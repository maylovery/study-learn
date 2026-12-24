# AnimationController、Ticker 与生命周期

## 一句话结论

AnimationController 用 Ticker 在有效帧回调中根据“经过时间”计算动画值；vsync 让不可见子树中的 Ticker 静默，减少无效刷新。Controller 必须和 State 生命周期同步创建、更新与 dispose。

> 课程对应：day16 `01_animation_basic.dart` 使用 `SingleTickerProviderStateMixin` 创建 Controller，监听 value/status，并在 dispose 中释放。

## 1. Ticker 不是定时器

Ticker 在 Scheduler 的帧回调中收到时间戳。Controller 根据开始时间、当前时间和 Simulation 算出这一帧的值：

```text
Engine 发出 VSync
  → Scheduler 开始一帧
  → Ticker 收到 elapsed time
  → AnimationController 计算 value/status
  → 通知 listener
  → build / layout / paint（按实际脏标记执行）
```

动画不是“每 16 ms 自增一次固定步长”。设备丢帧后，下一帧会根据真实经过时间跳到正确进度，因此时长基本保持一致，而不是慢动作播放所有缺失帧。

## 2. vsync 的作用

`vsync` 接收 TickerProvider，常由 State 混入以下之一：

- `SingleTickerProviderStateMixin`：该 State 生命周期内只创建一个 Ticker；
- `TickerProviderStateMixin`：需要多个 Controller/Ticker。

当子树被 `TickerMode` 禁用时，由 Provider 创建的 Ticker 会静默，不再产生逐帧通知，但时间仍会流逝；恢复后 Controller 会反映正确的时间进度。

vsync 的核心不是“强制锁定 60 FPS”，而是让动画跟框架调度和界面可见性协作。

## 3. Controller 的 value 与 status

默认 value 范围是 0.0～1.0，状态有：

| 状态 | 含义 |
| --- | --- |
| dismissed | 位于起点 |
| forward | 正向运行 |
| reverse | 反向运行 |
| completed | 位于终点 |

常用控制方法：

```text
forward / reverse / toggle
stop / reset
repeat(reverse: true)
animateTo / animateBack
fling / animateWith
```

`isAnimating` 表示当前是否运行；不能仅根据 status 猜测是否暂停，因为 stop 后 status 可能仍保留之前方向。

## 4. 正确生命周期

```dart
class DemoState extends State<Demo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didUpdateWidget(covariant Demo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
```

不要在 build 中创建 Controller；build 可执行很多次，会产生新的 Ticker 和状态错乱。若动画依赖父组件参数，应在 `didUpdateWidget` 同步可变配置。

## 5. 监听器的管理

`addListener` 用于值变化，`addStatusListener` 用于状态变化。若监听器不是随 Controller 一起销毁，或在 `didUpdateWidget` 更换了外部 Animation/Listenable，则必须移除旧监听再订阅新对象。

课程通过 status listener 在 completed 时 reverse、dismissed 时 forward；现代代码也可直接：

```dart
_controller.repeat(reverse: true);
```

如果 status listener 内每次到边界又启动动画，要确保页面离开时 Controller 被 dispose，避免持续消耗资源。

## 6. TickerFuture 与取消

`forward()`、`reverse()` 等返回 `TickerFuture`：

```dart
try {
  await _controller.forward().orCancel;
  await saveResult();
} on TickerCanceled {
  // Controller dispose 或动画被新的动作取消。
}
```

普通 TickerFuture 被取消后不会正常完成；需要显式感知取消时使用 `.orCancel`。这对串行动画和离开页面时终止业务流程很重要。

## 7. Animation 与 Animatable 的组合

```dart
final curved = CurvedAnimation(
  parent: _controller,
  curve: Curves.easeInOut,
  reverseCurve: Curves.easeOut,
);

final color = ColorTween(
  begin: Colors.blue,
  end: Colors.red,
).animate(curved);
```

多个 Animation 可以由同一个 Controller 驱动。不要为每个属性都创建 Controller；只有时间轴或控制行为真正独立时才需要多个 Controller。

## 8. 与 App 生命周期的关系

TickerMode 主要反映 Widget 子树是否启用动画，不等同于完整的 AppLifecycleState。视频、计时、网络等业务应另外监听应用前后台；不要误以为 vsync 会替你暂停所有后台工作。

如果 Flutter UI 被原生导航移除但 Widget 树和 Engine 仍存活，dispose 也未必立即发生。Add-to-App 项目应由宿主和 Dart 共同定义 Engine、页面及动画暂停策略。

## 9. 高频面试题

### Q1：Ticker 和 Timer 有什么区别？

Ticker 跟随 Flutter 帧调度，以帧时间戳驱动 UI 动画；Timer 只是在事件循环中按时间调度任务，不保证与屏幕刷新同步。

### Q2：vsync 为什么能省资源？

TickerProvider 会与 TickerMode 协作，在对应子树不可见或被禁用时让 Ticker 静默，避免无意义的逐帧回调。

### Q3：一个 State 该选哪个 TickerProvider mixin？

只创建一个 Controller/Ticker 用 SingleTickerProviderStateMixin；需要多个时用 TickerProviderStateMixin。这里指整个 State 生命周期内的创建数量，不只是“同时活跃数量”。

### Q4：为什么必须 dispose Controller？

Controller 持有 Ticker 和监听关系，不释放可能在 State 销毁后继续调度、泄漏资源，并触发 active ticker 的框架错误。

## 易错点与自测

- 把 Ticker 当成固定 16 ms 的 Timer。
- 在 build 中创建 AnimationController。
- 多属性联动却创建多个无必要的 Controller。
- 忘记处理父组件传入 duration 的变化。
- [ ] 能画出 VSync 到 Controller listener 的链路。
- [ ] 能解释 TickerMode 与 AppLifecycleState 的区别。
- [ ] 能正确处理 TickerFuture 的取消。

## 关联课程与官方资料

- 小马哥：`day16/.../_12_animation/01_animation_basic.dart`
- [AnimationController API](https://api.flutter.dev/flutter/animation/AnimationController-class.html)
- [Animations API overview](https://docs.flutter.dev/ui/animations/overview)
- [TickerProviderStateMixin dispose](https://api.flutter.dev/flutter/widgets/TickerProviderStateMixin/dispose.html)
