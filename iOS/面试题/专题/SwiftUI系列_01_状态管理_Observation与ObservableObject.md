# SwiftUI 状态管理：Observation 与 ObservableObject

> SwiftUI 状态管理的核心不是记忆属性包装器，而是明确三个问题：状态由谁创建、谁拥有生命周期、子 View 是只读还是需要修改。本文对比传统 Combine 体系与 iOS 17 之后的 Observation 体系，并给出使用决策和项目示例。

## 一、先把关键字分成两类

### 1. 模型的观察能力

表示一个模型的属性变化可以被 SwiftUI 观察：

- 传统体系：`ObservableObject + @Published`；
- 新体系：`@Observable`。

### 2. View 与状态的关系

表示 View 是否创建和拥有数据：

- `@State`：当前 View 拥有；
- `@Binding`：数据由外部拥有，当前 View 只有读写通道；
- `@StateObject`：当前 View 拥有传统 `ObservableObject`；
- `@ObservedObject`：外部拥有传统对象，当前 View 只观察；
- `@EnvironmentObject`：从上层环境获取传统对象。

因此这些关键字不是完全并列的，应该理解成两套组合：

```text
传统 Combine 体系
ObservableObject + @Published
    ├── @StateObject
    ├── @ObservedObject
    └── @EnvironmentObject

iOS 17+ Observation 体系
@Observable
    ├── @State
    ├── 普通属性
    ├── @Bindable
    └── @Environment(Type.self)
```

## 二、传统 ObservableObject 体系

### 1. ObservableObject

`ObservableObject` 是协议，表示 class 可以向观察者发送对象变化通知。

```swift
@MainActor
final class StockViewModel: ObservableObject {
    @Published var quote: Quote?
    @Published var isLoading = false
}
```

仅遵循 `ObservableObject` 不会让所有普通属性自动驱动 SwiftUI 刷新，通常需要为参与界面状态的属性添加 `@Published`。

适用场景：

- 项目需要支持 iOS 16 或更低版本；
- 现有代码大量使用 Combine；
- ViewModel 已基于 `ObservableObject`；
- 需要直接使用 Combine Publisher。

### 2. Published

`@Published` 用在 `ObservableObject` 内部。属性即将变化时，对象会发出变化通知。

```swift
final class StockViewModel: ObservableObject {
    @Published var price: Decimal = 0
    @Published var isFavorite = false
}
```

它不是用于 SwiftUI View 局部属性的包装器：

```swift
struct StockView: View {
    @Published var price = 0 // 错误用法
}
```

传统体系主要以对象变化通知为单位。一个 `@Published` 属性变化时，观察该对象的 View 可能重新计算，即使 `body` 没有读取这个属性。

### 3. StateObject

`@StateObject` 表示当前 View 创建并拥有一个 `ObservableObject`，SwiftUI 负责维持对象生命周期。

```swift
struct StockDetailView: View {
    @StateObject private var viewModel: StockViewModel

    init(symbol: String) {
        _viewModel = StateObject(
            wrappedValue: StockViewModel(symbol: symbol)
        )
    }

    var body: some View {
        StockContent(state: viewModel.state)
    }
}
```

特点：

- View 结构体可以被频繁重新创建；
- 对应 View 身份不变时，ViewModel 实例会保持；
- View 身份真正消失时，对象才随之释放；
- 只用于引用类型的 `ObservableObject`。

记忆方式：

> `@StateObject`：我创建，我拥有。

常见错误：

```swift
struct StockView: View {
    @ObservedObject private var viewModel = StockViewModel()
}
```

`@ObservedObject` 不负责生命周期，View 重建时可能重复创建对象。当前 View 创建对象时应改为：

```swift
@StateObject private var viewModel = StockViewModel()
```

### 4. ObservedObject

`@ObservedObject` 表示对象由外部创建和拥有，当前 View 只负责观察。

父 View：

```swift
struct ParentView: View {
    @StateObject private var viewModel = StockViewModel()

    var body: some View {
        StockContentView(viewModel: viewModel)
    }
}
```

子 View：

```swift
struct StockContentView: View {
    @ObservedObject var viewModel: StockViewModel

    var body: some View {
        Text(viewModel.priceText)
    }
}
```

适合：

- 父 View 创建 ViewModel；
- UIKit Coordinator 创建 ViewModel；
- 依赖注入容器管理对象；
- 多个子 View 观察同一个对象。

记忆方式：

> `@ObservedObject`：别人创建，我观察。

它不会延长或管理对象生命周期，外部必须继续持有对象。

### 5. EnvironmentObject

`@EnvironmentObject` 从祖先 View 注入的环境中取得一个 `ObservableObject`。

上层注入：

```swift
@main
struct TradingApp: App {
    @StateObject private var session = SessionStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
        }
    }
}
```

下层读取：

```swift
struct ProfileView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Text(session.userName)
    }
}
```

适合登录状态、用户 Session、主题和多个页面共享的账户信息。

优点：

- 不需要在每一层 View 中传递参数；
- 可以在不同 View 层级注入不同实例；
- 测试时可以替换为 Mock。

缺点：

- 依赖是隐式的；
- 上层忘记注入会在运行时失败；
- Preview 和测试需要手动注入；
- 滥用会让状态来源难以追踪。

`@EnvironmentObject` 不是单例，页面专属 ViewModel 也不应全部放入环境。

## 三、State

`@State` 表示当前 View 拥有一份由 SwiftUI 管理存储的状态。

### 1. 保存局部值状态

```swift
struct SearchView: View {
    @State private var keyword = ""
    @State private var selectedPeriod: KLinePeriod = .day
    @State private var isFilterPresented = false
}
```

适合：

- 输入框内容；
- 当前选项；
- 展开和收起；
- Sheet 是否展示；
- 页面局部筛选条件；
- 其他临时 UI 状态。

通常声明为 `private`，因为当前 View 是状态所有者，外部不应直接修改。

### 2. 保存 Observable 模型

iOS 17 之后，`@State` 也可用于管理当前 View 创建的 `@Observable` 对象：

```swift
@Observable
@MainActor
final class StockViewModel {
    var state: ViewState = .idle
}

struct StockView: View {
    @State private var viewModel = StockViewModel()
}
```

对应关系：

```text
传统 ObservableObject：@StateObject
新 @Observable：@State
```

### 3. 不适合持久化数据

`@State` 生命周期与 View 身份相关，不适合直接承担：

- 数据库业务数据；
- 应用重启后必须存在的数据；
- 跨模块全局状态；
- 敏感用户信息。

这些数据应该由持久层、Repository 或更高层的数据模型管理。

## 四、Binding

`@Binding` 表示当前 View 不拥有状态，只获得外部状态的读写入口。

父 View 拥有数据：

```swift
struct ParentView: View {
    @State private var isFavorite = false

    var body: some View {
        FavoriteButton(isFavorite: $isFavorite)
    }
}
```

子 View 修改数据：

```swift
struct FavoriteButton: View {
    @Binding var isFavorite: Bool

    var body: some View {
        Button {
            isFavorite.toggle()
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
        }
    }
}
```

数据关系：

```text
父 View：@State isFavorite，真正的数据所有者
                ↓ $isFavorite
子 View：@Binding isFavorite，读写入口
```

适合：

- 子 View 编辑父 View 的输入值；
- 自定义开关；
- 表单控件；
- 弹窗修改父页面筛选条件；
- 子组件控制父页面选中状态。

如果子 View 只显示数据，直接传递只读值：

```swift
struct PriceText: View {
    let price: Decimal
}
```

记忆方式：

> `@State` 是数据所有者，`@Binding` 是数据借用者。

## 五、Observable

`@Observable` 是 iOS 17+ Observation 体系中的宏，用于让引用模型支持属性观察。

```swift
import Observation

@Observable
@MainActor
final class StockViewModel {
    var quote: Quote?
    var period: KLinePeriod = .day
    var isLoading = false
    var errorMessage: String?
}
```

### 1. 不需要 Published

普通属性即可参与观察，不需要为每个属性添加 `@Published`。

### 2. 按 body 实际读取建立依赖

```swift
struct PriceView: View {
    let model: StockViewModel

    var body: some View {
        Text(model.quote?.priceText ?? "--")
    }
}
```

这个 View 读取了 `quote`，因此 `quote` 变化时更新。如果 `period` 变化但 `body` 没有读取它，通常不会因此更新这个 View。

这比传统对象级通知提供了更细粒度的数据依赖。

### 3. 外部传入时直接使用普通属性

```swift
struct StockContentView: View {
    let viewModel: StockViewModel

    var body: some View {
        Text(viewModel.quote?.priceText ?? "--")
    }
}
```

SwiftUI 会跟踪 `body` 对 Observable 属性的读取，不需要再添加 `@ObservedObject`。

### 4. 需要 Binding 时使用 Bindable

```swift
@Observable
final class SearchModel {
    var keyword = ""
    var onlyFavorites = false
}

struct SearchForm: View {
    @Bindable var model: SearchModel

    var body: some View {
        TextField("股票代码", text: $model.keyword)
        Toggle("只看自选", isOn: $model.onlyFavorites)
    }
}
```

区别：

```text
@Observable：让模型可以被观察
@State：当前 View 创建并拥有模型
普通属性：接收并读取外部模型
@Bindable：为模型属性生成 Binding
```

### 5. 忽略内部属性

不需要驱动 UI 的内部实现属性可以使用 `@ObservationIgnored`：

```swift
@Observable
final class StockViewModel {
    var quote: Quote?

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?
}
```

Task 句柄、缓存和内部协作对象通常不需要参与界面观察。

## 六、两套体系对照

| 目的 | 传统 Combine | iOS 17+ Observation |
|---|---|---|
| 声明可观察模型 | `ObservableObject` | `@Observable` |
| 声明可观察属性 | `@Published` | 普通 `var` |
| 当前 View 创建并拥有模型 | `@StateObject` | `@State` |
| 外部传入，只需读取 | `@ObservedObject` | 普通属性 |
| 外部传入，需要属性 Binding | `$viewModel.property` | `@Bindable` |
| 跨层级共享 | `@EnvironmentObject` | `@Environment(Type.self)` |
| 忽略内部属性 | 不使用 `@Published` | `@ObservationIgnored` |

## 七、完整项目示例

### 1. 传统 ObservableObject 方案

ViewModel：

```swift
@MainActor
final class StockViewModel: ObservableObject {
    @Published private(set) var state: ViewState = .idle
    @Published var selectedPeriod: KLinePeriod = .day

    func load(symbol: String) async {
        state = .loading

        do {
            let data = try await repository.load(
                symbol: symbol,
                period: selectedPeriod
            )
            state = .loaded(data)
        } catch is CancellationError {
            // 页面切换导致的正常取消
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}
```

页面拥有 ViewModel：

```swift
struct StockDetailView: View {
    @StateObject private var viewModel: StockViewModel

    init(symbol: String) {
        _viewModel = StateObject(
            wrappedValue: StockViewModel(symbol: symbol)
        )
    }

    var body: some View {
        StockContentView(viewModel: viewModel)
    }
}
```

子 View 观察：

```swift
struct StockContentView: View {
    @ObservedObject var viewModel: StockViewModel

    var body: some View {
        Text(viewModel.state.description)
    }
}
```

### 2. Observation 方案

ViewModel：

```swift
@Observable
@MainActor
final class StockViewModel {
    private(set) var state: ViewState = .idle
    var selectedPeriod: KLinePeriod = .day

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?
}
```

页面拥有 ViewModel：

```swift
struct StockDetailView: View {
    @State private var viewModel: StockViewModel

    init(symbol: String) {
        _viewModel = State(
            initialValue: StockViewModel(symbol: symbol)
        )
    }

    var body: some View {
        StockContentView(viewModel: viewModel)
    }
}
```

子 View 只读取：

```swift
struct StockContentView: View {
    let viewModel: StockViewModel

    var body: some View {
        Text(viewModel.state.description)
    }
}
```

子 View 需要修改周期：

```swift
struct PeriodSelector: View {
    @Bindable var viewModel: StockViewModel

    var body: some View {
        Picker(
            "周期",
            selection: $viewModel.selectedPeriod
        ) {
            ForEach(KLinePeriod.allCases) { period in
                Text(period.title).tag(period)
            }
        }
    }
}
```

## 八、使用场景决策

### 页面内部控制弹窗

```swift
@State private var isPresented = false
```

使用 `@State`。

### 子 View 修改父 View 的弹窗状态

父 View 使用 `@State`，子 View 使用 `@Binding`。

### 传统 ViewModel 由页面创建

```swift
@StateObject private var viewModel = StockViewModel()
```

### 传统 ViewModel 由父页面传入

```swift
@ObservedObject var viewModel: StockViewModel
```

### 传统 Session 跨层级共享

```swift
@EnvironmentObject private var session: SessionStore
```

### Observation ViewModel 由页面创建

```swift
@State private var viewModel = StockViewModel()
```

模型类型使用 `@Observable`。

### Observation 子 View 只读取 ViewModel

```swift
let viewModel: StockViewModel
```

使用普通属性。

### Observation 子 View 需要生成属性 Binding

```swift
@Bindable var viewModel: StockViewModel
```

## 九、最容易混淆的问题

### State 与 StateObject

```text
@State
- 值类型局部状态；
- iOS 17+ 的 @Observable 模型。

@StateObject
- 传统 ObservableObject 引用模型。
```

### Binding 与 ObservedObject

```text
@Binding
- 借用某一个值的读写能力；
- 例如 Bool、String、枚举。

@ObservedObject
- 观察外部传入的整个 ObservableObject。
```

### Observable 与 ObservableObject

```text
@Observable
- iOS 17+ Observation；
- 普通属性自动支持观察；
- 根据 body 实际读取建立依赖。

ObservableObject
- 传统 Combine；
- 属性通常需要 @Published；
- 以对象变化通知为主。
```

### EnvironmentObject 与单例

`@EnvironmentObject` 不是全局单例。不同 View 层级可以注入不同实例，测试时也可以替换。

### StateObject 与 ObservedObject 不是性能选择

它们表达的是所有权，而不是哪个更快：

```text
我创建并拥有 → @StateObject
外部创建，我观察 → @ObservedObject
```

选错可能造成对象重复创建、状态丢失或生命周期混乱。

## 十、总对比表

| 关键字 | 创建者 | 当前 View 是否拥有 | 是否可修改 | 典型场景 |
|---|---|---:|---:|---|
| 普通 `let` 属性 | 外部 | 否 | 否 | 只读输入 |
| `@State` | 当前 View | 是 | 是 | 局部状态、Observable 模型 |
| `@Binding` | 外部 | 否 | 是 | 子 View 修改父状态 |
| `ObservableObject` | 类型声明 | 不决定 | 是 | 传统 Combine 模型 |
| `@Published` | ObservableObject | 随对象 | 是 | 传统可观察属性 |
| `@StateObject` | 当前 View | 是 | 是 | 拥有 ObservableObject |
| `@ObservedObject` | 外部 | 否 | 是 | 观察外部 ObservableObject |
| `@EnvironmentObject` | 祖先 View | 否 | 是 | 传统跨层级共享对象 |
| `@Observable` | 类型声明 | 不决定 | 是 | 新 Observation 模型 |
| `@Bindable` | 外部 | 否 | 是 | 为 Observable 属性生成 Binding |

## 十一、记忆口诀

```text
@State：我拥有一个局部状态。

@Binding：状态是你的，但我需要修改。

ObservableObject：传统模型可以发变化通知。

@Published：传统模型的这个属性需要通知变化。

@StateObject：这个传统对象由我创建并持有。

@ObservedObject：这个传统对象由别人持有，我只观察。

@EnvironmentObject：这个传统对象由祖先注入，我从环境获取。

@Observable：新模型的属性按读取依赖被观察。

@Bindable：把 Observable 模型的属性变成 Binding。
```

## 十二、面试标准回答

> 这些关键字首先要区分模型的观察能力和数据所有权。传统体系由 `ObservableObject` 和 `@Published` 提供观察能力；当前 View 创建并拥有对象时使用 `@StateObject`，外部传入时使用 `@ObservedObject`，跨层级共享使用 `@EnvironmentObject`。
>
> `@State` 表示当前 View 拥有的状态，`@Binding` 表示 View 不拥有状态，只获得外部状态的读写通道。iOS 17 之后可以使用 `@Observable` 声明模型，当前 View 创建的 Observable 模型用 `@State` 管理生命周期；子 View 只读取时直接使用普通属性，需要为属性生成 Binding 时使用 `@Bindable`。
>
> 选择关键字的核心不是数据类型，而是谁创建、谁管理生命周期，以及当前 View 是只读还是需要修改。

## 参考资料

- [Apple：Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app/)
- [Apple：Managing user interface state](https://developer.apple.com/documentation/swiftui/managing-user-interface-state)
- [Apple：Migrating from ObservableObject to Observable](https://developer.apple.com/documentation/swiftui/migrating-from-the-observable-object-protocol-to-the-observable-macro)

