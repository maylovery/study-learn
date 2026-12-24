# State与状态管理

页面内的交互状态可以由最近的共同祖先持有。跨层共享时，需要明确哪些组件订阅数据，以及谁负责释放资源。

## 如何减少 Widget rebuild 的次数？

先找出哪一小块界面依赖变化的值，再把监听或 `setState` 放到那一层。比如播放进度每秒更新，整页只有时间标签依赖进度，就让标签监听进度，封面、简介和评论列表不必参与这次更新。

```dart
Widget elapsedLabel(ValueListenable<Duration> position) {
  return ValueListenableBuilder<Duration>(
    valueListenable: position,
    builder: (context, elapsed, child) => Text('${elapsed.inSeconds} 秒'),
  );
}
```

对于监听区域内部的固定内容，可通过 builder 的 `child` 参数传入，或使用 `const` 子组件。仅把一段代码拆成返回 Widget 的普通方法，父级执行时仍会调用该方法。可以用 DevTools 的 Track Widget Builds 确认哪些组件重建，再看实际帧耗时；即使重建次数很少，在 `build` 里排序大列表也可能造成卡顿。

## 什么是 InheritedWidget？它的作用是什么？

`InheritedWidget` 让后代通过 `BuildContext` 读取祖先提供的数据并登记依赖，适合主题、语言、计量单位等跨层级配置。祖先提供新的配置后，框架调用 `updateShouldNotify` 判断是否通知依赖者。变化的数据一般由上层 State 或其他状态对象持有。

```dart
class UnitScope extends InheritedWidget {
  const UnitScope({super.key, required this.metric, required super.child});
  final bool metric;

  static bool metricOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UnitScope>();
    return scope!.metric; // 调用者必须位于 UnitScope 下方。
  }

  @override
  bool updateShouldNotify(UnitScope oldWidget) => metric != oldWidget.metric;
}
```

在后代的 `build` 中调用 `UnitScope.metricOf(context)` 就建立了依赖。单位切换时，框架会通知这些后代重新构建。若需要在生命周期方法中根据该值做初始化或响应变化，应使用 `didChangeDependencies`，这样能接收到后续更新。

## 如何减少 Flutter 应用中的内存泄漏？

Dart 的垃圾回收器能回收不可达对象。页面退出后，如果长寿命对象仍引用页面的回调，回调又捕获了 State，整条引用链仍然可达。典型例子是注册到全局通知器的监听、单例保存的页面上下文，以及没有取消的周期定时器。另一个问题是资源释放，页面创建的控制器即使将来可以被回收，也应按其 API 约定及时释放。

```dart
// 位于 State 内；这两个资源均由当前页面创建。
final input = TextEditingController();
Timer? refreshTimer; // Timer 来自 dart:async。

@override
void dispose() {
  refreshTimer?.cancel();
  input.dispose();
  super.dispose();
}
```

向外部对象注册监听的一方应移除自己的监听，控制器则由创建并拥有它的一方释放。异步回调里的 `mounted` 检查只能防止页面退出后更新 UI，无法取消订阅。排查时可反复进入、退出同一页面，在 DevTools Memory 中对比 GC 后的堆快照；如果该 State 的存活数量持续增长，沿 retaining path 找到还在持有它的对象。

延伸阅读：[Provider、Riverpod、Bloc 的思路与选型](../面试题/Flutter面试知识体系/04_状态管理与数据流/03_Provider_Riverpod_Bloc思路与选型.md)
