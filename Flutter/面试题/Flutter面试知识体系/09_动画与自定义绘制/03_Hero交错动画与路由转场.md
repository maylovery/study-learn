# Hero、交错动画与路由转场

## 一句话结论

Hero 负责两个 Route 间同一视觉元素的共享元素过渡；交错动画用一个 Controller 配合多个 Interval 编排时间片；路由转场使用 route 的 primary/secondary Animation 描述新旧页面关系。三者都建立在 Animation 组合之上。

> 课程对应：day16 `main.dart` 用 Hero 展示网格图片到详情页，并用 PageRouteBuilder + FadeTransition 定制页面转场；`04_staggered_animation.dart` 演示多属性同时变化。

## 1. Hero 的工作过程

两个 Route 中具有相同 tag 的 Hero 会被 HeroController 配对：

```text
源 Route Hero
  → push/pop 开始
  → Hero 临时进入 Navigator 的 Overlay 飞行
  → 位置和尺寸在两端矩形间插值
  → 到达目标 Route Hero
```

基本用法：

```dart
// 列表页
Hero(
  tag: 'photo-$id',
  child: Image.network(url, fit: BoxFit.cover),
)

// 详情页
Hero(
  tag: 'photo-$id',
  child: Image.network(url),
)
```

同一个 Route 子树内 tag 必须唯一。tag 应表达稳定业务身份，不能使用会随重建变化的随机值。

## 2. Hero 常见问题

- 两端 Hero 首帧必须能找到并参与布局，否则无法正确配对；
- 两端 child 差异太大时，飞行中可能跳变，可用 `flightShuttleBuilder` 自定义；
- `placeholderBuilder` 可控制 Hero 离开原位置后的占位；
- 嵌套 Navigator 时 HeroController 的作用域会影响配对；
- 文本、主题或 MediaQuery 差异可能造成飞行过程视觉突变；
- tag 冲突常见于列表复制、分页数据或占位图。

Hero 是路由间共享元素动画，不是普通页面内位移动画。

## 3. 自定义路由转场

```dart
Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (context, animation, secondaryAnimation) {
      return const DetailPage();
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final offset = Tween(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic));

      return SlideTransition(
        position: animation.drive(offset),
        child: child,
      );
    },
  ),
);
```

课程把 `FadeTransition` 放在 `pageBuilder` 中也能得到效果，但职责更清晰的方式是：pageBuilder 只构建页面，transitionsBuilder 负责转场。

## 4. primary 与 secondary Animation

- `animation`：当前 Route 自己进入时从 0→1，退出时从 1→0；
- `secondaryAnimation`：上方新 Route push 进来时，当前 Route 可据此做伴随动画。

因此可以让新页面滑入，同时让旧页面轻微缩小或位移。还要考虑 `reverseTransitionDuration` 和 pop 的反向效果。

使用 Router/Navigator 2.0 时，自定义 `Page.createRoute` 或路由框架提供的 CustomTransitionPage，本质仍是创建 Route 和使用这两条 Animation。

## 5. 交错动画

交错动画不是启动多个 Timer，而是用一个 0～1 的总时间轴切分区间：

```text
Controller: 0.0 ───────────────────────────── 1.0
opacity:    [0.00 ─ 0.20]
move:              [0.15 ───── 0.60]
rotate:                         [0.50 ───── 1.00]
```

```dart
final opacity = Tween(begin: 0.0, end: 1.0).animate(
  CurvedAnimation(
    parent: controller,
    curve: const Interval(0.0, 0.2, curve: Curves.easeIn),
  ),
);

final offset = Tween<Offset>(
  begin: const Offset(0, 0.3),
  end: Offset.zero,
).animate(
  CurvedAnimation(
    parent: controller,
    curve: const Interval(0.15, 0.6, curve: Curves.easeOut),
  ),
);
```

Interval 可以顺序、重叠或留空。一个 Controller 统一控制暂停、反向和进度，也保证各属性时间关系稳定。

课程的 `04_staggered_animation.dart` 为多个属性都直接连接整个 Controller，严格说是“并行动画”；只有为不同属性配置不同 Interval，才体现真正的 staggered 时间编排。

## 6. 列表交错入场

多个列表项依次出现时，可根据 index 计算 Interval，但要注意：

- 将 Interval 裁剪到 0～1；
- 大列表不能让所有 item 同时常驻和动画；
- 滚出屏幕后是否重播要由产品语义决定；
- 避免每个 item 都创建无限重复的 Controller；
- 无障碍“减少动态效果”需求应提供简化或关闭策略。

如果元素动态插入/删除，可评估 AnimatedList、AnimatedGrid 或动画列表库，不必手写全局时间轴。

## 7. 转场性能

- 优先动画 transform、opacity 等不频繁改变布局的属性；
- 复杂 Hero 内容可用轻量 flightShuttle；
- 图片先缓存或固定占位尺寸，避免飞行中解码和布局跳动；
- 避免转场期间大量 `saveLayer`、模糊和全屏透明叠加；
- 使用 profile/release 真机查看 UI、raster 和 shader/图片解码开销。

## 8. 高频面试题

### Q1：Hero 为什么要求 tag 相同？

HeroController 用 tag 在前后 Route 中匹配同一个视觉实体，随后将飞行元素放入 Overlay，并在起止布局矩形之间做插值。

### Q2：交错动画需要多个 Controller 吗？

通常不需要。一个 Controller 表示总时间轴，每个属性通过 Interval 选取自己的有效区间，更容易统一控制和保持同步。

### Q3：PageRouteBuilder 的两个 animation 有何区别？

primary animation 描述当前 Route 自身进出；secondary animation 描述另一个 Route 覆盖当前 Route 的过程，可驱动旧页面伴随动画。

### Q4：课程多属性动画为什么不算严格交错？

它们都使用 Controller 的完整 0～1 区间，同时开始并同时结束。交错动画需要通过 Interval 等方式让属性的时间片错开或重叠。

## 易错点与自测

- 同一页面出现重复 Hero tag。
- 把页面构建和转场全部塞进 pageBuilder。
- 每个动画属性各建一个 Controller，难以同步。
- 列表交错动画无上限创建 Controller。
- [ ] 能讲出 Hero 从 Route 到 Overlay 再到目标的过程。
- [ ] 能解释 primary/secondary animation。
- [ ] 能用一条 0～1 时间轴设计三个 Interval。

## 关联课程与官方资料

- 小马哥：`day16/.../_12_animation/main.dart`、`04_staggered_animation.dart`
- [Introduction to animations](https://docs.flutter.dev/ui/animations)
- [Staggered animations](https://docs.flutter.dev/ui/animations/staggered-animations)
- [Animate a page route transition](https://docs.flutter.dev/cookbook/animation/page-route-animation)
