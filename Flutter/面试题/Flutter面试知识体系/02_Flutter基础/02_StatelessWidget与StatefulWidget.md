# StatelessWidget 与 StatefulWidget

## 一句话结论

两者的 Widget 对象本身都是不可变配置。区别在于：`StatelessWidget` 没有由框架长期保留的可变 State；`StatefulWidget` 创建独立 `State` 对象，让状态在 Widget 配置被替换时仍可保留。

> 课程对应：`_02_stateless_statefull` 的商品列表和计数器案例。

---

## 1. Widget 是配置

```dart
class ProductCard extends StatelessWidget {
  const ProductCard({
    required this.title,
    required this.imageUrl,
    super.key,
  });

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(title),
        Image.network(imageUrl),
      ],
    );
  }
}
```

Widget 字段应为 `final`。父组件传入新参数时，框架通常创建新的 Widget 配置，再由 Element 判断能否更新原有节点。

---

## 2. StatelessWidget

适合输出只依赖以下数据的 UI：

- 构造参数；
- `BuildContext` 中的主题、媒体信息、InheritedWidget；
- 外部状态管理传入的当前值。

“无状态”不是永远不变。主题、语言或父组件参数变化时，它仍会重新 build；只是它自己没有独立、可变、由框架保留的 State 对象。

---

## 3. StatefulWidget

```dart
class Counter extends StatefulWidget {
  const Counter({required this.initialValue, super.key});

  final int initialValue;

  @override
  State<Counter> createState() => _CounterState();
}

class _CounterState extends State<Counter> {
  late int count;

  @override
  void initState() {
    super.initState();
    count = widget.initialValue;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('$count'),
        FilledButton(
          onPressed: () {
            setState(() => count++);
          },
          child: const Text('增加'),
        ),
      ],
    );
  }
}
```

角色分工：

- `StatefulWidget`：父节点传来的不可变配置。
- `State`：可变数据、控制器、订阅及生命周期逻辑。
- `Element`：连接 Widget 与实际树节点，持有 State 并协调更新。

---

## 4. 为什么 `build` 写在 State 中

课程中提出了这个经典问题。主要原因：

1. build 直接读取 State 中的可变数据更自然；
2. 父组件重建时会产生新的 StatefulWidget 配置，但符合更新条件时旧 State 会保留；
3. State 可通过 `widget` 读取当前最新配置。

如果 build 写在不断被替换的 StatefulWidget 上，状态对象和构建上下文之间的职责会更混乱。

---

## 5. `setState` 做了什么

```dart
setState(() {
  count++;
});
```

可从面试层面概括为：

1. 同步执行回调并修改状态；
2. 将对应 Element 标记为 dirty；
3. 框架在后续构建阶段重新调用该 State 的 build；
4. 新旧 Widget 子树进行更新匹配；
5. 需要变化的布局或绘制继续向后传播。

`setState` 不是立刻把整个屏幕重绘，也不是直接修改 Widget。

回调必须是同步函数：

```dart
Future<void> refresh() async {
  final result = await loadData();
  if (!mounted) return;
  setState(() {
    data = result;
  });
}
```

不要把回调写成 `async`；先等待，再同步更新状态。

---

## 6. 状态应该放在哪里

判断原则：

- 只有当前小组件使用、生命周期相同：放本地 State。
- 多个兄弟节点共享：提升到共同祖先或状态容器。
- 跨页面、需要缓存或业务编排：放到独立状态/领域层。
- 纯输入参数：保留在 Widget 配置中。

状态位置越靠上，潜在重建范围和耦合越大；位置过低又会导致同步困难。选择最接近消费者的共同所有者。

---

## 7. build 的原则

build 可能频繁调用，应满足：

- 快速；
- 没有外部副作用；
- 不直接发网络请求、写数据库或创建重复订阅；
- 相同输入尽量产生相同 UI 描述。

以下写法危险：

```dart
@override
Widget build(BuildContext context) {
  loadData(); // 每次重建都可能发请求
  return const SizedBox();
}
```

一次性初始化放 `initState`；随配置变化重订阅放 `didUpdateWidget`；与依赖变化相关的处理放 `didChangeDependencies`。

---

## 8. 高频面试题

### Q1：StatelessWidget 真的没有状态吗？

它没有独立的可变 State 对象，但构建结果仍可依赖父组件参数和上下文中的外部状态，所以它也会重建和变化。

### Q2：StatefulWidget 为什么仍要求不可变？

Widget 是某一时刻的配置快照，框架会频繁创建和比较它；可变数据放到由 Element 关联并长期保留的 State 中，职责更清楚。

### Q3：父组件重建后 State 为什么没丢？

当新旧 Widget 的 `runtimeType` 和 `key` 满足更新条件时，原 Element 被复用，State 也继续保留，只把 `widget` 属性更新为新配置。

### Q4：`setState` 是否会重建整个应用？

不会。它从对应 State 的 Element 标记更新，重建该子树；之后框架通过新旧配置匹配尽量复用已有 Element 和 RenderObject。

## 9. 易错点与自测

- 认为 StatelessWidget 永远不会重建。
- 修改 Widget 字段保存状态。
- 在 build 中发请求或创建监听。
- `await` 之后不检查 `mounted` 就更新页面。
- 为所有小状态引入全局状态管理。

- [ ] 能解释 Widget、Element、State 三者分工。
- [ ] 能描述 `setState` 到重新 build 的主线。
- [ ] 能判断状态应该本地保存还是提升。
- [ ] 能解释 StatefulWidget 的 build 为什么在 State 中。

## 关联课程

```text
_02_stateless_statefull/01_statelessWidget综合案例.dart
_02_stateless_statefull/02_statefullWidget综合练习.dart
```

