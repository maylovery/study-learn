# iOS Flutter 蓝牙岗位详细面试题与答案

> 基于花火 AI 移动端工程师岗位描述整理，针对 iOS、SwiftUI、Flutter、FlutterBoost 和 BLE 项目背景定制。
>
> 已确认的项目事实：项目使用 FlutterBoost 管理 Native 与 Flutter 混合路由。
>
> 使用方法：先看岗位与项目表达，再按模块练习题目和紧随其后的答案；最后用文末的答题方法与七天计划复习。除 FlutterBoost 和用户明确提供的经历外，其余架构、库和实现细节均为参考项目方案。文中的 `[项目名]`、`[数据]`、`[版本]` 必须替换成真实经历，切勿在面试中编造指标。

## 阅读逻辑

本文件按“个人表达 → 基础能力 → 核心项目能力 → 复杂业务 → 工程交付 → 深入追问”的顺序组织：

```text
岗位与个人定位
  → 自我介绍和项目表达
  → iOS Swift SwiftUI
  → Flutter 架构和混合开发
  → BLE 与设备协议
  → 文件传输和 AI 流式业务
  → 稳定性 上线 行为题
  → 双端兼容 FlutterBoost 状态管理
  → BLE 文件 SSE 音频深入题
  → 连续模拟面试
```

## 参考项目架构口径

为了让各题答案前后一致，未确认的细节采用以下参考架构。它用于学习和系统设计，不代表你的项目已经实际使用：

```text
Native 主工程
  ├── FlutterBoost 混合路由
  ├── iOS CoreBluetooth / Android BluetoothGatt
  ├── 音频与后台任务
  └── Native Router

Flutter 业务层
  ├── 页面和交互
  ├── Device Repository
  ├── Transfer Repository
  ├── Conversation Repository
  └── 业务状态机

通信
  ├── FlutterBoost：跨 Native 与 Flutter 页面路由
  ├── MethodChannel 或 Pigeon：命令调用
  ├── EventChannel：持续事件
  └── 统一 requestId errorCode event schema

设备和服务
  ├── BLE：发现 鉴权 控制 状态
  ├── Wi-Fi：大文件传输
  ├── SSE：AI 流式回答
  └── HTTP：会话 素材 知识库
```

### 参考技术栈

| 模块 | 参考选择 | 选择理由 |
|---|---|---|
| 混合路由 | FlutterBoost | 已确认的项目技术栈，管理 Native 与 Flutter 容器 |
| Flutter 状态 | GetX | 已确认的项目技术栈；使用 Controller、Rx、Bindings 管理状态和依赖 |
| 命令桥接 | Pigeon；少量动态能力使用 MethodChannel | 类型安全，减少字段名和类型错误 |
| 持续事件 | EventChannel | 适合蓝牙状态、设备通知和传输进度 |
| iOS 蓝牙 | 自研 CoreBluetooth Service | 支持状态恢复、协议队列和完整日志 |
| Android 蓝牙 | 自研 BluetoothGatt Service | 处理 MTU、Gatt 队列和后台服务 |
| 网络 | Repository 封装的 HTTP 与流式客户端 | 隔离具体网络库，统一鉴权、重试和错误 |
| 本地任务 | 结构化数据库保存 checkpoint | 支持文件任务、会话和失败恢复 |

这张表是后续答案采用的统一参考口径。面试时如果真实项目不同，应将对应库名替换为真实技术栈，但可以保留架构分析和取舍方式。

---

## 1. 岗位基本点提炼

### 1.1 一句话理解这个岗位

这不是单纯的 Flutter 页面开发岗位，而是一个要求候选人能够在现有 Flutter 工程中，结合 iOS/Android 原生能力，独立完成 AI 对话、音频、文件上传、BLE 设备连接、Wi-Fi 文件传输、后台恢复和版本上线的综合型移动端岗位。

岗位最看重的不是“知道多少框架名称”，而是以下能力：

1. 能把一个复杂功能从需求拆解、开发、联调一直推进到上线。
2. 能处理 Flutter 与 iOS/Android 原生之间的边界。
3. 能处理 BLE、Wi-Fi、文件、音频、后台任务等系统级问题。
4. 能设计清晰的状态机，处理断线、重连、取消、重试和恢复。
5. 能解决线上问题，并用日志、监控和数据证明结果。

### 1.2 岗位要求按优先级排序

| 优先级 | 能力模块 | JD 中的体现 | 面试中可能重点追问 |
|---|---|---|---|
| S | BLE 与智能硬件 | BLE 连接、设备控制、断线重连、状态同步 | CoreBluetooth 全流程、状态机、重连、协议解析、弱信号问题 |
| S | Flutter 与原生混合开发 | Flutter/Dart，熟悉 Swift 或 Kotlin/Java | MethodChannel、EventChannel、插件封装、生命周期、性能 |
| S | 独立交付 | 开发、联调、测试、发布、线上排障 | 如何推进复杂项目、如何定位问题、如何保证上线质量 |
| A | Wi-Fi 文件传输 | 大文件断点续传、CRC/Hash、文件同步状态机 | 分片、续传、幂等、校验、后台恢复 |
| A | AI 流式业务 | AI 对话、语音转写、SSE、多轮会话、Agent | SSE 增量解析、会话隔离、取消、重连、重复数据 |
| A | 音频与后台 | 录音、播放、上传、后台任务恢复 | AVAudioSession、中断、后台 URLSession、权限 |
| B | 工程质量 | 双平台适配、性能优化、真机测试 | 架构、自动化测试、监控、Crash、卡顿、内存 |
| B | 发布与商业化 | iOS/Android 上架、审核、支付 | 隐私、权限、审核、灰度、回滚、支付一致性 |

### 1.3 这个岗位真正要解决的问题

这个产品包含三条复杂链路：

```text
智能录音卡
   │
   ├── BLE：发现、连接、鉴权、控制、查询状态
   │
   └── Wi-Fi：音频等大文件高速传输

移动端 App
   │
   ├── Flutter：双端业务界面、会话、知识库、任务状态
   ├── iOS/Android 原生：蓝牙、音频、后台、权限、文件系统
   └── 本地持久化：会话、任务、文件进度、设备状态

AI 服务
   │
   ├── 语音转写
   ├── SSE 流式对话
   ├── RAG 知识检索
   └── Agent 工具调用和多轮会话
```

面试时要表现出：你不仅能完成某一个 API 调用，还能把三条链路的状态统一管理，并在前后台切换、弱网、设备断连、进程终止后正确恢复。

---

## 2. 你的背景与岗位匹配分析

### 2.1 你的强匹配项

#### iOS 原生开发

你的 iOS 背景可以直接覆盖以下岗位难点：

- CoreBluetooth 系统行为和生命周期。
- AVFoundation、AVAudioSession、录音和播放。
- iOS 后台限制、状态恢复、后台 URLSession。
- 权限、隐私、文件系统和 App Store 上架。
- Swift 并发、内存管理、主线程和性能分析。

#### SwiftUI

SwiftUI 本身不一定是这个岗位的核心关键词，但它能够证明：

- 你理解状态驱动 UI。
- 你能处理 View、ViewModel 和业务状态之间的关系。
- 你理解异步事件如何驱动界面更新。
- 你可以在需要时开发或维护 iOS 原生页面。

面试中不要只说“会 SwiftUI”，要说清楚你如何控制状态所有权、更新粒度、异步任务和页面生命周期。

#### Flutter

Flutter 是岗位的直接要求。重点准备：

- Flutter 工程分层。
- 状态管理选择与使用边界。
- Flutter 调用原生蓝牙、音频和后台能力。
- MethodChannel、EventChannel、Pigeon。
- Flutter 页面与原生服务生命周期不一致的问题。
- 卡顿、内存、图片、列表和平台通道性能。

#### 蓝牙项目经验

这是你与岗位最强的匹配点。你应该把蓝牙项目作为第一主项目，至少能讲清：

1. 如何扫描和筛选设备。
2. 如何建立连接并发现服务与特征。
3. 如何发送命令和接收通知。
4. 如何解析协议、处理半包和校验。
5. 如何处理超时、断连、重连和设备重启。
6. 如何记录日志、复现问题和与固件团队联调。
7. 最终改善了什么真实指标。

### 2.2 需要重点补强的部分

| 需要补强 | 不要求你成为专家 | 至少要能回答 |
|---|---|---|
| SSE | 不需要实现服务端 | 如何解析增量、取消、重连、去重和切换会话 |
| RAG | 不需要训练模型 | 检索、上下文、引用来源、索引状态分别是什么 |
| AI Agent | 不需要实现推理框架 | 工具调用状态、用户确认、超时、取消和失败如何呈现 |
| Wi-Fi 传输 | 不要求精通网络协议栈 | BLE 控制面、Wi-Fi 数据面、分片、续传和校验 |
| 双端交付 | 你可以以 iOS 为主 | 如何通过 Flutter 和明确的平台接口保证 Android 一致性 |

### 2.3 推荐的个人定位

> 我是一名以 iOS 原生能力为技术底座、能够使用 Flutter 交付双端业务，并有真实 BLE 智能硬件协同经验的移动端工程师。我擅长处理异步状态、系统生命周期、设备协议和异常恢复，也能够推动功能从开发联调到上线。

---

## 3. 准备大纲

### A. 项目主线

- 主项目：蓝牙或智能硬件项目。
- 辅项目：Flutter 商业项目或 SwiftUI 复杂业务项目。
- 每个项目准备：30 秒、2 分钟、8 分钟三个版本。
- 每个项目至少准备两个真实问题案例和一个技术取舍。

### B. iOS 与 Swift

- struct/class 和值语义。
- ARC、闭包、Timer、通知和内存泄漏。
- async/await、Task、TaskGroup、actor、取消。
- 主线程、RunLoop、GCD 和线程安全。
- SwiftUI 状态所有权和性能。
- iOS 后台、权限、文件、音频和发布。

### C. Flutter

- 分层、状态管理、依赖注入。
- MethodChannel、EventChannel、Pigeon。
- FlutterEngine 和 Add-to-App。
- 生命周期、异步任务取消和事件去重。
- DevTools、卡顿、内存和渲染。

### D. BLE 与设备协同

- CoreBluetooth 全链路。
- 显式连接状态机。
- 指令队列、序列号、超时、重试和幂等。
- withResponse 与 withoutResponse。
- 分包、粘包、CRC、协议版本。
- 断线分类、重连退避、恢复校验。

### E. 文件与 Wi-Fi

- BLE 控制面与 Wi-Fi 数据面。
- 分片、窗口、限流和进度。
- 断点续传、分片位图和远端进度确认。
- CRC、SHA-256、HMAC 和签名的区别。
- 文件同步状态机和持久化恢复。

### F. AI 与音频

- SSE 事件格式、增量解析和 UI 节流。
- 会话隔离、请求 ID、取消和幂等。
- ASR 临时结果与最终结果。
- 音频中断、路由切换和后台。
- RAG 与 Agent 的客户端职责。

### G. 质量和交付

- 真机测试矩阵和弱网测试。
- 日志、埋点、Crash 和业务成功率。
- 灰度、开关、回滚和线上应急。
- App Store 隐私、权限和审核。
- 跨服务端、算法、固件和测试团队联调。

---

## 4. 自我介绍与项目表达

### 4.1 一分钟自我介绍模板

> 我有 `[X]` 年移动端开发经验，主要方向是 iOS，使用 Swift 和 SwiftUI，同时有 Flutter 跨端项目经验。我做过 `[项目类型]` 蓝牙设备项目，负责过扫描连接、服务发现、设备控制、数据接收、断线重连和异常排查等完整链路。在 `[另一个项目]` 中，我还负责过 `[Flutter/音频/文件/上线]` 相关模块，并参与需求拆解、接口联调、真机测试和版本发布。
>
> 我的优势是既能处理 Flutter 业务，也能下沉到 iOS 原生系统能力，尤其对蓝牙连接、异步状态和客户端稳定性有真实项目经验。这个岗位涉及 Flutter、iOS 原生、BLE、文件传输和 AI 流式交互，与我的技术背景比较匹配。对于 SSE、多轮会话和 AI 客户端状态，我也按照流式任务、会话隔离、取消、重试和恢复进行了系统准备。

必须加入至少一个真实结果：

- 连接成功率从 `[A%]` 提升到 `[B%]`。
- 断连相关投诉下降 `[X%]`。
- 文件传输速度提升 `[X%]`。
- Crash Free Users 达到 `[X%]`。
- 独立完成 `[版本/模块]` 并按期上线。

### 4.2 项目介绍八段式

1. **背景**：产品解决什么问题，用户怎样使用。
2. **职责**：你亲自负责什么，不要把团队成果全部说成自己完成。
3. **链路**：App、设备、服务端之间如何交互。
4. **难点**：只选 2～3 个真正复杂的问题。
5. **约束**：系统、硬件、弱网、后台、时间或兼容性限制。
6. **方案**：架构、状态机、协议、并发和取舍。
7. **验证**：日志、测试矩阵、监控和回归。
8. **结果**：真实指标、业务影响和复盘。

### 4.3 蓝牙项目两分钟模板

> 我负责的项目是 `[产品]`，通过 BLE 与 iOS App 协同。App 侧的完整链路包括扫描和筛选设备、建立连接、发现服务与特征、订阅通知、发送控制指令、解析设备数据，以及断线后的恢复。
>
> 项目最大的难点是 CoreBluetooth 是回调驱动的，用户操作、系统状态、设备事件和超时可能并发出现。早期如果只依赖多个布尔变量，就容易出现重复连接、旧回调覆盖新状态、已经断开但 UI 仍显示连接等问题。
>
> 我的处理方式是建立显式状态机，把系统回调统一转换成事件，由状态机决定下一步；指令层增加序列号、超时、重试和幂等；日志中记录设备 ID、RSSI、状态转换、命令耗时、错误码和固件版本。断线时区分用户主动断开、链路异常、蓝牙关闭和设备重启，采用不同恢复策略。重连成功后不会直接认为业务可用，而是重新发现服务、订阅特征、握手并校验设备状态。
>
> 最终 `[使用真实结果收尾]`。如果重新设计，我还会增加 `[自动化测试/远程日志/故障注入/协议版本管理]`。

---

## 5. iOS Swift 与 SwiftUI 面试题

### 5.1 Swift 中 struct 和 class 如何选择？

**参考回答：**

我首先看业务语义，而不是简单地认为 struct 性能更好。表示一个值、希望复制后互不影响、没有共享身份时，优先使用 struct；需要对象身份、共享生命周期、继承、deinit，或者要与 Objective-C 引用体系交互时使用 class。

值类型有利于降低共享可变状态，但不代表复制一定昂贵。Array、Dictionary、String 等标准库类型使用 Copy-on-Write，只有在发生实际写入且存储被共享时才复制底层数据。

在并发环境中，如果一个 class 被多个任务共享，我会明确它的隔离方式，例如使用 actor、串行队列或不可变接口，而不是依靠调用者“自觉不并发修改”。

**追问：SwiftUI 的 View 是 struct，为什么不会因为反复创建而很重？**

SwiftUI 的 View 更像界面声明值，不等同于 UIKit 中长期存活的 UIView 实例。`body` 重新计算会生成新的描述，但真正的状态和渲染节点由 SwiftUI 框架管理。昂贵资源不应在 `body` 中创建，而应放到合适的状态对象、缓存或服务中。

### 5.2 ARC 下常见的内存泄漏有哪些？

常见来源：

- 闭包强引用 `self`，而 `self` 又持有闭包。
- delegate 没有声明为 `weak`。
- Timer、CADisplayLink 长期持有 target。
- Notification、Combine subscription 或异步流没有取消。
- Task 长期运行并强捕获页面或 ViewModel。
- 单例持有页面级回调。

**排查方法：**

1. 在预期释放的对象中观察 `deinit`。
2. 使用 Xcode Memory Graph 查找引用环。
3. 使用 Instruments 的 Leaks 和 Allocations 观察持续增长。
4. 重复进入退出页面，比较对象数量和内存基线。
5. 检查 Task、Timer、通知和订阅是否在生命周期结束时取消。

```swift
final class DeviceViewModel {
    private var onUpdate: (() -> Void)?

    func start() {
        // 如果闭包由 self 持有，闭包再强持有 self，就会形成循环引用。
        onUpdate = { [weak self] in
            guard let self else { return }
            self.refreshUI()
        }
    }

    func stop() {
        onUpdate = nil
    }

    private func refreshUI() {}
}
```

不要机械地给所有闭包加 `[weak self]`。如果任务必须保证对象存活到操作完成，强持有可能是正确语义；关键是明确谁拥有谁、任务何时结束。

### 5.3 async/await、Task 和 actor 如何使用？

**参考回答：**

新代码优先使用结构化并发。父任务创建子任务，取消和优先级能够沿任务树传播。多个互不依赖的请求可以使用 `async let`；动态数量的并发任务使用 `TaskGroup`；共享可变状态使用 actor 隔离；UI 更新放在 `MainActor`。

`Task.detached` 不继承当前 actor 上下文和任务本地值，通常不应该作为普通“后台线程”使用。使用 continuation 包装回调 API 时必须保证只 resume 一次，否则会造成运行时错误。

```swift
actor PendingRequestStore {
    struct Pending {
        let createdAt: Date
        let continuation: CheckedContinuation<Data, Error>
    }

    private var requests: [UInt16: Pending] = [:]

    func insert(
        id: UInt16,
        continuation: CheckedContinuation<Data, Error>
    ) {
        requests[id] = Pending(
            createdAt: Date(),
            continuation: continuation
        )
    }

    func complete(id: UInt16, data: Data) {
        guard let pending = requests.removeValue(forKey: id) else { return }
        pending.continuation.resume(returning: data)
    }

    func failAll(_ error: Error) {
        let values = requests.values
        requests.removeAll()
        for pending in values {
            pending.continuation.resume(throwing: error)
        }
    }
}
```

上面是思路示例。生产代码还应处理：

- 请求超时。
- 任务取消后从字典移除。
- 序列号回绕。
- 重复响应。
- 设备断开时统一失败。

### 5.4 SwiftUI 的 State、StateObject、ObservedObject 如何选择？

- `@State`：View 自己拥有的轻量值状态。
- `@StateObject`：View 创建并拥有的引用模型，保证视图重算时对象身份稳定。
- `@ObservedObject`：对象由外部创建和管理，当前 View 只观察它。
- `@EnvironmentObject`：在明确的视图树范围共享依赖，不应滥用成没有边界的全局状态。
- 新 Observation 框架语法不同，但原则仍是：明确状态所有权、生命周期和更新粒度。

```swift
@MainActor
final class DeviceViewModel: ObservableObject {
    @Published private(set) var state: DeviceState = .idle
    private let service: DeviceService

    init(service: DeviceService) {
        self.service = service
    }
}

struct DeviceScreen: View {
    @StateObject private var viewModel: DeviceViewModel

    init(service: DeviceService) {
        _viewModel = StateObject(
            wrappedValue: DeviceViewModel(service: service)
        )
    }

    var body: some View {
        Text(String(describing: viewModel.state))
    }
}
```

### 5.5 SwiftUI 页面卡顿如何定位？

先使用 Instruments、Time Profiler 和 SwiftUI 更新诊断定位，不凭感觉优化。

重点检查：

- 状态粒度过大，导致整页重复更新。
- `body` 中执行排序、JSON 解析、图片解码等重任务。
- List 的 ID 不稳定，导致 Diff 失效。
- 图片原始尺寸过大。
- ObservableObject 发布过于频繁。
- 主线程执行文件或网络处理。
- UIKit/SwiftUI 桥接层反复创建对象。

优化后用同一台真机和相同测试场景比较：慢帧比例、CPU、内存峰值、页面打开时间，而不是只说“感觉流畅了”。

### 5.6 iOS 后台执行有什么限制？

iOS 不允许普通 App 无限后台运行。

- BLE：声明正确 Background Mode 后可以处理特定蓝牙事件，并可结合状态恢复，但系统决定何时唤醒。
- 文件上传下载：优先使用后台 `URLSession`，让系统接管传输。
- 短时间收尾：可以申请 background task，但时间有限。
- 音频：只有业务确实属于音频场景时才能使用对应后台模式。
- 进程可能被终止，因此任务状态必须持久化。

面试回答要强调：不要把可靠性建立在“App 一直活着”上，而要建立在任务元数据、远端进度确认、幂等接口和恢复流程上。

---

## 6. Flutter 与混合开发面试题

### 6.1 Flutter 工程如何分层？

一种可解释的分层方式：

```text
presentation
  ├── page / widget
  └── state / view model

application
  └── use case：连接设备、上传文件、发送消息

domain
  ├── entity
  ├── repository interface
  └── business rule

infrastructure
  ├── network
  ├── database
  ├── bluetooth plugin
  └── native bridge
```

重点不是套用固定架构名，而是做到：

- 页面不直接拼接网络、蓝牙和数据库逻辑。
- 状态来源单一，转换可追踪。
- 平台能力通过接口隔离。
- 业务层可以用 fake repository 测试。
- 模块边界与团队边界一致。

### 6.2 如何选择 Flutter 状态管理？

我会根据状态规模、团队熟悉度、可测试性、生命周期和调试能力选择，而不是只比较语法。

无论使用 Bloc、Riverpod、Provider 或其他方案，我都会坚持：

1. 局部 UI 状态留在页面附近。
2. 跨页面业务状态进入明确的容器。
3. 一次性事件与可持久状态分开。
4. 状态尽量不可变。
5. 异步任务可以取消。
6. 每次状态转换可以通过日志或 DevTools 观察。

### 6.3 Flutter 如何调用 iOS 的 CoreBluetooth？

命令型调用可以使用 MethodChannel，连续事件使用 EventChannel。接口较多时，建议使用 Pigeon 生成类型安全协议。

```dart
class DeviceBridge {
  static const MethodChannel _methods =
      MethodChannel('com.example.device/methods');

  static const EventChannel _events =
      EventChannel('com.example.device/events');

  Future<void> connect(String deviceId) async {
    await _methods.invokeMethod<void>('connect', {
      'deviceId': deviceId,
    });
  }

  Stream<DeviceEvent> events() {
    return _events.receiveBroadcastStream().map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      return DeviceEvent.fromJson(map);
    });
  }
}
```

原生侧不应把 `CBPeripheral` 等系统对象直接暴露给 Dart，而应输出稳定的业务事件：

```json
{
  "event": "connectionChanged",
  "deviceId": "...",
  "requestId": "...",
  "state": "ready",
  "errorCode": null,
  "timestamp": 1730000000
}
```

需要重点处理：

- FlutterEngine 与原生蓝牙服务生命周期不同。
- EventChannel 重复监听和取消监听。
- 原生回调线程切换。
- 错误码和取消语义统一。
- App 重启后 Dart 层如何获取当前原生状态。
- 大量二进制数据跨通道会有复制成本，不应把大文件逐块经 MethodChannel 搬运。

### 6.4 Flutter 卡顿怎样定位？

使用真机 profile 模式和 DevTools Performance，先区分：

- UI 线程耗时。
- Raster 线程耗时。
- 原生平台线程阻塞。
- GPU、图片或 shader 问题。

常见原因：

- Build 范围过大。
- 主 isolate 同步解析大 JSON 或文件。
- 图片过大且没有缓存或缩放。
- 长列表 item 结构复杂。
- 平台通道调用过于频繁。
- 原生插件在主线程执行阻塞操作。

优化后应提供数据，如 P95 帧耗时、慢帧比例、首屏时间和内存峰值。

### 6.5 Flutter 与原生混合页面有哪些风险？

- 单 Engine 启动快，但要隔离多个页面的路由和状态。
- 多 Engine 隔离强，但内存和启动成本更高。
- 页面返回栈可能同时存在 Flutter Navigator 和原生 NavigationController。
- 权限、主题、语言、生命周期要双向同步。
- 原生服务不应完全依赖某个 Flutter 页面存活。
- Debug 热重载行为不代表 Release 真实行为，必须在发布模式真机验证。

---

## 7. BLE CoreBluetooth 与设备协同面试题

### 7.1 描述 CoreBluetooth 完整连接流程

1. 创建 `CBCentralManager`。
2. 等待状态变为 `.poweredOn`。
3. 按服务 UUID 扫描。
4. 根据广播数据、设备业务 ID、RSSI 进行筛选和去重。
5. 选择目标设备并停止无效扫描。
6. 调用 connect。
7. 连接成功后发现指定服务。
8. 发现特征。
9. 对通知特征调用 `setNotifyValue(true)`。
10. 完成业务握手和鉴权。
11. 进入 ready，允许发送业务命令。
12. 断开时清理 pending request，并按原因决定是否重连。

每一步都应该有：超时、状态校验、错误处理、日志和取消逻辑。

### 7.2 为什么 BLE 连接要使用状态机？

CoreBluetooth 是异步回调模型。以下事件可能交错：

- 用户点击连接或断开。
- 扫描发现设备。
- 系统蓝牙关闭。
- 连接成功或失败。
- 服务发现完成。
- 设备主动断开。
- 超时触发。
- App 进入后台或恢复。

如果用多个布尔变量，很容易产生非法组合，例如：

```text
isConnected = true
isDiscovering = true
isDisconnecting = true
```

显式状态机可以把状态限定为有限集合：

```swift
enum DeviceConnectionState: Equatable {
    case idle
    case scanning
    case connecting(deviceID: UUID)
    case discovering(deviceID: UUID)
    case authenticating(deviceID: UUID)
    case ready(deviceID: UUID)
    case reconnecting(deviceID: UUID, attempt: Int)
    case disconnecting(deviceID: UUID)
    case failed(message: String)
}

enum DeviceEvent {
    case startScan
    case deviceSelected(UUID)
    case connected(UUID)
    case servicesDiscovered(UUID)
    case authenticated(UUID)
    case disconnected(UUID, Error?)
    case timeout
    case userDisconnect
    case bluetoothPoweredOff
}
```

一个简化的 reducer：

```swift
struct Transition {
    let state: DeviceConnectionState
    let effects: [Effect]
}

enum Effect {
    case scan
    case connect(UUID)
    case discoverServices(UUID)
    case authenticate(UUID)
    case scheduleReconnect(UUID, attempt: Int)
    case cancelAll
}

func reduce(
    state: DeviceConnectionState,
    event: DeviceEvent
) -> Transition {
    switch (state, event) {
    case (.idle, .startScan):
        return Transition(state: .scanning, effects: [.scan])

    case (.scanning, .deviceSelected(let id)):
        return Transition(
            state: .connecting(deviceID: id),
            effects: [.connect(id)]
        )

    case (.connecting(let id), .connected(let callbackID))
        where id == callbackID:
        return Transition(
            state: .discovering(deviceID: id),
            effects: [.discoverServices(id)]
        )

    case (.discovering(let id), .servicesDiscovered(let callbackID))
        where id == callbackID:
        return Transition(
            state: .authenticating(deviceID: id),
            effects: [.authenticate(id)]
        )

    case (.authenticating(let id), .authenticated(let callbackID))
        where id == callbackID:
        return Transition(state: .ready(deviceID: id), effects: [])

    case (_, .bluetoothPoweredOff):
        return Transition(
            state: .failed(message: "Bluetooth powered off"),
            effects: [.cancelAll]
        )

    default:
        // 记录非法或过期事件，不让它修改当前状态。
        return Transition(state: state, effects: [])
    }
}
```

面试中要说明：这是状态转换的核心思路，生产实现还需要串行化事件、超时 token、状态持久化、日志和依赖注入。

### 7.3 withResponse 和 withoutResponse 如何选择？

`withResponse`：

- 系统会返回写入是否成功。
- 更适合关键控制命令。
- 吞吐较低。
- 系统写成功不代表设备业务执行成功，业务协议仍需返回结果。

`withoutResponse`：

- 吞吐更高。
- 适合自行实现流控和确认的大量数据。
- 不能无限发送。
- 要关注 `maximumWriteValueLength`、`canSendWriteWithoutResponse` 和 `peripheralIsReady`。

一个合格回答还应提到：

- MTU 会影响单次可写长度。
- 数据层可能需要分片和序号。
- 写入队列要避免多个业务命令互相穿插。
- 关键命令需要业务 ACK、超时和重试。

### 7.4 断线重连如何设计？

先分类断线：

| 原因 | 是否重连 | 处理方式 |
|---|---|---|
| 用户主动断开 | 否 | 清理任务并保持 idle |
| 短暂信号丢失 | 是 | 指数退避加随机抖动 |
| 设备重启 | 是 | 等待重新广播后连接 |
| 蓝牙关闭 | 暂停 | 等 poweredOn 后再决定 |
| 权限拒绝 | 否 | 提示用户设置 |
| 协议鉴权失败 | 通常否 | 防止无限重试，提示并记录 |

退避示例：

```swift
func reconnectDelay(attempt: Int) -> TimeInterval {
    let capped = min(attempt, 6)
    let base = pow(2.0, Double(capped))
    let jitter = Double.random(in: 0...0.5)
    return min(base + jitter, 60)
}
```

重连成功不等于业务恢复。必须重新：

1. 发现服务和特征。
2. 开启通知。
3. 完成握手和鉴权。
4. 查询设备当前状态。
5. 与本地任务状态对账。
6. 再恢复未完成业务。

### 7.5 蓝牙协议如何设计和解析？

一种常见帧结构：

```text
| Magic | Version | Command | Sequence | Length | Payload | CRC |
```

字段作用：

- Magic：快速找到帧起点。
- Version：支持协议升级和兼容。
- Command：消息类型。
- Sequence：请求和响应配对、去重。
- Length：处理半包和粘包。
- Payload：业务数据。
- CRC：发现传输错误。

解析器应维护接收缓冲区：

```swift
struct PacketDecoder {
    private var buffer = Data()

    mutating func append(_ data: Data) throws -> [Packet] {
        buffer.append(data)
        var packets: [Packet] = []

        while true {
            guard buffer.count >= Packet.minimumHeaderSize else { break }

            guard let header = PacketHeader.parse(from: buffer) else {
                // 找不到合法帧头时，丢弃一个字节继续同步。
                buffer.removeFirst()
                continue
            }

            let frameLength = header.totalLength
            guard buffer.count >= frameLength else { break }

            let frame = buffer.prefix(frameLength)
            guard CRC16.verify(frame) else {
                buffer.removeFirst()
                continue
            }

            packets.append(try Packet.decode(frame))
            buffer.removeFirst(frameLength)
        }

        return packets
    }
}
```

这是思路代码。真实实现必须限制最大 payload 长度，防止错误长度造成内存问题，还要记录协议版本、解析错误和原始十六进制摘要。

### 7.6 蓝牙不稳定怎样定位？

按层排查：

1. **无线层**：RSSI、距离、干扰、手机壳、天线和环境。
2. **系统层**：蓝牙状态、权限、CoreBluetooth 错误、系统版本。
3. **连接层**：扫描、连接、服务发现、订阅是否超时。
4. **协议层**：序列号、长度、CRC、ACK、固件返回。
5. **业务层**：状态机是否接受了过期回调，任务是否重复。

日志至少包含：

- App 版本、系统版本、设备型号。
- 设备业务 ID 和固件版本。
- RSSI。
- 状态转换前后。
- 请求序列号、命令、耗时和错误码。
- 前后台切换时间。
- 手机端和固件端可关联的时间线或事件编号。

---

## 8. Wi-Fi 文件传输和断点续传面试题

### 8.1 为什么使用 BLE + Wi-Fi 双通道？

BLE 功耗低、发现和控制方便，但带宽有限；Wi-Fi 更适合传输录音文件等大数据。

推荐把：

- BLE 当作控制面：发现、鉴权、查询状态、下发网络参数、启动或取消传输。
- Wi-Fi 当作数据面：文件分片和高速传输。

两个通道必须通过统一的 `sessionId`、`deviceId` 和 `fileId` 关联。不能只看 BLE 已连接就认为文件链路可用。

### 8.2 大文件断点续传怎样设计？

传输开始前协商：

- fileId。
- 文件总大小。
- 分片大小。
- 文件版本。
- 整体 SHA-256。
- 已上传分片或远端 offset。

客户端持久化：

```swift
struct TransferCheckpoint: Codable {
    let taskID: UUID
    let deviceID: String
    let fileID: String
    let localPath: String
    let totalBytes: Int64
    let chunkSize: Int
    var confirmedOffset: Int64
    var retryCount: Int
    var expectedSHA256: String
    var state: TransferState
}
```

恢复时不能只相信本地进度：

```text
读取本地 checkpoint
        │
        ├── 文件不存在 → 任务失败
        ├── 设备或文件版本不匹配 → 重新协商
        └── 查询远端已确认进度
                    │
                    ├── 一致 → 从确认点继续
                    └── 不一致 → 以协议定义的安全点恢复
```

完成后：

1. 校验总大小。
2. 校验整体 SHA-256。
3. 服务端或设备原子地把临时文件切换成正式文件。
4. 标记任务完成。
5. 清理临时分片和 checkpoint。

### 8.3 CRC、Hash、HMAC 和签名有什么区别？

- CRC：快速发现随机传输错误，不防恶意篡改。
- SHA-256：验证内容是否一致，但不能证明是谁生成的。
- HMAC：双方持有共享密钥时，可验证内容和来源。
- 数字签名：使用私钥签名、公钥验证，适合固件包等发布物。

文件传输常见组合：分片 CRC + 整体 SHA-256。固件升级等高安全场景还需要签名校验。

### 8.4 文件同步状态机怎么设计？

```swift
enum TransferState: String, Codable {
    case pending
    case preparing
    case transferring
    case paused
    case verifying
    case completed
    case failed
    case cancelled
}
```

关键原则：

- UI 观察持久化任务状态，不直接绑定某个 socket 回调。
- 进度以“远端确认”计算，不以“本地已发送”计算。
- 暂停与取消不同：暂停保留恢复信息，取消要终止并清理。
- 重试必须有上限、退避和错误分类。
- App 重启后扫描未完成任务并重新对账。

---

## 9. AI 对话 SSE 音频和素材上传面试题

### 9.1 SSE 流式对话如何实现？

SSE 是服务端通过长连接持续向客户端发送文本事件。客户端需要增量解析：

```text
id: event-101
event: message
data: {"requestId":"r1","delta":"你好"}

```

两个换行表示一个事件结束。注意网络分块边界不一定等于 SSE 事件边界，因此需要缓冲区。

```swift
struct SSEEvent {
    var id: String?
    var event: String?
    var data: String = ""
}

struct SSEDecoder {
    private var buffer = ""

    mutating func append(_ text: String) -> [SSEEvent] {
        buffer += text.replacingOccurrences(of: "\r\n", with: "\n")
        var result: [SSEEvent] = []

        while let range = buffer.range(of: "\n\n") {
            let raw = String(buffer[..<range.lowerBound])
            buffer.removeSubrange(...range.upperBound)

            var event = SSEEvent()
            for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
                if line.hasPrefix("id:") {
                    event.id = line.dropFirst(3).trimmingCharacters(in: .whitespaces)
                } else if line.hasPrefix("event:") {
                    event.event = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
                } else if line.hasPrefix("data:") {
                    let value = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    event.data += event.data.isEmpty ? value : "\n" + value
                }
            }
            result.append(event)
        }
        return result
    }
}
```

生产实现还需要：

- UTF-8 跨 chunk 边界处理。
- 注释和 retry 字段。
- 心跳和空闲超时。
- `Last-Event-ID` 或业务游标。
- 取消和资源释放。
- 重连后去重。
- data 不是合法 JSON 时的错误处理。
- UI 更新节流，避免每个 token 都引起整页重绘。

### 9.2 如何处理会话切换和并发消息？

每个对象都要有明确 ID：

```text
conversationId：属于哪个会话
messageId：属于哪条消息
requestId：属于哪次网络请求
eventId：属于哪个流事件
```

事件到达时依次校验：

1. requestId 是否仍有效。
2. conversationId 是否匹配。
3. eventId 是否已经处理。
4. 当前请求是否已取消或完成。

用户切换会话后，旧流可以继续在后台更新旧会话，但不能写入当前页面；也可以按产品规则取消旧流。无论哪种方案，都必须明确。

### 9.3 SSE 断线后怎样恢复？

分三种情况：

1. 服务端支持 `Last-Event-ID`：带上最后事件 ID 重连。
2. 服务端支持业务 cursor：带 cursor 恢复。
3. 服务端不支持恢复：保留已展示内容，将消息标为中断，让用户重试。

不能简单地重新请求后直接拼接，因为服务端可能从头生成，导致重复文本或得到完全不同的答案。

### 9.4 语音转写链路怎样设计？

```text
权限
  → AVAudioSession 配置
  → 录音采集
  → 编码与分片
  → 上传或实时流
  → ASR 临时结果
  → 最终结果
  → 保存与后续 AI 处理
```

需要处理：

- 来电、Siri 等系统中断。
- 耳机、蓝牙音频设备切换。
- 采样率和声道变化。
- App 进入后台。
- 网络波动和上传积压。
- 用户取消。
- 临时结果与最终结果重复。
- 音频隐私、缓存清理和生命周期。

衡量指标：首字延迟、实时率、成功率、音频上传耗时和失败原因分布。

### 9.5 RAG 是什么，移动端负责什么？

RAG 通常包含：

1. 文档解析和切分。
2. 向量化和索引。
3. 根据问题检索相关内容。
4. 将检索结果作为上下文交给模型。
5. 生成答案并展示引用。

移动端一般不负责模型推理，但要负责：

- 素材上传和进度。
- 索引状态：等待、处理中、成功、失败。
- 知识库选择。
- 引用来源展示。
- 文件删除与索引状态一致性。
- 上传成功但索引失败时允许重试。

### 9.6 AI Agent 在端侧如何展示？

Agent 可能多次调用工具，因此端侧不能把所有内容都当成普通文本。建议区分：

- 模型思考或准备状态。
- 工具调用待确认。
- 工具执行中。
- 工具成功。
- 工具失败。
- 等待用户补充信息。
- 最终回答。

涉及支付、删除、分享或控制硬件等高风险工具调用时，必须由用户明确确认，不能因为模型输出了一条指令就直接执行。

### 9.7 素材上传怎样保证稳定？

1. 校验文件类型、大小、权限和可读性。
2. 创建持久化 upload task。
3. 使用分片和并发限流。
4. 使用幂等键避免重复创建。
5. 进入后台时交给后台 URLSession。
6. App 重启后查询远端进度。
7. 完成后进行 Hash 校验。
8. 上传和“绑定到知识库/消息”分成两个可重试步骤。

---

## 10. 架构 稳定性 性能和上线面试题

### 10.1 如何独立推进一个功能从开发到上线？

**参考回答：**

我会先把需求拆成用户流程、端侧状态、接口或设备协议、异常路径和验收指标，并提前识别权限、后台、系统兼容、审核和数据迁移风险。

开发前，我会与服务端、固件和产品确认：

- 接口和协议字段。
- 错误码。
- 超时和重试责任。
- 幂等规则。
- 版本兼容策略。
- 日志关联 ID。

开发中通过 mock、fake device 或录制数据减少联调阻塞；测试阶段覆盖真机、弱网、前后台、进程重启、升级安装和异常恢复；发布前准备监控、灰度、远程开关和回滚；上线后观察技术指标和关键业务成功率，并完成复盘。

### 10.2 稳定性如何衡量？

技术指标：

- Crash Free Users。
- 卡死或 ANR。
- 冷启动和首屏时间。
- 慢帧比例。
- 内存峰值。
- 接口错误率。

业务指标：

- 设备扫描成功率。
- 连接成功率和平均连接耗时。
- 意外断连率。
- 文件传输成功率和平均速度。
- SSE 首 token 延迟和中断率。
- 上传、转写、索引成功率。

优秀回答要说明：Crash 不高不代表业务稳定。如果蓝牙永远连接不上但 App 不崩溃，产品仍然不可用。

### 10.3 线上蓝牙连接失败突然升高，怎样处理？

1. 确认影响范围：版本、系统、机型、固件、地区和时间。
2. 检查最近变化：App、服务端、固件和配置。
3. 使用远程开关、停止灰度或回滚控制影响。
4. 根据埋点判断失败阶段：权限、扫描、连接、发现、订阅还是握手。
5. 建立最小复现，与固件日志对齐。
6. 修复并做专项回归。
7. 增加监控阈值、自动告警和发布检查项。

### 10.4 蓝牙或上传模块怎样做可测试？

- 把系统 API 包装成协议接口。
- 把系统回调转换为业务事件。
- 把时间、重试调度器和存储注入。
- reducer 尽量保持纯函数。
- 单测覆盖正常与非法状态转换。
- 使用 fake peripheral 或 mock server 做集成测试。
- 使用真机覆盖无线、系统生命周期和后台场景。

```swift
protocol BluetoothTransport {
    var events: AsyncStream<BluetoothEvent> { get }
    func scan() async throws
    func connect(id: UUID) async throws
    func write(_ data: Data, to characteristic: UUID) async throws
    func disconnect() async
}
```

业务层依赖 `BluetoothTransport`，测试时注入 Fake，就能构造连接超时、重复回调、断线和错误协议等场景。

### 10.5 跨团队联调出现争议如何推进？

不要争论“看起来是谁的问题”，而要统一证据：

- requestId 或 sequence。
- 统一时间戳。
- 原始报文摘要。
- 双方状态转换。
- 协议预期。
- App、服务、固件版本。

然后共同确认契约。若问题影响交付，同时给出：

1. 临时兼容方案。
2. 长期修复方案。
3. 风险和回滚方式。
4. 明确负责人和截止时间。

### 10.6 iOS 上架前检查什么？

- 权限用途文案是否准确。
- Privacy Manifest 和第三方 SDK 合规。
- 后台模式是否真实需要。
- 登录、注销和删除账号。
- 订阅、支付和恢复购买。
- 网络安全配置。
- 符号表和崩溃监控。
- 版本号和构建号。
- 审核账号和演示路径。
- 硬件依赖功能是否提供审核说明或视频。
- 升级安装、冷启动和弱网回归。

---

## 11. 行为题与参考答案

### 11.1 讲一个解决复杂问题的经历

建议选择蓝牙偶发断连、状态错乱、文件损坏或后台恢复失败。

回答框架：

- **S 情境**：问题影响多少用户，为什么难复现。
- **T 任务**：你负责定位、修复还是协调。
- **A 行动**：补日志、构造复现、分层排查、设计修复、验证。
- **R 结果**：真实数据和业务结果。
- **复盘**：增加了什么机制避免再次发生。

不要只说：“我查日志发现问题，然后修复了。”要解释你如何缩小范围、排除错误假设和验证根因。

### 11.2 讲一次技术取舍

可以选择：

- Flutter 通用实现 vs iOS 原生实现。
- BLE 传输 vs Wi-Fi 传输。
- 串行传输 vs 并发分片。
- 自动重连 vs 用户手动重连。
- 状态实时查询 vs 本地缓存。

回答至少包含：目标、约束、候选方案、评价标准、选择、代价和补偿措施。

示例：

> 我们选择把 BLE 核心能力放在原生插件中，而不是完全依赖通用 Flutter 插件。原因是项目需要状态恢复、特定协议流控和更详细的底层日志，通用插件的抽象无法覆盖。代价是 iOS 和 Android 都要维护实现，因此我们定义统一的 Dart 接口、错误码和事件 schema，并用契约测试保证双端行为一致。

### 11.3 你的不足是什么？

可以诚实地说 AI 业务深度暂时不如 iOS 和蓝牙，但回答不能停在“正在学习”。

> 我过去的核心项目更偏 iOS、Flutter 和 BLE，AI 对话业务的生产经验相对少。但我把它拆成客户端熟悉的工程问题：SSE 是可取消和可恢复的流；多轮会话需要会话隔离和持久化；素材上传需要幂等、进度和后台恢复；Agent 需要工具调用状态和用户确认。这些与我处理蓝牙状态机和文件任务的经验是相通的。我已经完成相关协议和状态模型的准备，能够较快在真实接口中落地。

### 11.4 为什么你适合这个岗位？

> 这个岗位的核心组合是 Flutter 业务交付、iOS 原生能力、BLE 智能硬件经验和复杂异步业务稳定性。我的 iOS、SwiftUI、Flutter 和蓝牙经历覆盖了前三项；蓝牙项目也证明我能处理状态机、系统生命周期、协议联调、异常恢复和真机问题。AI 流式交互和文件链路虽然是我需要进一步深入的部分，但它们的核心仍是请求标识、状态隔离、取消、重试、持久化和恢复，我能够把已有的工程方法迁移过来。

### 11.5 项目延期时你如何处理？

**参考回答：**

我会先区分是范围、依赖、技术风险还是质量问题造成延期，然后重新评估关键路径。对于外部依赖，我会通过 mock 或协议桩并行开发；对于范围问题，与产品明确必须上线、可降级和可后置部分；对于高风险功能，优先做技术验证。同步时会给出新的时间、风险、替代方案和需要谁决策，而不是只报告“可能延期”。

---

## 12. 可能出现的系统设计题

### 12.1 设计一个智能录音卡 App

可以按以下结构回答。

#### 模块划分

```text
UI Layer
  ├── Device
  ├── Recording
  ├── Transfer
  ├── Conversation
  └── Knowledge Base

Application Layer
  ├── ConnectDeviceUseCase
  ├── SyncRecordingUseCase
  ├── UploadMaterialUseCase
  └── SendMessageUseCase

Service Layer
  ├── BluetoothService
  ├── WiFiTransferService
  ├── AudioService
  ├── SSEService
  └── UploadService

Persistence
  ├── DeviceRecord
  ├── TransferTask
  ├── Conversation
  └── Message
```

#### 关键设计点

1. Flutter 管理业务 UI 和跨平台状态。
2. 原生层管理蓝牙、音频、后台传输和系统权限。
3. BLE 和 Wi-Fi 使用统一 sessionId。
4. 所有长任务持久化，不依赖页面存活。
5. 设备连接、文件传输和 SSE 分别有状态机。
6. 事件带 deviceId、conversationId、requestId 或 taskId。
7. 日志能够关联 App、设备、固件和服务端。
8. 高风险操作需要用户确认。
9. 使用远程开关和灰度控制风险。

### 12.2 如何避免三个状态机互相打架？

不要把设备连接、文件传输、AI 会话塞进一个巨大状态机。

- 连接状态机只负责设备连接是否 ready。
- 传输状态机负责文件任务。
- 会话状态机负责消息流。
- Application 层通过 use case 协调它们。

例如文件传输依赖设备 ready，但连接断开时，连接模块只发布事件，传输模块收到后进入 paused；重连并对账成功后，再由协调层决定是否恢复。

---

## 13. 面试前检查清单

### 项目材料

- [ ] 一分钟自我介绍已录音并回听。
- [ ] 蓝牙项目可以讲 2 分钟和 8 分钟两个版本。
- [ ] 准备 3 个蓝牙异常场景。
- [ ] 准备 1 个 Flutter 或 SwiftUI 复杂功能案例。
- [ ] 所有量化结果都真实可解释。

### 技术准备

- [ ] 能画 CoreBluetooth 完整流程。
- [ ] 能写出连接状态机的状态和事件。
- [ ] 能解释 withResponse 和 withoutResponse。
- [ ] 能解释 BLE + Wi-Fi 双通道。
- [ ] 能解释断点续传和远端进度对账。
- [ ] 能解释 CRC、SHA-256、HMAC 和签名。
- [ ] 能解释 SSE 缓冲解析、取消、重连和去重。
- [ ] 能解释 Flutter 平台通道和生命周期。
- [ ] 能解释 iOS 后台限制。

### 行为题

- [ ] 一个复杂问题 STAR 案例。
- [ ] 一个技术取舍案例。
- [ ] 一个跨团队联调案例。
- [ ] 一个上线或线上故障案例。
- [ ] 一个项目延期或需求变化案例。

---

## 14. 建议反问面试官的问题

1. 当前 Flutter 工程和 iOS/Android 原生模块的边界如何划分？
2. BLE 和 Wi-Fi 双通道目前已经完成到什么程度？
3. 当前硬件连接和文件同步最主要的线上问题是什么？
4. AI 对话使用什么流式协议，是否支持事件 ID 和断线恢复？
5. 移动端、服务端、算法和固件团队如何联调？
6. 是否有统一的请求 ID、设备日志和远程诊断体系？
7. 这个岗位入职三个月最重要的交付目标是什么？
8. iOS 和 Android 的发布节奏、自动化测试和监控覆盖如何？
9. Flutter 和原生分别由同一团队维护还是不同成员负责？
10. 对这个岗位的评价更看重交付速度、稳定性，还是架构建设？

---

## 15. 最后的回答原则

1. 先说结论，再解释原因。
2. 每个技术回答都覆盖正常流程、异常流程、系统限制和验证方法。
3. 每个项目回答都区分团队成果和个人贡献。
4. 不背术语，要说明为什么这样设计，以及代价是什么。
5. 不编造数据；没有指标时就说测试和验证方法。
6. 不熟悉的问题先澄清场景，再分层分析。
7. 遇到设计题，先讲目标和约束，再讲模块和数据流。
8. 蓝牙问题优先用状态机、序列号、超时、幂等和日志来组织答案。
9. AI 客户端问题优先用会话隔离、请求 ID、取消、重连和去重来组织答案。
10. 文件问题优先用持久化任务、远端确认、断点续传和完整性校验来组织答案。

最优先准备的五项：

1. 蓝牙项目两分钟介绍。
2. BLE 连接状态机。
3. BLE + Wi-Fi 断点续传方案。
4. SSE 会话与流状态模型。
5. 一个真实的线上故障 STAR 案例。

---

## 16. Flutter 在 iOS 和 Android 上的兼容性问题

这一类问题不要只回答“做适配”。面试官通常想确认你是否真正处理过双端差异。建议按以下结构回答：

> 现象是什么 → 为什么只在某个平台出现 → 如何定位 → 最终方案 → 如何防止回归。

### 16.1 面试题：你遇到过哪些 Flutter 双端兼容问题？

**参考回答：**

Flutter 能统一大部分 UI 和业务逻辑，但权限、生命周期、系统组件、文件路径、网络策略、键盘、WebView、后台任务和硬件能力仍然存在明显平台差异。我处理兼容问题时，不会在页面中到处写 `Platform.isIOS`，而是先判断差异属于 UI、系统能力还是业务规则，再放到对应的适配层。

可以从下面选择你真实遇到过的案例来讲。

#### 案例一：权限行为不同

**现象：**

- Android 扫描 BLE 设备时，在不同系统版本需要不同权限。
- iOS 首次使用蓝牙时由系统弹出权限提示，权限状态和 Android 不完全对应。
- 用户拒绝后，两个平台跳转设置页和再次请求的行为不同。

**根因：**

Android 的蓝牙权限随系统版本发生过变化；较新版本将扫描和连接权限进一步拆分。iOS 由 CoreBluetooth 和系统隐私机制管理授权。Flutter 层如果只设计一个简单的 `granted/denied`，无法表达 `restricted`、永久拒绝、蓝牙关闭等不同情况。

**方案：**

在平台层把系统状态归一化成业务状态：

```dart
enum BluetoothAvailability {
  ready,
  permissionDenied,
  permissionPermanentlyDenied,
  bluetoothPoweredOff,
  unsupported,
  restricted,
}
```

Flutter UI 只根据业务状态决定展示“申请权限”“打开蓝牙”或“前往设置”，具体权限 API 和系统版本判断由原生插件处理。

**面试加分点：**

- 权限通过不等于蓝牙已打开。
- 蓝牙已打开不等于 App 有权限。
- 不要在 App 启动时无场景申请所有权限。
- 权限文案必须与真实用途一致，否则影响审核。

#### 案例二：应用生命周期不同

**现象：**

用户切到后台后，iOS 的蓝牙扫描或普通定时任务停止；Android 某些机型在锁屏后连接也会被系统回收。

**根因：**

Flutter 的 `AppLifecycleState` 是统一抽象，但底层平台的后台策略不同。iOS 对后台执行限制严格；Android 还受到 Doze、厂商省电策略和 Foreground Service 规则影响。

**方案：**

- Flutter 层只记录业务需要，例如“当前有未完成传输”。
- iOS 使用合法的 Background Mode、后台 URLSession 或短时 background task。
- Android 按业务需要使用 Foreground Service，并展示合规通知。
- 长任务持久化，恢复时与设备或服务端对账。
- 不依赖 Dart Timer 在后台持续运行。

#### 案例三：键盘和安全区域差异

**现象：**

- iOS 底部 Home Indicator 导致按钮被遮挡。
- Android 不同导航模式下底部 inset 不同。
- 聊天页面弹出键盘时列表跳动、输入框位置异常。

**方案：**

- 使用 `SafeArea`、`MediaQuery.viewInsets` 和 `viewPadding`。
- 不硬编码底部高度。
- 聊天列表区分用户主动滚动和新消息自动滚动。
- 在真机测试全面屏、非全面屏、手势导航和三键导航。

```dart
Widget buildComposer(BuildContext context) {
  final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
  return AnimatedPadding(
    duration: const Duration(milliseconds: 180),
    padding: EdgeInsets.only(bottom: bottomInset),
    child: const MessageComposer(),
  );
}
```

#### 案例四：文件路径和文件选择器差异

**现象：**

- iOS 文件选择器可能返回安全作用域 URL。
- Android 可能返回 `content://` URI，而不是普通文件路径。
- Flutter 层直接使用 `File(path)` 在 Android 上读取失败。

**方案：**

不要假设选择结果一定是本地路径。通过插件读取流、复制到 App 沙盒，或在平台层处理 URI。任务持久化时保存自己沙盒中的稳定路径，而不是长期依赖外部临时 URI。

#### 案例五：网络安全策略差异

**现象：**

- iOS ATS 阻止不安全 HTTP。
- Android Network Security Config 阻止明文流量。
- 局域网设备连接在 iOS 需要本地网络权限说明。

**方案：**

- 生产环境优先使用 HTTPS。
- 局域网设备通信只对必要域名或地址配置例外。
- iOS 正确配置本地网络权限和 Bonjour 服务声明。
- 不使用“允许所有明文流量”的宽泛配置掩盖问题。

#### 案例六：WebView 和支付回调差异

**现象：**

iOS 使用 WKWebView，Android 使用系统 WebView，两端在 Cookie、User-Agent、文件上传、返回键和 URL Scheme 拦截上可能不同。

**方案：**

把 URL 拦截、登录态同步、支付回调和错误页做成统一协议，各端实现平台细节。Android 物理返回键和 iOS 手势返回都要验证，不要只测试页面内按钮。

#### 案例七：文本、字体和布局差异

**现象：**

同一段文字在两个平台换行不同，字体基线或粗细不同，导致按钮溢出。

**原因：**

字体文件、fallback、系统字体和文字缩放设置不同。

**方案：**

- 产品核心字体随 App 打包并明确字体族。
- 支持系统文字缩放时使用弹性布局。
- 不用固定高度容纳动态文字。
- 对中英文、长文本和大字体模式做截图回归。

### 16.2 面试题：如何管理双端差异，避免代码中到处判断平台？

**参考回答：**

我会把差异分三层处理：

1. **视觉差异**：封装成平台组件或主题，例如导航栏和弹窗。
2. **系统能力差异**：通过抽象接口和原生插件隔离，例如蓝牙、音频、文件和后台。
3. **业务规则差异**：放在配置或策略类中，不直接散落在 Widget。

```dart
abstract interface class DevicePlatform {
  Stream<DeviceEvent> get events;
  Future<PermissionResult> requestPermissions();
  Future<void> connect(String id);
  Future<void> disconnect(String id);
}

class DeviceRepository {
  DeviceRepository(this.platform);
  final DevicePlatform platform;

  Future<void> connectSafely(String id) async {
    final permission = await platform.requestPermissions();
    if (!permission.isGranted) {
      throw DevicePermissionException(permission);
    }
    await platform.connect(id);
  }
}
```

这样业务代码依赖能力而不是依赖某个平台。平台判断集中在依赖注入或插件注册位置。

### 16.3 面试题：如何做双端兼容测试？

**参考回答：**

我会建立分层测试矩阵：

| 维度 | iOS | Android |
|---|---|---|
| 系统版本 | 最低支持版、主流版、最新版 | 最低支持版、主流版、最新版 |
| 设备 | 小屏、主流屏、最新机型 | 不同厂商、不同内存档位 |
| 导航 | 手势返回、系统返回 | 手势导航、三键导航、物理返回 |
| 权限 | 首次、拒绝、设置中关闭 | 首次、永久拒绝、版本权限差异 |
| 生命周期 | 前后台、锁屏、被系统终止 | Doze、锁屏、厂商清理 |
| 网络 | Wi-Fi、蜂窝、弱网、切网 | 同左，并覆盖厂商网络策略 |
| 硬件 | 多固件版本、弱信号、设备重启 | 同左 |

自动化测试覆盖纯业务、状态机和平台契约；真机测试覆盖系统 UI、权限、蓝牙、音频和后台场景。

---

## 17. Flutter 与 iOS Android 原生如何通信

### 17.1 面试题：Flutter 双端是如何通信的？

这个问题可能有两层含义：

1. Flutter 和 iOS/Android 原生如何通信。
2. iOS 和 Android 两个客户端之间是否直接通信。

通常岗位问的是第一种。Flutter 与原生的常见方式如下：

| 方式 | 适用场景 | 特点 |
|---|---|---|
| MethodChannel | 一次请求一次响应 | 简单，适合 connect、startRecord 等命令 |
| EventChannel | 原生持续向 Flutter 推送事件 | 适合蓝牙状态、进度、传感器事件 |
| BasicMessageChannel | 双向消息流 | 可自定义 codec，适合非 RPC 消息 |
| Pigeon | 接口较多、要求类型安全 | 生成 Dart/Swift/Kotlin 桥接代码 |
| FFI | 调用 C/C++/Rust 库 | 适合计算库，不适合直接替代系统 UI/API 桥接 |
| Platform View | 嵌入原生视图 | 适合地图、相机等，注意性能和手势冲突 |

**项目回答模板：**

> 我们的 Flutter 和原生通信分为命令与事件两类。Flutter 发起连接、断开和控制命令时使用 `[MethodChannel/Pigeon]`；蓝牙状态、设备通知和传输进度使用 EventChannel。原生层维护真实的 CoreBluetooth 或 Android BluetoothGatt 对象，Flutter 只接收业务 ID 和标准化事件。所有调用带 requestId，错误使用统一 error code；页面销毁时取消订阅，但原生设备服务不依赖页面生命周期。

如果你的项目实际使用 Pigeon，就把 MethodChannel 替换掉，并说明 Pigeon 如何提高类型安全。不要声称使用过实际没用过的库。

### 17.2 MethodChannel 的调用是同步的吗？

不是业务意义上的同步调用。Dart 侧 `invokeMethod` 返回 Future，消息经过 Flutter Engine 的 binary messenger 到平台侧处理，再把结果返回。平台侧如果执行耗时任务，不能阻塞主线程，应异步处理后再回调 result，并确保 result 只调用一次。

### 17.3 MethodChannel 有哪些常见坑？

- Channel 名不一致。
- 参数类型不在 StandardMessageCodec 支持范围。
- 原生侧多次调用 result。
- 在主线程处理大文件或复杂计算。
- FlutterEngine 重建后重复注册 handler。
- 页面关闭后，旧请求结果写回新页面。
- 错误只返回字符串，无法让业务分类处理。
- 高频小事件产生大量跨通道开销。

推荐统一错误结构：

```dart
class PlatformFailure implements Exception {
  PlatformFailure({
    required this.code,
    required this.message,
    this.details,
    this.retryable = false,
  });

  final String code;
  final String message;
  final Object? details;
  final bool retryable;
}
```

### 17.4 EventChannel 如何管理生命周期？

Dart 侧只有首个订阅者时，原生 `onListen` 会被调用；取消订阅时调用 `onCancel`。原生侧应该：

- 保存当前 event sink。
- 防止重复注册系统监听。
- onCancel 后解除不再需要的观察。
- 如果底层服务需要跨页面存活，只解除 Flutter 观察，不停止整个蓝牙服务。
- 新监听建立后先发送当前快照，再发送增量事件，避免 Flutter 不知道当前状态。

```swift
final class DeviceEventStreamHandler: NSObject, FlutterStreamHandler {
    private var sink: FlutterEventSink?
    private let service: DeviceService
    private var token: ObservationToken?

    init(service: DeviceService) {
        self.service = service
    }

    func onListen(
        withArguments arguments: Any?,
        eventSink events: @escaping FlutterEventSink
    ) -> FlutterError? {
        sink = events
        events(service.currentSnapshot.asDictionary())
        token = service.observe { [weak self] event in
            DispatchQueue.main.async {
                self?.sink?(event.asDictionary())
            }
        }
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        token?.cancel()
        token = nil
        sink = nil
        return nil
    }
}
```

### 17.5 为什么不通过 MethodChannel 传输整个录音文件？

平台通道需要序列化并可能复制数据。大文件连续跨 Dart 与原生边界会增加内存峰值、GC 压力和延迟。

更合理的方式：

- 原生层负责系统文件或后台传输。
- Flutter 传 fileId、沙盒路径或任务参数。
- 原生持续上报进度和最终结果。
- Flutter 负责 UI 和任务状态展示。

---

## 18. Flutter 路由与 FlutterBoost

### 18.1 面试题：你们项目的路由是怎么设置的？

项目已经确认使用 FlutterBoost，因此回答应直接以混合工程为前提。

**推荐回答：**

> 我们是 Native 与 Flutter 混合工程，使用 FlutterBoost 管理跨技术栈路由。Native 导航栈负责外层页面容器，FlutterBoost 统一 Flutter 页面容器的打开、关闭和生命周期通知。路由通过统一名称或 URI 表达，例如 `device/detail`，参数只传可序列化的 ID 和轻量字段。
>
> Native 打开 Flutter 页面时，由 Native Router 根据 routeName 创建 FlutterBoost 容器并传入参数；Flutter 打开 Native 页面时，通过 FlutterBoost 的路由能力交给 iOS 或 Android Router。Flutter 页面内部的局部跳转仍可以使用 Navigator，但跨 Native 与 Flutter 的跳转必须走统一路由层。
>
> 返回处理上，我们约定跨容器返回由 Native 外层栈负责，Flutter 内部页面返回由 Flutter Navigator 负责，避免一次操作同时 pop 两个栈。我们还在统一路由层处理登录拦截、参数校验、埋点和非法路由降级。

**建议补充的真实信息：**

- 是单 FlutterEngine 还是多 Engine。
- FlutterBoost 的接入版本和升级经历。
- 哪些页面是 Native，哪些页面是 Flutter。
- 是否遇到过重复打开、白屏、生命周期或返回栈问题。

### 18.2 Navigator 1.0 和 Navigator 2.0 有什么区别？

Navigator 1.0 偏命令式：

```dart
Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => const DetailPage()),
);
```

Navigator 2.0 偏声明式，页面栈由当前路由状态推导，更适合：

- Web URL。
- Deep Link。
- 登录重定向。
- 页面栈恢复。
- 复杂嵌套路由。

在 FlutterBoost 混合工程中，Navigator 1.0/2.0 解决 Flutter 容器内部路由；FlutterBoost 解决 Native 与 Flutter 容器之间的混合路由。这两个层次不能混为一谈。

### 18.3 FlutterBoost 是什么？什么时候使用？

FlutterBoost 是面向混合栈场景的路由和容器管理方案，适合原生 App 中存在多个 Flutter 页面，且需要统一处理 Native 与 Flutter 页面跳转的项目。

它解决的主要问题不是普通 Flutter 页面内路由，而是：

- Native 页面与 Flutter 页面混合入栈。
- 多 Flutter 容器管理。
- 跨端统一路由协议。
- 页面可见性和生命周期通知。

**项目回答：**

> 我们项目使用 FlutterBoost，因为业务同时存在 Native 页面和多个 Flutter 页面，需要统一管理跨端打开、关闭、参数传递和页面生命周期。Native 维护外层容器栈，FlutterBoost 根据路由协议创建或复用 Flutter 容器。我们在它之上封装统一 Router，增加参数校验、登录拦截、埋点和异常降级。
>
> 这套方案的主要难点不是调用 open，而是返回栈和生命周期。必须明确一次返回由 Flutter 内部消费还是关闭 Native 容器；同一个 FlutterEngine 下，Flutter 页面可见性也不能简单等同于 App 的 resumed 或 paused。对于蓝牙等长生命周期服务，我们不把连接生命周期绑定到 FlutterBoost 页面生命周期。

### 18.4 FlutterBoost 常见问题有哪些？

#### 问题一 返回栈错乱

可能出现 Flutter 页面先 pop，Native 容器又被 close，导致多退一层。解决方式是建立明确规则：Flutter 内部仍有页面可返回时由 Flutter 消费；到达容器根页面后才请求 Native 关闭容器。

#### 问题二 页面生命周期误判

App 仍在前台，但某个 FlutterBoost 页面被 Native 页面覆盖。此时 AppLifecycleState 可能没有变化，页面却不可见。页面级刷新、埋点和视频暂停应使用 FlutterBoost 页面可见性通知，而不是只监听 App 生命周期。

#### 问题三 重复打开和参数不一致

连续点击可能打开多个相同页面。统一 Router 应支持防抖、singleTop 或业务唯一键，并校验 routeName 和参数 schema。

#### 问题四 Engine 与插件注册

共享 Engine 时要避免插件和 Channel 重复注册；多 Engine 时要考虑内存和每个 Engine 的插件初始化。蓝牙服务应作为原生长生命周期服务，由各 Engine 或容器观察，而不是每个页面各自创建 Central Manager。

#### 问题五 热重载正常但 Release 异常

混合路由、Engine 启动时序和插件注册必须用 Release 真机验证。Debug 热重载不能覆盖冷启动、进程恢复和 Native 首次打开 Flutter 页面的真实路径。

### 18.5 路由参数如何设计？

推荐传稳定 ID 和轻量参数：

```dart
context.pushNamed(
  'deviceDetail',
  pathParameters: {'deviceId': device.id},
  queryParameters: {'source': 'scan'},
);
```

不建议直接传整个可变对象，因为：

- 页面恢复和 Deep Link 无法重建对象。
- 对象可能已经过期。
- 原生与 Flutter 之间无法直接传递对象引用。
- 路由测试困难。

目标页面应通过 ID 从 repository 获取当前数据。

### 18.6 如何处理登录拦截和 Deep Link？

路由层先解析目标路由，再检查登录态。未登录时保存 intended route，跳转登录；登录成功后恢复目标。必须防止开放重定向和非法参数。

对于设备控制类 Deep Link，还要验证：

- 用户是否有设备权限。
- 设备是否属于当前账号。
- 当前是否已经连接正确设备。
- 高风险操作是否需要二次确认。

---

## 19. Flutter 蓝牙能力是插件提供还是通过原生桥接

### 19.1 面试题：Flutter 蓝牙是怎么实现的？

有三种常见方案：

| 方案 | 优点 | 缺点 | 适用场景 |
|---|---|---|---|
| 使用成熟 Flutter BLE 插件 | 开发快、双端接口统一 | 深度定制、状态恢复、问题定位可能受限 | 标准 BLE 场景、快速验证 |
| 基于插件二次封装 | 保留统一接口，可补业务能力 | 仍受底层插件架构限制 | 中等复杂项目 |
| 自研原生插件 | 控制力强、日志和协议可定制 | 双端维护成本高 | 智能硬件、复杂状态机、后台恢复 |

**定制回答模板：**

> 我们项目使用 `[真实方案]`。Flutter 层不直接持有平台蓝牙对象，而是调用统一的 DeviceRepository。iOS 原生使用 CoreBluetooth，Android 使用 BluetoothGatt。连接、断开、写命令是命令通道；扫描结果、连接状态、通知数据和错误是事件通道。原生层维护连接状态机和指令队列，Flutter 负责业务编排与 UI。这样做是因为 `[后台恢复/协议复杂/需要详细日志/已有插件不能满足]`。

如果你用过某个第三方插件，就说真实名称，并准备回答：为什么选它、改过什么、遇到什么问题、是否锁定版本、升级如何回归。

### 19.2 为什么复杂蓝牙项目更适合原生层维护连接？

- CoreBluetooth 和 BluetoothGatt 的生命周期本来就在原生层。
- App 进入后台时 Flutter isolate 可能不适合承担持续控制职责。
- 系统状态恢复和 Foreground Service 都是平台能力。
- 高频通知先在原生解析，可减少跨通道消息数量。
- 可以保留更完整的平台错误码和诊断日志。
- FlutterEngine 或页面重建时，连接不必被迫重建。

### 19.3 Flutter 与蓝牙原生桥接如何设计？

建议接口分为三部分。

#### 命令接口

```dart
abstract interface class DeviceCommands {
  Future<void> startScan(ScanOptions options);
  Future<void> stopScan();
  Future<void> connect(String deviceId);
  Future<void> disconnect(String deviceId);
  Future<CommandResponse> sendCommand(DeviceCommand command);
}
```

#### 事件接口

```dart
sealed class DeviceEvent {
  const DeviceEvent({required this.deviceId, required this.timestamp});
  final String deviceId;
  final DateTime timestamp;
}

final class ConnectionChanged extends DeviceEvent {
  const ConnectionChanged({
    required super.deviceId,
    required super.timestamp,
    required this.state,
    this.error,
  });

  final DeviceConnectionState state;
  final DeviceError? error;
}
```

#### 当前快照

```dart
abstract interface class DeviceSnapshotProvider {
  Future<DeviceSnapshot> currentSnapshot();
}
```

事件只能表示“发生了什么”，新页面订阅时可能错过旧事件，因此必须另外提供当前快照。

### 19.4 原生层如何处理请求与响应？

```text
Flutter sendCommand(requestId, command)
            │
            ▼
Native 校验当前连接状态
            │
            ▼
进入串行指令队列
            │
            ▼
编码 → 分包 → BLE Write
            │
            ▼
设备 Notification → 解包 → 校验 sequence
            │
            ├── 成功 → 返回 requestId 对应结果
            ├── 设备错误 → 返回业务错误码
            └── 超时/断连 → 失败并清理 pending request
```

不要让 Flutter 页面直接根据某个 Notification 猜测是哪条命令的响应。应由原生协议层完成 sequence 匹配，向 Flutter 输出业务结果。

### 19.5 如何避免原生蓝牙事件淹没 Flutter UI？

- 原生层先解析和合并高频数据。
- 信号强度等非关键事件节流。
- 传输进度按时间或百分比变化上报，不按每个字节上报。
- EventChannel 只发业务事件，不发所有底层回调。
- Flutter 状态层再次去重，例如状态未变化就不 emit。

---

## 20. Flutter 状态管理详细面试题

### 20.1 面试题：Flutter 有哪些状态管理方案？

#### setState

适合页面内部、生命周期短、逻辑简单的 UI 状态，例如选中 Tab、展开收起。

优点：简单、框架自带。

缺点：复杂业务容易让 Widget 同时承担 UI、异步流程和数据管理；跨页面共享困难。

#### InheritedWidget

Flutter 底层依赖传递机制。`Theme`、`MediaQuery` 等都基于类似思想。适合理解原理，业务中通常使用 Provider 等封装。

#### Provider + ChangeNotifier

优点：学习成本低、生态成熟、适合中小项目。

缺点：复杂项目中容易出现过大的 ChangeNotifier、可变状态和 notifyListeners 更新范围不清楚的问题。

改进方法：拆分模型、使用 Selector、限制可变入口、repository 与 UI model 分离。

#### Riverpod

优点：不依赖 BuildContext 获取状态，依赖关系明确，便于覆盖和测试；支持异步状态和自动释放。

注意点：provider 生命周期、family 参数、autoDispose 和 keepAlive 需要设计清楚；不要把所有变量都做成全局 provider。

#### Bloc/Cubit

优点：事件、状态和转换清晰，可观察、可测试，适合复杂流程和多人团队。

缺点：样板代码可能较多；简单页面如果也套完整 Bloc 会显得过重。Cubit 比 Bloc 更轻，Bloc 更适合需要保留显式事件语义的流程。

#### GetX

集成状态、路由和依赖管理，开发快。风险是全局访问和隐式依赖容易扩大，团队需要非常明确的约束。回答时不要简单贬低某个方案，要讲项目规模和治理方式。

### 20.2 面试题：你们项目为什么选择某个状态管理？

项目已经确认使用 GetX。推荐回答不能只说“代码少”，而要同时说明选择背景、使用边界和治理方式。

#### 项目标准回答

> 项目使用 GetX，主要考虑团队开发效率、响应式状态、依赖注入和较低的模板代码。项目包含设备列表、蓝牙连接、文件传输和 AI 会话等大量异步状态，GetX 的 Rx 与 Obx 可以让页面只订阅需要的字段；Bindings 可以按模块创建 Controller、Repository 和 Service；GetxController 的生命周期方法便于统一启动和释放订阅。
>
> 我们没有把 GetX 当成全局变量工具。按业务拆分 DeviceConnectionController、TransferController 和 ConversationController，Controller 只负责展示状态与用例编排；蓝牙协议、网络和持久化放在 Repository 或 Service。跨页面蓝牙连接由 GetxService 或原生 BluetoothService 管理，页面级 Controller 退出时可以释放，但不会因此断开设备。
>
> 对细粒度、高频变化的状态使用 Rx 与 Obx；需要一次批量刷新多个区域时使用 GetBuilder 和 update；搜索使用 debounce，传输进度使用 interval。项目路由已经由 FlutterBoost 管理，因此 GetX 主要承担状态和依赖管理，不同时接管跨 Native 与 Flutter 的路由，避免两个路由框架职责重叠。

#### 连接状态 Controller 示例

```dart
enum ConnectionPhase {
  idle,
  scanning,
  connecting,
  discovering,
  authenticating,
  ready,
  reconnecting,
  failed,
}

class ConnectionViewState {
  const ConnectionViewState({
    required this.phase,
    this.device,
    this.error,
  });

  final ConnectionPhase phase;
  final Device? device;
  final DeviceError? error;
}

class DeviceConnectionController extends GetxController {
  DeviceConnectionController(this._repository);

  final DeviceRepository _repository;
  final state = const ConnectionViewState(
    phase: ConnectionPhase.idle,
  ).obs;

  StreamSubscription<DeviceSnapshot>? _subscription;

  @override
  void onInit() {
    super.onInit();

    // 先读取快照，避免页面重新打开时只等待未来事件。
    _loadCurrentSnapshot();

    _subscription = _repository.snapshots.listen(
      (snapshot) {
        state.value = mapSnapshotToViewState(snapshot);
      },
      onError: (Object error, StackTrace stackTrace) {
        state.value = ConnectionViewState(
          phase: ConnectionPhase.failed,
          error: DeviceError.from(error),
        );
      },
    );
  }

  Future<void> connect(String deviceId) async {
    state.value = const ConnectionViewState(
      phase: ConnectionPhase.connecting,
    );

    try {
      await _repository.connect(deviceId);
      // 不在这里直接改成 ready。
      // ready 必须由原生完成服务发现、通知订阅和握手后上报。
    } catch (error) {
      state.value = ConnectionViewState(
        phase: ConnectionPhase.failed,
        error: DeviceError.from(error),
      );
    }
  }

  Future<void> _loadCurrentSnapshot() async {
    final snapshot = await _repository.currentSnapshot();
    state.value = mapSnapshotToViewState(snapshot);
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }
}
```

UI 使用 Obx 订阅：

```dart
class DeviceStatusView extends GetView<DeviceConnectionController> {
  const DeviceStatusView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final value = controller.state.value;
      return switch (value.phase) {
        ConnectionPhase.idle => const Text('未连接'),
        ConnectionPhase.connecting => const CircularProgressIndicator(),
        ConnectionPhase.ready => Text('已连接 ${value.device?.name ?? ''}'),
        ConnectionPhase.failed => Text(value.error?.message ?? '连接失败'),
        _ => Text(value.phase.name),
      };
    });
  }
}
```

加分解释：`connect()` 返回只代表命令被原生层接受，不代表设备已经业务可用。`ready` 必须由原生完成服务发现、通知订阅、鉴权和状态校验后上报。

#### 使用 Bindings 管理依赖

```dart
class DeviceBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DeviceRepository>(
      () => DeviceRepositoryImpl(
        bridge: Get.find<DeviceNativeBridge>(),
        store: Get.find<DeviceStore>(),
      ),
    );

    Get.lazyPut<DeviceConnectionController>(
      () => DeviceConnectionController(Get.find<DeviceRepository>()),
    );
  }
}
```

即使项目使用 FlutterBoost，也可以在打开模块时手动执行对应 Binding，或由统一模块入口负责注册；不要依赖 GetPage 才能使用 Bindings。

#### 长生命周期服务使用 GetxService

```dart
class DeviceSessionService extends GetxService {
  DeviceSessionService(this.bridge);

  final DeviceNativeBridge bridge;
  final current = DeviceSnapshot.disconnected().obs;
  StreamSubscription<DeviceSnapshot>? _subscription;

  Future<DeviceSessionService> init() async {
    current.value = await bridge.currentSnapshot();
    _subscription = bridge.snapshots.listen((value) {
      current.value = value;
    });
    return this;
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }
}
```

注册时要明确其生命周期：

```dart
await Get.putAsync<DeviceSessionService>(
  () => DeviceSessionService(Get.find()).init(),
  permanent: true,
);
```

只有账号、设备会话等真正需要贯穿 App 生命周期的服务才使用 `permanent: true`。页面 Controller 不应全部永久化。

#### GetBuilder 与 Obx 如何选择

- `Obx`：状态是 Rx，字段变化后自动刷新；适合连接状态、进度和列表等响应式数据。
- `GetBuilder`：由 Controller 显式调用 `update()`；适合多个字段一起改变、希望手动控制刷新时机的页面。
- `GetBuilder(id: ...)`：只刷新指定 ID 对应的区域。
- 不要让同一份状态同时使用 Obx 和 update 管理，否则数据流难以追踪。

#### Workers 的使用

```dart
class DeviceSearchController extends GetxController {
  final keyword = ''.obs;
  final transferProgress = 0.0.obs;

  Worker? _searchWorker;
  Worker? _progressWorker;

  @override
  void onInit() {
    super.onInit();

    _searchWorker = debounce<String>(
      keyword,
      (value) => search(value),
      time: const Duration(milliseconds: 400),
    );

    _progressWorker = interval<double>(
      transferProgress,
      (value) => reportProgress(value),
      time: const Duration(milliseconds: 200),
    );
  }

  @override
  void onClose() {
    _searchWorker?.dispose();
    _progressWorker?.dispose();
    super.onClose();
  }
}
```

`debounce` 适合用户停止输入后执行搜索；`interval` 适合限制高频进度刷新。Worker 返回的对象应在生命周期结束时 dispose。

下面是其他方案的对比模板，用于回答“为什么没有选择其他方案”。

#### Riverpod 回答模板

> 项目使用 Riverpod，主要考虑依赖关系、测试和异步状态。repository、设备服务和会话服务通过 provider 注入，页面只 watch 所需的最小状态。长生命周期的蓝牙连接服务不使用页面级 autoDispose；设备列表和筛选条件等页面状态可自动释放。对于连接命令，我们把一次性副作用和持久状态分开，防止页面重建重复连接。

#### Bloc 回答模板

> 项目使用 Bloc/Cubit，因为设备连接和文件传输都是显式状态机，事件到状态的转换适合集中管理。连接事件包括 startScan、connect、connected、disconnected 和 timeout；状态包括 idle、connecting、ready、reconnecting 和 failed。这样方便记录每次转换并做单元测试。简单页面局部状态仍使用 setState，不强制所有状态进入 Bloc。

#### Provider 回答模板

> 项目使用 Provider + ChangeNotifier，团队成本较低。我们避免创建一个巨大的全局 model，而是按设备、传输和会话拆分；外部只暴露不可变快照和命令方法；使用 Selector 限制刷新范围。异步任务在 model 销毁时取消，repository 不依赖页面生命周期。

### 20.3 如何区分业务状态和一次性事件？

业务状态可以被重复读取，例如当前连接状态、当前传输进度。一次性事件只应该消费一次，例如 Toast、打开系统设置、导航到登录页。

错误做法：把 `showToast = true` 放在持久状态中。页面重建后可能再次显示。

更好的方式：

- 状态流保存可重放状态。
- effect/event 流发送一次性副作用。
- 或让 UI 根据操作 Future 的结果执行局部提示。

### 20.4 如何防止页面销毁后异步结果更新状态？

- 对页面级任务，在 dispose 时取消。
- 使用 requestId 或 generation 判断结果是否过期。
- 服务级任务不跟随页面销毁，但结果写入 repository，不直接写页面。
- `mounted` 只能防止使用已销毁的 BuildContext，不能解决业务请求过期问题。

```dart
class SearchController extends GetxController {
  int _generation = 0;
  final items = <Item>[].obs;

  Future<void> search(String keyword) async {
    final current = ++_generation;
    final result = await repository.search(keyword);
    if (current != _generation) return; // 丢弃旧请求结果
    items.assignAll(result);
  }
}
```

### 20.5 蓝牙状态应该放在哪里？

不应只放在某个页面的 State 中。推荐层次：

```text
原生 Bluetooth Service：真实系统连接和协议状态
            │
Flutter Device Repository：标准化快照和事件
            │
Application State：当前用户选择、任务编排
            │
Page State：筛选、弹窗、动画等局部状态
```

页面退出不应自动断开设备，除非产品明确要求。用户主动断开才触发断开命令。

### 20.6 如何减少不必要的重建？

- 拆小 Widget 和状态。
- 一个 Obx 只读取当前区域需要的 Rx 字段。
- 批量刷新使用 GetBuilder 和明确的 update id。
- 状态对象保持不可变，避免无法判断是否变化。
- 高频进度使用 interval 或在数据源层节流。
- 列表 item 使用稳定 Key。
- 重计算移出 build。

不要为了避免重建而盲目使用 const 或缓存所有 Widget；先使用 DevTools 证明重建确实是瓶颈。

### 20.7 GetX 的主要缺点是什么？

#### 缺点一 全局访问容易形成隐式依赖

`Get.find<T>()` 在任何位置都能获取对象，使用方便，但调用方的构造函数看不出依赖，测试和重构时不容易发现影响范围。

治理方式：

- Controller 使用构造函数接收 Repository。
- `Get.find` 主要集中在 Binding 或模块入口。
- 业务实体和领域层不依赖 GetX。
- 禁止在任意工具类中随意查找 Controller。

#### 缺点二 容易把 Controller 写成巨型类

如果页面、网络、数据库、蓝牙协议和导航全部塞进一个 Controller，短期开发快，后期会难以测试和维护。

治理方式：

```text
View：渲染和用户事件
Controller：展示状态和用例编排
Repository：数据来源协调
Service：蓝牙 网络 文件等能力
Domain Model：业务规则
```

#### 缺点三 Rx 滥用会让状态来源不清楚

把每个字段都 `.obs`，并在多个地方直接修改，会导致状态变化难以追踪。多个 Rx 字段还可能产生不一致的中间状态。

治理方式：

- 复杂页面优先使用一个不可变 ViewState 的 `Rx<ViewState>`。
- Rx 对外只读，通过 Controller 方法修改。
- 不允许 View 直接写 Controller 的 Rx。
- 对关键状态转换记录日志。

#### 缺点四 生命周期和依赖作用域容易被误用

`permanent: true`、`fenix: true`、`Get.put`、`Get.lazyPut` 使用不当可能导致对象不释放、被意外重建或状态丢失。

治理方式：

- 页面 Controller 绑定页面或 FlutterBoost 容器生命周期。
- 跨页面服务使用 GetxService。
- 永久实例数量保持很少。
- 在 `onClose` 取消 Stream、Worker、Timer 和订阅。
- 明确 FlutterBoost 页面可见性与 Controller 销毁不是同一概念。

#### 缺点五 路由 状态和依赖集成过多

GetX 同时提供路由、状态和依赖管理，团队容易把框架能力全部耦合到业务代码。项目已经使用 FlutterBoost 管理混合路由，如果再大量使用 GetX 路由，可能出现返回栈、Deep Link 和生命周期职责冲突。

治理方式：

- FlutterBoost 负责跨 Native 与 Flutter 的路由。
- Flutter 内部局部导航也走统一 Router 封装。
- GetX 主要用于状态和依赖管理。
- Controller 不直接随意调用 `Get.to`、`Get.back`；导航通过 Router 接口或 UI effect。

#### 缺点六 一次性事件容易被持久状态重复消费

如果把 `showToast`、`navigateToLogin` 做成普通 RxBool，页面重建或重新订阅时可能重复执行。

治理方式：

- 导航和 Toast 使用单独 effect 通道。
- 或由用户操作 Future 的返回结果触发。
- 事件携带唯一 ID 并记录是否消费。

#### 缺点七 与 Flutter 标准依赖方式差异较大

GetX 不依赖 BuildContext 获取状态，开发方便，但团队新成员需要理解其全局容器、SmartManagement 和生命周期。代码迁移到其他状态框架的成本也可能较高。

面试时要承认这一点，并说明项目通过 Repository、接口和构造函数注入降低业务层对 GetX 的绑定。

### 20.8 GetX 如何做单元测试？

Controller 应依赖接口，而不是在内部直接 `Get.find` 网络或蓝牙对象：

```dart
class FakeDeviceRepository implements DeviceRepository {
  final controller = StreamController<DeviceSnapshot>.broadcast();

  @override
  Stream<DeviceSnapshot> get snapshots => controller.stream;

  @override
  Future<void> connect(String id) async {}

  @override
  Future<DeviceSnapshot> currentSnapshot() async {
    return DeviceSnapshot.disconnected();
  }
}
```

测试重点：

- 初始快照能否正确映射。
- connect 时是否进入 connecting。
- 原生 ready 事件是否变成 ready。
- 错误是否变成 failed。
- Controller onClose 后订阅是否取消。
- 旧请求结果是否被 generation 丢弃。

测试结束后清理 GetX 容器，避免不同用例共享实例。实际清理方式根据项目测试基类统一封装。

### 20.9 GetX 的面试总结回答

> GetX 的优势是代码简洁，状态、依赖注入和生命周期能力完整，Rx 加 Obx 可以做细粒度更新，Bindings 适合按模块装配依赖，Workers 适合防抖和节流。我们选择它是因为项目迭代快、页面和异步状态多，团队也有统一使用经验。
>
> 它的风险是全局访问、隐式依赖、Controller 膨胀和生命周期误用。我们的治理方式是：Controller 只负责展示状态和用例编排；Repository 与 Service 负责数据和系统能力；依赖集中在 Bindings；复杂状态使用单一不可变 ViewState；长生命周期服务使用 GetxService；页面订阅和 Worker 在 onClose 释放。另外，混合路由由 FlutterBoost 管理，不让 GetX 与 FlutterBoost 同时争夺路由职责。

---

## 21. 蓝牙 BLE 深入面试题与答案

### 21.1 BLE 和经典蓝牙有什么区别？

**参考回答：**

BLE 面向低功耗、小数据、间歇通信，使用 GATT 的 Service 和 Characteristic 模型；经典蓝牙更适合持续音频或传统串口等场景。iOS 普通 App 使用 CoreBluetooth 主要处理 BLE；经典蓝牙能力受协议和 MFi 等限制，不能把 Android 上可行的经典蓝牙方案直接照搬到 iOS。

智能录音卡通常可以使用 BLE 做控制和状态同步，用 Wi-Fi 传输较大的录音文件；如果产品还涉及蓝牙耳机音频链路，则属于不同的系统音频协议和路由问题。

### 21.2 BLE 中 Central、Peripheral、Service、Characteristic 是什么？

- Central：主动扫描和连接的一方，通常是手机。
- Peripheral：广播并提供服务的一方，通常是硬件设备。
- Service：一组相关能力的集合。
- Characteristic：具体读、写、通知能力。
- Descriptor：描述 Characteristic 的额外信息，例如通知配置。

一个设备可能有控制写特征、状态通知特征、文件控制特征等。App 应只发现所需 UUID，不要无目的发现所有服务和特征。

### 21.3 BLE 扫描如何设计？

**参考回答：**

我会先等待蓝牙状态 ready，再使用目标 Service UUID 扫描。扫描结果要基于设备业务 ID 去重，而不能只依赖显示名称；名称可能为空或重复。RSSI 只能作为近似信号，不能当作精确距离。

扫描策略包括：

- 明确扫描超时。
- 页面显示时扫描，离开后按业务需要停止。
- 已连接或已识别设备不重复加入。
- 对 RSSI 进行平滑或降低刷新频率。
- 后台扫描遵守平台限制。
- 设备没有出现在结果中时区分权限、蓝牙关闭、广播异常和过滤条件错误。

### 21.4 为什么不能用 peripheral.name 作为设备唯一标识？

因为名称可能为空、可修改、多个设备相同，且不能证明设备业务身份。iOS 的 peripheral identifier 是系统对该设备的标识，但业务上仍建议在广播 manufacturer data 或连接握手中获取设备序列号，并与账号绑定信息核对。

安全要求更高时，还要进行 challenge-response 鉴权，不能只凭一个公开设备 ID 就认为设备可信。

### 21.5 BLE 广播包里通常放什么？

可包括：

- Service UUID。
- Local Name。
- Manufacturer Data。
- Service Data。
- 设备模式、产品型号或协议版本的简要信息。

广播空间有限，不应放敏感信息。业务 ID 如果可被追踪，也要考虑隐私和轮换策略。

### 21.6 连接成功后为什么还不能立即发送业务命令？

`didConnect` 只说明链路连接成功。后面通常还需要：

1. 发现服务。
2. 发现特征。
3. 开启通知。
4. 等待通知订阅确认。
5. 完成协议握手或鉴权。
6. 查询设备状态。

只有完成这些步骤后才能进入业务 `ready`。否则容易出现第一条命令丢失、通知还没打开或连错协议版本的问题。

### 21.7 BLE 一次最多能写多少字节？

不能写死为 20 字节。实际长度与协商后的 ATT MTU、平台和写类型有关。iOS 应通过 `maximumWriteValueLength(for:)` 获取当前可写上限。协议层仍应支持应用分片，因为不同设备和系统条件下长度可能变化。

Android 还可能涉及主动请求 MTU，但请求结果不等于应用可以完全忽略设备端限制。双端应通过协议协商安全的 payload 大小。

### 21.8 BLE 如何分包和重组？

每个应用层分片至少包含：

```text
messageId | chunkIndex | totalChunks/offset | payloadLength | payload | checksum
```

接收方根据 messageId 和 index/offset 重组，并处理：

- 缺包。
- 重复包。
- 乱序包。
- 超时。
- 新消息覆盖旧消息。
- 最大长度限制。

控制命令通常较小，可使用简单请求响应；文件数据更适合 Wi-Fi，不应为了“统一”强行全部经 BLE 传输。

### 21.9 如何设计 BLE 指令队列？

**参考回答：**

我会区分串行命令和可并发命令。大部分设备协议为避免响应交叉，适合一次只执行一条命令。每条命令包含 requestId、sequence、编码数据、超时时间、重试策略和幂等属性。

```swift
struct BLECommand {
    let requestID: UUID
    let sequence: UInt16
    let payload: Data
    let timeout: Duration
    let maxRetries: Int
    let isIdempotent: Bool
}

actor CommandQueue {
    private var pending: [BLECommand] = []
    private var executing: BLECommand?

    func enqueue(_ command: BLECommand) {
        pending.append(command)
        startNextIfNeeded()
    }

    private func startNextIfNeeded() {
        guard executing == nil, !pending.isEmpty else { return }
        executing = pending.removeFirst()
        // 实际发送由外部 effect 执行；示例省略超时与取消。
    }
}
```

不能对非幂等指令随意重试。例如“开始录音”重复执行可能产生两个任务。协议应提供幂等 requestId，或重试前查询当前状态。

### 21.10 BLE 命令超时后应该立即重试吗？

不一定。先判断：

- 指令是否幂等。
- 是写入失败、响应丢失，还是设备仍在执行。
- 连接是否还健康。
- 设备是否支持根据 requestId 查询结果。

对于非幂等命令，最安全的做法常常是查询设备当前状态，而不是盲目重发。

### 21.11 如何处理重复响应和过期回调？

每个请求使用 sequence 或 requestId。pending map 中不存在的响应视为重复或过期，只记录日志，不更新当前业务。连接 generation 也很重要：旧连接的回调不能修改新连接状态。

```swift
struct ConnectionContext {
    let generation: UInt64
    let peripheralID: UUID
}

func handleConnected(id: UUID, callbackGeneration: UInt64) {
    guard callbackGeneration == currentContext.generation,
          id == currentContext.peripheralID else {
        return // 丢弃旧连接回调
    }
}
```

### 21.12 如何做断线重连，重连间隔为什么要退避？

如果设备关闭或不在范围内，固定高频重连会浪费电量、占用系统资源并制造大量日志。指数退避可以逐渐降低频率，随机抖动可以避免大量设备或客户端同时重试。

仍需设置：

- 最大尝试次数或总时间窗口。
- 用户主动断开不重连。
- App 前后台不同策略。
- 蓝牙关闭时暂停。
- 用户再次主动点击时重置退避。

### 21.13 iOS CoreBluetooth 状态恢复是什么？

创建 Central Manager 时提供 restoration identifier，并实现恢复回调。系统在特定蓝牙事件发生时可能重新唤醒 App，并把之前的 manager、已连接或待连接 peripheral 等状态交还。

回答时要强调：

- 状态恢复不是保证 App 永远运行。
- 恢复后仍要重建业务层对象和监听。
- 要持久化设备业务身份和任务状态。
- 系统恢复的连接状态要与本地业务状态对账。
- restoration identifier 要稳定且避免冲突。

### 21.14 Android BluetoothGatt 与 iOS CoreBluetooth 的主要差异有哪些？

- Android 权限随系统版本差异更明显。
- Android 常需要显式处理 GATT 对象关闭和资源释放。
- Android 厂商和系统蓝牙栈差异更大。
- Android 可能主动请求 MTU 和连接优先级。
- Android 后台长连接可能需要 Foreground Service。
- iOS 对连接参数和底层行为控制较少，系统管理更多。
- 两端错误码不能直接一一对应，应归一化为业务错误，同时保留原始平台码。

### 21.15 Android 常见 GATT 133 错误怎么回答？

不要把 133 当作单一根因，它是一个比较泛化的 GATT 错误。处理思路：

1. 记录具体阶段、设备、系统和固件。
2. 确保旧 GATT 正确 disconnect 和 close。
3. 避免重复并发 connect。
4. 适当延迟重连并退避。
5. 连接成功后串行执行 service discovery 和 descriptor 操作。
6. 在特定设备上复现，区分系统栈与固件问题。

不建议把“刷新 GATT 缓存的隐藏 API”当成通用正式方案。

### 21.16 如何进行设备鉴权？

不能只依赖设备名称或可公开读取的序列号。可使用 challenge-response：

1. App 请求随机 challenge。
2. 设备使用密钥对 challenge 和会话信息计算 MAC 或签名。
3. App 或服务端验证。
4. 建立短期 session，并防止重放。

密钥如何安全写入、是否每台设备唯一、App 是否应该持有验证密钥，要根据威胁模型设计。高安全场景让服务端参与验证，避免把通用秘密硬编码在 App 中。

### 21.17 如何做 OTA 固件升级？

典型流程：

1. 查询设备型号、电量、当前固件和升级能力。
2. 下载固件并验证 HTTPS、Hash 和数字签名。
3. 让设备进入升级模式。
4. 协商分片和 offset。
5. 分片传输、确认、重试和进度持久化。
6. 设备校验完整包。
7. 切换固件并重启。
8. 重新连接并验证版本。
9. 失败时支持安全回滚或保留可恢复 bootloader。

面试中应强调：固件签名比单纯 CRC 更重要；升级过程要防止设备变砖，并有电量门槛和中断恢复。

### 21.18 如何测试 BLE 模块？

#### 单元测试

- 状态机合法和非法转换。
- 指令超时、取消和重试。
- 分包、粘包、CRC 错误。
- 重复响应和序列号回绕。

#### 集成测试

- Fake peripheral 或硬件模拟器。
- 固件测试模式注入错误。
- 弱信号、断电、重启和离开范围。

#### 真机测试

- 多 iOS/Android 版本。
- 多手机型号。
- 多设备同时广播。
- 前后台、锁屏和进程终止。
- 蓝牙开关、权限变化和系统中断。
- 不同固件版本和升级路径。

### 21.19 如何降低 BLE 功耗？

- 不持续无条件扫描。
- 使用服务 UUID 过滤。
- 降低 RSSI 和非关键状态刷新频率。
- 批量处理可合并数据。
- 没有业务需要时停止连接或进入低频模式。
- 避免高频无效重连。
- 与固件共同优化广播间隔、连接间隔和通知频率。

最终要通过 Instruments、系统能耗工具和真实使用场景测量，不能只凭理论判断。

### 21.20 蓝牙项目最容易被追问的三个故障案例

建议你根据真实经历分别准备：

#### 案例 A：偶发连接失败

- 如何确认发生在扫描、连接还是发现服务。
- 是否与系统版本、机型或固件相关。
- 如何加入阶段耗时和错误码日志。
- 最终修复和指标。

#### 案例 B：命令响应错乱

- 是否并发发送导致响应交叉。
- 是否有 sequence。
- 超时请求是否仍可能返回。
- 如何使用指令队列和 pending map 修复。

#### 案例 C：断线后 UI 与真实状态不一致

- 状态是否分散在页面和服务中。
- 是否有过期回调。
- 是否重连后未重新握手。
- 如何用单一状态机和当前快照修复。

---

## 22. 文件传输深入追问题

### 22.1 为什么“已发送字节数”不能作为真实进度？

本地写入 socket 或系统缓冲区，只能证明数据交给了本机网络栈，不代表设备已经持久化。可靠进度应该以设备确认的 offset、分片位图或事务状态为准。

UI 可以显示平滑的估算进度，但恢复 checkpoint 必须使用远端确认进度。

### 22.2 分片应该串行还是并行？

串行简单、内存低，但吞吐可能不足。并行窗口可以提升吞吐，但需要：

- 窗口大小。
- ACK 和重传。
- 乱序处理。
- 内存和设备处理能力限制。
- 动态拥塞控制。

不能只追求最大并发。应通过设备性能、网络条件、失败率和耗电测试确定窗口。

### 22.3 断点续传的幂等如何保证？

- 每个上传任务有稳定 uploadId。
- 每个分片由 uploadId + chunkIndex 唯一确定。
- 重复上传同一分片返回相同结果或安全覆盖。
- 完成接口也是幂等的。
- 客户端超时后可以查询状态，而不是创建新任务。

### 22.4 App 被杀后如何恢复传输？

1. 读取持久化任务。
2. 检查本地文件存在且大小、Hash 未变化。
3. 重新建立设备或服务器连接。
4. 查询远端 uploadId 和确认进度。
5. 以双方一致的安全点继续。
6. 完成后校验整体 Hash。

如果是互联网文件上传，iOS 优先使用后台 URLSession；如果是局域网设备自定义协议，必须接受系统可能终止进程，并设计下一次启动恢复。

---

## 23. AI SSE 与多轮会话深入追问题

### 23.1 SSE 和 WebSocket 如何选择？

SSE 是服务端到客户端的单向文本流，基于 HTTP，适合模型回答流式输出；客户端请求仍可使用普通 HTTP。WebSocket 是全双工，适合双方都需要频繁实时推送的场景。

选择标准：

- 是否需要双向持续通信。
- 基础设施和代理支持。
- 重连、心跳和鉴权方式。
- 消息格式和二进制需求。
- 团队现有服务能力。

AI 文本生成通常 SSE 已足够；实时语音双向流可能更适合 WebSocket 或专用实时协议。

### 23.2 如何避免逐 token 更新导致 UI 卡顿？

- 网络层持续接收并合并 delta。
- 每 30～100ms 或达到一定字符数再更新 UI。
- 只更新当前生成消息，不重建整个会话列表。
- Markdown 解析也要节流，避免每个 token 全量解析。
- 长消息考虑增量渲染或降低高亮频率。

### 23.3 用户点击停止生成时要做什么？

1. 取消客户端请求或关闭流。
2. 把 request 状态改为 cancelled。
3. 保留已生成内容。
4. 通知服务端取消，减少无效计算。
5. 丢弃取消后到达的旧事件。
6. 允许用户重新生成，并使用新的 requestId。

### 23.4 多轮会话上下文由谁维护？

可以由服务端维护，也可以客户端每次提交历史摘要或消息。移动端不应自行无限拼接全部历史，否则 token、隐私和一致性不可控。

客户端至少维护 conversationId、messageId、角色、发送状态、本地时间、服务端时间和引用信息。删除、编辑或重试消息时要遵守服务端定义的会话版本规则。

### 23.5 如何处理消息发送成功但客户端超时？

使用 clientMessageId 作为幂等键。重试时携带同一个 ID，服务端返回已创建消息，而不是创建重复消息。客户端也可以通过 ID 查询状态。

---

## 24. 音频和录音深入面试题

### 24.1 AVAudioSession 常见 Category 如何选择？

- `.record`：只录音。
- `.playback`：只播放。
- `.playAndRecord`：同时录制和播放，语音场景常见。
- mode 如 `.voiceChat` 会影响系统音频处理和路由。

选择时考虑是否需要扬声器、蓝牙、与其他音频混音、静音键行为和后台播放。不要为了“保证能录”一直占用 AudioSession，用完应按产品需要释放或停用。

### 24.2 来电或耳机切换如何处理？

监听 AudioSession interruption 和 route change：

- 中断开始时暂停录音或播放并保存当前状态。
- 中断结束时根据系统允许和产品规则决定是否恢复。
- 路由变化时更新 UI，并确认采样参数是否变化。
- 不应在所有中断结束后无条件自动录音，避免隐私问题。

### 24.3 录音文件如何防止损坏？

- 使用临时文件写入。
- 定期 flush 或按格式正确结束容器。
- 保存任务元数据。
- 中断和异常时关闭 writer。
- 完成后验证时长、大小和可解码性。
- 再原子改名为正式文件。
- 上传后根据保留策略清理本地缓存。

---

## 25. 工程架构和线上排障深入题

### 25.1 Flutter 插件如何做版本治理？

- 锁定依赖版本，升级经过专项回归。
- 评估插件维护活跃度、License 和平台支持。
- 对关键插件做一层业务封装，避免页面直接依赖第三方 API。
- 必要时 fork，但要记录与上游差异和同步策略。
- Flutter、Dart、Xcode、Gradle 升级要建立兼容矩阵。
- 蓝牙、WebView、音频等系统插件必须真机回归。

### 25.2 如何设计统一日志？

建议日志字段：

```text
timestamp
level
appVersion / build
platform / osVersion / model
userSessionId（脱敏）
deviceId / firmwareVersion（脱敏）
conversationId / requestId / transferId
module
stateFrom / stateTo
event
errorCode / platformErrorCode
duration
```

日志要限量、分级和脱敏。录音内容、聊天内容、Token 和密钥不能直接写日志。

### 25.3 如何处理 Flutter Crash 与原生 Crash？

- Flutter framework 异常通过 `FlutterError.onError` 收集。
- isolate 未捕获异常通过平台提供的 dispatcher 或 zone 策略处理。
- iOS/Android 原生 Crash 使用原生崩溃采集和符号化。
- 平台通道错误要保留 Dart 和原生两侧关联 requestId。
- Crash 之外还要监控卡死、OOM 和业务失败。

### 25.4 如何回答“你做过哪些性能优化”？

使用固定格式：

> 指标 → 定位工具 → 根因 → 修改 → 对比结果 → 防回归。

示例：

> 聊天页面长会话滚动出现慢帧。通过 Flutter DevTools 发现每个流式 token 都触发整个消息列表重建，并且 Markdown 全量解析。我们把当前生成消息拆为独立状态，只更新对应 item，并将 UI 刷新节流到 `[真实值]`，同时缓存已完成消息的渲染结果。优化后 P95 帧耗时从 `[真实值]` 降到 `[真实值]`。随后增加长会话性能测试防止回归。

### 25.5 如何回答“你如何保证代码质量”？

可以覆盖：

- 代码评审和模块所有权。
- 静态检查和格式化。
- 状态机、协议和 repository 单测。
- 平台通道契约测试。
- 真机测试矩阵。
- Feature Flag 和灰度。
- Crash 与业务指标监控。
- 线上复盘转化为测试和检查项。

不要只回答“多写注释”。注释不能替代清晰边界、测试和可观测性。

---

## 26. 一组连续模拟面试题

下面这组问题适合按真实面试节奏连续练习。

### 第一轮：Flutter 基础和项目

1. 你们为什么选择 Flutter，而不是双端原生？
2. 哪些模块仍然使用原生？为什么？
3. 项目是纯 Flutter 还是混合工程？
4. Flutter 与原生如何通信？
5. 为什么选择 MethodChannel、Pigeon 或 FlutterBoost？
6. 原生事件如何推送给 Flutter？
7. 页面关闭后蓝牙连接是否断开？为什么？
8. 路由由 Flutter 管还是原生管？
9. Deep Link 如何进入指定 Flutter 页面？
10. 你们用什么状态管理，为什么？
11. 如何防止一个状态变化重建整个页面？
12. 遇到哪些 iOS/Android 兼容问题？
13. 最难定位的一次兼容问题是什么？
14. Flutter 插件升级造成过什么问题？
15. 如何测试两个平台行为一致？

### 第二轮：蓝牙和硬件

1. CoreBluetooth 完整连接流程是什么？
2. 什么时候认为设备真正 ready？
3. 为什么要用状态机？
4. 扫描如何过滤和去重？
5. RSSI 能否准确计算距离？
6. withResponse 和 withoutResponse 的区别是什么？
7. MTU 如何影响写入？
8. 如何分包和重组？
9. 如何处理半包、粘包、重复包和乱序？
10. 指令如何匹配响应？
11. 超时后为什么不能总是直接重试？
12. 如何处理旧连接回调污染新连接？
13. 断线重连策略是什么？
14. 重连后如何恢复业务？
15. App 被杀后如何恢复蓝牙任务？
16. iOS 和 Android 蓝牙差异是什么？
17. 如何定位偶发 1% 的连接失败？
18. 如何与固件团队对齐日志？
19. OTA 如何保证安全？
20. 蓝牙模块如何测试？

### 第三轮：AI 文件和稳定性

1. SSE 如何解析？
2. 网络 chunk 和 SSE event 是一一对应的吗？
3. 如何取消生成？
4. 会话切换时旧流怎么办？
5. SSE 重连如何防止重复内容？
6. AI 消息如何保证幂等？
7. 大文件为什么不经 MethodChannel 传？
8. 断点续传以本地 offset 还是远端 offset 为准？
9. CRC 和 SHA-256 的区别是什么？
10. App 被杀后传输如何恢复？
11. 音频中断如何处理？
12. 蓝牙连接失败激增如何止损？
13. 你关注哪些业务稳定性指标？
14. 如何灰度和回滚？
15. 如何证明优化真的有效？

---

## 27. 需要你按真实项目补充的信息

为了把答案从“通用正确”变成“像你亲自做过”，建议在文档中补齐：

```text
Flutter 版本：
Dart 版本：
最低 iOS / Android 版本：
项目是纯 Flutter 还是混合工程：
状态管理方案：
路由方案：
是否使用 FlutterBoost：
蓝牙方案或插件：
iOS 原生蓝牙封装方式：
Android 蓝牙封装方式：
设备协议结构：
是否使用 Wi-Fi 传文件：
文件大小和传输速度：
最难的兼容问题：
最难的蓝牙问题：
上线结果和真实指标：
```

填写后，每道项目题都尽量引用这些真实信息，而不是泛泛回答。

---

## 28. 面试回答组织方式

### 4.1 技术问题五段式

```text
结论
  → 使用场景
  → 实现方案
  → 异常与边界
  → 验证和取舍
```

例如回答“如何做断线重连”：

1. 先说断线必须分类。
2. 再说主动断开不重连、异常断开退避重连。
3. 说明状态机和 generation 防旧回调。
4. 说明重连成功后重新发现、订阅、握手和对账。
5. 最后说日志、成功率和测试方法。

### 4.2 项目问题 STAR 加技术复盘

```text
Situation：业务背景和影响
Task：你的责任
Action：定位、方案、协调、验证
Result：真实结果
Review：如果重做会怎样改进
```

### 4.3 系统设计题六段式

1. 澄清目标和约束。
2. 定义核心实体和 ID。
3. 拆分模块和职责。
4. 描述主流程和状态机。
5. 补充异常、恢复和安全。
6. 给出监控、测试和取舍。

---

## 29. 七天复习计划

### 第一天 项目主线和 FlutterBoost

- 完成一分钟自我介绍。
- 完成蓝牙项目两分钟介绍。
- 画 Native、FlutterBoost、Flutter 路由关系图。
- 练习混合栈、返回栈和生命周期问题。

### 第二天 Flutter 和双端兼容

- 复习平台通道。
- 选择三个兼容案例。
- 复习状态管理和异步任务取消。
- 练习 Flutter 性能问题。

### 第三天 BLE 基础

- 画 CoreBluetooth 完整流程。
- 写连接状态和事件。
- 复习扫描、服务、特征、通知和写入。
- 准备一个连接失败案例。

### 第四天 BLE 进阶

- 复习 MTU、分包、指令队列和幂等。
- 复习断线重连和状态恢复。
- 准备 Android GATT 差异。
- 准备 OTA 和鉴权回答。

### 第五天 文件和 AI

- 画 BLE 加 Wi-Fi 双通道流程。
- 复习断点续传和 Hash。
- 画 SSE 会话状态。
- 练习取消、切换、重连和去重。

### 第六天 音频 质量和上线

- 复习 AVAudioSession 和中断。
- 准备稳定性指标。
- 准备线上事故处理。
- 复习 iOS 审核和隐私。

### 第七天 模拟面试

- 第一轮：项目和 Flutter。
- 第二轮：BLE 和系统设计。
- 第三轮：AI、文件和稳定性。
- 回听录音，删除空话和重复内容。
- 将所有假设替换成真实项目事实。

---
