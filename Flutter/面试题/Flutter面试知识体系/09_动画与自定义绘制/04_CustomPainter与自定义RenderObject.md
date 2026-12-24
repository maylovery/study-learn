# CustomPainter 与自定义 RenderObject

## 一句话结论

CustomPainter 适合在已有布局尺寸内自定义 Canvas 绘制；自定义 RenderObject 则能介入约束、布局、绘制、命中测试和语义。前者能解决时不要直接下沉 RenderObject，后者适合全新布局协议或极致复用与性能控制。

> 课程关联：day13 的 Widget-Element-RenderObject 三棵树和渲染流程。本篇属于课程原理的工程扩展，课程中没有独立 CustomPainter 案例。

## 1. 两者位于哪一层

```text
CustomPaint Widget
  → RenderCustomPaint
  → 调用 CustomPainter.paint(Canvas, Size)

自定义 RenderObjectWidget
  → 自定义 RenderObjectElement
  → 自定义 RenderObject
      ├── performLayout
      ├── paint
      ├── hitTest
      └── semantics
```

CustomPainter 是绘制委托，不负责决定自己的布局尺寸；CustomPaint 的尺寸仍由 Flutter 约束布局规则确定。

## 2. CustomPainter 基本实现

```dart
class ProgressPainter extends CustomPainter {
  const ProgressPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = Colors.blue;

    final rect = Offset.zero & size;
    canvas.drawArc(
      rect.deflate(8),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant ProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
```

```dart
CustomPaint(
  size: const Size.square(120),
  painter: ProgressPainter(progress),
)
```

`painter` 在 child 后面绘制背景，`foregroundPainter` 在 child 前面绘制。

## 3. Canvas 状态与坐标

`paint` 收到的坐标原点通常是当前绘制区域左上角。Canvas 是有状态的：translate、rotate、scale、clip 会影响后续绘制，成对使用 save/restore 控制作用域。

```dart
canvas.save();
canvas.translate(size.width / 2, size.height / 2);
canvas.rotate(angle);
canvas.drawRect(rect, paint);
canvas.restore();
```

Flutter 会尽量复用 Canvas，错误的混合模式可能影响同一 Canvas 上的其他内容。需要隔离图层时才考虑 `saveLayer`；它会分配离屏缓冲并切换渲染目标，通常比 `save` 昂贵。

## 4. shouldRepaint 的意义

提供同类型的新 Painter 时，RenderCustomPaint 调用 `shouldRepaint(oldDelegate)` 判断内容是否变化：

- 比较所有会影响绘制结果的不可变字段；
- 不要无条件返回 true；
- 也不要字段变化后仍返回 false；
- 它是避免不必要重绘的提示，但祖先重绘等原因仍可能触发 paint。

`RepaintBoundary` 用于隔离重绘范围和生成独立合成缓存，但不是越多越好；边界也有 layer 与内存成本，应结合重绘频率和 DevTools 验证。

## 5. 动画直接驱动重绘

把 Animation 传给 `CustomPainter(repaint: animation)`，可以让 RenderCustomPaint 直接监听并标记重绘，避免动画每一帧先经过 Widget build：

```dart
class SpinnerPainter extends CustomPainter {
  SpinnerPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    // 使用 animation.value 绘制
  }

  @override
  bool shouldRepaint(covariant SpinnerPainter oldDelegate) => false;
}
```

这只省去 build，不代表 paint 免费；复杂路径、阴影、模糊和大面积重绘仍可能成为 raster 瓶颈。

## 6. 命中测试与语义

Canvas 画出的图形不是一组 Widget，框架不会自动知道每个扇区、节点或按钮的语义。

CustomPainter 可覆盖：

- `hitTest`：判断坐标是否命中绘制内容；
- `semanticsBuilder`：为视觉区域构建语义节点；
- `shouldRebuildSemantics`：判断语义是否变化。

复杂图表若只绘制像素而没有 semantics，读屏用户将无法理解和操作。交互式图形还要把全局触点转换到本地坐标，再进行几何命中计算。

## 7. 何时自定义 RenderObject

以下需求才值得考虑：

- Flutter 现有 Row/Column/Stack/Flow 等无法表达的新布局算法；
- 子节点尺寸和位置需要紧密的单遍计算；
- 需要直接控制 layout、paint、hitTest、semantics；
- 高频核心组件中，组合 Widget 的中间层产生了经测量确认的成本。

自定义单子节点 RenderObject 通常由 `SingleChildRenderObjectWidget` 暴露：

```dart
class GapWidget extends SingleChildRenderObjectWidget {
  const GapWidget({super.key, required this.gap, super.child});
  final double gap;

  @override
  RenderGap createRenderObject(BuildContext context) => RenderGap(gap);

  @override
  void updateRenderObject(BuildContext context, RenderGap renderObject) {
    renderObject.gap = gap;
  }
}
```

RenderObject 的属性 setter 必须在值变化时调用正确的脏标记：

```text
影响尺寸或位置 → markNeedsLayout()
只影响像素外观 → markNeedsPaint()
影响无障碍信息 → markNeedsSemanticsUpdate()
```

## 8. 自定义 RenderBox 的核心职责

`performLayout` 必须遵守父传子 constraints、子回 size：

```dart
@override
void performLayout() {
  child?.layout(innerConstraints, parentUsesSize: true);
  size = constraints.constrain(computedSize);
}
```

随后在 paint 中用 Offset 绘制 child，并在 hitTestChildren 中按相同布局偏移做命中。布局、绘制和命中使用的坐标必须一致，否则会出现“看得见但点不到”。

多子节点还需定义 ParentData，管理 sibling 链和每个 child 的 offset。此层代码错误影响大，应配合布局测试、golden test 和语义测试。

## 9. 高频面试题

### Q1：CustomPainter 会参与布局吗？

Painter 本身不决定布局，只在 CustomPaint 已获得的 Size 内绘制。需要决定自身或子节点尺寸时，应使用布局 Widget 或 RenderObject。

### Q2：shouldRepaint 返回 false 就永不重绘吗？

不是。它只用于新旧同类型 delegate 替换时的判断；祖先重绘、尺寸变化或 repaint Listenable 等仍可能触发绘制。

### Q3：为什么 repaint 参数比每帧 setState 更高效？

Listenable 可直接让 RenderCustomPaint 标记 paint dirty，跳过不必要的 Widget build 和 layout；但绘制本身的工作量不会消失。

### Q4：什么时候需要 markNeedsLayout 而不是 markNeedsPaint？

属性会改变当前节点尺寸、子节点约束或位置时需要 layout；只改变颜色、线宽等像素外观时通常只需 paint。

## 易错点与自测

- 在 paint 中创建大量可复用对象或做重型计算。
- shouldRepaint 永远返回 true。
- 滥用 saveLayer、全屏透明和复杂裁剪。
- 只画图形，不实现交互命中和无障碍语义。
- RenderObject setter 使用错误的 markNeeds 方法。
- [ ] 能解释 CustomPainter 为什么不负责布局。
- [ ] 能说清 repaint Listenable 的更新链路。
- [ ] 能描述自定义 RenderObject 的布局、绘制、命中职责。

## 关联课程与官方资料

- 小马哥：`day13/document/Flutter的Widget-Element-RenderObject.htm`
- [CustomPainter API](https://api.flutter.dev/flutter/rendering/CustomPainter-class.html)
- [CustomPaint API](https://api.flutter.dev/flutter/widgets/CustomPaint-class.html)
- [Performance best practices](https://docs.flutter.dev/perf/best-practices)
