# Plugin 的结构与注册流程

## 一句话结论

Flutter Plugin 是“Dart 公共 API + 各平台实现 + 注册元数据”的可复用包；现代 v2 embedding 中，每个 FlutterEngine 都创建并注册自己的插件实例，插件必须在 attach/detach 回调中建立和释放资源。

> 课程对应：day23 的 `image_picker` 展示了业务如何使用插件，`batterylevel` 展示了将平台代码直接写进 Runner。后者若要跨项目复用，就应提取为 Plugin。

## 1. Package 与 Plugin

| 类型 | 内容 | 是否必须有原生代码 |
| --- | --- | --- |
| Dart package | 可复用 Dart 代码 | 否 |
| Flutter package | 可包含 Widget、资源 | 否 |
| Plugin package | Dart API 与平台实现 | 通常有，也可包含 Web 实现 |
| FFI package | 通过 `dart:ffi` 调用原生库 | 有原生库，但不以 Channel 为核心 |

Plugin 适合系统 API、第三方原生 SDK、需要平台生命周期的能力；纯算法库不应为了“统一”而包装成 Plugin。

## 2. 典型目录与 pubspec

```text
my_plugin/
├── lib/my_plugin.dart          # 面向业务的 Dart API
├── android/.../MyPlugin.kt     # Android 实现
├── ios/Classes/MyPlugin.swift  # iOS 实现
├── example/                    # 可运行示例与集成验证
├── test/                       # Dart/平台接口测试
└── pubspec.yaml                # 平台和入口类声明
```

```yaml
flutter:
  plugin:
    platforms:
      android:
        package: com.example.my_plugin
        pluginClass: MyPlugin
      ios:
        pluginClass: MyPlugin
```

构建工具根据元数据发现各平台入口并生成注册代码，应用一般不需要手写注册列表。

## 3. Android v2 embedding 生命周期

```kotlin
class BatteryPlugin : FlutterPlugin, MethodCallHandler {
  private lateinit var channel: MethodChannel

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel = MethodChannel(binding.binaryMessenger, "com.example/battery")
    channel.setMethodCallHandler(this)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
  }
}
```

`onAttachedToEngine` 提供当前 Engine 的 `BinaryMessenger` 和应用级 Context。插件不能假设永远存在 Activity。

需要页面、权限、Intent 或生命周期时实现 `ActivityAware`：

```text
onAttachedToActivity
onDetachedFromActivityForConfigChanges
onReattachedToActivityForConfigChanges
onDetachedFromActivity
```

配置变更会导致 Activity 重建，必须释放旧引用并连接新 Activity，不能把 Activity 存进静态变量。

## 4. iOS 注册与资源释放

iOS 插件通常实现 `FlutterPlugin`，由生成的 registrant 获取 registrar 后注册：

```swift
public static func register(with registrar: FlutterPluginRegistrar) {
  let channel = FlutterMethodChannel(
    name: "com.example/battery",
    binaryMessenger: registrar.messenger()
  )
  let instance = BatteryPlugin()
  registrar.addMethodCallDelegate(instance, channel: channel)
}
```

通知监听、代理、计时器和系统资源也要按生命周期解除。注册成功不代表插件可以永久持有 ViewController。

## 5. 自动注册与课程旧代码

普通 Flutter App 中，工具生成的 `GeneratedPluginRegistrant` 会完成依赖插件注册。课程 Android 示例在 `configureFlutterEngine` 中手动调用：

```kotlin
GeneratedPluginRegistrant.registerWith(flutterEngine)
```

这属于旧版本或特定自定义 Engine 场景的写法。现代模板通常由 embedding 自动注册；重复手动注册可能造成重复 Handler、重复监听或状态混乱。自建/缓存 Engine 时，应根据当前宿主集成方式确认是否自动注册，而不是机械复制旧代码。

## 6. 多 Engine 下的插件设计

每个 FlutterEngine 都有独立的插件实例和生命周期。因此插件应：

- 把 Engine 相关状态放在实例字段，不放全局静态变量；
- detach 时移除 Channel Handler、监听器和回调；
- 若必须共享原生单例，用引用计数或集中协调；
- 不假设一次进程只有一个 Engine 或一个 Flutter 页面。

这是 Add-to-App、多 Flutter 页面中常见的隐藏 Bug 来源。

## 7. Federated Plugin

联邦插件把职责拆为：

```text
my_plugin                 面向 App 的 API
my_plugin_platform_interface  平台统一接口与实例约束
my_plugin_android         Android 实现
my_plugin_ios             iOS 实现
my_plugin_web             Web 实现
```

优点是各平台可独立演进，也方便社区补齐新平台。官方认可的实现可由 app-facing 包通过 `default_package` 自动引入；非认可实现需要 App 显式依赖。

平台接口包通常使用 token verification，防止第三方通过 `implements` 绕过新增方法的兼容机制。

## 8. 插件调用与权限不是一回事

课程的旧 `image_picker` API：

```dart
File file = await ImagePicker.pickImage(source: ImageSource.gallery);
```

现代插件通常使用实例 API 和空安全类型，例如 `XFile?`。但无论 API 版本如何，业务仍要处理：

- 用户取消选择；
- Android/iOS 权限与系统配置；
- App 被系统回收后结果恢复；
- 文件持久化、隐私和大图内存；
- 插件声明支持的平台与最低系统版本。

插件封装了平台差异，但不会消除平台约束。

## 9. 高频面试题

### Q1：插件为什么要注册？

注册过程把平台实现和当前 Engine 的 Messenger、生命周期绑定起来，使 Dart 发出的通道消息能找到对应 Handler。

### Q2：FlutterPlugin 与 ActivityAware 有什么区别？

FlutterPlugin 管 Engine 连接；ActivityAware 管 Android Activity 连接。只需 Application Context 的插件不应依赖 Activity。

### Q3：为什么 detach 时要清理 Handler？

Engine 可以销毁或重建，不清理会导致资源泄漏、旧 Messenger 回调、重复监听以及多 Engine 相互干扰。

### Q4：联邦插件解决什么问题？

把稳定的业务 API、平台接口契约和各平台实现解耦，让不同维护者可以独立发布和扩展平台支持。

## 易错点与自测

- 把 Activity 或 ViewController 放入静态单例长期持有。
- 只实现 attach，不实现 detach。
- 认为一个进程中只会存在一个插件实例。
- 在现代普通 App 中无条件手动调用 GeneratedPluginRegistrant。
- [ ] 能画出 Plugin 的 Dart、元数据、平台实现三层。
- [ ] 能说清 Engine 生命周期与 Activity 生命周期的区别。
- [ ] 能解释 federated plugin 的三个包角色。

## 关联课程与官方资料

- 小马哥：`day23/code/image_picker`、`day23/code/batterylevel`
- [Developing packages & plugins](https://docs.flutter.dev/packages-and-plugins/developing-packages)
- [Supporting the new Android plugins APIs](https://docs.flutter.dev/release/breaking-changes/plugin-api-migration)
