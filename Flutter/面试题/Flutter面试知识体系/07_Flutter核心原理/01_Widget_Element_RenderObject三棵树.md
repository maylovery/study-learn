# Widget、Element、RenderObject 三棵树

## 一句话结论

Widget 是不可变配置，Element 是配置在树中的持久实例和更新枢纽，RenderObject 负责布局、绘制、命中测试与语义。每个挂载的 Widget 对应 Element，但只有 RenderObjectWidget 对应 RenderObject，所以渲染树是 Element 树的子集。

> 课程对应：day13《Flutter 的 Widget-Element-RenderObject》和 `_08_source_key/01_源码分析.dart`。

## 1. 三者职责

| 对象 | 特征 | 主要职责 |
| --- | --- | --- |
| Widget | 不可变、轻量、可频繁创建 | 描述当前 UI 配置 |
| Element | 持久、关联树位置 | 持有 Widget、协调更新、依赖、生命周期 |
| RenderObject | 持久、可变 | layout、paint、hitTest、semantics |

```text
Widget tree:        MyPage → Center → Padding → Text
Element tree:       ...每个 Widget 都有对应 Element...
RenderObject tree:           RenderPositionedBox → RenderPadding → RenderParagraph
```

`MyPage` 等组合 Widget 不一定直接创建 RenderObject，它们不断 build，直到落到 RenderObjectWidget。

## 2. 创建链路

```text
Widget.createElement
  → Element.mount
  → ComponentElement.build（组合型 Widget）
  → 子 Widget 继续展开
  → RenderObjectElement
  → RenderObjectWidget.createRenderObject
```

- StatelessWidget → StatelessElement。
- StatefulWidget → StatefulElement，并由它调用 createState。
- RenderObjectWidget → RenderObjectElement，并创建/更新 RenderObject。

BuildContext 是 Element 对外实现的接口，因此表示 Widget 在树中的位置。

## 3. 更新与复用

核心判断：

```dart
oldWidget.runtimeType == newWidget.runtimeType &&
oldWidget.key == newWidget.key
```

满足 `Widget.canUpdate` 时，复用原 Element，只把它的 widget 更新为新配置；RenderObject 通常也继续复用并更新属性。否则旧 Element 子树卸载，新建节点。

这解释了：

- Widget 频繁创建通常不等于底层对象全部重建；
- StatefulWidget 配置更新时 State 可以保留；
- 列表重排需要稳定 Key 维持业务身份。

## 4. StatefulWidget 与 State

StatefulElement 同时关联当前 StatefulWidget 和 State：

```text
StatefulElement
  ├── widget → 当前配置
  └── state  → 跨配置更新保留的可变状态
```

父组件提供同类型同 Key 的新 Widget 后，StatefulElement 更新 `state.widget` 并调用 `didUpdateWidget`，而不是重新 createState。

## 5. 为什么要分开三棵树

- Widget 层强调声明式组合，可以轻量重建。
- Element 保存树位置、状态和依赖，避免配置变化时丢失身份。
- RenderObject 专注高性能布局绘制，只保留真正参与渲染的节点。
- 布局变化无需遍历大量纯组合 Widget 节点。

## 6. 高频面试题

### Q1：Widget 是视图吗？

更准确地说，Widget 是 UI 的不可变配置；Element 表示其挂载实例，RenderObject 承担实际布局和绘制工作。

### Q2：BuildContext 是什么？

BuildContext 是 Element 的接口，代表当前节点在树中的位置，因此祖先查找和依赖关系都与具体 Context 所在位置有关。

### Q3：Container 对应哪个 RenderObject？

不能简单一一对应。Container 是组合型便利 Widget，会根据参数组合 Align、Padding、DecoratedBox、ConstrainedBox 等，最终可能产生多个或不同 RenderObject。

### Q4：三棵树节点数相同吗？

Widget 与挂载的 Element 通常一一对应；RenderObject 只对应 RenderObjectElement，因此数量通常更少。

## 易错点与自测

- 把 Widget 当成最终绘制对象。
- 认为每次 build 都重建全部 Element/RenderObject。
- 认为每个 Widget 都有 RenderObject。
- 忽略 Key 对 Element 复用的影响。
- [ ] 能画出三棵树关系。
- [ ] 能从 createElement 讲到 createRenderObject。
- [ ] 能解释 StatefulWidget 更新后 State 为何保留。

## 关联课程与官方资料

- 小马哥：`day13/document/Flutter的Widget-Element-RenderObject.htm`
- [Flutter architectural overview](https://docs.flutter.dev/resources/architectural-overview)

