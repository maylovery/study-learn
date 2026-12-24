# Flutter Channel 通信原理

> 适用场景：Flutter 原生混合开发、插件开发、Platform Channel 源码面试  
> 说明：参考文章中部分源码基于 Flutter 早期版本。本文保留稳定的核心链路，并补充当前 Flutter 中的类名与机制变化。

## 一、核心结论

Flutter Channel 本质上不是直接调用原生函数，而是一套异步消息通信机制：

> 以 Channel Name 为路由键，将方法名和参数编码成二进制消息，通过 Flutter Engine 在 Dart Isolate 与宿主平台之间传递；原生执行完成后，再把结果编码并沿原路径返回。

整体结构：

```text
Dart Framework
MethodChannel / EventChannel / BasicMessageChannel
             ↓
MethodCodec / MessageCodec
             ↓
BinaryMessenger
             ↓
dart:ui PlatformDispatcher
             ↓
Flutter Engine（C++）
PlatformMessage / PlatformMessageResponse
             ↓
Platform Task Runner
             ↓
Android / iOS Embedder
             ↓
FlutterJNI / FlutterBinaryMessenger
             ↓
DartMessenger / 原生 Channel Handler
             ↓
业务 Plugin / 原生 API
```

返回过程：

```text
原生业务结果
→ result.success / error / notImplemented
→ Codec 编码结果
→ BinaryReply
→ Embedder / JNI
→ Flutter Engine
→ 根据 responseId 找到 Dart 回调
→ Dart Isolate
→ Completer.complete
→ Future 完成
→ decodeEnvelope
```

---

## 二、Channel 的核心组成

### 1. Channel Name

```dart
const channel = MethodChannel(
  'com.example.device',
);
```

Channel Name 是 Flutter 与原生共同约定的逻辑地址。

Android：

```kotlin
MethodChannel(
    flutterEngine.dartExecutor.binaryMessenger,
    "com.example.device"
)
```

iOS：

```swift
FlutterMethodChannel(
    name: "com.example.device",
    binaryMessenger: controller.binaryMessenger
)
```

三端名称必须一致。底层维护的核心关系类似：

```text
channelName → messageHandler
```

Channel Name 是消息路由键。同一个 Flutter Engine 中，命名相同的 Channel 可能互相干扰或覆盖 Handler，因此应使用稳定且唯一的命名空间。

### 2. Codec

Channel 最终传递的是二进制数据，需要 Codec 完成业务对象与 `ByteData/ByteBuffer` 之间的转换。

#### MessageCodec

用于普通消息：

- `StandardMessageCodec`
- `JSONMessageCodec`
- `StringCodec`
- `BinaryCodec`

#### MethodCodec

用于方法调用：

- `StandardMethodCodec`
- `JSONMethodCodec`

MethodCodec 负责两类数据：

```text
MethodCall：方法名 + 参数
Envelope：成功结果 / 错误结果 / 未实现
```

例如：

```dart
channel.invokeMethod(
  'getBatteryLevel',
  {'forceRefresh': true},
);
```

会编码为：

```text
MethodCall
├── method：getBatteryLevel
└── arguments：{forceRefresh: true}
```

原生成功时返回 Success Envelope，失败时返回包含 errorCode、message、details 的 Error Envelope。

### 3. BinaryMessenger

`MethodChannel` 自己不直接与 Engine 通信。真正负责收发二进制消息的是 `BinaryMessenger`：

```text
MethodChannel：方法调用语义
EventChannel：事件流语义
BasicMessageChannel：普通消息语义
BinaryMessenger：二进制消息运输层
```

现代 Flutter 默认的 Messenger 通常来自：

```dart
ServicesBinding.instance.defaultBinaryMessenger
```

宿主端对应关系：

```text
Android：FlutterEngine → DartExecutor → BinaryMessenger / DartMessenger
iOS：FlutterEngine / FlutterViewController → FlutterBinaryMessenger
```

---

## 三、Dart 调用原生的完整过程

### 1. Flutter 发起调用

```dart
static const channel = MethodChannel(
  'com.example.device',
);

final level = await channel.invokeMethod<int>(
  'getBatteryLevel',
);
```

调用过程：

```text
invokeMethod
→ 创建 MethodCall
→ codec.encodeMethodCall
→ 得到 ByteData
→ BinaryMessenger.send
```

简化理解：

```dart
Future<T?> invokeMethod<T>(
  String method, [
  dynamic arguments,
]) async {
  final ByteData? result = await binaryMessenger.send(
    name,
    codec.encodeMethodCall(
      MethodCall(method, arguments),
    ),
  );

  return codec.decodeEnvelope(result!);
}
```

### 2. 创建响应 Future

`BinaryMessenger.send()` 建立一次请求与响应回调的关联，概念上类似：

```dart
final completer = Completer<ByteData?>();

platformDispatcher.sendPlatformMessage(
  channelName,
  data,
  (reply) {
    completer.complete(reply);
  },
);

return completer.future;
```

所以 `await invokeMethod()` 等待的不是同步原生函数，而是等待 Platform Message 的异步 reply。

### 3. 进入 dart:ui 与 Engine

```text
DefaultBinaryMessenger
→ PlatformDispatcher.sendPlatformMessage
→ native 方法
→ Flutter Engine C++ 层
```

旧版文章中常见：

```text
BinaryMessages.send
→ ui.window.sendPlatformMessage
```

现代 Flutter 的对应概念主要是：

```text
BinaryMessenger
→ PlatformDispatcher
```

Engine 会将数据包装成：

```text
PlatformMessage
├── channel
├── data
└── response
```

其中 `response` 保存本次调用的 Dart 响应回调。

### 4. Engine 线程切换

消息大致经过：

```text
Dart UI Task Runner
→ RuntimeController / Engine
→ Shell
→ Platform Task Runner
→ PlatformView
```

这里会从 Dart 执行所在的 UI Task Runner 切换到宿主平台的 Platform Task Runner。Android/iOS 的 Platform Task Runner 通常对应平台主线程。

注意：

> Channel API 是异步的，不代表原生业务处理自动运行在后台线程。原生耗时任务仍需要插件主动切换到工作线程，完成后再返回结果。

---

## 四、Android 端接收过程

### 1. Engine 进入 JNI

```text
PlatformViewAndroid
→ JNI
→ FlutterJNI.handlePlatformMessage
```

传递的核心数据包括：

```text
channel
message
replyId
```

`replyId` 用于将原生返回结果关联到 Dart 侧原来的 Future。

### 2. FlutterJNI 交给 DartMessenger

```text
FlutterJNI
→ PlatformMessageHandler
→ DartMessenger.handleMessageFromDart
```

DartMessenger 内部维护：

```text
channelName → BinaryMessageHandler
```

注册 Channel：

```kotlin
MethodChannel(
    flutterEngine.dartExecutor.binaryMessenger,
    CHANNEL
).setMethodCallHandler { call, result ->
    // 业务处理
}
```

最终会在 BinaryMessenger 上建立：

```text
CHANNEL → IncomingMethodCallHandler
```

消息到达后：

```text
根据 channelName 查找 Handler
→ 创建 Reply(replyId)
→ handler.onMessage(message, reply)
```

### 3. 解码 MethodCall

```text
ByteBuffer
→ codec.decodeMethodCall
→ MethodCall(method, arguments)
```

然后调用原生业务：

```kotlin
when (call.method) {
    "getBatteryLevel" -> {
        result.success(getBatteryLevel())
    }

    else -> {
        result.notImplemented()
    }
}
```

---

## 五、原生结果如何回到 Dart

### 1. 原生编码结果

成功：

```kotlin
result.success(85)
```

对应：

```text
codec.encodeSuccessEnvelope(85)
```

失败：

```kotlin
result.error(
    "UNAVAILABLE",
    "Battery unavailable",
    null
)
```

对应：

```text
codec.encodeErrorEnvelope(...)
```

未实现：

```kotlin
result.notImplemented()
```

### 2. 通过 replyId 返回

```text
BinaryReply.reply
→ FlutterJNI.invokePlatformMessageResponseCallback
→ JNI
→ Engine
```

Engine 根据 `replyId` 找到本次调用对应的 `PlatformMessageResponse`，然后把结果投递回 Dart UI Task Runner。

### 3. Dart Future 完成

```text
Engine 回调 Dart
→ PlatformDispatcher 响应回调
→ Completer.complete(reply)
→ BinaryMessenger.send 返回
→ MethodChannel.decodeEnvelope
→ invokeMethod Future 完成
```

成功结果返回给调用者；Error Envelope 通常转换为 `PlatformException`；未实现通常转换为 `MissingPluginException`。

完整往返链路：

```text
Dart invokeMethod
→ encodeMethodCall
→ BinaryMessenger.send
→ Engine
→ Platform Task Runner
→ FlutterJNI
→ DartMessenger
→ 原生 MethodCallHandler
→ result.success/error
→ encodeEnvelope
→ replyId
→ Engine
→ Dart callback
→ Completer.complete
→ decodeEnvelope
→ Future 完成
```

---

## 六、iOS 端的通信过程

iOS 与 Android 原理一致，只是 Embedder 和宿主类不同：

```text
Flutter Dart
→ BinaryMessenger
→ Engine
→ iOS Platform Runner
→ FlutterBinaryMessenger
→ FlutterMethodChannel
→ FlutterMethodCallHandler
```

注册示例：

```swift
let channel = FlutterMethodChannel(
    name: "com.example.device",
    binaryMessenger: controller.binaryMessenger
)

channel.setMethodCallHandler { call, result in
    if call.method == "getBatteryLevel" {
        result(85)
    } else {
        result(FlutterMethodNotImplemented)
    }
}
```

返回流程：

```text
FlutterResult
→ Codec 编码
→ Binary Reply
→ Engine
→ Dart Future
```

Android 与 iOS 的公共部分：

```text
Dart Channel
→ Codec
→ BinaryMessenger
→ Engine PlatformMessage
```

平台差异：

```text
Android：FlutterJNI / DartMessenger
iOS：FlutterBinaryMessenger / FlutterMethodChannel
```

---

## 七、原生主动调用 Flutter

Platform Channel 是双向的。

Android：

```kotlin
channel.invokeMethod(
    "loginStateChanged",
    mapOf("loggedIn" to true)
)
```

Flutter：

```dart
channel.setMethodCallHandler(
  (MethodCall call) async {
    switch (call.method) {
      case 'loginStateChanged':
        return true;
      default:
        throw MissingPluginException();
    }
  },
);
```

反向链路：

```text
Native MethodChannel.invokeMethod
→ Native BinaryMessenger.send
→ FlutterJNI.dispatchPlatformMessage
→ Engine
→ Dart UI Task Runner
→ PlatformDispatcher.onPlatformMessage
→ ChannelBuffers
→ DefaultBinaryMessenger Handler
→ Dart MethodChannel Handler
→ Dart 业务方法
→ Dart reply
→ Engine
→ 原生 Result Callback
```

现代 Flutter 中加入了 `ChannelBuffers`，用于处理消息到达时 Dart Handler 尚未注册的情况。旧文章中直接描述 `_handlers` Map，属于版本差异。

---

## 八、三种 Channel 的底层区别

三种 Channel 都基于 BinaryMessenger，区别主要在协议层。

### 1. BasicMessageChannel

```text
业务消息
→ MessageCodec.encodeMessage
→ BinaryMessenger
→ 对端 decodeMessage
```

适合普通双向消息、自定义消息协议以及 String、Map、List、二进制数据。

```dart
final channel = BasicMessageChannel<Object?>(
  'app/message',
  const StandardMessageCodec(),
);
```

### 2. MethodChannel

在二进制消息之上增加：

```text
方法名
参数
成功结果
错误结果
未实现
```

适合一次请求、一次返回，例如支付、相机、设备信息和原生方法调用。

### 3. EventChannel

```text
Flutter receiveBroadcastStream
→ 向原生发送 listen
→ 原生保存 EventSink
→ 原生持续发送事件
→ Flutter 解码为 Stream Event
→ 最后一个监听者取消时发送 cancel
```

Flutter 侧内部使用 Broadcast Stream，将原生事件包装成 Dart Stream：

```text
EventChannel
→ StreamController.broadcast
→ Stream
```

适合播放器状态、网络变化、传感器和下载进度。

三种 Channel 的统一结构：

```text
                 业务协议层
┌────────────────────────────────┐
│ BasicMessageChannel：普通消息   │
│ MethodChannel：方法调用         │
│ EventChannel：事件流            │
└────────────────────────────────┘
                 ↓
              Codec
                 ↓
          BinaryMessenger
                 ↓
          Flutter Engine
```

---

## 九、线程模型

Flutter Engine 中主要关注：

- Platform Thread：宿主平台主线程。
- UI Thread：执行 Dart Root Isolate 和构建 Scene。
- Raster Thread：执行栅格化。
- IO Thread：图片等资源相关任务。

Dart 调原生：

```text
Dart UI Task Runner
→ Engine
→ Platform Task Runner
→ 原生 Handler
```

原生回 Dart：

```text
Platform Task Runner
→ Engine
→ Dart UI Task Runner
→ Dart Handler
```

注意事项：

1. Channel API 异步，不代表原生处理自动运行在后台线程。
2. 原生耗时任务应切到工作线程，完成后按平台规则返回。
3. 不要在 Channel Handler 中长时间阻塞平台主线程。
4. 一次 MethodChannel 调用只能返回一次结果。
5. 如果没有返回 `success/error/notImplemented`，Dart Future 可能长期不完成。
6. 后台 Isolate 可通过 `BackgroundIsolateBinaryMessenger` 使用部分 Platform Channel 能力，但原生主动推送事件等场景仍有限制。

---

## 十、为什么 Channel 不适合传视频帧

每次 Channel 通信通常包括：

```text
Dart 对象
→ Codec 序列化
→ ByteData
→ 跨运行时传输或复制
→ 原生对象
→ 原生处理
→ 再编码回复
```

高频、大体积数据会产生：

- 编解码开销。
- 内存分配和数据复制。
- GC 压力。
- 线程切换。
- 消息堆积。
- 延迟抖动。

适合 Channel：

- 播放、暂停。
- seek。
- 播放状态变化。
- 获取设备信息。
- 低频业务命令。

不适合 Channel：

- 视频帧。
- 相机原始帧。
- PCM 音频帧。

高频图像或音视频数据一般使用：

- Texture。
- FFI/native interop。
- 共享缓冲区。
- 原生播放器或相机渲染通路。

---

## 十一、旧版源码与当前实现的映射

| 旧文章常见写法 | 当前理解 |
|---|---|
| `BinaryMessages` | `BinaryMessenger` / `DefaultBinaryMessenger` |
| `ui.window` | `PlatformDispatcher`、`FlutterView` 等拆分后的 API |
| `getFlutterView()` | `flutterEngine.dartExecutor.binaryMessenger` |
| `FlutterNativeView` | FlutterEngine、DartExecutor、FlutterJNI 等新版 Embedding 结构 |
| `FlutterView` 兼任 Messenger | Engine/DartExecutor 暴露 BinaryMessenger |
| 只能主 Isolate 发送 | Root Isolate 为主；后台 Isolate 可通过专门机制使用部分能力 |
| `_handlers` 直接接收 | 现代实现还涉及 `ChannelBuffers` 等机制 |

阅读旧源码文章时，应记住各层职责，而不是机械背诵具体类名。

稳定的职责划分是：

```text
Channel：业务通信协议
Codec：编码和解码
BinaryMessenger：二进制传输抽象
Engine：跨 Dart 与宿主平台转发
Embedder：平台接入
Plugin Handler：执行原生业务
Response：将结果关联回原始调用
```

---

## 十二、常见面试追问

### 1. Channel 为什么是异步的

因为消息需要跨越 Dart Isolate、Engine 和宿主线程。`invokeMethod()` 返回 Future，本质上通过 Completer 等待原生 reply。但异步并不代表原生业务自动在后台线程执行。

### 2. Channel 如何找到对应原生方法

先通过 Channel Name 找到注册的 Handler；MethodChannel 再从消息中解码出 method 和 arguments，由 Handler 根据 method 分发到具体业务。

### 3. 多个请求如何匹配各自响应

Engine/Embedder 会为需要响应的消息保存响应对象或分配 responseId/replyId。原生返回结果时携带该 ID，Engine 据此找到原调用对应的 Dart 回调。

### 4. 为什么原生 Result 只能调用一次

一次 MethodChannel 调用只对应一个 Future 和一个 reply。重复提交会破坏请求—响应关系，Android 实现也会防止重复回复。

### 5. MethodChannel 是否只能 Flutter 调原生

不是。双方都可以主动调用对方注册的方法，底层都是通过 BinaryMessenger 发送消息。

### 6. Channel 是否线程安全

不能只用“安全”或“不安全”概括。消息通过 Engine 跨线程投递，但 Channel 的注册和调用必须遵守平台线程约束；业务状态也需要自行处理并发、生命周期、请求乱序和重复回调。

### 7. MethodChannel 和 Pigeon 的关系

Pigeon 可以基于 Platform Channel 生成 Dart、Swift、Kotlin 等强类型接口，减少手写方法名、Map 字段和类型转换错误。Channel 是通信基础，Pigeon 是更上层的接口生成与类型约束工具。

---

## 十三、面试口述答案

> Flutter Platform Channel 本质是一套基于异步消息的跨运行时 RPC 机制。MethodChannel、EventChannel 和 BasicMessageChannel 是协议层封装，底层共同依赖 BinaryMessenger。
>
> 以 MethodChannel 为例，Flutter 调用 `invokeMethod` 后，会用 MethodCodec 把方法名和参数编码成 ByteData，再由 BinaryMessenger 通过 `dart:ui` 交给 Flutter Engine。Engine 创建 PlatformMessage，从 Dart 的 UI Task Runner 切换到宿主 Platform Task Runner；Android 通过 FlutterJNI 和 DartMessenger 根据 Channel Name 找到 Handler，iOS 则通过 FlutterBinaryMessenger 分发。原生 MethodChannel 解码出 MethodCall，调用业务 Handler。
>
> 原生执行后通过 `success`、`error` 或 `notImplemented` 将结果编码成 Envelope，并通过 replyId 返回 Engine。Engine 找到这次调用对应的 PlatformMessageResponse，把结果投递回 Dart，完成 Completer，最后 MethodChannel 解码 Envelope，使 `invokeMethod` 返回的 Future 完成。
>
> 三种 Channel 的区别主要在上层语义：BasicMessageChannel 是普通双向消息；MethodChannel 是方法调用和一次响应；EventChannel 通过 listen、cancel 协议把原生持续事件包装成 Dart Broadcast Stream。Channel 有编解码、数据复制和线程切换成本，适合控制信令和状态，不适合传输音视频帧等高频大数据。

---

## 十四、参考资料

- [Flutter Channel 通信原理（上）](https://www.jianshu.com/p/3cee638eda6a)
- [掘金：Flutter Channel 相关文章](https://juejin.cn/post/7034475651792896036)
- [Gityuan：深入理解 Flutter Platform Channel 机制](https://gityuan.com/2019/08/10/flutter_channel/)
- [Flutter 官方 Platform Channel 文档](https://docs.flutter.dev/platform-integration/platform-channels)
- [Flutter Platform Channel API](https://api.flutter.dev/flutter/services/MethodChannel-class.html)
- [Flutter Pigeon](https://docs.flutter.dev/interop/pigeon)

