# 02 Task

> `Task` 是 Swift 并发里**异步任务的基本单位**。它主要做两件事：一是在同步代码里开启异步上下文（按钮点击、`viewDidLoad` 里不能直接 await）；二是作为并发执行、取消、优先级的管理单位。
> 本篇回答：Task 有哪几种创建方式、各自继承什么？结构化和非结构化并发的区别？取消是怎么工作的？`Task {}` 在哪个线程执行？怎么和回调风格的旧代码桥接？有哪些内存和错误处理的坑？

---

## 1. 最常见的用法

```swift
class ProfileViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        // viewDidLoad 是同步方法，不能直接 await，用 Task 开启异步上下文
        Task {
            do {
                let user = try await api.fetchUser()
                nameLabel.text = user.name    // UIViewController 是 @MainActor，这里在主线程
            } catch {
                showError(error)
            }
        }
    }
}
```

---

## 2. 四种创建方式

| 方式 | 结构化 | 继承上下文 | 典型场景 |
|---|---|---|---|
| `Task { }` | 否 | **继承**当前 actor、优先级、TaskLocal | 从同步代码进入异步，最常用 |
| `Task.detached { }` | 否 | **不继承** actor 和 TaskLocal（可以指定优先级） | 明确需要脱离当前 actor 的工作，很少用 |
| `async let` | 是 | 继承 | 固定数量的几个子任务并行 |
| `withTaskGroup` / `withThrowingTaskGroup` | 是 | 继承 | 数量动态的一批子任务并行 |

苹果建议**优先用 `Task {}`**，只有确实需要脱离上下文时才用 `Task.detached`。

### 2.1 继承的是什么

```swift
@MainActor
func onButtonTap() {
    Task {
        // 继承了 MainActor：这里在主线程执行
    }
    Task.detached {
        // 没有继承：这里不在 MainActor 上，访问 UI 需要 await MainActor.run
    }
}
```

继承的三样东西：
1. **actor 隔离**：在 `@MainActor` 的上下文里创建，任务也跑在 MainActor 上
2. **优先级**
3. **TaskLocal 值**（随任务传递的上下文，例如链路追踪 ID）

---

## 3. 结构化并发

**结构化**的意思是：子任务的生命周期被限制在父任务的作用域内。

- 父任务结束前，所有子任务必须结束
- 父任务被取消，子任务**自动取消**
- 一个子任务抛错，其他子任务**自动取消**，错误向上传播

`Task {}` 和 `Task.detached {}` 是**非结构化**的：创建后独立运行，不会随创建它的作用域结束而取消，需要自己保存和管理。

### 3.1 async let：固定几个任务并行

```swift
func loadHomePage() async throws -> HomePage {
    async let banner = api.fetchBanner()
    async let goods  = api.fetchGoods()
    async let coupon = api.fetchCoupon()

    // 三个请求同时发出，这里等全部完成
    return try await HomePage(banner: banner, goods: goods, coupon: coupon)
}
```

替代以前 `DispatchGroup` 的 `enter` / `leave` / `notify`。其中一个请求抛错时，另外两个会被自动取消。

### 3.2 TaskGroup：数量不固定

```swift
func downloadImages(_ urls: [URL]) async -> [URL: UIImage] {
    await withTaskGroup(of: (URL, UIImage?).self) { group in
        for url in urls {
            group.addTask { (url, try? await download(url)) }
        }
        var result: [URL: UIImage] = [:]
        for await (url, image) in group {      // 按完成顺序依次拿结果
            result[url] = image
        }
        return result
    }
}
```

不需要子任务的返回值时，可以用 `withDiscardingTaskGroup`，避免结果在内存里堆积。

### 3.3 TaskGroup 限制并发数

一次性添加 1000 个下载任务会同时发起 1000 个请求。限流写法：先放 N 个，每完成一个再补一个。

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

### 3.4 async let 和 TaskGroup 怎么选

| | async let | TaskGroup |
|---|---|---|
| 数量 | 编译期固定 | 运行时动态 |
| 返回类型 | 各不相同 | 统一 |
| 例子 | 首页同时请求 banner、商品、优惠券 | 批量下载一组图片 |

---

## 4. 取消

### 4.1 协作式取消

`task.cancel()` **不会强行停止任务**，只是给任务打一个"已取消"标记。任务内部要主动检查：

```swift
let task = Task {
    for page in 1...100 {
        try Task.checkCancellation()        // 已取消则抛出 CancellationError
        // 或：if Task.isCancelled { break }
        let data = try await api.fetch(page: page)
        process(data)
    }
}

task.cancel()
```

系统的异步 API（`URLSession` 的 async 方法、`Task.sleep`）本身会响应取消并抛出 `CancellationError`。**自己写的循环和耗时计算要自己检查**，否则取消后照样跑完。

### 4.2 示例：`try?` 吞掉取消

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

输出（带时间）：
```
0.0s 第1次
1.0s 第2次
2.0s 第3次
2.5s 第4次      ← 取消后 sleep 立刻抛错，被 try? 吞掉，循环继续
2.5s 第5次
```

取消之后任务并没有停，只是 `sleep` 不再等待。**`try?` 会把 `CancellationError` 一起吞掉**，需要在循环里显式检查 `Task.isCancelled`，或者改用 `try` 让错误抛出去。

### 4.3 取消时立即执行清理

旧的回调接口不懂 Swift 的取消，可以用 `withTaskCancellationHandler` 在取消时主动取消底层请求：

```swift
func fetchData() async throws -> Data {
    let request = LegacyRequest(url: url)
    return try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { continuation in
            request.start { result in continuation.resume(with: result) }
        }
    } onCancel: {
        request.cancel()    // 任务被取消时立即调用，可能在任意线程执行
    }
}
```

### 4.4 取消的传播

| | 父任务取消时 |
|---|---|
| `async let`、TaskGroup 的子任务 | 自动取消 |
| 在任务里创建的 `Task {}` | **不会**自动取消 |
| `Task.detached {}` | **不会**自动取消 |

---

## 5. 结果与错误

```swift
let task = Task { () throws -> User in
    try await api.fetchUser()
}

let user = try await task.value      // 等待结果，错误会在这里重新抛出
let result = await task.result       // 以 Result 形式拿到，不抛出
```

**不读取 `value` 的任务，错误会被静默吞掉**：

```swift
Task {
    try await api.submit()    // 抛错了，但没人读取 task.value，错误就这样消失
}
```

所以"发出去就不管"的任务，内部必须 `do-catch` 自己处理错误（提示用户、上报日志）。

---

## 6. `Task {}` 不等于后台线程

**这是最常见的误解。**

`Task {}` 会继承当前的 actor。在 ViewController 里创建的 Task，依然跑在 **MainActor** 上：

```swift
// 在 UIViewController 里
Task {
    let result = heavyCompute()     // ❌ 同步的耗时计算，照样卡主线程
    label.text = result
}
```

只有遇到 `await` 并真正挂起时，主线程才会被让出来。同步的耗时计算要放到非主线程的上下文里执行：

```swift
Task {
    let result = await Task.detached(priority: .userInitiated) {
        heavyCompute()              // 在后台执行
    }.value
    label.text = result             // 回到 MainActor
}
```

也可以把计算封装进一个不在 MainActor 上的 async 函数。较新的 Swift 版本调整了非隔离 async 函数的默认执行位置，并提供 `@concurrent` 明确标记"在后台并发执行"，具体行为以所用版本的官方文档为准。

### 6.1 协作式线程池与"向前推进"

- Swift 并发的任务运行在**协作式线程池**上，线程数约等于 CPU 核数，不会像 GCD 那样线程爆炸
- 前提是**任务不阻塞线程**：`await` 挂起时线程会去执行别的任务
- **不要在 async 上下文里用信号量、锁去等待另一个任务的结果**。线程数有限，如果所有线程都在阻塞等待，负责产出结果的任务就没有线程可用，整个池子卡死
- 长时间的同步循环里可以调用 `await Task.yield()`，主动让出执行机会

---

## 7. 生命周期与内存

### 7.1 非结构化任务不会自动取消

页面关闭了，`Task {}` 还在跑，请求回来照样执行回调。长时间运行的任务要保存起来，在合适的时机取消：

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

SwiftUI 的 `.task { }` 修饰符在视图消失时**自动取消**，比在 `onAppear` 里手动创建 Task 更安全。

### 7.2 Task 会持有捕获的对象直到结束

- Task 的闭包强引用捕获的 `self`，**短任务结束后就释放**，一般没问题
- 但如果是**永远不结束的任务**（例如 `for await` 监听一个 AsyncStream），self 就永远不会释放
- 如果 self 还持有这个 task，就形成循环引用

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
deinit { task?.cancel() }
```

### 7.3 cell 复用时要取消旧任务

```swift
final class GoodsCell: UICollectionViewCell {
    private var imageTask: Task<Void, Never>?

    func configure(with url: URL) {
        imageTask?.cancel()
        imageTask = Task {
            let image = try? await ImageLoader.shared.load(url)
            guard !Task.isCancelled else { return }    // cell 已被复用，不再赋值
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

不取消的话，快速滑动时旧图片可能在新数据之后才回来，**出现图片错位**。

---

## 8. 与旧代码桥接

### 8.1 回调 → async

```swift
func fetchUser() async throws -> UserModel {
    try await withCheckedThrowingContinuation { continuation in
        NetWorkRequest(UserApi.info, modelType: UserModel.self) { model, _ in
            continuation.resume(returning: model)
        } failureCallback: { error in
            continuation.resume(throwing: APIError(error.message))
        }
    }
}
```

**`resume` 必须且只能调用一次：**
- 调用两次：崩溃
- 一次都不调：调用方**永远挂起**，且不报任何错

回调有多个出口（成功、失败、超时、被取消）时尤其要检查每条路径。`withChecked...` 版本在 Debug 下会检查 resume 的次数，开发阶段优先使用；`withUnsafe...` 版本没有检查，性能略好。

### 8.2 async → 回调（给 OC 或旧代码调用）

```swift
@objc func loadUser(completion: @escaping (UserModel?, Error?) -> Void) {
    Task {
        do {
            completion(try await fetchUser(), nil)
        } catch {
            completion(nil, error)
        }
    }
}
```

---

## 9. 优先级与 TaskLocal

```swift
Task(priority: .userInitiated) { ... }   // 用户正在等待的结果
Task(priority: .background) { ... }      // 预加载、清理缓存
```

- 优先级影响调度顺序，**不是**保证先完成
- 高优先级任务等待低优先级任务的结果时，运行时会**提升**被等待任务的优先级，缓解优先级反转

`@TaskLocal` 是随任务向下传递的上下文值，子任务会继承：

```swift
enum Trace {
    @TaskLocal static var requestID: String?
}

await Trace.$requestID.withValue(UUID().uuidString) {
    await api.fetchUser()      // 内部任意位置都能读到 Trace.requestID，用于日志串联
}
```

---

## 10. 常用 API 速查

| API | 作用 |
|---|---|
| `Task { }` / `Task.detached { }` | 创建非结构化任务 |
| `task.value` / `task.result` | 等待并获取结果 |
| `task.cancel()` | 标记取消 |
| `Task.isCancelled` / `Task.checkCancellation()` | 检查取消 |
| `withTaskCancellationHandler` | 取消时立即执行清理 |
| `Task.sleep(for:)` | 挂起一段时间，不阻塞线程，响应取消 |
| `Task.yield()` | 主动让出执行机会 |
| `async let` / `withTaskGroup` | 结构化并发 |
| `withCheckedThrowingContinuation` | 回调转 async |
| `@TaskLocal` | 随任务传递的上下文 |

---

## 11. 常见坑

1. **以为 `Task {}` 在后台执行**：在 MainActor 上下文里创建，同步耗时计算照样卡主线程（第 6 节）。
2. **以为 `cancel()` 会停止任务**：只是打标记，自己的循环和计算要检查（4.1）。
3. **`try?` 吞掉 `CancellationError`**，取消后循环继续执行（4.2）。
4. **非结构化任务没有保存和取消**，页面关闭后回调仍在执行。
5. **永不结束的任务强引用 self**，导致页面无法释放（7.2）。
6. **cell 复用时没有取消旧任务**，出现图片错位（7.3）。
7. **任务内的错误没有处理**，不读 `value` 时被静默吞掉（第 5 节）。
8. **continuation 没有 resume 或 resume 多次**：前者永久挂起，后者崩溃（8.1）。
9. **async 里用信号量等待其他任务**，可能耗尽协作式线程池（6.1）。
10. **随手用 `Task.detached`**：丢失 actor 和优先级上下文，还要手动切回主线程。

---

## 12. 高频面试题（附答案）

### Q1：Task 的作用是什么？
一是从同步代码进入异步上下文，比如在 `viewDidLoad`、按钮点击里调用 async 接口；二是作为并发执行的单位，可以获取结果、取消、设置优先级。

### Q2：`Task {}` 和 `Task.detached {}` 有什么区别？
`Task {}` 继承当前的 actor 隔离、优先级和 TaskLocal 值；`Task.detached {}` 都不继承（可以显式指定优先级）。例如在 `@MainActor` 的方法里创建 `Task {}`，任务仍然跑在主线程上；`Task.detached` 则不在 MainActor 上，访问 UI 要手动切回。苹果建议优先用 `Task {}`。

### Q3：什么是结构化并发？和非结构化有什么区别？
结构化并发（`async let`、TaskGroup）的子任务生命周期被限制在父作用域内：父任务结束前子任务必须结束，父任务取消时子任务自动取消，一个子任务出错会取消其他子任务。非结构化任务（`Task {}`、`Task.detached`）创建后独立运行，不会自动取消，需要自己保存引用和管理。

### Q4：`async let` 和 TaskGroup 怎么选？
数量在编译期固定、返回类型各不相同，用 `async let`，比如首页同时请求 banner、商品、优惠券。数量在运行时才知道、返回类型相同，用 TaskGroup，比如批量下载一组图片。

### Q5：Task 的取消是怎么工作的？
协作式取消：`cancel()` 只是设置标记，不会强行停止。任务内部要调用 `Task.checkCancellation()` 抛出错误，或检查 `Task.isCancelled` 提前返回。系统异步 API（URLSession、Task.sleep）会自动响应取消。结构化并发中取消会自动传播给子任务，非结构化任务不会。

### Q6：怎么让不支持取消的旧接口也能被取消？
用 `withTaskCancellationHandler`，在 `onCancel` 里调用旧接口自己的取消方法（例如取消网络请求）。注意 `onCancel` 可能在任意线程上立即执行，里面的操作要线程安全。

### Q7：`Task {}` 里的代码在哪个线程执行？是后台线程吗？
不一定是后台线程。`Task {}` 继承当前 actor，在 ViewController 等 `@MainActor` 上下文里创建的任务仍然在主线程执行，同步耗时计算照样会卡住主线程。只有 await 挂起时才让出主线程。要在后台执行同步计算，需要放到非主 actor 的上下文里，比如 `Task.detached` 或一个非 MainActor 的 async 函数。

### Q8：Task 会造成循环引用吗？
Task 会强引用闭包捕获的对象，直到任务结束。短任务结束后自动释放，一般没问题。但如果任务永远不结束（比如 `for await` 监听一个流），且 self 又持有这个 task，就会形成循环引用，页面无法释放。解决办法是 `[weak self]`，并在销毁时 cancel。

### Q9：Task 里抛出的错误去哪了？
只有在读取 `task.value` 时才会重新抛出。不读取结果的任务，错误会被静默丢弃。所以不关心返回值的任务要在内部 do-catch 处理错误。

### Q10：用 continuation 把回调转成 async 要注意什么？
resume 必须且只能调用一次：调用两次会崩溃，一次都不调调用方会永远挂起。回调有多个出口时每条路径都要确认。开发阶段用 `withCheckedContinuation`，它会在 Debug 下检查 resume 次数。

### Q11：TaskGroup 一次添加 1000 个任务会怎样？怎么限流？
会同时发起 1000 个子任务，例如 1000 个网络请求同时发出。限流方法是先添加 N 个，然后每完成一个（`group.next()`）再添加一个，始终保持 N 个在执行。

### Q12：Swift Concurrency 和 GCD 相比有什么优势？
1. 编译器检查线程安全（actor 隔离、Sendable）；
2. 结构化并发自动管理子任务的生命周期和取消；
3. await 挂起任务而不阻塞线程，协作式线程池的线程数约等于 CPU 核数，不会像 GCD 那样线程爆炸；
4. 代码按顺序书写，没有回调嵌套。

### Q13：为什么不能在 async 代码里用信号量等待另一个任务？
协作式线程池的线程数量有限，Swift 并发要求任务不阻塞线程（向前推进保证）。如果所有线程都阻塞在信号量上，负责产出结果的那个任务就没有线程可以运行，导致整体卡死。

### Q14：cell 里用 Task 加载图片要注意什么？
cell 复用时要取消上一个任务，结果回来后检查 `Task.isCancelled` 再赋值，否则快速滑动时旧图片可能覆盖新数据，出现图片错位。可以在 `prepareForReuse` 和 `configure` 里 cancel。

### Q15：SwiftUI 里 `.task {}` 和在 `onAppear` 里创建 Task 有什么区别？
`.task {}` 的生命周期和视图绑定，视图消失时自动取消；`onAppear` 里创建的 Task 是非结构化的，视图消失后仍会继续执行，需要自己保存和取消。

---

## 13. 结合项目

- **网络层是回调风格**（`NetWorkRequest(api) { ... } failureCallback: { ... }`），引入 Swift 并发时可以先用 `withCheckedThrowingContinuation` 包一层 async 版本（8.1），业务逐步迁移，不用一次性改完。
- **首页多接口并发请求**：以前的 `DispatchGroup` 可以换成 `async let`（3.1），一个失败时其余自动取消，代码也更直观。
- **搜索防抖**：保存上一次的搜索任务，输入变化时先取消再创建新任务，结果回来后检查是否已取消，避免旧结果覆盖新结果。

```swift
private var searchTask: Task<Void, Never>?

func textDidChange(_ text: String) {
    searchTask?.cancel()
    searchTask = Task {
        try? await Task.sleep(for: .milliseconds(300))   // 防抖
        guard !Task.isCancelled else { return }
        let result = try? await api.search(text)
        guard !Task.isCancelled else { return }          // 结果已过时，不刷新
        render(result)
    }
}
```

- **与 RxSwift 并存**：项目 ViewModel 大量使用 RxSwift，迁移时两者会共存一段时间。新增的简单请求类逻辑可以直接写 async/await，复杂的事件流组合暂时保留 RxSwift。
