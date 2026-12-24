# ListView、GridView、CustomScrollView 与 Sliver

## 一句话结论

ListView 和 GridView 是常用滚动视图；大量数据应使用 builder 懒构建。CustomScrollView 通过多个 Sliver 在同一滚动坐标系中组合伸缩头部、列表和网格，避免嵌套滚动带来的约束与手势问题。

## 1. ListView

```dart
ListView.separated(
  itemCount: items.length,
  itemBuilder: (context, index) => ItemTile(
    key: ValueKey(items[index].id),
    item: items[index],
  ),
  separatorBuilder: (_, __) => const Divider(height: 1),
)
```

- 默认构造：立即提供 children，适合少量固定内容。
- builder：按需构建，适合大量或动态数据。
- separated：在懒构建基础上插入分隔项。
- `itemExtent`、`prototypeItem`：高度固定/可预测时帮助滚动估算。

## 2. GridView

```dart
GridView.builder(
  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 1.2,
  ),
  itemCount: items.length,
  itemBuilder: (_, index) => ProductCard(item: items[index]),
)
```

- FixedCrossAxisCount：固定列数。
- MaxCrossAxisExtent：限制单元格交叉轴最大尺寸，列数随宽度变化，更适合响应式。

## 3. Sliver 是什么

Sliver 是可滚动区域的一段布局协议组件，不是单指“银色组件”。它根据当前视口和滚动位置只布局需要的部分。

```dart
CustomScrollView(slivers: [
  const SliverAppBar(
    pinned: true,
    expandedHeight: 240,
    flexibleSpace: FlexibleSpaceBar(title: Text('电影')),
  ),
  SliverGrid(
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
    ),
    delegate: SliverChildBuilderDelegate(
      (context, index) => ProductCard(item: items[index]),
      childCount: items.length,
    ),
  ),
  SliverList.builder(
    itemCount: reviews.length,
    itemBuilder: (_, index) => ReviewTile(review: reviews[index]),
  ),
])
```

普通 Box Widget 放入 slivers 时使用 `SliverToBoxAdapter`；多个固定 Box 可使用 `SliverList` 统一表达。

## 4. 为什么用 CustomScrollView

```text
一个 ScrollPosition
  ├── SliverAppBar
  ├── SliverGrid
  ├── SliverList
  └── SliverToBoxAdapter
```

所有片段共享一个滚动坐标系，折叠头部、网格转列表等效果自然衔接。相比多个 shrinkWrap 列表嵌套，约束更明确，也更利于懒布局。

## 5. 高频面试题

### Q1：ListView(children) 与 builder 的区别？

前者提前创建整个 children 列表；builder 按需创建当前视口附近的子节点，大数据应优先 builder。

### Q2：ListView 与 SliverList 什么关系？

ListView 是易用的滚动组件，内部也以 Sliver 协议完成列表布局；需要和其他滚动片段组合时显式使用 CustomScrollView + SliverList。

### Q3：`shrinkWrap: true` 为什么可能慢？

它需要根据内容计算滚动组件自身尺寸，可能增加布局范围与次数。少量嵌套内容可用，大数据更适合统一 Sliver。

## 易错点与自测

- 大列表用 `children: List.generate(...)`。
- 列表项无稳定 Key 导致状态错位。
- 多个同方向滚动视图嵌套。
- Sliver 列表中直接放普通 Box Widget。
- [ ] 能选择 ListView 三种构造方式。
- [ ] 能解释 Sliver 的视口按需布局。
- [ ] 能把头部+网格+列表改成一个 CustomScrollView。

## 关联课程与官方资料

- 小马哥：`_05_scroll_widgets/01_ListViewDemo.dart`、`02_GridViewDemo.dart`、`03_CustomScrollView.dart`
- [Using slivers](https://docs.flutter.dev/ui/layout/scrolling/slivers)

