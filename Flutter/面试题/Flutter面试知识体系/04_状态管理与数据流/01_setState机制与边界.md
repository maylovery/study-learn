# setState 的机制与边界

## 一句话结论

`setState` 用于通知框架“这个 State 的输出可能改变了”：它同步执行回调并把对应 Element 标记为 dirty，随后在构建阶段重新 build 该子树。它适合生命周期局部、规模较小的临时 UI 状态，不适合充当跨页面业务状态仓库。

## 1. 从调用到界面更新

```dart
setState(() {
  count++;
});
```

主线可概括为：

```text
同步修改 State
  → Element.markNeedsBuild
  → dirty Element 被加入构建调度
  → 下一构建阶段调用 build
  → 新旧 Widget 配置匹配
  → 必要时继续 layout / paint
```

`setState` 不会直接执行绘制，也不等于整个 App 都重新渲染。

## 2. 为什么回调不能 async

框架需要明确知道状态修改何时完成；异步回调会返回 Future，使修改边界不清楚。正确写法：

```dart
Future<void> refresh() async {
  setState(() => loading = true);
  try {
    final result = await repository.load();
    if (!mounted) return;
    setState(() => data = result);
  } finally {
    if (mounted) setState(() => loading = false);
  }
}
```

等待期间页面可能被销毁，所以异步间隙后要检查 `mounted`，并尽量取消不再需要的任务。

## 3. 重建边界

`setState` 标记当前 State 对应的 Element；该 State 的 build 返回的子树会参与更新。因此把高频状态放得过高，会扩大重建范围。

```dart
class LikeButton extends StatefulWidget {
  const LikeButton({super.key});
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> {
  bool liked = false;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
      onPressed: () => setState(() => liked = !liked),
    );
  }
}
```

状态只影响按钮，就让 StatefulWidget 边界停在按钮，而不是让整个页面持有它。

## 4. 状态更新原则

- 回调内只放同步、必要的状态修改。
- I/O 和耗时计算放在回调外完成。
- 先判断新旧状态是否真的不同，避免高频无效更新。
- 多个必须原子更新的字段放在同一次 setState。
- build 保持快速、无副作用。

```dart
void updateProgress(double value) {
  final next = value.clamp(0.0, 1.0);
  if (next == progress) return;
  setState(() => progress = next);
}
```

## 5. 适用与不适用场景

适合：展开/收起、选中状态、表单局部输入、当前 Tab、短生命周期加载状态。

考虑独立状态层：跨页面共享、复杂异步状态、多来源组合、持久化、撤销重做、需要独立单元测试、多人协作需要明确事件与状态约束。

不要因为项目用了 Provider/Bloc，就禁止所有 setState；局部 UI 状态仍可用最简单的工具。

## 6. 高频面试题

### Q1：setState 后会立即调用 build 吗？

回调同步执行，但 build 通常由框架加入后续构建调度，并非 setState 内直接完整重建和绘制。

### Q2：为什么 setState 后整个页面看起来都 build？

重建从当前 State 边界开始。如果 State 位于页面根部，其 build 子树都会参与更新。可下沉状态边界、拆组件，或使用更细粒度监听。

### Q3：build 多次是否等于全部重新绘制？

不等于。build 产生新配置，Element/RenderObject 会尽量复用；只有受影响的布局、绘制阶段才继续执行。仍应避免 build 中的昂贵同步工作。

## 易错点与自测

- setState 回调写成 async。
- dispose 后 setState。
- 在 build 中触发 setState 形成循环。
- 高频滚动每个像素重建整页。
- [ ] 能说出 setState 更新链路。
- [ ] 能划分局部状态与应用状态。
- [ ] 能缩小一个计数器的重建边界。

