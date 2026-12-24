# Swift Actor MainActor 与 SwiftUI 线程安全

> 本篇聚焦 Actor 隔离、可重入、Sendable、MainActor、UIKit/SwiftUI 的线程规则，以及 Swift 中的原子性问题。

## Actor

Actor 是 Swift Concurrency 隔离共享可变状态的机制。

```swift
actor Account {
    private var balance: Decimal = 0

    func deposit(_ amount: Decimal) {
        balance += amount
    }

    func currentBalance() -> Decimal {
        balance
    }
}
```

Actor 外部访问：

```swift
await account.deposit(100)
let balance = await account.currentBalance()
```

Actor 保证：

- Actor 隔离状态一次只由一个任务访问。
- 防止传统意义上的同时内存读写。
- 编译器可以检查许多跨隔离访问。
- 不必为每个属性手动加锁。

适合：

- 内存缓存。
- 登录态。
- Token 刷新状态。
- 行情数据仓库。
- 下载状态。
- 共享计数器。

## Actor 可重入与逻辑竞态

Actor 可以防止数据竞争，但不能自动防止所有业务竞态。

```swift
actor BankAccount {
    private var balance = 100

    func withdraw(_ amount: Int) async -> Bool {
        guard balance >= amount else {
            return false
        }

        await verifyTransaction()

        balance -= amount
        return true
    }
}
```

可能发生：

```text
任务 A 检查 balance = 100
→ 遇到 await，Actor 允许其他任务进入

任务 B 检查 balance = 100
→ 遇到 await

任务 A 恢复，扣除 80
任务 B 恢复，再扣除 80
```

这是 Actor Reentrancy。

Actor 保证同一时刻不会有两个任务执行隔离代码，但方法在 `await` 处挂起后，其他任务可以进入 Actor。

解决思路：

- 不让关键“检查—修改”跨越 `await`。
- `await` 返回后重新校验状态。
- 先预留状态，再执行异步工作。
- 使用事务 ID、版本号或状态机。
- 失败时设计补偿或回滚。

## Actor 是否支持多读单写

普通 Actor 更接近串行隔离：

```text
读操作
→ 写操作
→ 读操作
```

Actor 不会因为一个方法只读就自动让多个读取并行。

如果读取非常频繁，可以：

- Actor 内维护权威可变状态。
- 生成不可变、Sendable 快照。
- 外部并行读取快照。
- 重计算在 Actor 外执行，最终结果回 Actor 提交。

```swift
struct MarketSnapshot: Sendable {
    let symbol: String
    let price: Decimal
    let timestamp: Date
}

actor MarketStore {
    private var snapshot: MarketSnapshot?

    func update(_ value: MarketSnapshot) {
        snapshot = value
    }

    func currentSnapshot() -> MarketSnapshot? {
        snapshot
    }
}
```

## Sendable

`Sendable` 表示一个值可以安全跨并发隔离域传递。

```swift
struct UserSnapshot: Sendable {
    let id: String
    let name: String
}
```

通常适合 Sendable 的类型：

- 不可变值类型。
- 成员都是 Sendable 的 Struct。
- Actor 引用。
- 经过正确同步保护的类型。

包含可变引用状态的 Class 通常不能自动认为是线程安全的：

```swift
final class UserCache {
    var users: [User] = []
}
```

`@unchecked Sendable` 表示开发者自己承诺线程安全，编译器不再检查：

```swift
final class UserCache: @unchecked Sendable {
    // 必须自行提供完整同步机制
}
```

它不能用来单纯消除并发警告。

## MainActor

MainActor 是用于隔离主线程相关状态和 UI 操作的全局 Actor。

```swift
@MainActor
final class ProfileViewModel: ObservableObject {
    @Published var name = ""
    @Published var isLoading = false

    func updateName(_ value: String) {
        name = value
    }
}
```

调用：

```swift
await MainActor.run {
    viewModel.updateName("Tom")
}
```

或者：

```swift
Task { @MainActor in
    viewModel.name = "Tom"
}
```

不要在 MainActor 中执行大量同步计算：

```swift
@MainActor
func calculateIndicators() {
    // 大量 CPU 计算仍会阻塞 UI
}
```

正确方向：

```text
后台计算不可变结果
→ 完成后回 MainActor
→ 更新 UI 状态
```

## UIKit 的线程规则

UIKit 绝大多数 UI 操作只能在主线程执行：

```objc
dispatch_async(dispatch_get_main_queue(), ^{
    self.label.text = @"Finished";
});
```

后台线程适合：

- 网络。
- JSON 解析。
- 图片处理。
- 数据库。
- 算法计算。

主线程适合：

- 修改 View。
- 修改约束。
- 刷新列表。
- 页面跳转。
- 更新动画和交互状态。

后台更新 UIKit 可能：

- 立即 Crash。
- 触发 Main Thread Checker。
- 偶发界面错乱。
- 暂时看起来正常。
- 在特定设备或系统版本才暴露。

## SwiftUI 的线程与原子性

### 状态包装器不等于线程同步

```swift
@State private var count = 0
```

`@State` 负责 SwiftUI View 状态和刷新关系，不是通用原子变量。

同样：

- `@StateObject` 不等于线程安全。
- `@ObservedObject` 不等于线程安全。
- `@Published` 不等于线程安全。
- Observation 不等于自动加锁。
- Combine Publisher 不等于自动切换主线程。

这些能力主要负责状态观察和 UI 更新，不负责任意后台线程同步。

### UI 状态使用 MainActor

```swift
@MainActor
@Observable
final class UserViewModel {
    var users: [User] = []
    var isLoading = false

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let result = await service.loadUsers()
        users = result
    }
}
```

建议：

```text
ViewModel 的 UI 可观察状态
→ MainActor

网络、数据库、解析、重计算
→ 非 MainActor 的服务或 Actor

最终结果
→ 回 MainActor 提交
```

### async 不会自动后台化

```swift
@MainActor
func load() async {
    let result = heavySynchronousCalculation()
    users = result
}
```

即使函数是 `async`，同步计算仍然在 MainActor 上执行并阻塞 UI。

### 并发修改 SwiftUI 状态的结果

可能出现：

- 后台发布状态的运行时警告。
- 页面闪烁。
- 旧数据覆盖新数据。
- 列表 diff 与数据源不一致。
- 偶发 Crash。
- 严格并发模式下的编译警告或错误。

## Swift 是否有 atomic 属性

Swift 没有 Objective-C 那样的：

```objc
@property (atomic)
```

Swift 中需要明确使用：

- Actor。
- MainActor。
- 串行队列。
- 锁。
- 读写锁。
- 原子操作。
- 不可变值和快照。

下面不是整体原子操作：

```swift
var count = 0
count += 1
```

即使某些硬件上 Int 的单次读取或写入不会撕裂，也不能说明“读取—计算—写回”是线程安全的。

## Atomic、锁、队列和 Actor

| 机制 | 保护粒度 | 适用场景 |
| --- | --- | --- |
| 原子操作 | 单个数值或指针的特定操作 | 计数器、状态位、底层无锁结构 |
| Lock | 一段同步临界区 | 小范围同步共享状态 |
| 串行队列 | 一组顺序任务 | 状态机、Objective-C 业务状态 |
| 读写锁 | 多读单写 | 读多写少的数据结构 |
| Actor | Swift 隔离域 | 异步业务状态、现代 Swift 并发 |
| MainActor | UI 隔离域 | UIKit、SwiftUI 状态 |

原子操作还可能涉及内存顺序：

- relaxed。
- acquire。
- release。
- acquire-release。
- sequentially consistent。

普通业务不应在没有明确性能数据和并发经验时自行实现复杂无锁数据结构。

