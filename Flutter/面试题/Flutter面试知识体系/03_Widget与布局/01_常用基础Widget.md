# 常用基础 Widget

## 一句话结论

Flutter UI 的核心是组合：Text、Image、Icon、Button、TextField 等叶子能力，通过 Container、Padding、Align、SizedBox 等单子布局组件组合成页面。面试重点不是背属性，而是说明约束、状态、资源和生命周期。

> 课程对应：`_03_basic_widgets` 与 `_04_layout_widgets`。

## 1. Text 与富文本

```dart
const Text(
  '一蓑烟雨任平生',
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
  textAlign: TextAlign.center,
  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
)
```

`Text.rich` 可组合不同样式和内联 Widget：

```dart
const Text.rich(TextSpan(children: [
  TextSpan(text: 'Hello ', style: TextStyle(color: Colors.red)),
  WidgetSpan(child: Icon(Icons.favorite, size: 16)),
  TextSpan(text: ' Flutter'),
]))
```

注意系统字体缩放、国际化文本长度和无障碍语义，不要用固定高度强行容纳文本。

## 2. Image 与 Icon

```dart
Image.network(
  imageUrl,
  width: 200,
  height: 120,
  fit: BoxFit.cover,
  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
)
```

- `Image.asset`：本地资源，需在 `pubspec.yaml` 声明。
- `Image.network`：网络图片，要处理加载、错误和缓存策略。
- `fit`：在已确定的显示区域内如何缩放裁剪。
- 图片内存近似与解码后的像素数相关，不能只看压缩文件大小。

Icon 字体通常是矢量轮廓，可调尺寸和颜色；品牌图标或复杂插画可使用 SVG/图片方案。

## 3. 现代按钮体系

课程里的 `RaisedButton`、`FlatButton`、`OutlineButton` 已由以下组件替代：

| 旧组件 | 现代组件 |
| --- | --- |
| RaisedButton | ElevatedButton |
| FlatButton | TextButton |
| OutlineButton | OutlinedButton |

```dart
FilledButton.icon(
  onPressed: enabled ? submit : null,
  icon: const Icon(Icons.send),
  label: const Text('提交'),
)
```

`onPressed: null` 表示禁用状态。样式优先放入主题统一管理，局部特殊样式再使用 `styleFrom` 或 ButtonStyle。

## 4. TextField 与 Form

```dart
class LoginForm extends StatefulWidget {
  const LoginForm({super.key});
  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: const InputDecoration(
        labelText: '用户名',
        border: OutlineInputBorder(),
      ),
    );
  }
}
```

多字段校验优先使用 `Form`、`FormField` 和 validator。不要在 StatelessWidget 字段里长期持有未释放的 Controller。

## 5. 常用单子布局

- `Padding`：给子节点增加内边距。
- `Align` / `Center`：放松约束并定位子节点。
- `SizedBox`：指定尺寸或间距。
- `ConstrainedBox`：添加最小/最大约束。
- `DecoratedBox`：只负责装饰绘制。
- `Container`：组合约束、装饰、内外边距、对齐等便利能力。
- `SafeArea`：避开系统遮挡区域。

Container 不是必须的“盒子标签”；只需要间距时直接用 Padding/SizedBox，意图更清楚。

## 6. 高频面试题

### Q1：Container 的 width 为什么有时不生效？

尺寸必须服从父节点传下来的约束。父节点给出紧约束时，Container 的期望尺寸无法突破该约束。

### Q2：TextField Controller 为什么要 dispose？

Controller 是有生命周期的可监听对象。由 State 创建就应由该 State 释放，避免监听和资源长期存活。

### Q3：网络图片优化看什么？

显示尺寸、解码尺寸、占位与错误、磁盘/内存缓存、列表预取和并发请求；压缩包小不代表解码内存小。

## 易错点与自测

- 固定高度导致大字体文本裁切。
- 在 build 中创建 Controller。
- 用老按钮 API。
- 所有布局无脑套 Container。
- [ ] 能说明 Text 溢出和系统缩放。
- [ ] 能说明 Image 的 fit 与内存成本。
- [ ] 能正确管理 Controller 生命周期。

## 关联课程

```text
_03_basic_widgets/02_文本的Widget.dart
_03_basic_widgets/03_按钮的Widget.dart
_03_basic_widgets/04_图片的Widget.dart
_04_layout_widgets/01_button-image-icon.dart
_04_layout_widgets/02_TextField演练.dart
_04_layout_widgets/03_单子布局Widget.dart
```

