# Dart 语言基础与面向对象

## 一句话结论

Dart 是一门强类型、支持类型推断的面向对象语言：**一切可赋值给变量的值都是对象，函数也是对象**；它支持单继承、接口、Mixin、空安全，以及多种构造函数形式。

面试时不要只背语法，要能说明：

- `var`、`final`、`const` 分别解决什么问题；
- 可选参数为什么是 Flutter Widget API 的基础；
- Dart 没有专门的 `interface` 关键字，如何实现接口；
- 常量构造函数、重定向构造函数和工厂构造函数有什么区别；
- `extends`、`implements`、`with` 应该怎么选。

---

## 1. 变量与类型

### 1.1 `var`、显式类型、`dynamic` 和 `Object`

```dart
var name = 'Flutter';       // 推断为 String，之后不能赋值为 int
String language = 'Dart';  // 显式声明类型
Object value = 'hello';    // 可以接收任意非空对象，使用成员前需要类型判断
dynamic data = 'hello';    // 关闭静态成员检查，错误可能推迟到运行时
```

核心区别：

| 写法 | 静态类型检查 | 类型是否确定 | 典型场景 |
| --- | --- | --- | --- |
| `var` | 有 | 根据初始值推断 | 局部变量，类型明显 |
| 显式类型 | 有 | 声明时确定 | 公共 API、字段、需要增强可读性时 |
| `Object` / `Object?` | 有 | 顶层类型 | 接收不同类型，同时保留类型安全 |
| `dynamic` | 弱化 | 运行时确定 | 动态数据边界；应谨慎使用 |

> 面试回答：`var` 不是动态类型，它只是让编译器推断静态类型；`dynamic` 才会让很多成员调用绕过编译期检查。

### 1.2 `final` 与 `const`

```dart
final requestTime = DateTime.now(); // 运行时确定，只能赋值一次
const maxRetryCount = 3;             // 编译期常量

final numbers1 = <int>[1, 2];
numbers1.add(3); // 合法：变量不能重新指向其他 List，但 List 本身可变

const numbers2 = <int>[1, 2];
// numbers2.add(3); // 运行时抛出 UnsupportedError
```

两者都限制变量只能赋值一次，但含义不同：

- `final`：值可以在运行时产生，只保证引用不能再次赋值。
- `const`：值必须能在编译期确定，并创建不可变的常量对象。
- `const` 对象的所有组成部分也必须是编译期常量。

### 1.3 空安全

```dart
String title = '首页'; // 不可为 null
String? subtitle;      // 可以为 null

print(subtitle?.length);      // 条件访问
print(subtitle ?? '暂无副标题'); // 提供默认值
```

`!` 表示“我确定它不为 null”，不是空值转换工具：

```dart
String? token;
// print(token!.length); // token 为 null 时会在运行时抛出异常
```

工程中应优先使用类型提升、空判断、`?.` 和 `??`，只在能够证明非空时使用 `!`。

---

## 2. 集合与常用运算符

### 2.1 List、Set 与 Map

```dart
final languages = <String>['Dart', 'Swift'];
final uniqueIds = <int>{1, 2, 2};
final scores = <String, int>{'Dart': 100, 'Flutter': 95};
```

- `List`：有序、允许重复，通过下标访问。
- `Set`：元素唯一，适合去重和成员判断。
- `Map`：键值映射，键唯一。

### 2.2 集合 `if`、集合 `for` 与展开运算符

```dart
final isDebug = true;
final base = <String>['home', 'profile'];

final menus = <String>[
  ...base,
  if (isDebug) 'debug',
  for (final index in [1, 2]) 'page-$index',
];
```

这类声明式集合语法在 Flutter 的 `children` 中很常见，可以减少临时变量和命令式拼接。

### 2.3 级联运算符

```dart
final buffer = StringBuffer()
  ..write('Hello')
  ..write(' ')
  ..write('Dart');
```

`..` 的连续调用都作用于同一个对象，整个表达式返回最初的接收者，而不是最后一个方法的返回值。

---

## 3. 函数

### 3.1 函数是一等对象

函数可以赋值给变量、作为参数传递，也可以作为返回值：

```dart
int add(int a, int b) => a + b;

int calculate(int a, int b, int Function(int, int) operation) {
  return operation(a, b);
}

final result = calculate(2, 3, add);
```

Flutter 中的 `VoidCallback`、`ValueChanged<T>` 以及各种 `builder`，本质上都是函数类型的应用。

### 3.2 位置参数与命名参数

```dart
void createUser(
  String id, {
  required String name,
  int age = 18,
  String? avatar,
}) {}

createUser('001', name: '小明', age: 20);
```

- `String id`：必传位置参数。
- `{String? avatar}`：可选命名参数。
- `{required String name}`：必传命名参数。
- `{int age = 18}`：有默认值的命名参数。
- `[String? value]`：可选位置参数；调用时不能写参数名。

Flutter 构造函数广泛使用命名参数，是因为参数多时语义清晰，也不依赖调用顺序。

---

## 4. 类与构造函数

### 4.1 默认构造函数与命名构造函数

```dart
class User {
  final String name;
  final int age;

  User(this.name, this.age);

  User.guest()
      : name = '游客',
        age = 0;
}
```

Dart 不支持构造函数重载，通常使用命名构造函数表达不同的创建语义。

### 4.2 初始化列表

```dart
class Point {
  final double x;
  final double y;
  final double distanceFromOrigin;

  Point(this.x, this.y)
      : distanceFromOrigin = x * x + y * y;
}
```

初始化列表在构造函数体执行前运行，常用于：

- 初始化 `final` 字段；
- 参数校验；
- 调用父类构造函数；
- 重定向到另一个构造函数。

### 4.3 重定向构造函数

```dart
class Size {
  final double width;
  final double height;

  const Size(this.width, this.height);

  const Size.square(double side) : this(side, side);
}
```

它不重复初始化逻辑，而是把构造过程转发给同一个类的另一个构造函数。

### 4.4 常量构造函数

```dart
class AppConfig {
  final String environment;

  const AppConfig(this.environment);
}

const config1 = AppConfig('prod');
const config2 = AppConfig('prod');

void main() {
  print(identical(config1, config2)); // true
}
```

声明 `const` 构造函数需要满足：

- 类的实例字段必须是 `final`；
- 构造函数不能有函数体；
- 创建编译期常量实例时，调用处需要处于 `const` 上下文。

相同编译期常量表达式通常会得到规范化的同一个实例。Flutter 中大量 Widget 提供 `const` 构造函数，可表达配置不可变；当参数都是常量时，应优先写 `const`。

> 注意：`const` 的主要价值是不可变语义和常量规范化。是否减少重建成本要结合 Widget 所在位置与框架更新过程判断，不应简单表述为“写了 const 就不会 build”。

### 4.5 工厂构造函数

```dart
class Logger {
  static final Map<String, Logger> _cache = <String, Logger>{};

  final String name;

  Logger._(this.name);

  factory Logger(String name) {
    return _cache.putIfAbsent(name, () => Logger._(name));
  }
}
```

`factory` 构造函数：

- 不承诺每次创建新实例；
- 可以返回缓存对象；
- 可以返回当前类的子类型实例；
- 不能直接通过 `this` 访问实例成员，因为实例可能尚未创建。

---

## 5. 继承、接口与 Mixin

### 5.1 `extends`

```dart
class Animal {
  void eat() => print('eat');
}

class Dog extends Animal {
  @override
  void eat() {
    super.eat();
    print('dog eats');
  }
}
```

`extends` 用于表达“是什么”的关系。子类继承父类实现；Dart 类只支持单继承。

### 5.2 `implements`

```dart
abstract interface class Cache {
  String? get(String key);
  void set(String key, String value);
}

class MemoryCache implements Cache {
  final Map<String, String> _data = <String, String>{};

  @override
  String? get(String key) => _data[key];

  @override
  void set(String key, String value) => _data[key] = value;
}
```

`implements` 只继承接口契约，不继承具体实现，因此实现类要实现接口暴露的全部实例成员。

### 5.3 `with`

```dart
mixin Loggable {
  void log(String message) => print('[log] $message');
}

class Repository with Loggable {
  void load() => log('loading');
}
```

Mixin 用于横向复用行为，避免为了复用少量能力建立不合理的继承关系。

选择原则：

| 关键字 | 表达关系 | 是否复用实现 |
| --- | --- | --- |
| `extends` | 是一个（is-a） | 是 |
| `implements` | 遵守某个契约 | 否 |
| `with` | 具备某种可复用能力 | 是 |

---

## 6. Getter、Setter、静态成员与枚举

### 6.1 Getter 与 Setter

```dart
class Rectangle {
  double width;
  double height;

  Rectangle(this.width, this.height);

  double get area => width * height;

  set scale(double value) {
    if (value <= 0) {
      throw ArgumentError.value(value, 'value', '必须大于 0');
    }
    width *= value;
    height *= value;
  }
}
```

Getter/Setter 让调用形式保持为属性访问，同时封装计算和校验逻辑。

### 6.2 静态成员

```dart
class HttpConfig {
  static const Duration timeout = Duration(seconds: 10);
}
```

静态成员属于类而不是实例。静态方法没有实例上下文，不能直接访问 `this` 或实例字段。

### 6.3 增强枚举

```dart
enum RequestState {
  idle('空闲'),
  loading('加载中'),
  success('成功'),
  failure('失败');

  const RequestState(this.label);

  final String label;
}
```

相较于字符串或整数常量，枚举有明确的取值范围，能获得更好的类型检查和分支穷尽性。

---

## 7. 高频面试题

### Q1：`final` 和 `const` 有什么区别？

`final` 表示变量只能赋值一次，值可以在运行时确定；`const` 表示编译期常量，对象及其组成部分必须在编译期可确定。`final` 限制的是变量引用不能更换，不一定保证对象内部不可变；`const` 创建的是常量对象。

### Q2：`var` 和 `dynamic` 有什么区别？

`var` 会根据初始值推断出一个确定的静态类型，后续赋值和成员调用仍受编译器检查。`dynamic` 会弱化静态检查，错误可能延迟到运行时。能确定类型时优先使用具体类型或 `var`。

### Q3：Dart 为什么不支持构造函数重载？

Dart 使用命名构造函数表达不同的创建语义，例如 `User.guest()`、`User.fromJson()`。这种方式比仅依靠不同参数列表更直观。

### Q4：普通构造函数和 `factory` 构造函数有什么区别？

生成式构造函数负责初始化一个新实例；`factory` 不保证创建新对象，可以返回缓存对象或子类型对象，并且不能直接访问 `this`。单例、缓存和按条件返回不同实现是常见使用场景。

### Q5：为什么 Flutter Widget 经常使用 `const` 构造函数？

Widget 本身是不可变配置。`const` 能明确表达不可变性，并使相同常量表达式规范化复用；框架在更新子节点时也能利用对象相同等条件跳过部分工作。但 `const` 不等于对应位置永远不会触发 `build`，性能结论必须结合树的更新过程分析。

### Q6：抽象类和接口有什么区别？

抽象类可以包含抽象成员和具体实现，通常通过 `extends` 复用实现；接口强调契约，通过 `implements` 使用，实现类不能直接复用接口类的实现。Dart 中每个类都会隐式定义一个接口，现代 Dart 还可使用 `interface class` 等类修饰符明确限制。

### Q7：`extends`、`implements` 和 `with` 怎么选？

- 存在稳定的父子类型关系并希望继承实现：`extends`。
- 只要求调用方遵守能力契约：`implements`。
- 多个不相关类型需要复用一组行为：`with`。

---

## 8. 追问链路

```text
final 与 const
  → const 构造函数有什么限制
  → 常量规范化是什么
  → const Widget 是否还会 build
  → Widget 与 Element 如何更新

函数是一等对象
  → 闭包捕获了什么
  → Future 回调如何调度
  → 微任务队列与事件队列有什么区别
  → Isolate 如何处理 CPU 密集任务

extends / implements / with
  → 为什么 Dart 是单继承
  → Mixin 如何约束可混入的类型
  → Flutter 中有哪些典型 Mixin
  → AutomaticKeepAliveClientMixin 和 TickerProviderStateMixin 做了什么
```

---

## 9. 易错点

1. 把 `var` 说成动态类型。
2. 认为 `final List` 的元素也不能修改。
3. 滥用 `dynamic` 和非空断言 `!`，把编译期问题推迟到运行时。
4. 认为 Dart 支持传统的构造函数重载。
5. 认为 `implements` 会继承接口类中的方法实现。
6. 为了代码复用滥用继承，而不是组合或 Mixin。
7. 把 `const Widget` 简化成“永远不会重建”。
8. 在 `State` 等有生命周期的对象中创建资源，却忘记在 `dispose` 中释放。

---

## 10. 自测清单

- [ ] 能在 30 秒内说清 `var`、`Object`、`dynamic` 的区别。
- [ ] 能举例说明 `final` 引用不变但对象内容可变。
- [ ] 能写出必传命名参数、可选命名参数和默认值。
- [ ] 能解释初始化列表为什么在构造函数体之前执行。
- [ ] 能分别写出命名、重定向、常量和工厂构造函数。
- [ ] 能说明 `const Widget` 的真实作用，不夸大性能收益。
- [ ] 能根据场景选择 `extends`、`implements` 或 `with`。
- [ ] 能从 Dart 函数继续回答 Future、事件循环和 Isolate。

## 关联源码

当前课程示例可对照：

```text
小马哥flutter40个小时/Flutter资料day01~23/day03/code/DartLearn/
├── 01_Dart的基本语法
├── 02_Dart的函数使用
├── 03_Dart特殊运算符
└── 04_Dart的面向对象
```
