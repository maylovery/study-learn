# 01 Actor

> Actor 是 Swift 5.5 随并发模型引入的引用类型，用来**保护可变状态，在编译期防止数据竞争**：同一时刻只允许一个任务访问它的内部状态，外部访问必须 `await`。
> 本篇回答：actor 解决了什么问题？隔离规则有哪些？底层是怎么执行的？什么是可重入、为什么会出 bug、怎么处理？`@MainActor` 是什么？什么时候不该用 actor？

---

## 1. 基本用法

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

// cache.store(image, for: url)   ❌ 编译错误：跨 actor 调用必须 await
// cache.cache[url] = image       ❌ 编译错误：不能从外部修改 actor 的属性
```

actor 和 class 的相同点：引用类型、可以有属性和方法、可以遵守协议。
不同点：**不支持继承**；内部可变状态被隔离，外部只能通过 `await` 访问。

---

## 2. 它解决了什么问题

以前保护共享状态靠锁或串行队列：

```swift
final class ImageCache {
    private var cache: [URL: UIImage] = [:]
    private let lock = NSLock()

    func store(_ image: UIImage, for url: URL) {
        lock.lock(); defer { lock.unlock() }
        cache[url] = image
    }

    func image(for url: URL) -> UIImage? {
        cache[url]      // 忘记加锁，编译器不会提醒，线上偶现崩溃
    }
}
```

**锁的问题是全靠人自觉**：新加一个方法忘了加锁、读的时候觉得"读一下没事"不加锁，编译器都发现不了，只会表现为线上偶现的崩溃或数据错乱。

actor 把这件事交给编译器：**只要是 actor 的可变状态，外部一律不能同步访问，漏写 `await` 直接编译失败。**

另一个区别在等待方式：
- 锁：拿不到锁时**阻塞线程**
- actor：排队时**挂起任务**，线程可以去执行其他任务

---

## 3. 隔离规则

| 规则 | 说明 |
|---|---|
| 内部访问不需要 await | actor 自己的方法里直接读写属性，已经处于隔离区内 |
| 外部访问必须 await | 调用 actor 的方法、读取它的 `var` 属性，本质是排队进入 actor |
| 外部不能修改属性 | 即使加了 await 也不行，只能通过 actor 的方法修改 |
| `nonisolated` | 不访问可变状态的成员可以标记为 `nonisolated`，外部同步调用 |
| `let` 常量 | 同一模块内，`Sendable` 类型的 `let` 属性可以不用 await 直接读，因为它不会变化 |
| 跨边界的值必须 `Sendable` | 传入、传出 actor 的参数和返回值必须能安全地跨并发域传递 |
| `isolated` 参数 | 函数参数标为 `isolated`，函数体就运行在该 actor 上，可以直接访问它的状态 |

```swift
actor Account {
    let id: String                          // 外部可以直接读
    private var balance = 0

    init(id: String) { self.id = id }

    nonisolated var description: String {   // 只用了 id，不涉及 balance
        "Account \(id)"
    }

    func deposit(_ amount: Int) {
        balance += amount
    }

    func transfer(_ amount: Int, to other: Account) async {
        balance -= amount
        await other.deposit(amount)         // 访问另一个 actor 仍然要 await
    }
}

// isolated 参数：函数体运行在 account 上，内部不用 await
func audit(_ account: isolated Account) {
    account.deposit(0)
}
```

**`nonisolated` 的常见用途**：实现 `Hashable`、`CustomStringConvertible` 这类要求同步实现的协议时，只用 `let` 常量来实现。

---

## 4. 底层是怎么执行的

- 每个 actor 可以理解为有一个**待执行任务队列**，由它的**执行器（executor）**串行地一个个执行
- 默认 actor 的执行器运行在系统的**协作式线程池**上（线程数约等于 CPU 核数）
- **actor 不绑定线程**：这一次在线程 A 上执行，挂起恢复后可能在线程 B 上。它保证的只是"串行访问"，不是"同一个线程"
- 从一个 actor 调用另一个 actor 的方法，需要从当前执行器**切换**到目标执行器（称为 hop），切换有一定开销，但不需要创建线程
- 高优先级任务在等待低优先级任务占用的 actor 时，运行时会**提升**正在执行的任务的优先级，缓解优先级反转

**只有 `@MainActor` 保证在主线程执行。** 所以在普通 actor 里不要依赖线程局部存储，也不要假设代码跑在某个特定线程上。

---

## 5. 可重入（最重要的坑）

### 5.1 现象

**actor 保证同一时刻只有一个任务在执行，但不保证一个方法从头执行到尾不被打断。**

方法里遇到 `await` 时，当前任务挂起，**这期间其他任务可以进入同一个 actor 修改状态**。挂起的任务恢复后，之前读到的状态可能已经过期了。

### 5.2 示例：actor 里也会丢失更新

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

输出：
```
1
```

期望是 10，实际通常是 1。原因：10 个任务依次进入 actor，每个都读到 `value == 0`，然后都在 `sleep` 处挂起；恢复后各自写入 `0 + 1`。**actor 没有被同时访问，但"读-改-写"被 await 拆成了两段，中间被别人插入了。**

修正：不要让读和写跨过 await。

```swift
func incrementSlowly() async {
    try? await Task.sleep(for: .milliseconds(100))
    value += 1           // 读和写在同一段没有 await 的代码里完成
}
```

### 5.3 示例：图片重复下载

```swift
actor ImageLoader {
    private var cache: [URL: UIImage] = [:]

    func load(_ url: URL) async throws -> UIImage {
        if let cached = cache[url] { return cached }

        let image = try await download(url)   // 挂起点：其他任务可以进来
        cache[url] = image
        return image
    }
}
```

两个任务同时加载同一张图：第一个在 `download` 处挂起，第二个进来发现缓存还是空的，于是也开始下载，**同一张图被下载两次**。

修正：**缓存进行中的任务，而不只是结果**。

```swift
actor ImageLoader {
    private var cache: [URL: UIImage] = [:]
    private var inFlight: [URL: Task<UIImage, Error>] = [:]

    func load(_ url: URL) async throws -> UIImage {
        if let cached = cache[url] { return cached }
        if let task = inFlight[url] { return try await task.value }   // 已有人在下载，等它

        let task = Task { try await download(url) }
        inFlight[url] = task                     // 在第一个 await 之前就登记
        defer { inFlight[url] = nil }

        let image = try await task.value
        cache[url] = image
        return image
    }
}
```

### 5.4 原则

1. **每个 `await` 之后，都要假设 actor 的状态可能已经变了**
2. 需要保证一致的"检查 + 修改"，放在同一段没有 `await` 的代码里完成
3. 需要"占位"的场景，在第一个 `await` 之前就把占位写进状态（如上面的 `inFlight`）

### 5.5 为什么要设计成可重入

如果 actor 不可重入，A 在等 B、B 又回调 A，就会互相等待形成**死锁**。可重入避免了这类死锁，代价是需要开发者自己处理 await 前后的状态变化。

---

## 6. @MainActor 与全局 actor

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

| 用法 | 说明 |
|---|---|
| 标注类型 | 类型的所有成员都在主线程执行；`UIViewController`、`UIView` 本身已标注 |
| 标注方法、属性、闭包 | 只约束这一部分 |
| `await MainActor.run { }` | 在非主线程上下文中切到主线程执行一段代码 |
| `MainActor.assumeIsolated { }` | 断言当前已在主线程，同步执行；用于和旧代码（例如确定在主线程回调的 delegate）桥接，**断言失败会崩溃** |
| `@globalActor` | 自定义全局 actor，例如给数据库访问定义一个 `@DatabaseActor` |

以前切主线程要手写 `DispatchQueue.main.async`，忘了切就是 UI 在子线程更新；现在由编译器检查。

较新的 Swift 版本还提供了"**默认主 actor 隔离**"的工程设置，开启后未标注的代码默认运行在 MainActor 上，UI 层不用到处写 `@MainActor`（具体版本和配置以官方文档为准）。

---

## 7. Actor 与 Sendable

- actor 本身自动遵守 `Sendable`：它内部有隔离保护，可以安全地在并发域之间传递
- 传入、传出 actor 的值必须是 `Sendable`，否则可能在 actor 外被并发修改，隔离就失去了意义
- 值类型（所有成员都是 Sendable）自动满足；class 一般要求 `final` 且只有不可变的 Sendable 属性
- 内部用锁保证线程安全的 class，可以标注 `@unchecked Sendable`，表示"由开发者自己保证"，编译器不再检查。迁移期常用，但必须有注释说明保护方式

Swift 6 语言模式下，这些检查从警告变成编译错误。

---

## 8. 什么时候不用 actor

**actor 最大的代价是"async 传染"**：只要访问 actor，调用方就必须是 async 的，调用方的调用方也要跟着变。

| 方案 | 编译期检查 | 调用方式 | 等待时 | 适合 |
|---|---|---|---|---|
| **actor** | 有 | 调用方必须 async | 挂起任务，不占线程 | 新写的 Swift 并发代码、状态较复杂的服务 |
| **锁**（`NSLock`、`os_unfair_lock`，iOS 18 起的 `Mutex`） | 无（`Mutex` 配合 Sendable 有部分保证） | 同步 | 阻塞线程 | 调用频繁、必须同步返回的底层代码 |
| **串行队列** | 无 | 同步或异步 | `sync` 会阻塞线程 | 老代码、需要兼容 OC |

适合用锁而不是 actor 的典型场景：
- 被大量同步代码调用的底层接口（路由、配置读取、埋点）
- 临界区极短、调用极频繁（每次 actor 切换的开销相对不可忽略）
- 需要给 OC 代码调用的接口

---

## 9. 常见坑

1. **忽略可重入**：以为 actor 方法是原子的，跨 await 做"检查后修改"（5.2、5.3）。
2. **以为 actor 绑定某个线程**：只有 `@MainActor` 绑定主线程。
3. **在 actor 里执行耗时的同步计算**：actor 是串行的，一个耗时方法会让其他所有访问排队。耗时计算应该放在 actor 外面，只把结果交给 actor。
4. **在 async 上下文里用信号量或锁等待另一个任务的结果**：协作式线程池的线程数有限，阻塞线程可能导致整个池子卡住。
5. **把被大量同步调用的单例直接改成 actor**：所有调用点都要改成 async，改造面远超预期。
6. **滥用 `nonisolated(unsafe)`、`@unchecked Sendable` 消除报错**：等于关掉了检查，问题依然存在。
7. **`MainActor.assumeIsolated` 用在不确定是否主线程的地方**：断言失败直接崩溃。

---

## 10. 高频面试题（附答案）

### Q1：actor 是什么？解决了什么问题？
actor 是 Swift 并发里用来保护可变状态的引用类型。同一时刻只允许一个任务访问它的内部状态，外部访问必须 await。相比锁，最大的优势是**编译期检查**：漏写 await 直接编译不过，不会出现因为漏加锁导致的线上偶现崩溃。另外排队等待时挂起的是任务，不阻塞线程。

### Q2：actor 和 class 有什么区别？
相同点：都是引用类型，都可以有属性、方法、遵守协议。区别：actor 的可变状态被隔离，外部只能通过 await 访问、不能直接修改属性；actor 不支持继承；actor 自动遵守 Sendable。

### Q3：为什么外部访问 actor 必须 await？
因为外部调用需要排队进入 actor 的串行执行队列，可能要等前面的任务执行完，所以是一个潜在的挂起点，必须标记 await。内部访问已经在隔离区内，所以不需要。

### Q4：什么是 actor 的可重入？会导致什么问题？怎么解决？
actor 方法遇到 await 挂起时，其他任务可以进入同一个 actor 修改状态，恢复后之前读到的状态可能已经过期。典型问题：跨 await 的"读-改-写"丢失更新；图片加载时两个任务都认为缓存为空，重复下载。
解决：每个 await 之后都要重新确认状态；把"检查 + 修改"放在同一段没有 await 的代码里；需要占位时在第一个 await 之前写入状态，比如缓存进行中的 `Task` 而不只是结果。

### Q5：为什么 actor 要设计成可重入的？
如果不可重入，A 等待 B、B 又回调 A 时会互相等待形成死锁。可重入避免了这类死锁，代价是开发者要处理 await 前后的状态变化。

### Q6：actor 的方法在哪个线程上执行？
普通 actor 不绑定线程，运行在系统的协作式线程池上，每次执行、每次挂起恢复都可能在不同线程上，它只保证串行访问。只有 `@MainActor` 保证在主线程。

### Q7：actor 会死锁吗？
正常使用下，actor 之间互相 await 不会像锁那样死锁，因为 actor 是可重入的，等待时挂起任务而不是阻塞线程。但如果在 async 代码里用信号量或锁**阻塞线程**去等待另一个任务，就可能把协作式线程池耗尽，造成整体卡死。

### Q8：`nonisolated` 有什么用？
标记不访问 actor 可变状态的成员，外部可以同步调用，不需要 await。常用于实现要求同步的协议（Hashable、CustomStringConvertible），或者只依赖 `let` 常量的计算属性。

### Q9：`@MainActor` 是什么？和 `DispatchQueue.main.async` 有什么区别？
`@MainActor` 是全局 actor，保证代码在主线程执行。区别在于它是**编译期约束**：从非主线程上下文调用 `@MainActor` 的方法，编译器会要求 await，不会出现忘了切主线程的问题；而 `DispatchQueue.main.async` 完全靠开发者自觉。

### Q10：`MainActor.run` 和 `MainActor.assumeIsolated` 的区别？
`MainActor.run` 是异步地切到主线程执行，需要 await。`assumeIsolated` 是断言"当前已经在主线程"，同步执行；用于确定在主线程回调、但编译器无法得知的旧代码（例如 UIKit delegate），断言失败会崩溃。

### Q11：actor 和 Sendable 是什么关系？
actor 自动遵守 Sendable，可以安全地跨并发域传递。传入、传出 actor 的值必须是 Sendable，否则这个值可能在 actor 外被并发修改，隔离就失效了。

### Q12：actor、锁、串行队列怎么选？
新写的 Swift 并发代码、状态复杂的服务优先用 actor，有编译期保证。被大量同步代码调用、临界区很短、需要给 OC 调用的底层接口用锁，避免 async 传染。老代码或需要兼容 OC 的场景用串行队列。

### Q13：把一个线程不安全的单例改成 actor 要注意什么？
1. **评估调用方**：所有调用点都要变成 async，如果单例被大量同步代码调用，改造成本很高，可能用锁更合适；
2. **检查可重入**：原来依赖"方法内顺序执行"的逻辑，在有 await 的地方要重新确认状态；
3. **跨边界的类型**要改成 Sendable；
4. **耗时操作移出 actor**，避免串行化后变成瓶颈。

### Q14：actor 里能执行耗时计算吗？
不建议。actor 是串行执行的，一个耗时的同步方法会让其他所有访问排队等待。应该在 actor 外（普通 async 函数或后台任务里）完成计算，只把结果交给 actor 保存。

---

## 11. 结合项目

**`RouterServiceManager` 的读写不一致**（HURouter）：

```swift
class RouterServiceManager: NSObject {
    private var allServices = [String: NSObject.Type]()
    private var lock = NSRecursiveLock()

    func register(...) {
        lock.lock()
        allServices[routableService.typeName] = serviceClass   // 写：加了锁
        lock.unlock()
    }

    func makeDestination<Protocol>(to routableService: RoutableService<Protocol>) -> Protocol? {
        guard let serviceClass = allServices[routableService.typeName] else {   // 读：没加锁
            return nil
        }
        return serviceClass.init() as? Protocol
    }
}
```

- 写入加了锁，读取没有。注册集中在启动阶段，实际触发概率很低，但严格来说读写并发时存在数据竞争。**这正是 actor 能在编译期拦下的那类问题。**
- 但这里**不适合直接改成 actor**：`makeDestination` 在业务代码里被大量同步调用，改成 actor 后所有调用点都要变成 async。更务实的做法是读取也加锁，或改用读写锁。
- 面试时用这个例子，可以同时说明"知道 actor 解决什么问题"和"知道它不是所有场景的最优解"。

**迁移到 Swift 6 时的建议**（组件化项目）：
- 自底向上：先改基础库（网络、存储、工具），再改业务模块
- UI 层统一 `@MainActor`，模型层改为 Sendable 的值类型
- 带状态的服务类：调用方已是 async 的改 actor；被同步调用的保留锁并标注 `@unchecked Sendable`，写清楚保护方式
