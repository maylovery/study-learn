# Swift Task 实战指南：从创建、取消到那些容易踩的坑

> 在 Swift 并发里，几乎所有异步代码都跑在某个 `Task` 里。它看起来很简单，一个 `Task { }` 就能调用 async 方法，但"它在哪个线程执行""取消了为什么还在跑""页面关了请求为什么还回来"这些问题，很多人都踩过。这篇文章把 Task 的用法和坑系统地梳理一遍。

---

## 一、Task 是干什么的

Task 主要做两件事：

1. **在同步代码里开启异步上下文**：`viewDidLoad`、按钮点击这些方法是同步的，不能直接 `await`，需要用 `Task { }` 包一层
2. **作为并发执行的单位**：可以获取结果、可以取消、可以设置优先级

```swift
class ProfileViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task {
            do {
                let user = try await api.fetchUser()
                nameLabel.text = user.name
            } catch {
                showError(error)
            }
        }
    }
}
```

---

## 二、四种创建方式

| 方式 | 结构化 | 继承上下文 |
|---|---|---|
| Task { } | 否 | 继承 |
| Task.detached { } | 否 | 不继承 |
| async let | 是 | 继承 |
| TaskGroup | 是 | 继承 |

**继承的是三样东西**：当前的 actor 隔离、优先级、TaskLocal 值。

```swift
@MainActor
func onButtonTap() {
    Task {
        // 继承了 MainActor：这里在主线程
    }
    Task.detached {
        // 没有继承：这里不在主线程
    }
}
```

苹果的建议是**优先用 `Task { }`**，只有确实需要脱离当前上下文时才用 `Task.detached`。

---

## 三、结构化并发：async let 与 TaskGroup

**结构化**的意思是：子任务的生命周期被限制在父任务的作用域里。父任务结束前，子任务必须结束；父任务被取消，子任务**自动取消**；一个子任务出错，其他子任务也会被**自动取消**。

### 1. async let：固定几个请求并行

```swift
func loadHomePage() async throws -> HomePage {
    async let banner = api.fetchBanner()
    async let goods  = api.fetchGoods()
    async let coupon = api.fetchCoupon()

    return try await HomePage(banner: banner, goods: goods, coupon: coupon)
}
```

这里的 `HomePage` 通常就是一个普通的结构体，初始化方法是**同步**的：

```swift
struct HomePage {
    let banner: [Banner]
    let goods: [Goods]
    let coupon: Coupon?
}
```

那最后一行的 `try await` 在等什么？它等的是那三个 `async let` 的结果，等价于：

```swift
let b = try await banner
let g = try await goods
let c = try await coupon
return HomePage(banner: b, goods: g, coupon: c)
```

**三个请求在 `async let` 那三行就已经同时发出去了**，这里只是依次取结果，总耗时约等于最慢的那个请求。任何一个抛错，其余还没完成的请求会被自动取消。

实际项目里，**次要数据失败不应该拖垮整个页面**。比如优惠券接口挂了，首页还是应该正常展示：

```swift
let b = try await banner        // 主要数据：失败就整体失败
let g = try await goods
let c = try? await coupon       // 次要数据：失败了就是 nil
```

### 2. TaskGroup：数量不固定

```swift
func downloadImages(_ urls: [URL]) async -> [URL: UIImage] {
    await withTaskGroup(of: (URL, UIImage?).self) { group in
        for url in urls {
            group.addTask { (url, try? await download(url)) }
        }
        var result: [URL: UIImage] = [:]
        for await (url, image) in group {
            result[url] = image
        }
        return result
    }
}
```

### 3. 限制并发数

一次性往 TaskGroup 里加 1000 个任务，就会同时发出 1000 个请求。限流的写法是：**先放 N 个，每完成一个再补一个**。

```swift
func downloadAll(_ urls: [URL], maxConcurrent: Int = 4) async -> [URL: Data] {
    await withTaskGroup(of: (URL, Data?).self) { group in
        var iterator = urls.makeIterator()
        var result: [URL: Data] = [:]

        for _ in 0..<maxConcurrent {
            if let url = iterator.next() {
                group.addTask { (url, try? await fetch(url)) }
            }
        }
        while let (url, data) = await group.next() {
            result[url] = data
            if let next = iterator.next() {
                group.addTask { (next, try? await fetch(next)) }
            }
        }
        return result
    }
}
```

**怎么选**：数量固定、类型各不相同用 `async let`；数量运行时才知道、类型相同用 TaskGroup。

---

## 四、取消：只打标记，不会强行停止

`task.cancel()` **不会停止任务**，只是给它打一个"已取消"的标记。任务内部要自己检查：

```swift
let task = Task {
    for page in 1...100 {
        try Task.checkCancellation()        // 已取消就抛出 CancellationError
        let data = try await api.fetch(page: page)
        process(data)
    }
}

task.cancel()
```

系统的异步 API（`URLSession` 的 async 方法、`Task.sleep`）会自动响应取消。**自己写的循环和耗时计算，要自己检查**，否则取消了照样跑完。

### 一个隐蔽的坑：try? 会吞掉取消

```swift
let task = Task {
    for i in 1...5 {
        print("第\(i)次")
        try? await Task.sleep(for: .seconds(1))
    }
}
try? await Task.sleep(for: .seconds(2.5))
task.cancel()
```

输出：

```
0.0s 第1次
1.0s 第2次
2.0s 第3次
2.5s 第4次
2.5s 第5次
```

取消之后任务并没有停，只是 `sleep` 不再等待了。原因是 **`try?` 把 `CancellationError` 一起吞掉了**，循环照常往下走。要么在循环里检查 `Task.isCancelled`，要么改成 `try` 让错误抛出去。

### 取消的传播

- `async let`、TaskGroup 的子任务：父任务取消时**自动取消**
- 在任务里创建的 `Task { }`：**不会**自动取消
- `Task.detached { }`：**不会**自动取消

---

## 五、最常见的误解：Task { } 不等于后台线程

很多人以为 `Task { }` 里的代码会在后台执行。其实它会**继承当前的 actor**，在 ViewController 里创建的 Task 依然跑在主线程上：

```swift
// 在 UIViewController 里
Task {
    let result = heavyCompute()     // ❌ 同步的耗时计算，照样卡主线程
    label.text = result
}
```

只有遇到 `await` 并真正挂起时，主线程才会被让出来。同步的耗时计算要放到非主线程的上下文里：

```swift
Task {
    let result = await Task.detached {
        heavyCompute()              // 只有这一段在后台
    }.value
    label.text = result             // 回来后自然在主线程
}
```

**外层 `Task { }` 留在主线程，只把真正耗时的那一小段放进 `Task.detached`**。这样更新 UI 的代码不需要任何切换，也不会忘记切回主线程。

---

## 六、从后台切回主线程的几种写法

如果已经在 `Task.detached` 里了，想回到主线程更新 UI，有这几种方式：

**1. await MainActor.run { }**

```swift
Task.detached {
    let result = heavyCompute()
    await MainActor.run {
        self.nameLabel.text = result
    }
}
```

最直接，也可以带返回值。注意 `MainActor.run` 里的闭包是同步的，**里面不能再写 await**。

**2. 调用 @MainActor 的方法（推荐）**

```swift
Task.detached {
    let result = heavyCompute()
    await self.render(result)       // await 时自动切到主线程
}

func render(_ text: String) {       // ViewController 本身是 @MainActor
    nameLabel.text = text
}
```

调用 `@MainActor` 的方法时，`await` 本身就完成了切换，UI 逻辑也集中在一处。

**3. Task { @MainActor in }**

```swift
Task.detached {
    let result = heavyCompute()
    Task { @MainActor in
        self.nameLabel.text = result
    }
}
```

**不等待**，提交更新后后面的代码直接往下执行。

**4. DispatchQueue.main.async**

能用，但编译器不知道这段代码在主线程，失去了 Swift 并发的编译期检查，在 async 代码里不推荐。

另外要注意：**不要用 `MainActor.assumeIsolated`**。它的意思是"断言当前已经在主线程"，在 `Task.detached` 里并不成立，会直接崩溃。

---

## 七、生命周期与内存

### 1. 非结构化任务不会自动取消

页面关了，`Task { }` 还在跑，请求回来照样执行回调。耗时的任务要保存起来，合适的时机取消：

```swift
final class FeedViewController: UIViewController {
    private var loadTask: Task<Void, Never>?

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadTask = Task { await viewModel.load() }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        loadTask?.cancel()
    }
}
```

SwiftUI 的 `.task { }` 修饰符会在视图消失时**自动取消**，比在 `onAppear` 里手动创建 Task 更安全。

### 2. 永不结束的任务会导致内存泄漏

Task 会强引用闭包里捕获的 `self`，**直到任务结束**。短任务结束后自动释放，一般没问题。但如果是监听一个流、永远不会结束的任务，self 就永远不会释放：

```swift
// ❌ 监听永不结束，self 永远不释放
task = Task {
    for await event in eventStream {
        self.handle(event)
    }
}

// ✅ 弱引用 + 销毁时取消
task = Task { [weak self] in
    for await event in eventStream {
        guard let self else { return }
        self.handle(event)
    }
}
```

### 3. cell 复用时要取消旧任务

列表里用 Task 加载图片，cell 被复用时如果不取消旧任务，快速滑动时旧图片可能在新数据之后才回来，**出现图片错位**：

```swift
final class GoodsCell: UICollectionViewCell {
    private var imageTask: Task<Void, Never>?

    func configure(with url: URL) {
        imageTask?.cancel()
        imageTask = Task {
            let image = try? await ImageLoader.shared.load(url)
            guard !Task.isCancelled else { return }
            imageView.image = image
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageView.image = nil
    }
}
```

---

## 八、和回调风格的旧代码桥接

大部分项目的网络层还是回调风格，可以用 continuation 包一层 async 版本，业务逐步迁移：

```swift
func fetchUser() async throws -> User {
    try await withCheckedThrowingContinuation { continuation in
        network.request(.userInfo) { result in
            switch result {
            case .success(let user):
                continuation.resume(returning: user)
            case .failure(let error):
                continuation.resume(throwing: error)
            }
        }
    }
}
```

**`resume` 必须且只能调用一次**：调用两次会崩溃；一次都不调，调用方会永远挂起，而且不会有任何报错。回调有多个出口（成功、失败、超时、取消）时，每条路径都要确认。开发阶段用 `withChecked...` 版本，它会在 Debug 下检查 resume 的次数。

---

## 九、面试常问

**Q：Task { } 和 Task.detached { } 有什么区别？**

`Task { }` 继承当前的 actor、优先级和 TaskLocal 值；`Task.detached { }` 都不继承。在 `@MainActor` 的方法里创建 `Task { }`，任务仍然跑在主线程上。

**Q：Task 的取消是怎么工作的？**

协作式取消。`cancel()` 只设置标记，任务内部要调用 `Task.checkCancellation()` 或检查 `Task.isCancelled`。结构化并发里取消会自动传播给子任务，非结构化任务不会。

**Q：Task { } 里的代码是在后台线程执行吗？**

不一定。它继承当前 actor，在 ViewController 里创建的任务仍然在主线程执行，同步的耗时计算照样会卡住主线程。

**Q：async let 和 TaskGroup 怎么选？**

数量固定、类型各不相同用 `async let`；数量运行时才知道、类型相同用 TaskGroup。

**Q：Swift 并发和 GCD 相比有什么优势？**

编译器检查线程安全；结构化并发自动管理子任务的生命周期和取消；`await` 挂起任务而不阻塞线程，线程数约等于 CPU 核数，不会出现 GCD 那样的线程爆炸；代码按顺序书写，没有回调嵌套。

**Q：为什么不能在 async 代码里用信号量等待另一个任务？**

Swift 并发的线程池线程数有限，要求任务不阻塞线程。如果所有线程都阻塞在信号量上，负责产出结果的那个任务就没有线程可以运行，整体会卡死。

---

## 十、总结

1. **Task { } 继承上下文，Task.detached 不继承**：优先用 `Task { }`，detached 只包住真正需要脱离当前 actor 的那一小段
2. **Task { } 不等于后台线程**：在主线程上下文里创建的任务，同步耗时计算照样卡主线程
3. **取消是协作式的**：`cancel()` 只打标记，自己的循环要检查，小心 `try?` 吞掉取消
4. **非结构化任务要自己管理生命周期**：保存引用、及时取消，长期运行的任务注意循环引用

掌握这四点，Task 基本就能用得放心了。
