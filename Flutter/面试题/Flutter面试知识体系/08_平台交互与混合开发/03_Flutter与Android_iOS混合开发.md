# Flutter 与 Android/iOS 混合开发

## 一句话结论

Add-to-App 是把 Flutter module 集成进现有原生 App，由宿主管理 FlutterEngine 和原生页面容器；核心取舍是首屏延迟、Engine 内存、页面隔离、路由通信与生命周期，而不只是“打开一个 Flutter 页面”。

> 课程对应：day23 `my_flutter` 是 Flutter module，`test_demo_ios` 通过预先启动的 `FlutterEngine` 创建 `FlutterViewController`。思路仍成立，具体依赖接入应以当前官方 Gradle、CocoaPods 或 Swift Package 文档为准。

## 1. 基本组成

```text
原生 Android/iOS App
  ├── 原生页面与导航栈
  ├── Flutter module（Dart 代码与资源）
  ├── FlutterEngine（运行 Dart、插件、渲染管线）
  └── FlutterActivity / FlutterFragment / FlutterViewController
```

FlutterEngine 与页面容器不是同一个对象：Engine 可以先运行但暂不显示 UI，也可以在页面销毁后继续存活，之后重新连接视图。

## 2. 两种 Engine 策略

| 策略 | 优点 | 代价 |
| --- | --- | --- |
| 页面进入时新建 Engine | 隔离简单、用完可释放 | 首次启动延迟明显，频繁创建成本高 |
| 预热并缓存 Engine | 页面打开快、状态可保留 | 常驻内存、生命周期与路由更复杂 |

课程 iOS 示例在 AppDelegate 中：

```swift
lazy var flutterEngine = FlutterEngine(name: "coderwhy")
flutterEngine.run()
```

点击按钮后把同一 Engine 交给 `FlutterViewController`。这正是预热思路：把初始化开销提前，但 Engine 会更早执行 Dart 代码并占用资源。

Android 常用 `FlutterEngineCache` 保存预热 Engine，使用结束且不再复用时应从缓存移除并 `destroy()`。iOS 也要由宿主明确拥有和释放 Engine。

## 3. 多页面与 FlutterEngineGroup

同一个 Engine 一般维护一棵 Dart UI 树和一套导航状态，不能把它简单理解成可同时驱动多个独立 Flutter 页面。

需要多个并存的 Flutter 实例时，可用 `FlutterEngineGroup` 创建多个 Engine。它们共享部分底层资源，后续 Engine 的增量开销通常低于完全独立创建，但每个实例仍有自己的 Dart Isolate、状态和插件实例。

选择建议：

- 页面串行出现且希望保留状态：复用一个缓存 Engine；
- 页面需要同时显示或强隔离：多个 Engine；
- 页面很多：统一 Engine 池和销毁策略，避免无限常驻。

## 4. 路由与数据通信

混合导航需要明确谁是总路由：通常由原生导航栈负责跨技术栈跳转，Flutter Navigator 管 Flutter 区域内部页面。

常见通信方式：

- 初始路由或 Dart entrypoint 参数：启动时配置页面；
- Platform Channel / Pigeon：运行期命令和结果；
- 共享存储或后端状态：低耦合数据同步；
- 原生统一路由服务：Flutter 请求宿主打开原生页。

缓存 Engine 已经执行了 Dart entrypoint，之后再设置 initial route 往往来不及。此时应在启动前设置路由，或在运行期通过 Channel/路由协议切页。

## 5. 生命周期与返回栈

必须对齐以下状态：

```text
宿主 App 前后台
  ↕
Activity / Fragment / ViewController 出现与消失
  ↕
FlutterView attach / detach
  ↕
FlutterEngine 存活或销毁
  ↕
Dart AppLifecycleState
```

页面关闭不一定代表 Engine 被销毁。预热 Engine 没连接 UI 时，Dart 可能处于 `detached`，后台任务、动画、订阅和插件必须正确响应状态。

返回键也要定协议：Flutter 内部能 pop 时先 pop，否则交给宿主关闭 Flutter 容器；手势返回、深链和恢复路径也要保持一致。

## 6. 插件注册与宿主依赖

- 插件要注册在实际承载 Dart Isolate 的那个 Engine 上。
- 多 Engine 会产生多个插件实例，插件必须支持独立生命周期。
- 依赖 Activity/ViewController 的插件只有连接到页面后才具备 UI 上下文。
- 原生工程还要满足插件要求的权限、最低系统版本、Gradle/Pods/SPM 配置。

出现“完整 Flutter App 正常，Add-to-App 失效”时，优先检查当前 Engine 是否注册插件、宿主权限配置以及插件是否错误假设默认 Activity 存在。

## 7. 工程集成方式

Android 可通过 Gradle 源码依赖或构建 AAR 集成；iOS 可按官方流程使用 CocoaPods、Framework 或 Swift Package 等方式。不同方式在自动构建、产物分发、CI 和调试体验上不同。

不要依赖 module 内部的隐藏生成目录作为长期稳定 API。升级 Flutter 时，应重新阅读当前平台接入文档并在 CI 中验证宿主 Release 构建。

## 8. 性能与稳定性检查

- 在 release/profile 模式测首屏，不用 debug 数据下结论；
- 记录 Engine 创建、Dart entrypoint、首帧显示三个时间点；
- 为预热失败或资源不足设计降级；
- 监控 Engine 数量、内存、GPU 资源与插件泄漏；
- 处理原生/Flutter 页面间截图、过渡动画和状态恢复；
- 统一 Flutter SDK、module 产物与宿主版本兼容矩阵。

## 9. 高频面试题

### Q1：为什么预热 Engine 能优化首屏？

它提前完成 Engine 初始化和 Dart 代码启动，展示时只需把渲染表面连接到 Engine。但代价是启动阶段工作增加、Engine 常驻内存以及状态管理更复杂。

### Q2：一个 Engine 能否给多个 Flutter 页面使用？

可以在不同时间复用并重新连接容器，但它们共享同一 Dart 状态与导航。需要同时显示或互相隔离时，应考虑 FlutterEngineGroup 创建多个 Engine。

### Q3：Flutter 页面关闭后为什么任务还在运行？

关闭 ViewController/Activity 可能只 detach 视图，缓存 Engine 和 Dart Isolate 仍然存活。是否继续运行取决于 Engine 的拥有者和生命周期策略。

### Q4：混合栈路由如何设计？

确定一个总路由方，定义原生到 Flutter、Flutter 到原生、返回键和深链协议，避免两套路由各自维护一份不一致的页面状态。

## 易错点与自测

- 把 FlutterViewController/FlutterActivity 当成 Engine 本身。
- 缓存 Engine 后仍试图临时设置 initial route。
- 页面关闭后不管理仍在运行的订阅和任务。
- 每打开一个页面就创建 Engine，却从不销毁。
- [ ] 能比较即时创建、缓存 Engine 和 EngineGroup。
- [ ] 能说明混合导航的返回栈策略。
- [ ] 能列出 Add-to-App 插件失效的排查顺序。

## 关联课程与官方资料

- 小马哥：`day23/code/my_flutter`、`day23/code/test_demo_ios`
- [Add Flutter to an existing app](https://docs.flutter.dev/add-to-app)
- [Load sequence, performance, and memory](https://docs.flutter.dev/add-to-app/performance)
- [Multiple Flutter screens or views](https://docs.flutter.dev/add-to-app/multiple-flutters)
