# Swift Concurrency 与 Sendable 项目实践

> 本文从异步表达、任务组织、Actor 隔离、数据传递和任务生命周期五个层面梳理 Swift Concurrency，并以行情详情、K 线切换和实时行情为项目场景。

## 一、并发模型总览

```text
async/await：表达异步流程
Task：承载一次异步工作
async let / TaskGroup：组织并发子任务
Actor / MainActor：隔离共享可变状态
Sendable：约束跨并发域传递的数据
```

最重要的结论：

> `async/await` 解决异步代码表达，不自动提供并行能力，也不自动保证线程安全。线程安全主要依靠不可变值、Actor 隔离、`Sendable` 和明确的任务生命周期。

## 二、异步、并发、并行与线程安全

- 异步：任务等待网络或磁盘时可以挂起，让执行资源处理其他工作；
- 并发：多个任务的生命周期重叠；
- 并行：多个任务可能在不同 CPU 核心同时执行；
- 线程安全：多个任务访问共享状态时，结果仍然正确。

```swift
let quote = try await quoteService.fetchQuote(symbol: symbol)
```

`await` 表示潜在挂起点。任务恢复后不保证回到原来的物理线程，除非代码受到 `MainActor` 等隔离。

下面代码即使放进异步函数仍不安全：

```swift
final class Counter {
    var value = 0
}

func increase(_ counter: Counter) async {
    counter.value += 1
}
```

多个任务同时执行 `value += 1` 仍可能数据竞争。

## 三、async/await

### 1. 线性表达异步流程

```swift
func loadPage() async throws -> PageData {
    let user = try await loadUser()
    let permission = try await loadPermission(userID: user.id)
    let quotes = try await loadQuotes(permission: permission)

    return PageData(
        user: user,
        permission: permission,
        quotes: quotes
    )
}
```

它改善了控制流、错误传播、取消和生命周期表达。

### 2. 连续 await 默认串行

```swift
let quote = try await fetchQuote()
let news = try await fetchNews()
```

只有第一个完成后才开始第二个。`await` 不等于自动并发。

## 四、Task

### 1. Task 是异步工作单元

```swift
let task = Task {
    try await loadData()
}
```

Task 不等于一条固定线程。`Task {}` 创建非结构化任务，通常继承当前 Actor 隔离、优先级和 Task Local。

```swift
@MainActor
final class QuoteViewModel {
    func start() {
        Task {
            // 继承 MainActor；不适合直接执行同步重计算
        }
    }
}
```

不能把 `Task {}` 当成“切到后台线程”。

### 2. 保存并取消 Task

```swift
@MainActor
final class QuoteViewModel {
    private var loadTask: Task<Void, Never>?

    func load() {
        loadTask?.cancel()

        loadTask = Task {
            await performLoad()
        }
    }

    deinit {
        loadTask?.cancel()
    }
}
```

需要与页面生命周期绑定的任务必须保存句柄，否则很难准确取消。

### 3. 优先级

| 场景 | 优先级建议 |
|---|---|
| 用户正在等待的详情页 | `.userInitiated` |
| 普通刷新 | 默认或 `.medium` |
| 下一页预加载 | `.utility` |
| 日志整理、非关键缓存 | `.background` |

优先级是调度提示，不是严格执行顺序，也不能代替业务依赖。

## 五、async let 与 TaskGroup

### 1. async let 处理固定数量任务

```swift
func loadStockPage(symbol: String) async throws -> StockPageData {
    async let quote = quoteService.fetchQuote(symbol: symbol)
    async let chart = chartService.fetchKLine(symbol: symbol, period: .day)
    async let news = newsService.fetchNews(symbol: symbol)

    return try await StockPageData(
        quote: quote,
        chart: chart,
        news: news
    )
}
```

适用于子任务数量固定、互不依赖，并且调用方需要全部结果的情况。

### 2. TaskGroup 处理动态数量任务

```swift
func loadQuotes(symbols: [String]) async throws -> [Quote] {
    try await withThrowingTaskGroup(of: Quote.self) { group in
        for symbol in symbols {
            group.addTask {
                try await quoteService.fetchQuote(symbol: symbol)
            }
        }

        var quotes: [Quote] = []
        for try await quote in group {
            quotes.append(quote)
        }
        return quotes
    }
}
```

TaskGroup 的完成顺序不等于添加顺序。需要保持股票原始顺序时，应让子任务返回 `(index, result)`，最后排序。

TaskGroup 不自动限制业务并发量。加载几百只股票时仍需分批、限制网络并发，或优先加载可见区域。

### 3. 结构化并发

```text
父任务
├── 子任务 A
├── 子任务 B
└── 子任务 C
```

`async let` 和 TaskGroup 具有明确父子关系：

- 父任务离开作用域前等待子任务；
- 父任务取消会向子任务传播取消；
- 子任务继承优先级和上下文；
- 子任务不会无管理地超过父作用域存活。

## 六、取消机制

### 1. 取消是协作式的

```swift
task.cancel()
```

只是将任务标记为已取消，不会强制杀死任务。任务需要主动响应：

```swift
try Task.checkCancellation()
```

或：

```swift
guard !Task.isCancelled else { return }
```

### 2. 长计算主动检查

```swift
func calculateIndicators(
    candles: [Candle]
) async throws -> [IndicatorPoint] {
    var result: [IndicatorPoint] = []

    for (index, candle) in candles.enumerated() {
        if index.isMultiple(of: 100) {
            try Task.checkCancellation()
            await Task.yield()
        }

        result.append(calculatePoint(candle))
    }
    return result
}
```

`Task.yield()` 只是让出执行机会，不等于切换后台线程。大计算应放到明确的非 MainActor 服务。

### 3. 页面生命周期取消

SwiftUI 可以使用：

```swift
.task(id: requestContext) {
    await viewModel.load(context: requestContext)
}
```

View 消失或 `id` 改变时，SwiftUI 会取消旧任务。UIKit 中应在合适的生命周期或 `deinit` 取消保存的 Task。

## 七、Actor

### 1. 隔离共享可变状态

```swift
actor QuoteStore {
    private var quotes: [String: Quote] = [:]

    func update(_ quote: Quote) {
        quotes[quote.symbol] = quote
    }

    func quote(for symbol: String) -> Quote? {
        quotes[symbol]
    }
}
```

Actor 外部访问需要潜在地等待：

```swift
await quoteStore.update(quote)
let current = await quoteStore.quote(for: "AAPL")
```

Actor 适合保护实时行情缓存、K 线数据、Token 刷新状态、请求去重表、WebSocket 订阅集合和缓存索引。

### 2. 行情顺序保护

```swift
struct Quote: Sendable {
    let symbol: String
    let price: Decimal
    let timestamp: Int64
    let sequence: Int64
}

actor MarketDataStore {
    private var quotes: [String: Quote] = [:]

    func apply(_ incoming: Quote) {
        if let current = quotes[incoming.symbol],
           current.sequence >= incoming.sequence {
            return
        }
        quotes[incoming.symbol] = incoming
    }
}
```

Actor 避免字典并发读写，`sequence` 进一步防止旧行情覆盖新行情。

### 3. Actor 可重入

Actor 方法执行到 `await` 时会挂起，Actor 可以处理其他任务。恢复后状态可能已变化。

```swift
actor TokenManager {
    private var token: String?

    func refreshIfNeeded() async throws -> String {
        if let token { return token }

        let newToken = try await requestNewToken()
        // await 期间其他任务可能已经修改 token
        token = newToken
        return newToken
    }
}
```

改进方式是保存进行中的刷新 Task，实现请求合并，并在每个 `await` 后重新检查业务条件。

> Actor 能避免底层数据竞争，但不会自动避免跨 `await` 的业务状态竞争。

## 八、MainActor

### 1. UI 状态隔离

```swift
@MainActor
final class QuoteViewModel: ObservableObject {
    @Published private(set) var state: ViewState = .idle

    func load(symbol: String) async {
        state = .loading

        do {
            let quote = try await repository.fetchQuote(symbol: symbol)
            state = .loaded(quote)
        } catch is CancellationError {
            // 用户切换条件，不作为业务错误展示
        } catch {
            state = .failed(error)
        }
    }
}
```

ViewModel 标记 `@MainActor` 可以让 UI 状态修改位置明确，并由编译器检查隔离边界。

### 2. 不在 MainActor 做重计算

```swift
@MainActor
func load() async throws {
    let data = try await downloadData()
    let result = expensiveSynchronousParsing(data) // 阻塞 UI
    state = result
}
```

网络等待会挂起 MainActor，但随后同步解析仍会占用 MainActor。应让 Repository 或计算服务完成非 UI 工作，只把不可变结果交回 MainActor。

## 九、Sendable

### 1. 什么时候使用

当一个值从一个并发隔离域传到另一个隔离域时，需要考虑 `Sendable`：

- Actor 方法的参数和返回值；
- 普通 Actor 与 MainActor 之间的数据；
- TaskGroup 父子任务之间的数据；
- `Task.detached` 捕获的数据；
- 跨并发域执行的闭包。

```text
这个值是否跨 Task、Actor 或 MainActor？
    ├── 否：通常不需要 Sendable
    └── 是
         ↓
是否为不可变值，且成员也可安全传递？
    ├── 是：声明 Sendable
    └── 否
         ↓
是否包含共享可变状态？
    ├── 是：优先 Actor 或不可变快照
    └── 内部已有完整锁保护：谨慎使用 @unchecked Sendable
```

### 2. 不可变值类型

```swift
struct Candle: Codable, Sendable {
    let timestamp: Int64
    let open: Decimal
    let high: Decimal
    let low: Decimal
    let close: Decimal
}

enum KLinePeriod: Sendable {
    case minute(Int)
    case day
    case week
}
```

网络 DTO、数据库查询结果、页面展示模型、行情快照和请求参数都适合设计成不可变 `struct + Sendable`。

### 3. 容器的条件一致性

当元素是 `Sendable` 时，`Array`、`Dictionary`、`Optional` 等标准容器也可以安全传递。结构体虽然是值类型，但如果内部持有共享可变 class，仍然不一定安全。

### 4. 普通可变 class

```swift
final class MutableQuote {
    var price: Decimal = 0
}
```

多个任务共享同一个实例可能数据竞争。应优先改成不可变 struct、Actor，或者在类型内部用正确的锁保护。

### 5. `@Sendable` 闭包

```swift
func submit(
    operation: @escaping @Sendable () async -> Void
) {
    Task {
        await operation()
    }
}
```

`@Sendable` 表示闭包可以安全跨并发域执行，并限制捕获不安全的共享可变状态。

### 6. `@unchecked Sendable`

```swift
final class LockedCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: Data] = [:]
}
```

它表示开发者人工承诺类型线程安全，不会自动加锁或消除数据竞争。只适合内部确实由锁、不可变性等机制完整保护，但编译器无法证明的类型。不能为了消除编译错误随意添加。

## 十、Structured Concurrency 与 detached

优先选择顺序：

```text
普通 await
→ async let
→ TaskGroup
→ 有明确持有者的 Task
→ 最后才考虑 Task.detached
```

`Task.detached` 不继承当前 Actor 隔离等上下文，容易丢失取消、优先级和生命周期关系。它不应被当作切换后台线程的通用工具，也不适合普通页面请求。

## 十一、股票详情页完整设计

### 1. 不可变页面数据

```swift
struct StockPageData: Sendable {
    let quote: Quote
    let candles: [Candle]
    let orderBook: OrderBook
    let isFavorite: Bool
    let profile: CompanyProfile
}
```

### 2. Repository 并发请求

```swift
actor StockRepository {
    func loadPage(
        symbol: String,
        period: KLinePeriod
    ) async throws -> StockPageData {
        async let quote = network.fetchQuote(symbol: symbol)
        async let candles = network.fetchCandles(
            symbol: symbol,
            period: period
        )
        async let orderBook = network.fetchOrderBook(symbol: symbol)
        async let favorite = network.fetchFavoriteState(symbol: symbol)
        async let profile = network.fetchCompanyProfile(symbol: symbol)

        return try await StockPageData(
            quote: quote,
            candles: candles,
            orderBook: orderBook,
            isFavorite: favorite,
            profile: profile
        )
    }
}
```

### 3. ViewModel 取消和版本校验

```swift
@MainActor
final class StockDetailViewModel: ObservableObject {
    @Published private(set) var state: State = .idle

    private let repository: StockRepository
    private var loadTask: Task<Void, Never>?
    private var requestVersion = 0

    func load(symbol: String, period: KLinePeriod) {
        loadTask?.cancel()
        requestVersion += 1

        let version = requestVersion
        state = .loading

        loadTask = Task { [weak self, repository] in
            do {
                let data = try await repository.loadPage(
                    symbol: symbol,
                    period: period
                )

                try Task.checkCancellation()

                guard let self,
                      version == self.requestVersion else {
                    return
                }

                self.state = .loaded(data)
            } catch is CancellationError {
                // 页面条件变化导致的正常取消
            } catch {
                guard let self,
                      version == self.requestVersion else {
                    return
                }
                self.state = .failed(error.localizedDescription)
            }
        }
    }

    func cancel() {
        requestVersion += 1
        loadTask?.cancel()
        loadTask = nil
    }
}
```

取消用于减少无效工作，版本号用于保证旧结果不能覆盖新状态。第三方 API 或计算任务可能不及时响应取消，因此两种机制应同时使用。

## 十二、实时行情设计

WebSocket 会同时产生推送、订阅确认、断线重连、快照和增量数据。可以由 Actor 统一管理：

```swift
actor MarketStreamManager {
    private var subscriptions: Set<String> = []
    private var latestQuotes: [String: Quote] = [:]
    private var connectionGeneration = 0

    func apply(_ quote: Quote, generation: Int) {
        guard generation == connectionGeneration else { return }

        if let old = latestQuotes[quote.symbol],
           old.sequence >= quote.sequence {
            return
        }
        latestQuotes[quote.symbol] = quote
    }

    func reconnect() {
        connectionGeneration += 1
        latestQuotes.removeAll()
    }
}
```

- Actor 防止字典并发读写；
- `sequence` 防止行情乱序；
- `connectionGeneration` 防止旧连接数据污染新连接。

## 十三、桥接旧回调 API

```swift
func requestQuote(symbol: String) async throws -> Quote {
    try await withCheckedThrowingContinuation { continuation in
        legacyClient.requestQuote(symbol: symbol) { result in
            continuation.resume(with: result)
        }
    }
}
```

Continuation 必须恰好恢复一次，不能遗漏或重复恢复。底层支持取消时，可以用 `withTaskCancellationHandler` 把 Swift Task 的取消传递给旧网络请求。

## 十四、常见错误

1. 认为 `await` 自动切到后台线程；
2. 在 MainActor 中创建 `Task` 做同步重计算；
3. Actor 方法跨 `await` 后不重新检查状态；
4. 取消 Task 后认为结果一定不会返回；
5. 到处使用 `Task.detached`；
6. 用 `@unchecked Sendable` 消除编译错误；
7. 创建无限数量 Task，没有背压和并发限制；
8. 所有 Service 都改成 Actor，而不区分是否存在共享可变状态。

## 十五、项目迁移步骤

1. 从网络、数据库、图片和 ViewModel 等业务边界改造回调；
2. ViewModel 标记 `@MainActor`，UI 状态只在 MainActor 修改；
3. Repository 返回不可变的 Sendable 数据；
4. 将 Token、行情缓存、订阅集合和请求去重器改成 Actor；
5. 为页面退出、切换股票和切换周期建立取消机制；
6. 对旧结果增加版本或上下文校验；
7. 逐模块开启 Complete Strict Concurrency Checking；
8. 审查非 Sendable 数据、闭包捕获、MainActor 边界和 `@unchecked Sendable`。

## 十六、面试标准回答

> Swift Concurrency 我主要从异步表达、任务生命周期和数据隔离三个方面使用。`async/await` 把网络和数据库回调改成线性流程，但不自动保证线程安全。固定数量的并发请求使用 `async let`，动态数量使用 TaskGroup，并优先选择结构化并发，让取消、优先级和生命周期沿父子任务传播。
>
> UI ViewModel 使用 `@MainActor`，但网络解析和 K 线计算不放在主 Actor。实时行情缓存、WebSocket 订阅集合和 Token 刷新状态使用 Actor 隔离；跨 Actor 传递的行情快照、K 线和请求参数设计成不可变 `struct` 并遵循 `Sendable`。
>
> 在股票详情页中，行情、K 线、盘口和公司资料可以用 `async let` 并发加载。用户切换股票、周期或退出页面时取消旧 Task。因为取消是协作式的，还会维护请求版本号，拒绝旧结果覆盖新页面。Actor 方法遇到 `await` 后可能重入，因此恢复后会重新校验状态。`Task.detached` 只用于真正独立的任务，不当作切后台线程的通用方式。

## 参考资料

- [The Swift Programming Language：Concurrency](https://docs.swift.org/latest/documentation/the-swift-programming-language/concurrency/)
- [Swift Standard Library：TaskGroup](https://docs.swift.org/latest/documentation/swift/taskgroup/)
- [Swift Standard Library：Sendable](https://docs.swift.org/latest/documentation/swift/sendable/)
- [Apple：Updating an app to use strict concurrency](https://developer.apple.com/documentation/swift/updating-an-app-to-use-strict-concurrency)

