# Row、Column、Flex、Stack 与 Wrap

## 一句话结论

Row/Column 用 Flex 算法沿主轴排列，Expanded/Flexible 分配剩余空间；Stack 用于层叠和定位；Wrap 用于空间不足时自动换行。选择组件的依据是布局关系，而不是视觉结果碰巧相似。

## 1. Flex 主轴与交叉轴

| 组件 | 主轴 | 交叉轴 |
| --- | --- | --- |
| Row | 水平 | 垂直 |
| Column | 垂直 | 水平 |

```dart
Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  crossAxisAlignment: CrossAxisAlignment.center,
  children: const [Icon(Icons.home), Text('首页')],
)
```

`mainAxisSize: min` 让 Flex 沿主轴尽量包裹内容；默认 `max` 在有界主轴中尽量占满。

## 2. Expanded 与 Flexible

```dart
Row(children: [
  Expanded(child: Text(title)),
  const SizedBox(width: 8),
  const Icon(Icons.chevron_right),
])
```

- Expanded = Flexible(fit: FlexFit.tight)，强制占满分配空间。
- Flexible 默认 loose，可以小于分配上限。
- `flex` 是剩余空间的分配比例，不是屏幕百分比。

Flex 大致先布局非 flex 子节点，再按 flex 比例分配剩余主轴空间。

## 3. Baseline

不同字号文字需要按基线对齐时：

```dart
Row(
  crossAxisAlignment: CrossAxisAlignment.baseline,
  textBaseline: TextBaseline.alphabetic,
  children: const [
    Text('¥', style: TextStyle(fontSize: 14)),
    Text('99', style: TextStyle(fontSize: 30)),
  ],
)
```

使用 baseline 必须指定 `textBaseline`，且更适合文本语义。

## 4. Stack 与 Positioned

```dart
Stack(children: [
  Image.asset('assets/cover.jpg', fit: BoxFit.cover),
  const Positioned(
    left: 8,
    right: 8,
    bottom: 8,
    child: Text('标题'),
  ),
])
```

- 非 Positioned 子节点参与确定 Stack 尺寸。
- Positioned 通过 left/right/top/bottom/width/height 定位。
- `clipBehavior` 控制超出区域是否裁剪，替代课程旧版 `overflow` 参数。

如果只是简单对齐覆盖，可用 Stack 的 alignment；需要精确边距再用 Positioned。

## 5. Wrap

```dart
Wrap(
  spacing: 8,
  runSpacing: 8,
  children: tags.map((tag) => Chip(label: Text(tag))).toList(),
)
```

Wrap 会在主轴空间不足时换到下一 run，适合标签、筛选项和不定宽按钮。若数据量很大且需要懒加载，应选择 GridView/SliverGrid。

## 6. 高频面试题

### Q1：Expanded 与 Flexible 的区别？

两者都参与剩余空间分配；Expanded 使用 tight fit，子节点必须填满份额；Flexible 默认 loose，子节点最多使用该份额。

### Q2：Row 溢出怎么解决？

先判断产品语义：文本应收缩则用 Expanded/Flexible 和 overflow，应换行则 Wrap，应滚动则 SingleChildScrollView。不要只为了消除黄黑条随便裁剪。

### Q3：Stack 的大小由谁决定？

受父约束和非 Positioned 子节点影响；Positioned 子节点通常不参与 Stack 自身尺寸计算。

## 易错点与自测

- 把 flex 当百分比。
- Row 长文本不加约束。
- 在无界主轴使用 Expanded。
- 用大量 Positioned 做本应响应式的普通页面。
- [ ] 能切换主轴/交叉轴解释属性。
- [ ] 能选择 Expanded、Flexible、Wrap 或滚动。
- [ ] 能解释 Stack 的尺寸来源。

## 关联课程

```text
_04_layout_widgets/04_stack绝对定位布局.dart
```

