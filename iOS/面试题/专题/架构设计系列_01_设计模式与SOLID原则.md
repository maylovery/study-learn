# iOS 设计模式与 SOLID 原则

> 设计模式是针对重复设计问题形成的成熟方案，SOLID 是约束代码结构的设计原则。设计模式回答“这类问题可以怎么解决”，SOLID 回答“代码怎样保持可扩展、可测试和可维护”。

## 一、设计模式与 SOLID 的区别

```text
设计模式：面对某类重复出现的问题，可以采用什么成熟方案
SOLID：如何约束代码结构，使系统更容易扩展、测试和维护
```

设计模式是方案，SOLID 是原则。使用设计模式的代码仍可能违反 SOLID，符合 SOLID 也不代表必须大量使用模式。

GoF 设计模式通常分为：

```text
创建型：对象怎么创建
结构型：对象怎么组合
行为型：对象怎么协作
```

MVC、MVVM、VIPER、Coordinator 属于应用架构或架构模式，不完全等同于 GoF 对象设计模式。

## 二、创建型模式

创建型模式解决创建过程复杂、创建逻辑分散、调用方依赖具体类型等问题。

### 1. 单例模式 Singleton

保证某个类型在指定作用域内只有一个共享实例。

```swift
final class AppConfiguration {
    static let shared = AppConfiguration()

    private init() {}
}
```

适合：

- 应用配置；
- 系统级服务的统一入口；
- 不包含复杂可变状态的共享对象。

风险：

- 形成全局可变状态；
- 生命周期不明确；
- 测试时难以替换；
- 并发修改产生数据竞争；
- 模块之间形成隐式耦合。

不建议把网络、数据库、登录状态、缓存和路由都做成不可替换的单例。可以让生产环境使用共享实例，但业务层依赖协议：

```swift
protocol NetworkServicing {
    func request<T: Decodable>(
        _ endpoint: Endpoint
    ) async throws -> T
}

final class StockViewModel {
    private let network: any NetworkServicing

    init(network: any NetworkServicing) {
        self.network = network
    }
}
```

### 2. 工厂方法 Factory Method

把对象创建逻辑集中起来，调用方只提供业务参数或依赖抽象。

```swift
protocol ChartRenderer {
    func render(data: [Candle])
}

final class LineChartRenderer: ChartRenderer {
    func render(data: [Candle]) {}
}

final class CandleChartRenderer: ChartRenderer {
    func render(data: [Candle]) {}
}

enum ChartRendererFactory {
    static func make(
        type: ChartType
    ) -> any ChartRenderer {
        switch type {
        case .line:
            LineChartRenderer()
        case .candle:
            CandleChartRenderer()
        }
    }
}
```

适合：

- 根据配置创建不同实现；
- UIKit 和 SwiftUI 页面工厂；
- 不同环境的网络服务；
- 不同市场的交易规则；
- 根据文件类型选择解析器。

如果工厂内部出现巨大的 `switch`，说明模块注册或依赖管理可能需要继续拆分。

### 3. 抽象工厂 Abstract Factory

工厂方法通常创建一种产品，抽象工厂创建一组相互匹配的产品。

```swift
protocol ThemeFactory {
    func makeButtonStyle() -> AppButtonStyle
    func makeColorPalette() -> ColorPalette
    func makeTypography() -> Typography
}
```

```text
LightThemeFactory
├── LightButtonStyle
├── LightColorPalette
└── LightTypography

DarkThemeFactory
├── DarkButtonStyle
├── DarkColorPalette
└── DarkTypography
```

适合需要保证一组对象风格或兼容性一致的场景。

### 4. 建造者 Builder

把复杂对象的构建过程拆成多个可组合步骤。

```swift
struct RequestBuilder {
    private var request: URLRequest

    init(url: URL) {
        request = URLRequest(url: url)
    }

    func method(_ method: String) -> Self {
        var copy = self
        copy.request.httpMethod = method
        return copy
    }

    func header(_ value: String, for key: String) -> Self {
        var copy = self
        copy.request.setValue(value, forHTTPHeaderField: key)
        return copy
    }

    func build() -> URLRequest {
        request
    }
}
```

使用：

```swift
let request = RequestBuilder(url: url)
    .method("POST")
    .header(token, for: "Authorization")
    .build()
```

适合网络请求、页面模块、富文本、图表配置和复杂测试数据。只有少量简单参数时不需要 Builder。

### 5. 原型模式 Prototype

通过复制现有对象创建新对象。

Swift 值类型天然具有复制语义：

```swift
struct ChartConfiguration {
    var lineWidth: Double
    var showVolume: Bool
}

var newConfig = oldConfig
newConfig.lineWidth = 2
```

引用类型可以实现 `NSCopying`。适合创建成本较高，而且新对象与模板对象大部分属性相同的场景。

## 三、结构型模式

结构型模式解决对象和模块如何组合，同时降低调用方对复杂内部实现的依赖。

### 1. 适配器 Adapter

把现有接口转换成业务需要的接口。

旧 SDK：

```swift
protocol LegacyQuoteClient {
    func requestQuote(
        symbol: String,
        completion: @escaping (LegacyQuote?) -> Void
    )
}
```

业务接口：

```swift
protocol QuoteService {
    func fetchQuote(symbol: String) async throws -> Quote
}
```

适配器：

```swift
final class LegacyQuoteAdapter: QuoteService {
    private let client: LegacyQuoteClient

    init(client: LegacyQuoteClient) {
        self.client = client
    }

    func fetchQuote(symbol: String) async throws -> Quote {
        try await withCheckedThrowingContinuation { continuation in
            client.requestQuote(symbol: symbol) { result in
                // 转换 LegacyQuote → Quote，并恢复 continuation
            }
        }
    }
}
```

适合旧回调转 `async/await`、第三方 SDK 转换为内部协议、Objective-C 与 Swift 混编、网络 DTO 转领域模型，以及 UIKit 组件接入 SwiftUI。

适配器的职责是接口兼容，不应同时承担大量业务规则。

### 2. 外观模式 Facade

为复杂子系统提供一个简单统一入口。

```swift
final class TradingFacade {
    private let accountService: AccountService
    private let riskService: RiskService
    private let orderService: OrderService

    func submitOrder(_ order: Order) async throws -> OrderResult {
        try await accountService.checkLogin()
        try await riskService.validate(order)
        return try await orderService.submit(order)
    }
}
```

调用方不需要了解登录、风控和订单子系统的协作细节。

Facade 简化入口，但不能变成承担全部业务的万能管理类。

### 3. 装饰器 Decorator

在不修改原对象的情况下增加能力。

```swift
protocol NetworkClient {
    func request(_ request: URLRequest) async throws -> Data
}

final class LoggingNetworkClient: NetworkClient {
    private let wrapped: any NetworkClient

    init(wrapped: any NetworkClient) {
        self.wrapped = wrapped
    }

    func request(_ request: URLRequest) async throws -> Data {
        print("开始请求")
        let data = try await wrapped.request(request)
        print("请求结束")
        return data
    }
}
```

可以继续组合：

```text
BaseNetworkClient
→ RetryNetworkClient
→ LoggingNetworkClient
→ MetricsNetworkClient
```

适合网络日志、重试、缓存、性能监控、权限和加密。SwiftUI 的 View Modifier 也体现装饰器思想：

```swift
Text("价格")
    .font(.headline)
    .foregroundStyle(.red)
    .padding()
```

### 4. 代理模式 Proxy

代理对象控制对真实对象的访问。

```swift
final class CachedImageLoader: ImageLoading {
    private let remoteLoader: any ImageLoading
    private let cache: ImageCache

    func load(_ url: URL) async throws -> UIImage {
        if let image = cache.image(for: url) {
            return image
        }

        let image = try await remoteLoader.load(url)
        cache.store(image, for: url)
        return image
    }
}
```

适合延迟加载、缓存、权限、远程服务和调用统计。

三种相似结构的意图区别：

```text
Adapter：改变接口
Decorator：增加能力
Proxy：控制访问
```

### 5. 组合模式 Composite

把单个对象和对象组合通过统一接口处理。

```swift
protocol ValidationRule {
    func validate(_ input: String) -> Bool
}

struct AllRules: ValidationRule {
    let rules: [any ValidationRule]

    func validate(_ input: String) -> Bool {
        rules.allSatisfy { $0.validate(input) }
    }
}
```

适合表单验证、权限树、菜单树、UI 节点和组合业务规则。

### 6. 桥接模式 Bridge

把抽象部分与实现部分拆开，使两者可以独立变化。

```text
通知类型                 发送渠道
├── 交易通知             ├── Push
└── 行情通知             ├── WebSocket
                         └── 本地通知
```

通知内容和发送渠道分别抽象，通过组合建立关系，而不是为每一种组合创建子类。

## 四、行为型模式

行为型模式解决对象之间如何分工、通信和响应变化。

### 1. 策略模式 Strategy

把一组可以替换的算法封装成统一接口。

```swift
protocol IndicatorStrategy {
    func calculate(candles: [Candle]) -> [IndicatorPoint]
}

struct MAStrategy: IndicatorStrategy {
    func calculate(candles: [Candle]) -> [IndicatorPoint] {
        // MA
    }
}

struct MACDStrategy: IndicatorStrategy {
    func calculate(candles: [Candle]) -> [IndicatorPoint] {
        // MACD
    }
}
```

适合行情指标、排序、缓存、重试、市场价格计算和不同登录方式。

策略模式适用于“同一件事有多种算法”。

### 2. 状态模式 State

对象行为随内部状态变化。

```swift
enum OrderState {
    case draft
    case submitting
    case submitted
    case cancelled
    case failed
}
```

简单状态可使用枚举。每种状态包含复杂行为时，可以拆成状态对象：

```swift
protocol OrderStateHandling {
    func submit(context: OrderContext)
    func cancel(context: OrderContext)
}
```

适合订单、播放器、网络连接、登录流程和下载任务。

```text
Strategy：调用方主动选择算法
State：对象根据当前状态改变行为
```

### 3. 观察者模式 Observer

一个对象变化时通知一个或多个观察者。

iOS 常见实现：

- NotificationCenter；
- Combine Publisher；
- KVO；
- SwiftUI Observation；
- Delegate；
- AsyncSequence。

适合状态变化通知、系统事件和数据流。

常见问题：

- 忘记取消订阅；
- 通知来源不明确；
- Notification 字符串难追踪；
- 多个观察者形成复杂时序；
- 全局通知造成隐式耦合。

一对一明确事件优先 Delegate 或闭包；跨层数据流可以使用 Combine、Observation 或 AsyncSequence。

### 4. 命令模式 Command

把一次操作封装成对象或值。

```swift
protocol Command {
    func execute() async throws
}

struct SubmitOrderCommand: Command {
    let order: Order
    let service: OrderService

    func execute() async throws {
        try await service.submit(order)
    }
}
```

适合操作队列、撤销重做、交易指令、离线任务和失败重试。Swift 闭包也可以作为轻量命令。

### 5. 责任链 Chain of Responsibility

请求依次经过多个处理节点，每个节点决定处理、拒绝或继续传递。

```text
订单请求
→ 登录校验
→ 参数校验
→ 账户权限
→ 风控校验
→ 提交订单
```

适合网络中间件、鉴权、订单校验、事件处理、路由拦截和日志过滤。

与 Facade 的区别：

- Facade 为复杂子系统提供简单入口；
- 责任链让请求按顺序经过多个处理节点。

### 6. 模板方法 Template Method

父类型定义流程骨架，子类型实现部分步骤。

```swift
class BaseDataLoader {
    final func load() async throws -> Data {
        try await prepare()
        let data = try await request()
        return try transform(data)
    }

    func prepare() async throws {}

    func request() async throws -> Data {
        fatalError("需要子类实现")
    }

    func transform(_ data: Data) throws -> Data {
        data
    }
}
```

Swift 中通常优先考虑协议组合，避免深层继承。

### 7. 中介者 Mediator

多个对象不直接互相依赖，而通过中介者协调。

Coordinator 带有中介者思想：

```text
HomeViewController ─┐
StockViewController ├→ AppCoordinator
TradeViewController ┘
```

页面不需要知道另一个页面如何创建和展示。适合页面路由、模块通信和多组件协作。

### 8. 备忘录 Memento

保存对象某个时刻的状态，以便恢复。

适合：

- 编辑草稿；
- 撤销和重做；
- Scene 状态恢复；
- K 线配置恢复；
- 页面状态恢复。

应该保存恢复需要的数据，不直接序列化复杂 UI 对象。

## 五、iOS 常见架构模式

### 1. MVC

```text
Model ↔ Controller ↔ View
```

UIKit 使用方便，但容易出现 Massive View Controller。

ViewController 应主要负责生命周期、UI 事件转发、页面组装和界面更新。网络、数据库、复杂计算、路由和埋点应拆到独立模块。

### 2. MVVM

```text
View ↔ ViewModel → Model / Service
```

ViewModel 负责：

- 页面展示状态；
- 用户输入转换；
- 调用 UseCase 或 Repository；
- 加载和错误状态；
- 将领域模型转换为展示模型。

ViewModel 不应直接创建 ViewController、持有 NavigationController，或承担全部网络与数据库细节。

SwiftUI 状态驱动机制适合 MVVM，但 SwiftUI 并不强制使用 MVVM。

### 3. Coordinator

把导航和页面组装从 ViewController 或 SwiftUI View 中移出：

```swift
enum AppRoute {
    case stockDetail(symbol: String)
    case trade(symbol: String)
    case login
}
```

Coordinator 决定使用 UIKit 还是 SwiftUI 页面，以及 Push、Present、登录拦截、Deep Link 和依赖注入。

### 4. Repository

为数据访问提供统一抽象：

```swift
protocol QuoteRepository {
    func quote(symbol: String) async throws -> Quote
}
```

上层不关心数据来自网络、数据库、内存缓存、WebSocket 或 Mock。Repository 不属于 GoF 模式，但在移动端分层架构中很常见。

## 六、SOLID 原则总览

```text
S：Single Responsibility Principle，单一职责
O：Open Closed Principle，开闭原则
L：Liskov Substitution Principle，里氏替换
I：Interface Segregation Principle，接口隔离
D：Dependency Inversion Principle，依赖倒置
```

## 七、S：单一职责原则

### 定义

> 一个类型应该只有一个主要的变化原因。

不是一个类只能有一个方法，而是一个类应服务于一个明确职责。

违反示例：

```swift
final class StockViewController: UIViewController {
    func requestQuote() {}
    func parseJSON() {}
    func saveToDatabase() {}
    func calculateIndicator() {}
    func uploadLog() {}
    func navigateToTrade() {}
}
```

这个控制器同时负责 UI、网络、解析、数据库、指标、埋点和路由。

可以拆成：

```text
StockViewController：页面生命周期和事件转发
StockViewModel：页面状态和交互逻辑
QuoteRepository：行情数据
IndicatorCalculator：指标计算
AnalyticsService：埋点
StockCoordinator：页面跳转
```

判断方法是问：这个类型为什么会修改？如果答案同时包含 UI、接口、数据库、路由和埋点变化，通常说明职责过多。

单一职责不是把每个方法都拆成一个类，而是按变化原因和业务边界拆分。

## 八、O：开闭原则

### 定义

> 对扩展开放，对修改关闭。

增加新能力时，尽量新增实现，而不是反复修改稳定核心逻辑。

违反示例：

```swift
func calculate(type: IndicatorType) -> [Point] {
    switch type {
    case .ma:
        // MA
    case .macd:
        // MACD
    case .rsi:
        // RSI
    }
}
```

每增加一个指标都要修改原方法。

改进：

```swift
protocol IndicatorStrategy {
    func calculate(candles: [Candle]) -> [Point]
}

struct MAStrategy: IndicatorStrategy {}
struct MACDStrategy: IndicatorStrategy {}
struct RSIStrategy: IndicatorStrategy {}
```

新增指标时增加 Strategy，不修改稳定调用流程。

开闭原则不是禁止修改旧代码，而是为真实且稳定的变化方向建立扩展点。只有两个固定分支时，清晰的 `switch` 可能比复杂抽象更合理。

## 九、L：里氏替换原则

### 定义

> 子类型必须能够替换父类型，并且不破坏调用方对父类型行为的预期。

违反示例：

```swift
class Cache {
    func store(_ data: Data, for key: String) {}
}

final class ReadOnlyCache: Cache {
    override func store(_ data: Data, for key: String) {
        fatalError("不支持写入")
    }
}
```

调用方认为所有 `Cache` 都可以写入，但换成 `ReadOnlyCache` 后崩溃，违反行为契约。

改进为能力拆分：

```swift
protocol CacheReading {
    func data(for key: String) -> Data?
}

protocol CacheWriting {
    func store(_ data: Data, for key: String)
}

typealias Cache = CacheReading & CacheWriting
```

只读缓存只实现 `CacheReading`。

子类型不应该：

- 加强输入前置条件；
- 削弱结果保证；
- 抛出契约之外的错误；
- 破坏父类型不变量；
- 对合法调用直接 `fatalError`。

Swift 的协议组合通常比深层继承更容易满足里氏替换。

## 十、I：接口隔离原则

### 定义

> 调用方不应该被迫依赖它不需要的方法。

违反示例：

```swift
protocol UserService {
    func login()
    func logout()
    func uploadAvatar()
    func fetchProfile()
    func deleteAccount()
    func submitOrder()
    func fetchQuotes()
}
```

只需要行情的模块也被迫依赖账户和订单功能。

改进：

```swift
protocol Authenticating {
    func login() async throws
    func logout() async
}

protocol UserProfileLoading {
    func fetchProfile() async throws -> UserProfile
}

protocol QuoteLoading {
    func fetchQuote(symbol: String) async throws -> Quote
}

protocol OrderSubmitting {
    func submit(_ order: Order) async throws -> OrderResult
}
```

需要多个能力时使用协议组合：

```swift
typealias TradingService =
    Authenticating & QuoteLoading & OrderSubmitting
```

适用于 Delegate、Repository、网络能力和模块 Service 的拆分。接口越小，测试替身越容易编写。

## 十一、D：依赖倒置原则

### 定义

> 高层模块不依赖低层具体实现，二者都依赖抽象；抽象不依赖细节，细节依赖抽象。

违反示例：

```swift
final class StockViewModel {
    private let network = AlamofireNetworkClient()
    private let database = SQLiteDatabase()
}
```

ViewModel 直接依赖具体框架，导致难以测试和替换实现。

改进：

```swift
protocol QuoteRepository {
    func fetchQuote(symbol: String) async throws -> Quote
}

@MainActor
final class StockViewModel {
    private let repository: any QuoteRepository

    init(repository: any QuoteRepository) {
        self.repository = repository
    }
}
```

生产实现：

```swift
final class DefaultQuoteRepository: QuoteRepository {
    private let network: NetworkClient
    private let cache: QuoteCache
}
```

测试实现：

```swift
final class MockQuoteRepository: QuoteRepository {
    var result: Result<Quote, Error>

    func fetchQuote(symbol: String) async throws -> Quote {
        try result.get()
    }
}
```

依赖通过构造器注入：

```swift
let viewModel = StockViewModel(
    repository: DefaultQuoteRepository(...)
)
```

依赖注入是实现依赖倒置的一种手段，二者不是同一个概念。构造器注入通常已经足够，不一定需要第三方容器。

## 十二、股票详情页的综合设计

```text
StockDetailView
    ↓ 用户事件
StockDetailViewModel
    ↓ 依赖协议
QuoteRepository
    ├── NetworkQuoteRepository
    ├── CachedQuoteRepository
    └── MockQuoteRepository

IndicatorCalculator
    ├── MAStrategy
    ├── MACDStrategy
    └── RSIStrategy

StockCoordinator
    ├── 详情页
    ├── 交易页
    └── 登录页
```

SOLID 对应关系：

- S：ViewModel、Repository、计算器和 Coordinator 各司其职；
- O：新增指标时增加 Strategy；
- L：不同 QuoteRepository 可以安全替换；
- I：页面只依赖需要的数据读取接口；
- D：ViewModel 依赖 QuoteRepository 协议，不依赖具体网络库。

## 十三、设计模式与 SOLID 的对应关系

| 设计目标 | 可能使用的模式 | 相关 SOLID |
|---|---|---|
| 替换算法 | Strategy | O、L、D |
| 隔离第三方 SDK | Adapter | S、D |
| 简化复杂子系统 | Facade | S |
| 增加日志和缓存 | Decorator、Proxy | O、D |
| 管理导航 | Coordinator、Mediator | S、D |
| 多阶段校验 | Chain of Responsibility | O、S |
| 创建不同页面 | Factory | O、D |
| 响应数据变化 | Observer | S、D |

设计模式只是帮助实现原则的工具。错误使用会造成类型过多、调用链过长、调试困难和简单问题复杂化。

## 十四、常见误区

### 1. 为了模式而使用模式

两个简单分支不一定需要 Strategy，只有一个实现也不一定需要 Factory。抽象应由真实变化推动。

### 2. 协议越多越符合 SOLID

大量只有一个实现、没有替换和测试价值的协议会增加阅读成本。

适合建立协议的地方：

- 模块边界；
- 外部依赖；
- 需要 Mock 的服务；
- 已知存在多个实现；
- 稳定抽象和易变细节的边界。

### 3. 单一职责等于一个类一个方法

单一职责关注变化原因，不关注方法数量。

### 4. 开闭原则等于永远不修改旧代码

抽象不再成立或实现错误时仍应重构。开闭原则强调常规扩展不应反复修改稳定部分。

### 5. 继承就等于满足里氏替换

编译器只能证明类型关系，不能证明行为契约。

### 6. 依赖注入必须使用第三方框架

构造器注入已经能解决大部分场景：

```swift
StockViewModel(repository: repository)
```

## 十五、面试标准回答

> 设计模式是针对重复设计问题形成的成熟方案，通常分为创建型、结构型和行为型。创建型解决对象创建，例如 Factory 和 Builder；结构型解决对象组合，例如 Adapter、Facade、Decorator 和 Proxy；行为型解决对象协作，例如 Strategy、Observer、State 和责任链。iOS 项目中可以用 Adapter 隔离第三方 SDK，用 Strategy 封装不同指标算法，用 Decorator 给网络层增加缓存和日志，用 Coordinator 管理 UIKit 与 SwiftUI 路由。
>
> SOLID 包括五个原则：单一职责要求类型只有一个主要变化原因；开闭原则要求稳定模块通过扩展增加能力；里氏替换要求实现可以在不破坏行为契约的情况下替换抽象；接口隔离要求调用方只依赖需要的最小能力；依赖倒置要求业务层依赖协议，而不是 Alamofire、数据库等具体实现。
>
> 实际项目中不会为了模式而增加抽象，而是根据真实变化点设计。股票详情页中，ViewModel 处理页面状态，Repository 负责数据访问，Coordinator 管理路由，指标计算通过 Strategy 扩展，ViewModel 依赖 Repository 协议并由外部注入。这样既符合 SOLID，也方便测试和替换实现。

