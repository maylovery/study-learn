# Key 的分类、作用与使用场景

## 一句话结论

Key 帮助框架在同一父节点的子节点更新中识别 Widget 身份。没有 Key 时主要按类型和位置匹配；有 Key 时把 key 也纳入身份判断。LocalKey 解决局部列表身份，GlobalKey 提供全树唯一身份和跨位置保留 State，但成本更高。

> 课程对应：`_08_source_key/02_key的案例解析.dart` 与 `03_globalkey的使用.dart`。

---

## 1. 为什么需要 Key

State 保存在 Element 中，不保存在 StatefulWidget 配置中。当列表插入、删除、交换顺序时，如果框架只按位置和类型匹配，原 State 可能对应到错误的数据项。

```text
更新前：位置0 A→StateA，位置1 B→StateB
删除 A
更新后：位置0 B 若只按类型匹配，可能复用旧位置0的 StateA
```

给 B 一个稳定 Key 后，框架能按业务身份把 B 与原来的 Element/State 对应起来。

---

## 2. 更新判断

核心条件可以概括为：

```dart
oldWidget.runtimeType == newWidget.runtimeType &&
oldWidget.key == newWidget.key
```

满足时旧 Element 通常可以更新为新 Widget；不满足则旧节点被移除并创建新节点。

Key 的匹配主要发生在同一父节点的直接子节点范围。把 Key 放错层级，可能仍然解决不了状态错位。

---

## 3. Key 分类

```text
Key
├── LocalKey
│   ├── ValueKey
│   ├── ObjectKey
│   └── UniqueKey
└── GlobalKey
```

### ValueKey

以值的 `==` 和 `hashCode` 作为身份，列表最常用：

```dart
ListView(
  children: users
      .map((user) => UserTile(key: ValueKey(user.id), user: user))
      .toList(),
)
```

key 应使用稳定且唯一的业务 ID，不要用可能变化的显示名称。

### ObjectKey

以某个对象的身份作为 Key：

```dart
UserTile(key: ObjectKey(user), user: user)
```

适合对象实例本身稳定且能代表身份的场景。若每次请求都创建新的模型实例，ObjectKey 可能无法表达同一业务实体。

### UniqueKey

每个实例只等于自身：

```dart
final key = UniqueKey();
```

适合明确要求创建全新身份的场景。课程案例如果在每次 build 都为每一项创建 `UniqueKey()`，会导致身份每次改变，无法稳定保留 State；真实列表通常应改用 `ValueKey(id)`。

### GlobalKey

全应用树唯一，可访问关联的 State、Widget、Context，并支持子树在位置之间移动时保留状态。

```dart
final formKey = GlobalKey<FormState>();

Form(
  key: formKey,
  child: const TextField(),
)

final valid = formKey.currentState?.validate() ?? false;
```

GlobalKey 移动子树需要触发 deactivate，并使相关依赖重新建立，成本高于 LocalKey。只在确有跨树身份或命令式访问需求时使用。

---

## 4. 列表案例

```dart
class TodoList extends StatefulWidget {
  const TodoList({super.key});

  @override
  State<TodoList> createState() => _TodoListState();
}

class _TodoListState extends State<TodoList> {
  final todos = <Todo>[
    Todo('1', '学习 Dart'),
    Todo('2', '学习 Flutter'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final todo in todos)
          TodoItem(
            key: ValueKey(todo.id),
            todo: todo,
          ),
      ],
    );
  }
}
```

如果 `TodoItem` 有输入框、动画或本地状态，稳定 key 能让状态跟着 todo.id 走，而不是跟着旧下标走。

---

## 5. Key 应放在哪一层

框架比较的是同一父节点下的直接子节点。如果外面包了一层无 Key 的 Padding：

```dart
Padding(
  padding: const EdgeInsets.all(8),
  child: TodoItem(key: ValueKey(todo.id), todo: todo),
)
```

父节点首先比较的是 Padding，内部 Key 可能无法解决外层列表重排。应把 Key 放到参与重排的最外层直接子节点：

```dart
Padding(
  key: ValueKey(todo.id),
  padding: const EdgeInsets.all(8),
  child: TodoItem(todo: todo),
)
```

---

## 6. 什么时候不需要 Key

- 固定结构、不会重排的静态子节点；
- 无本地状态且错位不会产生语义问题的简单展示；
- 框架按位置匹配已经准确表达身份。

Key 不是通用性能优化。无意义地给所有 Widget 加 Key 会增加复杂度，错误 Key 还可能强制丢弃状态。

---

## 7. 高频面试题

### Q1：Key 保存状态吗？

不保存。State 存在 Element 中，Key 只是帮助更新算法识别新 Widget 应匹配哪个旧 Element，从而决定 State 是否复用。

### Q2：为什么列表删除后颜色或输入状态错位？

多个同类型 StatefulWidget 没有稳定 Key 时，框架可能按位置复用 Element，导致旧位置的 State 绑定到新的数据项。使用稳定业务 ID 的 ValueKey 通常可解决。

### Q3：ValueKey 与 UniqueKey 怎么选？

需要跨重建保持同一业务项身份时用 ValueKey；明确需要每次视为全新节点时才用 UniqueKey。列表 build 中临时创建 UniqueKey 往往会丢状态。

### Q4：GlobalKey 有什么代价？

它维护全树唯一身份，移动子树会触发 deactivate 和依赖重建；创建在 build 中还会每次丢弃旧子树状态。能用 LocalKey 或状态提升解决时，不用 GlobalKey。

## 8. 易错点与自测

- 用列表下标作为会增删排序数据的 Key。
- 在每次 build 中创建 UniqueKey 或 GlobalKey。
- Key 放在重排节点内部而不是直接子节点。
- 认为加 Key 一定提升性能。
- 同一棵树同时使用重复 GlobalKey。

- [ ] 能画出无 Key 删除列表首项时的 State 错位。
- [ ] 能区分 ValueKey、ObjectKey、UniqueKey、GlobalKey。
- [ ] 能判断 Key 应放在哪一层。
- [ ] 能解释 GlobalKey 为什么应长期持有。

## 关联课程与官方资料

- 小马哥：`_08_source_key/02_key的案例解析.dart`、`03_globalkey的使用.dart`
- [GlobalKey API](https://api.flutter.dev/flutter/widgets/GlobalKey-class.html)

