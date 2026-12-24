# 一帧的产生、VSync 与性能指标

## 一句话结论

VSync 提供显示刷新节奏；Flutter 在需要更新时请求帧，UI 线程完成 Dart 构建、布局、绘制并产出 Scene，Raster 线程完成光栅化和 GPU 提交。60Hz 每帧约 16.67ms，120Hz 约 8.33ms，任一关键阶段超出预算都可能卡顿。

## 1. 为什么需要 VSync

显示器按固定节奏刷新。动画若脱离这个节奏盲目更新，会浪费计算并可能撕裂。Ticker/AnimationController 由帧回调驱动，在显示刷新时计算当前动画值。

VSync 不是“每次都强制 build”；只有存在调度的更新/动画等工作时才需要产生新 Scene。

## 2. 帧流程

```text
输入 / 动画 / 状态变化
  → scheduleFrame
  → 平台 VSync 信号
  → beginFrame：动画、瞬时帧回调
  → drawFrame：build → layout → paint → composite
  → Scene 交给 Engine
  → Raster 线程光栅化
  → GPU 提交并等待显示
```

UI 与 Raster 可流水工作，但持续超出预算仍会积压/丢帧。

## 3. UI 慢与 Raster 慢

UI 线程慢：

- build 内计算/I/O；
- 大范围无效重建；
- 复杂布局、Intrinsic 多遍测量；
- JSON 解析和大列表同步转换。

Raster 慢：

- 复杂绘制、模糊、阴影、裁剪；
- 超大图片解码/上传；
- 过多 Layer 或离屏缓冲；
- GPU fill rate 压力。

两者要看 Timeline/Performance Overlay 分开判断。

## 4. 帧预算

```text
60 Hz  → 1000 / 60  ≈ 16.67 ms
90 Hz  → 1000 / 90  ≈ 11.11 ms
120 Hz → 1000 / 120 ≈ 8.33 ms
```

不能只背 16ms。设备刷新率越高，单帧预算越紧。也不要只看平均值；P90、P99 和 worst frame 更能暴露偶发卡顿。

## 5. Jank 与 shader

Jank 是帧未及时准备造成的可见停顿。Impeller 通过预编译较小的 shader 集合和预建管线状态，目标之一是减少传统运行时 shader 编译卡顿，但业务侧的 UI/Raster 开销仍需优化。

## 6. 测量原则

1. 真机 Profile 模式复现。
2. 用 DevTools Timeline 定位慢帧。
3. 分清 UI、Raster、平台或 I/O。
4. 找具体事件和调用栈。
5. 做单一改动后重复测量。
6. 对关键流程建立基准和 P90/P99 指标。

Debug 模式有断言、JIT 和调试开销，不能用于最终性能结论。

## 7. Scheduler 阶段意识

`addPostFrameCallback` 在当前帧管线结束后执行，适合需要布局结果的一次性逻辑；它不会自动请求下一帧，也不应成为循环业务调度器。

在 build/layout 中直接触发新的 setState 容易产生“构建期间标脏”错误；需要调整时先判断能否通过数据流解决，而不是一律塞到 post frame。

## 8. 高频面试题

### Q1：60fps 为什么是 16.67ms？

一秒 1000ms 除以 60 次刷新。120Hz 则约 8.33ms，因此性能目标应基于设备刷新率。

### Q2：UI 线程不红但仍卡顿，可能是什么？

Raster 阶段复杂、图片上传、平台线程阻塞、外部纹理或系统调度等。需要结合 Timeline 和 Raster 指标定位。

### Q3：addPostFrameCallback 会每帧执行吗？

每次注册只在目标帧结束后回调一次，也不会因为注册本身自动请求新帧。

## 易错点与自测

- 所有设备只按 16ms 预算。
- Debug 模式测性能。
- 只看平均帧耗时。
- UI 卡顿全部归因 GPU。
- [ ] 能画出 VSync 到显示的链路。
- [ ] 能分别列出 UI/Raster 慢的原因。
- [ ] 能设计一次性能排查流程。

## 官方资料

- [Flutter performance profiling](https://docs.flutter.dev/perf/ui-performance)
- [Performance metrics](https://docs.flutter.dev/perf/metrics)

