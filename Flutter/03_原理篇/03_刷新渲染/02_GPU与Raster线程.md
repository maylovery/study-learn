# GPU与Raster线程

区分引擎的 raster 工作与 GPU 执行。以静态图表叠加动态光标为例，观察独立图层何时减少重复绘制。

## 如何使用 RepaintBoundary 优化界面重绘性能？

设想一张走势图，底图有几千个数据点，上面叠着跟随手指移动的十字线。如果两者共用绘制层，移动十字线可能让底图反复记录相同的绘制指令。把稳定的底图包进 `RepaintBoundary`，框架就可以保留其独立图层，在十字线变化时复用底图的绘制结果。

```dart
// 放在有确定宽高的图表区域中，两个 painter 分别负责底图和十字线。
Stack(
  fit: StackFit.expand,
  children: [
    RepaintBoundary(child: CustomPaint(painter: chartPainter)),
    CustomPaint(painter: crosshairPainter),
  ],
)
```

边界隔离的是 paint 阶段。它不会拦截 `build` 或布局，也不保证引擎一定缓存位图。底图本身每帧都变化时，新增图层还会占用资源。可以先用重绘高亮观察拖动时底图是否跟着闪，再在真机 profile 模式下重复同一段拖动，对比 DevTools 帧时间。

延伸阅读：[build、layout、paint 与 compositing](../../面试题/Flutter面试知识体系/07_Flutter核心原理/02_构建布局绘制与合成.md)
