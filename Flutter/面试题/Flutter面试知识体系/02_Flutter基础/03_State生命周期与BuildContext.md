# State 生命周期与 BuildContext

## 一句话结论

State 从 `createState` 开始，经 `initState`、依赖建立、反复 build、配置更新，最终 `dispose`；BuildContext 本质上是 Element 对外暴露的接口，表示当前 Widget 在树中的位置，而不是全局环境对象。

> 课程对应：`_03_basic_widgets/01_生命周期细节.dart`。

---

## 1. 生命周期主线

```text
createState
  → initState
  → didChangeDependencies
  → build（可能多次）
  → didUpdateWidget → build（配置更新时）
  → deactivate（暂时从树移除）
  → dispose（永久结束）
```

热重载时还可能调用 `reassemble`，它主要用于开发阶段，不应承载正式业务逻辑。

---

## 2. 各回调职责

### `createState`

由 StatefulWidget 创建 State。一个 StatefulWidget 配置如果在不同位置多次插入树，可能对应多个 State。

### `initState`

只对这个 State 调用一次，适合：

- 创建 Controller；
- 订阅由构造参数提供的 Listenable/Stream；
- 发起一次初始化动作；
- 初始化依赖 `widget` 的字段。

```dart
@override
void initState() {
  super.initState();
  controller = TextEditingController(text: widget.initialText);
  widget.notifier.addListener(_onChanged);
}
```

不应在此使用会建立 InheritedWidget 依赖的监听式 API；这类逻辑放 `didChangeDependencies`。

### `didChangeDependencies`

在 `initState` 后调用；当此 Element 依赖的 InheritedWidget 更新时还会再次调用。

适合响应 Theme、Localizations 或自定义 InheritedWidget 等依赖变化，但要防止重复执行昂贵工作。

### `build`

描述当前 UI。可能因 `setState`、父配置更新、依赖变化等频繁执行，应快速且无副作用。

### `didUpdateWidget`

同一位置的新旧 Widget 具有相同 `runtimeType` 和 `key` 时，Element/State 被复用，框架更新 `widget` 后调用此方法。

```dart
@override
void didUpdateWidget(covariant UserPanel oldWidget) {
  super.didUpdateWidget(oldWidget);
  if (oldWidget.notifier != widget.notifier) {
    oldWidget.notifier.removeListener(_onChanged);
    widget.notifier.addListener(_onChanged);
  }
}
```

该方法之后框架一定会 build，通常无需额外调用 `setState`。

### `deactivate`

State 暂时从树移除。它可能在同一帧被重新插入其他位置，例如 GlobalKey 移动子树，因此一般不要在这里释放最终资源。

### `dispose`

生命周期终点，之后 `mounted == false`，不能再 `setState`。在这里取消监听、关闭控制器、Timer 和订阅。

---

## 3. 订阅的完整模式

```dart
class MessageView extends StatefulWidget {
  const MessageView({required this.source, super.key});
  final ValueListenable<String> source;

  @override
  State<MessageView> createState() => _MessageViewState();
}

class _MessageViewState extends State<MessageView> {
  void _listener() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.source.addListener(_listener);
  }

  @override
  void didUpdateWidget(covariant MessageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      oldWidget.source.removeListener(_listener);
      widget.source.addListener(_listener);
    }
  }

  @override
  void dispose() {
    widget.source.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(widget.source.value);
}
```

口诀：`initState` 订阅，`didUpdateWidget` 换源，`dispose` 取消。

---

## 4. BuildContext 是什么

每个 Widget 被挂入树后对应一个 Element；Element 实现 BuildContext 接口。因此 Context 表示当前节点在树中的位置。

它用于：

- 向祖先查找 Theme、MediaQuery、Navigator；
- 建立 InheritedWidget 依赖；
- 查找 RenderObject；
- 显示依赖当前树位置的路由、弹层或提示。

Context 不等于 Widget，也不是到处复用的全局句柄。

---

## 5. Context 的作用域陷阱

Context 只能查找它上方已有的祖先：

```dart
Scaffold(
  body: Builder(
    builder: (innerContext) {
      return FilledButton(
        onPressed: () {
          ScaffoldMessenger.of(innerContext).showSnackBar(
            const SnackBar(content: Text('完成')),
          );
        },
        child: const Text('提示'),
      );
    },
  ),
)
```

`Builder` 创建更内层的 Context，让查找从 Scaffold 下方开始。很多 “找不到 Navigator/Scaffold/Provider” 问题都是 Context 层级不对。

---

## 6. 异步间隙与 `mounted`

```dart
Future<void> submit() async {
  await repository.save();
  if (!mounted) return;
  Navigator.of(context).pop();
}
```

异步等待期间页面可能被移除。恢复后使用 State 或 Context 前应确认仍挂载。对局部 context 也可检查 `context.mounted`。

更根本的方案是取消无用任务，并避免让页面对象承担过长生命周期工作。

---

## 7. 高频面试题

### Q1：`initState` 中能访问 `context` 吗？

State 此时已经关联 Context，但不应调用需要建立 InheritedWidget 依赖的监听式查找。依赖初始化应放 `didChangeDependencies`；一次性、不建立依赖的操作需要结合具体 API 判断。

### Q2：`didUpdateWidget` 什么时候调用？

父节点提供了新的 Widget 配置，并且新旧 Widget 的 runtimeType 和 key 可更新同一个 Element 时调用。State 被保留，`widget` 指向新配置。

### Q3：`deactivate` 与 `dispose` 的区别？

deactivate 表示暂时移出树，仍可能在同一帧重新插入；dispose 表示生命周期永久结束，需要最终释放资源。

### Q4：BuildContext 为什么不能跨异步随便使用？

Context 对应树中位置，等待期间该节点可能已经卸载。恢复后应检查 mounted，或重新设计任务和导航的所有权。

## 8. 易错点与自测

- 在 build 中创建 Controller 或订阅。
- 只在 initState 订阅，参数换源时忘记 didUpdateWidget。
- 在 deactivate 中提前释放最终资源。
- dispose 后调用 setState。
- 使用祖先层级不正确的 Context。

- [ ] 能完整说出 State 生命周期主线。
- [ ] 能写出订阅、换源、取消的标准模式。
- [ ] 能解释 BuildContext 与 Element 的关系。
- [ ] 能诊断一次 Context 层级问题。

## 关联课程与官方资料

- 小马哥：`_03_basic_widgets/01_生命周期细节.dart`
- [State lifecycle](https://api.flutter.dev/flutter/widgets/State-class.html)
- [didUpdateWidget](https://api.flutter.dev/flutter/widgets/State/didUpdateWidget.html)

