# InheritedWidget 与依赖传播

## 一句话结论

InheritedWidget 让祖先向整棵子树提供数据；后代通过 `dependOnInheritedWidgetOfExactType` 查找时会登记依赖。当新的 InheritedWidget 判断需要通知，只有登记过相应依赖的 Element 会被标记重建，并触发 State 的 `didChangeDependencies`。

> 课程对应：`_09_state_manager/01_inheritedWidget.dart`。

## 1. 基本实现

```dart
class CounterScope extends InheritedWidget {
  const CounterScope({
    required this.count,
    required super.child,
    super.key,
  });

  final int count;

  static CounterScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CounterScope>();
    assert(scope != null, 'CounterScope not found');
    return scope!;
  }

  @override
  bool updateShouldNotify(CounterScope oldWidget) {
    return oldWidget.count != count;
  }
}
```

使用：

```dart
@override
Widget build(BuildContext context) {
  final count = CounterScope.of(context).count;
  return Text('$count');
}
```

## 2. 数据变化从哪里来

InheritedWidget 本身仍是不可变配置。通常由上层 State 持有可变值：

```text
State.setState
  → 创建新的 CounterScope(count: newValue)
  → 旧 Element 更新 Widget
  → updateShouldNotify(oldWidget)
  → 通知已登记依赖的后代
```

所以它主要解决“向下传递和依赖通知”，不负责提供可变状态容器。

## 3. 查找与依赖的区别

- `dependOnInheritedWidgetOfExactType`：读取并建立依赖，数据通知时会重建。
- `getInheritedWidgetOfExactType`：只读取，不登记依赖，适合一次性访问。

在 build 中展示数据通常需要 depend；事件回调只调用对象方法时，往往不需要监听式依赖。

## 4. didChangeDependencies

State 首次初始化后会调用一次；其依赖的 InheritedWidget 变化时再次调用。

```dart
@override
void didChangeDependencies() {
  super.didChangeDependencies();
  locale = Localizations.localeOf(context);
}
```

Theme、MediaQuery、Localizations、Navigator 等 Flutter 常用能力都与这种树上作用域查找思想有关。

## 5. updateShouldNotify

返回 false 表示即使新的 InheritedWidget 配置替换旧配置，也不通知依赖者。比较应覆盖消费者真正关心的数据。

当一个 Scope 放入很多互不相关字段时，任意字段变化可能导致所有依赖者更新。可拆分 Scope，或使用 `InheritedModel`/Selector 类机制细化依赖。

## 6. Context 陷阱

```dart
CounterScope(
  count: 1,
  child: Builder(
    builder: (innerContext) => Text(
      '${CounterScope.of(innerContext).count}',
    ),
  ),
)
```

查找从当前 Context 的祖先开始。若使用创建 Scope 之前的外层 Context，会找不到刚创建的 Scope；Builder 可产生内部 Context。

## 7. 高频面试题

### Q1：InheritedWidget 如何做到局部通知？

后代通过 depend API 查找时，InheritedElement 记录依赖关系。配置更新且 updateShouldNotify 返回 true 时，只通知登记过依赖的 Element。

### Q2：为什么 Provider 与 InheritedWidget 经常一起出现？

Provider 在底层利用树上作用域与依赖机制，同时封装对象创建、释放、读取和选择性重建，减少直接编写 InheritedWidget 的样板代码。

### Q3：InheritedWidget 能直接修改数据吗？

它是不可变 Widget。可变状态通常由上层 State、ChangeNotifier 或其他容器持有，再创建新的 InheritedWidget 配置向下传播。

## 易错点与自测

- 在 Scope 祖先的 Context 中查找 Scope。
- updateShouldNotify 永远 true 导致无意义通知。
- 把大量无关字段塞进一个 Scope。
- 一次性读取也建立长期依赖。
- [ ] 能画出依赖登记与通知链路。
- [ ] 能区分 depend 与 get。
- [ ] 能解释 didChangeDependencies 的触发来源。

## 关联课程

```text
_09_state_manager/01_inheritedWidget.dart
```

