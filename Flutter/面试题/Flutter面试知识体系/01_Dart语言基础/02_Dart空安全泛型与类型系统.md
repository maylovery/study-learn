# Dart 空安全、泛型与类型系统

## 一句话结论

Dart 是带类型推断的强类型语言。空安全把“是否允许为 `null`”放进类型系统；泛型用于保留容器和 API 的类型信息。二者的共同目标是：**尽可能在编译期发现错误，而不是把错误留到运行时。**

> 课程版本提示：小马哥 day02、day03 的代码写于空安全之前，类似 `String name;`、`int age;` 的字段在现代 Dart 中需要初始化、声明为可空，或者使用 `late`。

---

## 1. Dart 的类型系统

### 1.1 `var` 仍然是静态类型

课程的 `02_声明变量.dart` 强调：类型推导只是省略书写，变量仍有明确类型。

```dart
var age = 20; // 推断为 int
age = 30;
// age = '30'; // 编译错误
```

面试中最容易混淆的是 `var`、`Object` 和 `dynamic`：

```dart
Object object = 'Flutter';
// object.substring(1); // 编译错误：Object 没有 substring

dynamic value = 'Flutter';
value.substring(1); // 编译器允许，是否安全推迟到运行时
```

- `var`：由初始值推断出静态类型。
- `Object`：所有非空对象的顶层类型，调用成员仍受静态检查。
- `Object?`：可以保存包括 `null` 在内的任意值。
- `dynamic`：绕过许多静态成员检查，应只用于无法确定类型的数据边界。

### 1.2 `num`、`int` 与 `double`

```dart
num amount = 10;
amount = 10.5;

int count = 10;
double price = 10.5;
```

`int` 和 `double` 都是 `num` 的子类型。参数只需要数值能力时可用 `num`，需要整数语义或浮点 API 时应使用具体类型。

### 1.3 类型判断与类型转换

```dart
void printLength(Object value) {
  if (value is String) {
    // 判断后发生类型提升，value 在此分支中视为 String。
    print(value.length);
  }
}

Object value = 'Dart';
final text = value as String;
```

- `is`：判断是否属于某类型，并可能触发类型提升。
- `is!`：否定类型判断。
- `as`：类型断言；实际类型不匹配会在运行时抛出异常。

能用判断和类型提升时，不要滥用 `as`。

---

## 2. 空安全

### 2.1 可空与不可空类型

```dart
String title = '首页'; // 不可空
String? subtitle;      // 可空，初始值为 null
```

`String` 和 `String?` 是不同类型。不可空变量在使用前必须完成初始化。

课程旧代码：

```dart
class Person {
  String name;
  int age;
}
```

现代 Dart 可根据业务语义改为：

```dart
class Person {
  Person({required this.name, required this.age});

  final String name;
  final int age;
}
```

不要为了消除编译错误就把所有字段都改成 `?`。是否可空应该由业务语义决定。

### 2.2 常用空安全运算符

```dart
String? name;

final length = name?.length;       // name 为 null 时结果为 null
final displayName = name ?? '游客'; // 提供默认值
name ??= '游客';                    // 仅当 name 为 null 时赋值
```

课程的 `01_赋值运算符.dart` 已演示 `??` 和 `??=`；空安全之后，它们仍是处理可空值的首选方式。

### 2.3 非空断言 `!`

```dart
String? token;
// print(token!.length); // token 为 null 时运行期异常
```

`!` 是开发者对编译器作出的保证，不会执行空值转换。使用它意味着你承担证明非空的责任。

合理场景通常是生命周期或框架约束已经保证非空，但静态分析无法推断；如果数据本身可能缺失，应显式处理空值。

### 2.4 `late`

```dart
class DetailController {
  late final String id;

  void initialize(String value) {
    id = value;
  }
}
```

`late` 表示“稍后初始化”。它把初始化检查的一部分推迟到运行时：

- 读取尚未初始化的 `late` 变量会抛出错误；
- `late final` 初始化后不能再次赋值；
- 不应该用 `late` 掩盖不清晰的生命周期设计。

### 2.5 `required`

```dart
class UserCard {
  const UserCard({required this.name, this.avatar});

  final String name;
  final String? avatar;
}
```

`required` 表示命名参数必须在调用处提供；参数的值是否可为 `null` 由类型决定：

```dart
void update({required String? remark}) {}

update(remark: null); // 参数必须传，但值允许为 null
```

---

## 3. 泛型

### 3.1 为什么需要泛型

课程从 `List<String> args`、`Map<String, dynamic>` 开始使用泛型。泛型让同一套结构适配不同类型，同时保留静态检查。

```dart
final names = <String>['why', 'lilei'];
final scores = <String, int>{'Dart': 100};

// names.add(100); // 编译错误
```

如果只写原始类型或大量使用 `dynamic`，容器中元素的类型信息会丢失，错误更容易推迟到运行时。

### 3.2 泛型函数

```dart
T first<T>(List<T> values) {
  if (values.isEmpty) {
    throw StateError('values 不能为空');
  }
  return values.first;
}

final name = first<String>(['Dart', 'Flutter']);
```

大多数时候类型参数可以推断：

```dart
final name = first(['Dart', 'Flutter']);
```

### 3.3 泛型类

```dart
sealed class Result<T> {
  const Result();
}

final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);
  final Object error;
}
```

网络层常用 `Result<User>`、`Result<List<Movie>>` 保留响应数据类型，比返回 `Map<String, dynamic>` 更安全。

### 3.4 泛型约束

```dart
abstract class Entity {
  String get id;
}

T findById<T extends Entity>(List<T> items, String id) {
  return items.firstWhere((item) => item.id == id);
}
```

`T extends Entity` 表示类型参数必须是 `Entity` 或其子类型，因此函数内部可以安全访问 `id`。

---

## 4. 函数类型与 `typedef`

课程的 `04_函数是一等公民.dart` 定义了：

```dart
typedef Calculate = int Function(int num1, int num2);
```

现代代码也常给复杂回调或函数签名取别名：

```dart
typedef Json = Map<String, Object?>;
typedef JsonFactory<T> = T Function(Json json);

T parse<T>(Json json, JsonFactory<T> factory) => factory(json);
```

Flutter 常见函数类型：

- `VoidCallback`：`void Function()`
- `ValueChanged<T>`：`void Function(T value)`
- `ValueGetter<T>`：`T Function()`
- `WidgetBuilder`：`Widget Function(BuildContext context)`

---

## 5. 库、可见性与导入

课程 day03 演示了系统库、自定义库、第三方库以及 `as`、`show`、`hide`、`export`。

```dart
import 'dart:math' as math;
import 'package:http/http.dart' show Client;

export 'src/date_utils.dart';
```

- `dart:`：Dart SDK 自带库。
- `package:`：依赖包或当前包的公开库。
- 相对路径：同一包内部的相邻源码。
- `as`：解决命名冲突或增强来源语义。
- `show` / `hide`：限制导入符号。
- `export`：组织对外公开 API。

Dart 使用下划线表示库级私有：

```dart
class _InternalParser {}
```

“私有”不是以类为边界，而是以 library 为边界。

---

## 6. 高频面试题

### Q1：`Object?` 和 `dynamic` 有什么区别？

两者都能保存任意值，但 `Object?` 仍保留静态类型检查，调用具体成员前需要判断或转换；`dynamic` 会跳过许多编译期成员检查，错误可能在运行时出现。

### Q2：`late` 和可空类型怎么选？

值在使用前一定会初始化，只是无法在声明或构造时初始化，可以考虑 `late`；值在业务上确实可能不存在，应使用可空类型。`late` 不是让空安全报错消失的通用方案。

### Q3：`!` 和 `?` 分别代表什么？

类型后的 `?` 声明该类型允许为 `null`；表达式后的 `!` 是非空断言，告诉编译器此处一定非空，判断错误会产生运行时异常。

### Q4：泛型有什么价值？

泛型在复用代码的同时保留类型信息，让编译器检查输入输出，并减少强制转换。集合、网络模型、状态封装和仓储层都大量使用泛型。

### Q5：Dart 的私有成员为什么以下划线开头？

Dart 没有 `private` 关键字，以下划线开头的标识符对当前 library 私有。隐私边界是库，不是单个类。

---

## 7. 易错点

1. 把 `var` 当成 `dynamic`。
2. 为了通过空安全检查，把所有字段都声明为可空。
3. 大量使用 `!`，把编译期安全退化成运行时崩溃。
4. 用 `late` 掩盖初始化时机不清晰的问题。
5. 网络层始终返回 `dynamic` 或裸 `Map`，导致类型信息一路丢失。
6. 以为 `_name` 只对当前类私有；它实际对当前库私有。

## 8. 自测清单

- [ ] 能解释课程旧代码为什么在现代 Dart 中可能无法通过空安全检查。
- [ ] 能说清 `Object`、`Object?` 和 `dynamic`。
- [ ] 能判断一个字段应使用 `required`、`?` 还是 `late`。
- [ ] 能写出泛型函数、泛型类和泛型上界。
- [ ] 能用 `typedef` 表达一个 JSON 转模型函数。
- [ ] 能说明 `as`、`show`、`hide`、`export` 的作用。

## 关联课程

```text
day02/code/DartLearn/
├── 01_Dart的基本语法/02_声明变量.dart
├── 02_Dart的函数使用/04_函数是一等公民.dart
└── 03_Dart特殊运算符/01_赋值运算符.dart

day03/code/DartLearn/
├── 04_Dart的面向对象
└── 05_Dart中库的使用
```
