# Flutter 约束布局模型

## 一句话结论

Flutter Box 布局遵循：**约束向下传递，尺寸向上返回，父节点决定位置。** 子节点不能随意选择尺寸，只能在父节点给出的最小/最大宽高范围内确定大小。

## 1. BoxConstraints

```text
minWidth ≤ width ≤ maxWidth
minHeight ≤ height ≤ maxHeight
```

- 紧约束：最小值等于最大值，只允许一个尺寸。
- 松约束：最小值通常为 0，允许子节点在最大值内选择。
- 无界约束：某方向最大值为 infinity，常出现在滚动主轴。

## 2. 一次布局过程

```text
父 RenderObject 给子节点 constraints
  → 子节点递归布局子树
  → 子节点选择满足约束的 size
  → size 返回父节点
  → 父节点设置 child offset
```

这是高效的一遍布局模型。Widget 本身不执行最终布局，实际工作主要由 RenderObject 完成。

## 3. 为什么 width/height 不一定生效

```dart
const SizedBox(
  width: 100,
  height: 100,
  child: ColoredBox(color: Colors.red),
)
```

`100×100` 是在父约束允许范围内的要求。若屏幕根节点强制子节点铺满，直接放置的尺寸可能被覆盖；包在 Center 中后，Center 给子节点松约束，100×100 才能成立。

## 4. 常见错误

### RenderFlex overflow

Row 的非 flex 子节点可能按自身所需宽度布局，总宽超出屏幕后溢出。根据语义选择：

- `Expanded`：占用分配到的剩余空间；
- `Flexible`：允许收缩；
- `Wrap`：需要换行；
- 水平滚动：内容本就应超出视口。

### Unbounded height

```dart
Column(
  children: [
    Expanded(child: ListView.builder(itemBuilder: ...)),
  ],
)
```

Column 中的列表需要得到明确的剩余高度，通常用 Expanded。反过来，在垂直滚动区域内的 Column 使用 Expanded，会因为主轴无界而报错。

### 嵌套滚动列表

`shrinkWrap: true` 会让列表测量内容来决定自身尺寸，适合少量内容，不是无限列表的通用修复；大量数据会增加布局成本。优先考虑统一成一个 CustomScrollView。

## 5. LayoutBuilder 与 MediaQuery

```dart
LayoutBuilder(
  builder: (context, constraints) {
    return constraints.maxWidth >= 600
        ? const TabletLayout()
        : const PhoneLayout();
  },
)
```

- LayoutBuilder：根据当前父节点提供的局部约束布局。
- MediaQuery：读取窗口尺寸、系统边距、文字缩放等环境信息。

响应式组件优先依据可用约束，而不应处处读取整个屏幕宽度。

## 6. 高频面试题

### Q1：Flutter 布局为什么不是子节点决定位置？

子节点只返回满足约束的尺寸；父节点掌握多个子节点和对齐规则，因此由父节点设置各子节点位置。

### Q2：Expanded 与 SizedBox 谁生效？

Expanded 让 Flex 给子节点紧约束时，内部 SizedBox 不能突破分配尺寸；父约束优先。

### Q3：为什么 ListView 放 Column 会报无限高度？

ListView 希望占满可用视口，但 Column 可能没有给它明确的主轴上限。使用 Expanded/SizedBox 提供界限，或重构为统一 Sliver 滚动。

## 易错点与自测

- 把期望尺寸当成绝对尺寸。
- 用 shrinkWrap 修复所有嵌套列表。
- 在无界主轴里使用 Expanded。
- 用屏幕宽度代替局部约束做组件响应式。
- [ ] 能背出并解释三条布局规则。
- [ ] 能诊断 overflow 和 unbounded 错误。
- [ ] 能区分 tight、loose、unbounded。

## 官方资料

- [Understanding constraints](https://docs.flutter.dev/ui/layout/constraints)

