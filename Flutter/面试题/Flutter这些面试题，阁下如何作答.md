# Flutter 这些面试题，阁下如何作答？

2024-11-13

## 1. Flutter 中的 static、final、const、dynamic 和 var 如何影响内存？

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

## 2. 为什么 Flutter 使用不可变的 Widget？它如何帮助提升性能？

Widget 描述某一时刻的界面配置。父组件更新时可以交出一份新配置，框架把它与当前位置已有的 Element 匹配。类型和 Key 相同时，通常可以更新原 Element，继续使用关联的 State 和底层渲染对象。频繁创建轻量配置的同时，布局、焦点、输入状态等工作成果仍有机会复用。

例如计数器从 1 变成 2 时，`Text('$count')` 会产生新配置，底层文本对象按需重新布局和绘制。旁边的 `const Icon(Icons.add)` 可以复用同一 Widget 实例，父级更新走到它时可以跳过由本次配置更新引起的子树遍历。图标如果依赖的主题发生变化，仍可自行重建。性能收益来自这些具体的复用机会，单纯把字段声明为 `final` 并不会降低每次布局的成本。

## 3. 如何使用 RepaintBoundary 优化界面重绘性能？

设想一张走势图，底图有几千个数据点，上面叠着跟随手指移动的十字线。如果两者共用绘制层，移动十字线可能让底图反复记录相同的绘制指令。把稳定的底图包进 `RepaintBoundary`，框架就可以保留其独立图层，在十字线变化时复用底图的绘制结果。

```dart
// 放在有确定宽高的图表区域中，两个 painter 分别负责底图和十字线。
Stack(
  fit: StackFit.expand,
  children: [
    RepaintBoundary(child: CustomPaint(painter: chartPainter)),
    CustomPaint(painter: crosshairPainter),
  ],
)
```

边界隔离的是 paint 阶段。它不会拦截 `build` 或布局，也不保证引擎一定缓存位图。底图本身每帧都变化时，新增图层还会占用资源。可以先用重绘高亮观察拖动时底图是否跟着闪，再在真机 profile 模式下重复同一段拖动，对比 DevTools 帧时间。

## 4. 如何减少 Flutter 应用中的内存泄漏？

Dart 的垃圾回收器能回收不可达对象。页面退出后，如果长寿命对象仍引用页面的回调，回调又捕获了 State，整条引用链仍然可达。典型例子是注册到全局通知器的监听、单例保存的页面上下文，以及没有取消的周期定时器。另一个问题是资源释放，页面创建的控制器即使将来可以被回收，也应按其 API 约定及时释放。

```dart
// 位于 State 内；这两个资源均由当前页面创建。
final input = TextEditingController();
Timer? refreshTimer; // Timer 来自 dart:async。

@override
void dispose() {
  refreshTimer?.cancel();
  input.dispose();
  super.dispose();
}
```

向外部对象注册监听的一方应移除自己的监听，控制器则由创建并拥有它的一方释放。异步回调里的 `mounted` 检查只能防止页面退出后更新 UI，无法取消订阅。排查时可反复进入、退出同一页面，在 DevTools Memory 中对比 GC 后的堆快照；如果该 State 的存活数量持续增长，沿 retaining path 找到还在持有它的对象。

## 5. Flutter 中的热重载（Hot Reload）和热重启（Hot Restart）有什么区别？

| 调试操作 | 会发生什么 | 适用场景 |
| --- | --- | --- |
| 热重载，终端按 `r` | 将新 Dart 代码加载进当前运行环境并触发重建。已有 State 通常保留，已有页面的 `initState` 和应用入口 `main` 不会重新执行。 | 调整布局、文案，或修改下一次点击要执行的回调。 |
| 热重启，终端按 `R` | 从 `main` 重新启动 Dart 应用，重新创建内存中的应用状态。磁盘中保存的数据仍然存在。 | 修改启动流程、验证初始化逻辑，或需要清空当前内存状态。 |

例如页面在 `initState` 中把计数器设为 1，用户已经点到了 5。把初始值改为 10 后执行热重载，已有页面仍显示 5；热重启后重新进入该页才会看到 10。若改动的是 Android 或 iOS 插件的原生实现，需要停止应用并重新编译运行。

## 6. 如何减少 Widget rebuild 的次数？

先找出哪一小块界面依赖变化的值，再把监听或 `setState` 放到那一层。比如播放进度每秒更新，整页只有时间标签依赖进度，就让标签监听进度，封面、简介和评论列表不必参与这次更新。

```dart
Widget elapsedLabel(ValueListenable<Duration> position) {
  return ValueListenableBuilder<Duration>(
    valueListenable: position,
    builder: (context, elapsed, child) => Text('${elapsed.inSeconds} 秒'),
  );
}
```

对于监听区域内部的固定内容，可通过 builder 的 `child` 参数传入，或使用 `const` 子组件。仅把一段代码拆成返回 Widget 的普通方法，父级执行时仍会调用该方法。可以用 DevTools 的 Track Widget Builds 确认哪些组件重建，再看实际帧耗时；即使重建次数很少，在 `build` 里排序大列表也可能造成卡顿。

## 7. 什么是 InheritedWidget？它的作用是什么？

`InheritedWidget` 让后代通过 `BuildContext` 读取祖先提供的数据并登记依赖，适合主题、语言、计量单位等跨层级配置。祖先提供新的配置后，框架调用 `updateShouldNotify` 判断是否通知依赖者。变化的数据一般由上层 State 或其他状态对象持有。

```dart
class UnitScope extends InheritedWidget {
  const UnitScope({super.key, required this.metric, required super.child});
  final bool metric;

  static bool metricOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UnitScope>();
    return scope!.metric; // 调用者必须位于 UnitScope 下方。
  }

  @override
  bool updateShouldNotify(UnitScope oldWidget) => metric != oldWidget.metric;
}
```

在后代的 `build` 中调用 `UnitScope.metricOf(context)` 就建立了依赖。单位切换时，框架会通知这些后代重新构建。若需要在生命周期方法中根据该值做初始化或响应变化，应使用 `didChangeDependencies`，这样能接收到后续更新。

## 8. as、show 和 hide 在 import 语句中的区别是什么？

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

## 9. `async` 和 `async*` 在 Dart 中有什么区别？

`async` 函数常用 `Future<T>` 表示一次操作，调用者通过 `await` 得到一个结果或接收错误。`async*` 定义异步生成器，调用得到 `Stream<T>`，被监听后才开始执行；每次 `yield` 发出一个数据事件，函数可以继续执行并发出后续事件。

```dart
Future<int> readOnce() async => 42;

Stream<int> countdown(int start) async* {
  for (var n = start; n >= 0; n--) {
    yield n;
    if (n > 0) await Future<void>.delayed(const Duration(seconds: 1));
  }
}

Future<void> main() async {
  print(await readOnce()); // 42
  await for (final n in countdown(2)) {
    print(n); // 依次输出 2、1、0
  }
}
```

加载一次用户资料适合 Future，连续上报下载进度适合 Stream。需要主动结束监听时，可以用 `listen` 拿到订阅并调用 `cancel`。`async*` 创建的流是单订阅流。

## 10. 什么是 Flutter 里的 Key？有什么用？

Key 为 Widget 提供身份信息。框架协调同一父节点的子项时，根据 Widget 的类型和 Key 匹配已有 Element。对没有 Key 的同类型列表项，位置常常决定复用哪个 Element；在列表头部插入一项，输入框的编辑状态就可能留在旧位置，显示到另一条记录上。

```dart
Column(
  children: [
    for (final task in tasks)
      TaskEditor(key: ValueKey(task.id), task: task),
  ],
)
```

这里假设每个任务有稳定且唯一的 ID。`ValueKey` 放在参与排序的直接子节点上，重排后编辑状态就能跟随任务。如果外面还包着 `Padding`，应把 Key 放到该层。每次构建都创建新的 `UniqueKey` 会让身份持续变化。`GlobalKey` 适合访问特定表单的 State，或在同一帧跨父节点移动并保留子树状态，普通列表重排用局部 Key 即可。

## 11. Dart 如何并行执行多个任务？

先区分任务是在等待 I/O，还是在占用 CPU。两个独立的网络请求可以先发起，再用 `Future.wait` 一起等待，等待时间能够重叠。同一个 isolate 内的 Dart 回调仍依次执行，把大计算包进 Future 也仍会占用当前 isolate。

在原生平台，可以把耗时计算交给另一个 isolate，使其有机会与 UI 并行运行。下面的函数异步返回记录数，JSON 解码发生在工作 isolate。

```dart
import 'dart:convert';
import 'dart:isolate';

Future<int> countRecords(String jsonArray) {
  return Isolate.run(() => (jsonDecode(jsonArray) as List).length);
}
```

isolate 之间通过消息交换可发送的数据，各自管理可变状态。创建 isolate 和传递大对象有成本，一批很短的任务更适合合并处理；持续计算可复用长期工作 isolate。Flutter Web 的 `compute` 在当前事件循环执行，不能依靠它把同步计算移出浏览器主线程。

## 12. Widget、Element 和 RenderObject 之间是什么关系？

| 对象 | 职责 | 文本变化时的例子 |
| --- | --- | --- |
| Widget | 以不可变配置描述界面 | 父级创建新的 `Text('已完成')`。 |
| Element | 代表 Widget 在树中的挂载位置，维护父子关系、依赖和配置更新；StatefulElement 还持有关联的 State | 类型和 Key 匹配时，原有 Element 接收新配置并更新子树。`BuildContext` 由 Element 实现。 |
| RenderObject | 处理布局、绘制和命中测试 | 底层 `RenderParagraph` 收到新的文本数据后，按需重新布局和绘制。 |

三者并非一一对应。`Text` 是一个 StatelessWidget，它通过构建子 Widget 最终得到用于渲染文字的对象。真正负责创建和更新 RenderObject 的是 RenderObjectWidget 及其对应 Element。调用 `setState` 时，关联 Element 被标记为需要重建；只有更新后的渲染属性需要布局或绘制时，才继续触发相应阶段。

## 13. Dart 是值传递还是引用传递？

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

## 14. Dart 语法中 dynamic、var 和 Object 三者有什么区别？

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

## 15. Dart 是不是单线程模型？它是如何运行的？

从一个 isolate 看，同一时刻只执行一段 Dart 代码。当前同步调用栈结束后，运行时会先清空微任务队列，再处理下一个普通事件。定时器、用户输入等都需要事件循环有机会继续。一个 Dart 应用可以有多个 isolate，各自有事件循环，原生平台可以并行运行它们。

```dart
import 'dart:async';

void main() {
  print('A');
  Timer.run(() => print('B'));
  scheduleMicrotask(() => print('C'));
  print('D');
}
// 输出顺序：A、D、C、B。
```

即使先注册了定时器，同步的 D 和微任务 C 仍会先执行。在 Flutter 主 isolate 上运行长循环，用户输入和构建帧的回调都得等它结束。不断追加微任务也会推迟普通事件；需要大量计算时，应考虑拆分工作或使用工作 isolate。

## 16. 什么是异步编程？Flutter 中如何处理异步操作？

异步编程允许应用在等待网络、文件或定时器时继续处理用户输入。`await` 会暂停当前异步函数，等结果就绪后从暂停点继续。一次性加载常用 Future，连续数据用 Stream。界面还需要表达加载中、成功和失败，并考虑页面在等待期间被移除的情况。

例如，下面的 State 片段假设页面通过 `widget.loadName` 提供返回 `Future<String>` 的加载函数，且该数据源在页面存活期间固定。将 Future 保存在 State 中，父级重建时就能沿用同一次请求。

```dart
late Future<String> name;

@override
void initState() {
  super.initState();
  name = widget.loadName();
}

@override
Widget build(BuildContext context) {
  return FutureBuilder<String>(
    future: name,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const CircularProgressIndicator();
      }
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() { name = widget.loadName(); }),
          child: const Text('加载失败，点击重试'),
        );
      }
      return Text(snapshot.requireData);
    },
  );
}
```

如果改成在按钮回调里手动 `await` 后调用 `setState`，应在等待后检查 `mounted`。如果用户能快速切换账号，还要判断结果是否仍属于当前账号，例如用请求序号过滤过期结果；页面仍挂载时，较早请求也可能最后返回。
