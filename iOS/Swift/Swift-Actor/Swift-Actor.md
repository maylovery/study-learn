# 深入理解 Swift Actor：它解决了什么，又埋了哪些坑

> 从 Swift 5.5 开始，`actor` 成了 Swift 并发的核心。很多人对它的理解停留在"加了 actor 就线程安全了"，但真正用起来才发现：它不绑定线程、会被"打断"、还会让调用方全变成 async。这篇文章从原理讲到坑，最后聊聊它什么时候不该用。

---

## 一、Actor 是什么

一句话：**Actor 是一种用来保护可变状态的引用类型，同一时刻只允许一个任务访问它的内部状态，外部访问必须 `await`。**

```swift
actor ImageCache {
    private var cache: [URL: UIImage] = [:]

    func image(for url: URL) -> UIImage? {
        cache[url]                          // 内部访问，不需要 await
    }

    func store(_ image: UIImage, for url: URL) {
        cache[url] = image
    }
}

let cache = ImageCache()

Task {
    await cache.store(image, for: url)      // 外部访问必须 await
    let img = await cache.image(for: url)
}

// cache.store(image, for: url)   ❌ 编译错误：缺少 await
// cache.cache[url] = image       ❌ 编译错误：不能从外部修改属性
```

它和 class 一样是引用类型，可以有属性、方法、遵守协议。区别在于：**不支持继承**，以及内部的可变状态被"隔离"了起来。

---

## 二、它到底解决了什么问题

在 actor 之前，保护共享状态靠的是锁或串行队列：

```swift
final class ImageCache {
    private var cache: [URL: UIImage] = [:]
    private let lock = NSLock()

    func store(_ image: UIImage, for url: URL) {
        lock.lock(); defer { lock.unlock() }
        cache[url] = image
    }

    func image(for url: URL) -> UIImage? {
        cache[url]      // 忘了加锁，编译器不会提醒
    }
}
```

**锁最大的问题是全靠人自觉。** 新加一个方法忘了加锁，或者觉得"只是读一下没关系"，编译器都发现不了，最后表现为线上偶现的崩溃和数据错乱，还特别难复现。

actor 把这件事交给了编译器：**只要是 actor 的可变状态，外部一律不能同步访问，漏写 `await` 直接编译失败。**

另一个区别在"等待"的方式：

- 锁：拿不到锁时，**线程被阻塞**
- actor：排队时，**任务被挂起**，线程可以去执行别的任务

---

## 三、隔离规则

记住这几条就够了：

- **内部访问不需要 await**：actor 自己的方法里，直接读写属性
- **外部访问必须 await**：调用方法、读取 `var` 属性，本质上是排队进入 actor
- **外部不能直接改属性**：加了 await 也不行，只能通过 actor 的方法修改
- **`nonisolated`**：不碰可变状态的成员，可以标记为 `nonisolated`，外部同步调用
- **`let` 常量**：同一模块内，Sendable 类型的 `let` 属性可以直接读，因为它不会变
- **跨边界的值必须是 Sendable**：传进、传出 actor 的数据要能安全跨并发域

```swift
actor Account {
    let id: String                          // 外部可以直接读
    private var balance = 0

    init(id: String) { self.id = id }

    nonisolated var description: String {   // 只用了 id，不涉及 balance
        "Account \(id)"
    }

    func deposit(_ amount: Int) {
        balance += amount                   // 内部直接改
    }
}
```

`nonisolated` 最常见的用法，是实现 `Hashable`、`CustomStringConvertible` 这类要求同步实现的协议。

---

## 四、Actor 跑在哪个线程上？

这是很多人的误解：**普通 actor 并不绑定线程。**

- 每个 actor 可以理解为有一个待执行的任务队列，由它的执行器（executor）串行执行
- 默认执行器运行在系统的**协作式程池**上，线程数约等于 CPU 核数
- 这一次在线程 A 上执行，挂起恢复后可能就到了线程 B

**actor 保证的是"串行访问"，而不是"同一个线程"。** 只有 `@MainActor` 保证在主线程执行。所以在普通 actor 里，不要依赖线程局部存储，也不要假设代码跑在某个特定线程上。

---

## 五、最大的坑：可重入

### 1. 现象

**actor 保证同一时刻只有一个任务在执行，但不保证一个方法从头执行到尾不被打断。**

方法里遇到 `await` 时，当前任务会挂起，**这期间其他任务可以进入同一个 actor，修改它的状态**。等挂起的任务恢复时，之前读到的状态可能已经过期了。

### 2. actor 里也会"丢失更新"

```swift
actor Counter {
    var value = 0

    func incrementSlowly() async {
        let current = value
        try? await Task.sleep(for: .milliseconds(100))   // 挂起点
        value = current + 1
    }
}

let counter = Counter()
await withTaskGroup(of: Void.self) { group in
    for _ in 0..<10 {
        group.addTask { await counter.incrementSlowly() }
    }
}
print(await counter.value)
```

你期望输出 10，实际输出通常是：

```
1
```

原因：10 个任务依次进入 actor，每个都读到 `value == 0`，然后都在 `sleep` 处挂起；恢复后各自写入 `0 + 1`。

**actor 并没有被同时访问，但"读-改-写"被 await 拆成了两段，中间被别人插了进来。**

修正方法是不让读和写跨过 await：

```swift
func incrementSlowly() async {
    try? await Task.sleep(for: .milliseconds(100))
    value += 1           // 读和写在同一段没有 await 的代码里完成
}
```

### 3. 图片重复下载

更贴近实际的例子：

```swift
actor ImageLoader {
    private var cache: [URL: UIImage] = [:]

    func load(_ url: URL) async throws -> UIImage {
        if let cached = cache[url] { return cached }

        let image = try await download(url)   // 挂起点
        cache[url] = image
        return image
    }
}
```

两个任务同时加载同一张图：第一个在 `download` 处挂起，第二个进来发现缓存还是空的，于是也开始下载。**同一张图被下载了两次。**

解决办法是**缓存"进行中的任务"，而不只是结果**：

```swift
actor ImageLoader {
    private var cache: [URL: UIImage] = [:]
    private var inFlight: [URL: Task<UIImage, Error>] = [:]

    func load(_ url: URL) async throws -> UIImage {
        if let cached = cache[url] { return cached }
        if let task = inFlight[url] {
            return try await task.value          // 已经有人在下载，等它就行
        }

        let task = Task { try await download(url) }
        inFlight[url] = task                     // 在第一个 await 之前登记
        defer { inFlight[url] = nil }

        let image = try await task.value
        cache[url] = image
        return image
    }
}
```

### 4. 三条原则

1. **每个 `await` 之后，都要假设 actor 的状态可能已经变了**
2. 需要保证一致的"检查 + 修改"，放在同一段**没有 await** 的代码里完成
3. 需要"占位"的场景，在**第一个 await 之前**就把占位写进状态

### 5. 为什么要设计成可重入？

如果 actor 不可重入，A 在等 B、B 又回调 A，两者就会互相等待，形成**死锁**。可重入避免了这类死锁，代价是需要开发者自己处理 await 前后的状态变化。

---

## 六、@MainActor

`@MainActor` 是系统提供的全局 actor，**保证代码在主线程执行**：

```swift
@MainActor
final class ProfileViewModel: ObservableObject {
    @Published var name = ""

    func load() async {
        let user = await api.fetchUser()    // 请求期间主线程被释放
        name = user.name                    // 恢复后一定在主线程
    }
}
```

几个常用的写法：

- **标注类型**：类型的所有成员都在主线程执行，UIKit 的 `UIViewController`、`UIView` 本身已经标注
- **`await MainActor.run { }`**：在非主线程的上下文中切到主线程执行一段代码
- **`MainActor.assumeIsolated { }`**：断言当前已在主线程并同步执行，用于和旧代码桥接，**断言失败会直接崩溃**

以前切主线程要手写 `DispatchQueue.main.async`，忘了切就是 UI 在子线程更新；现在由编译器帮你检查。

---

## 七、什么时候不该用 Actor

**actor 最大的代价是"async 传染"**：只要访问 actor，调用方就必须是 async 的，调用方的调用方也要跟着变。

| 方案    | 编译期检查 | 调用方式     | 等待时        |
| ----- | ----- | -------- | ---------- |
| actor | 有     | 必须 async | 挂起任务       |
| 锁     | 无     | 同步       | 阻塞线程       |
| 串行队列  | 无     | 同步或异步    | sync 会阻塞线程 |

我自己遇到过一个典型的例子：项目里有个路由服务的注册表，**写入的时候加了锁，读取的时候却没加**：

```swift
final class ServiceRegistry {
    private var services: [String: AnyObject.Type] = [:]
    private let lock = NSRecursiveLock()

    func register(_ key: String, _ type: AnyObject.Type) {
        lock.lock()
        services[key] = type          // 写：加了锁
        lock.unlock()
    }

    func service(for key: String) -> AnyObject.Type? {
        services[key]                 // 读：没加锁
    }
}
```

注册集中在启动阶段完成，平时触发的概率很低，但严格来说，读写同时发生时就是数据竞争。**这正是 actor 能在编译期拦下来的那类问题。**

但它并不适合改成 actor：读取方法在业务代码里被**大量同步调用**，改成 actor 之后，所有调用点都要加 `await`、变成 async，改造成本远远超过收益。更务实的做法是**读取也加上锁**，或者换成读写锁。

所以我的选择原则是：

- **新写的 Swift 并发代码、状态复杂的服务**：优先 actor，有编译期保证
- **被大量同步代码调用、临界区很短、需要给 OC 调用的底层接口**：用锁
- **老代码、需要兼容 OC**：串行队列

---

## 八、面试常问

**Q：actor 和锁相比，最大的优势是什么？**

编译期检查。漏写 await 直接编译不过，不会出现"忘了加锁导致线上偶现崩溃"的问题。另外排队时挂起的是任务，不阻塞线程。

**Q：什么是 actor 的可重入？**

方法里遇到 await 挂起时，其他任务可以进入同一个 actor 修改状态，恢复后之前读到的状态可能已经过期。解决办法是每个 await 之后重新确认状态，把"检查 + 修改"放在同一段没有 await 的代码里。

**Q：actor 在哪个线程执行？**

普通 actor 不绑定线程，运行在协作式线程池上，只保证串行访问。只有 `@MainActor` 保证在主线程。

**Q：actor 会死锁吗？**

actor 之间互相 await 不会死锁，因为它是可重入的，等待时挂起任务而不是阻塞线程。但如果在 async 代码里用信号量或锁去阻塞线程、等待另一个任务，就可能耗尽协作式线程池，导致整体卡死。

**Q：actor 里能做耗时计算吗？**

不建议。actor 是串行执行的，一个耗时方法会让其他所有访问排队。应该在 actor 外完成计算，只把结果交给 actor 保存。

---

## 九、总结

1. **actor 的价值在于编译期检查**：把"靠人自觉加锁"变成"编译器强制保证"
2. **actor 保证串行，不保证原子**：每个 await 都是一个可能被插队的点，这是最容易踩的坑
3. **actor 不是万能的**：它会让调用方全变成 async，对被大量同步调用的底层接口，锁往往是更务实的选择

理解这三点，基本就能在项目里用好 actor 了。
