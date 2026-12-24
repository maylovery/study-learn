# Dart语法

从变量声明、空安全和集合入手，再用函数传参验证对象的可变性。

## Flutter 中的 static、final、const、dynamic 和 var 如何影响内存？

这些关键字分别管成员归属、赋值约束和类型检查。要判断内存占用，还要看实际创建了多少对象、谁持有它们，以及引用会保留多久。

| 关键字 | 语义 | 对内存的影响 |
| --- | --- | --- |
| `static` | 成员属于类，同一 isolate 中各实例共用 | 静态字段持有的缓存可能在页面退出后仍然可达。缓存持续增长时要设置淘汰策略。 |
| `final` | 变量只能赋值一次，值可以在运行时得到 | 引用固定，但被引用的可变集合仍可增长。 |
| `const` | 定义编译期常量 | 相同的常量对象可以共享实例。常量集合也禁止修改内容。 |
| `var` | 让分析器推断静态类型 | 对于同一个初始化表达式，把显式类型改成 `var` 不会额外复制对象。 |
| `dynamic` | 对该值的成员访问等操作延后到运行时检查 | 它影响类型检查和调用方式，不能据此推断对象大小。 |

```dart
void main() {
  final names = <String>['Ada'];
  names.add('Lin'); // 合法，names 仍指向原列表。
  const a = <int>[1, 2];
  const b = <int>[1, 2];
  print(identical(a, b)); // true
  print(identical(names, ['Ada', 'Lin'])); // false，后者是新列表。
}
```

## as、show 和 hide 在 import 语句中的区别是什么？

`as` 给导入库加前缀，常用于解决同名符号或标明来源。`show` 只引入列出的公开名称，`hide` 则排除列出的公开名称。前缀可以和筛选组合使用。

```dart
import 'dart:math' as math show Point, sqrt;

void main() {
  const origin = math.Point<int>(0, 0);
  print(origin);
  print(math.sqrt(9)); // 3.0
  // math.Random() 在这里不可见，因为 show 没有列出 Random。
}
```

如果改用 `import 'dart:math' hide Random;`，就可以直接写 `sqrt(9)`。三者控制当前库可用的名字，对以下划线开头的库私有成员仍适用 Dart 的可见性规则。

## Dart 是值传递还是引用传递？

Dart 按值传递参数。对于对象，传入的是对象引用的值：形参和实参起初指向同一个对象，但它们是两个独立的变量。修改该对象的内容，调用方可以观察到；把形参重新指向另一个对象，只会改变函数内的绑定。

```dart
void edit(List<int> values) {
  values.add(2); // 修改调用方也能看到的列表。
  values = [99]; // 只改变局部形参的指向。
  values.add(100);
}

void main() {
  final numbers = [1];
  edit(numbers);
  print(numbers); // [1, 2]
}
```

因此，若希望函数用一份新列表替换调用方的列表，应返回新列表，让调用方接收返回值。调用方声明 `final numbers` 只限制重新赋值，无法阻止函数修改列表内容。

## Dart 语法中 dynamic、var 和 Object 三者有什么区别？

`var` 是声明时的类型推断语法。`var value = 1` 会推断出 `int`，之后只能赋给它符合该类型的值。`Object` 是所有非空对象的共同超类型，可以先后保存不同类型的值，使用特有成员前要有相应类型信息。需要接收空值时使用 `Object?`。`dynamic` 允许直接尝试调用成员，值不支持该操作时才会在运行时报错。

```dart
int textLength(Object? value) {
  if (value is String) return value.length; // 类型提升后可以访问 length。
  return 0;
}

void main() {
  var count = 1;
  count += 2;
  print(count);          // 3
  print(textLength(7));  // 0
  dynamic input = 7;
  // print(input.length); // 能通过静态检查，执行时抛出 NoSuchMethodError。
}
```

面试中可以举 JSON 边界的例子：取出的字段可能是字符串、数字或 null。先把字段接为 `Object?` 再用 `is` 验证，可以在输入处明确处理错误格式，让后续业务代码继续享受静态检查。

延伸阅读：[Dart 语言基础与面向对象](../面试题/Flutter面试知识体系/01_Dart语言基础/01_Dart语言基础与面向对象.md)
