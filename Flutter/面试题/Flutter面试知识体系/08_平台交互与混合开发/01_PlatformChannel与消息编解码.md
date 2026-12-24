# Platform Channel 与消息编解码

## 一句话结论

Platform Channel 是 Flutter Engine 提供的跨语言异步消息通道：Dart 与宿主端必须约定相同的通道名、方法名、参数结构和 Codec；少量接口可直接使用 Channel，接口较多时优先用 Pigeon 生成类型安全代码。

> 课程对应：day23 `batterylevel`，Dart 通过 `MethodChannel("coderwhy.com/battery")` 调用 Android/iOS 的电量 API。课程展示了核心机制，但示例基于较早版本，实际项目还要补上类型、异常和生命周期处理。

## 1. 整体链路

```text
Dart API
  → MethodChannel.invokeMethod
  → Codec 编码为二进制消息
  → BinaryMessenger / Flutter Engine
  → Android 或 iOS Channel Handler
  → 系统 API
  → result 回传并解码为 Future 结果
```

消息和响应是异步传递的。Channel 是通信协议，不等于新线程；宿主 Handler 默认涉及平台主线程时，耗时工作仍应转移到后台执行。

## 2. 三种常用 Channel

| 类型 | 通信模型 | 典型场景 |
| --- | --- | --- |
| MethodChannel | 方法调用，一次请求对应一次结果 | 获取电量、打开系统页面、调用 SDK |
| EventChannel | 持续事件流，Dart 侧得到 Stream | 传感器、定位、网络状态变化 |
| BasicMessageChannel | 双向发送普通消息 | 自定义协议、双向消息总线 |

如果只是调用一个系统能力，优先 MethodChannel；如果原生端会连续主动推送，优先 EventChannel，不要通过循环调用 MethodChannel 模拟流。

## 3. MethodChannel 的现代写法

```dart
import 'package:flutter/services.dart';

class BatteryApi {
  static const _channel = MethodChannel('com.example.app/battery');

  Future<int> getLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      if (level == null) {
        throw StateError('Native returned null');
      }
      return level;
    } on PlatformException catch (e) {
      throw BatteryException(e.code, e.message);
    } on MissingPluginException {
      throw StateError('Battery plugin is not registered on this engine');
    }
  }
}
```

页面在 `await` 后更新 UI 时还要判断生命周期：

```dart
final level = await api.getLevel();
if (!context.mounted) return;
setState(() => _level = level);
```

课程代码直接使用动态类型，并在异步完成后无条件 `setState`；面试中应主动指出这两个工程风险。

## 4. 参数与 StandardMessageCodec

标准 Codec 支持 null、bool、数字、String、List、Map，以及若干 typed data。它不会自动序列化任意 Dart/Java/Kotlin/Swift 对象。

```dart
final result = await _channel.invokeMapMethod<String, Object?>(
  'createUser',
  {'name': 'Ada', 'age': 20},
);
```

协议设计要明确：

- 字段名、是否可空、默认值和版本兼容策略；
- 成功返回值与错误码；
- Android、iOS 对整数等类型的映射差异；
- 大文件不要整体塞进 Channel，优先传路径、句柄或使用更合适的数据通道。

## 5. 原生端的结果语义

宿主 Handler 对一次 MethodCall 只能完成一次：

```text
success(value)       成功，可返回 null
error(code, message, details)  业务或系统错误
notImplemented       当前方法没有实现
```

`notImplemented` 与 `error` 不同：前者通常会在 Dart 侧表现为插件/方法缺失，后者是已识别调用但执行失败。

通道名应带反向域名前缀以避免冲突，例如 `com.example.app/battery`。Dart 与宿主任一字符不一致，都会像“没有注册”一样失败。

## 6. 线程与 Isolate

- Dart 调用 Channel 不会自动把原生耗时任务移出主线程。
- 平台侧可使用 Flutter 提供的 Task Queue 或自行切换线程处理耗时任务，再遵守平台 API 和回调的线程约束。
- 根 Isolate 可直接使用插件；后台 Isolate 使用 Channel 前需要通过根 Isolate 的 token 完成注册。
- UI API 通常只能在平台主线程调用。

因此，“Channel 是异步的，所以绝不会卡 UI”是错误结论。

## 7. 何时使用 Pigeon

纯 Channel 的问题是协议依赖字符串和动态 Map，重命名或类型变化难以在编译期发现。Pigeon 从 Dart 声明生成 Dart/Kotlin/Java/Swift/Objective-C 等胶水代码，适合：

- 接口数量多、参数模型复杂；
- Flutter 与原生由不同团队维护；
- 需要双向调用和清晰的版本契约。

Pigeon 底层仍使用平台消息机制，不是绕过 Platform Channel，而是为其增加类型安全和样板代码生成。

## 8. 高频面试题

### Q1：Platform Channel 如何工作？

Dart 和宿主端通过同名 Channel 建立逻辑协议，消息由 Codec 编码，经 BinaryMessenger 和 Engine 传递，宿主处理后再异步回传结果。

### Q2：MethodChannel 能传自定义对象吗？

不能直接传。要转换为 StandardMessageCodec 支持的基础结构、自定义 Codec，或用 Pigeon 生成模型和通信代码。

### Q3：为什么会出现 MissingPluginException？

常见原因包括插件未在当前 Engine 注册、通道或方法名不一致、平台不支持、热重载后原生注册代码未重新加载，以及后台 Engine/Isolate 使用了错误的 Messenger。

### Q4：Channel 调用是否一定在主线程？

消息本身是异步的，但线程模型要分别看 Dart 和宿主 Handler。平台 UI API 要在主线程，耗时工作应切后台，不能把“返回 Future”理解为“工作已自动并行”。

## 易错点与自测

- 用 MethodChannel 高频传输大块图像数据。
- 忘记处理 `PlatformException`、`MissingPluginException` 和 null。
- `await` 后直接 `setState`，未判断页面是否还挂载。
- 两端协议靠口头约定，没有集中定义或版本管理。
- [ ] 能比较三种 Channel。
- [ ] 能从 `invokeMethod` 讲到 BinaryMessenger 和宿主回调。
- [ ] 能解释 Pigeon 解决了什么问题。

## 关联课程与官方资料

- 小马哥：`day23/code/batterylevel`
- [Writing custom platform-specific code](https://docs.flutter.dev/platform-integration/platform-channels)
- [Pigeon package](https://pub.dev/packages/pigeon)
