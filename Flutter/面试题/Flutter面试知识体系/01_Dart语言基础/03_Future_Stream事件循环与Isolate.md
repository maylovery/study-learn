# Future、Stream、事件循环与 Isolate

## 一句话结论

Dart 的一个 Isolate 内通常按单线程事件循环执行代码：`Future` 表示一个异步结果，`Stream` 表示一串异步事件；微任务队列优先于事件队列。CPU 密集任务不能靠普通 `async` 自动并行，需要拆到其他 Isolate。

> 本文以小马哥 day03《彻底搞定 Dart 的异步》的“单线程、事件循环、Future”主线为基础，并补充 Flutter 面试常问的 Stream、Isolate、取消与异常处理。

---

## 1. 同步、异步与并发

### 1.1 `async` 不等于多线程

```dart
Future<void> load() async {
  final data = await fetchData();
  print(data);
}
```

`await` 会暂停当前异步函数的后续逻辑，把控制权交回事件循环，但不会阻塞整个 Isolate。异步操作完成后，函数从暂停点继续。

需要区分：

- **异步**：等待期间不阻塞当前执行上下文继续处理其他事件。
- **并发**：多个任务在一段时间内交替推进。
- **并行**：多个任务在同一时刻由不同执行单元运行。

在同一 Isolate 中使用 `async/await` 主要解决异步等待，不会让 CPU 密集计算自动并行。

---

## 2. Future

### 2.1 Future 的三种状态

一个 `Future<T>` 最终会：

1. 尚未完成；
2. 以一个 `T` 值完成；
3. 以一个错误和堆栈完成。

```dart
Future<String> fetchName() async {
  await Future<void>.delayed(const Duration(milliseconds: 100));
  return 'Flutter';
}
```

### 2.2 `then` 与 `async/await`

```dart
fetchName()
    .then((name) => print(name))
    .catchError((Object error, StackTrace stackTrace) {
  print(error);
});
```

等价的 `async/await` 写法通常更接近同步控制流：

```dart
Future<void> showName() async {
  try {
    final name = await fetchName();
    print(name);
  } catch (error, stackTrace) {
    print('$error\n$stackTrace');
  } finally {
    print('结束');
  }
}
```

`await` 不会阻塞线程，它只暂停当前异步函数。

### 2.3 Future 链的返回值

```dart
Future<int> loadCount() {
  return Future<int>.value(10)
      .then((value) => value + 1)
      .then((value) => value * 2);
}
```

`then` 回调：

- 返回普通值时，下一个 Future 以该值完成；
- 返回 Future 时，链会等待这个 Future；
- 抛出异常时，链转入错误状态。

忘记 `return` 是 Future 链中常见错误。

### 2.4 串行与并发等待

串行：

```dart
final user = await loadUser();
final orders = await loadOrders(user.id);
```

第二个任务依赖第一个结果时必须串行。

无依赖任务并发启动：

```dart
final results = await Future.wait([
  loadBanner(),
  loadCategories(),
  loadRecommendations(),
]);
```

不要把没有依赖关系的请求写成不必要的连续 `await`。

---

## 3. 事件循环

### 3.1 两类队列

一个 Isolate 中重点关注：

- **Microtask queue（微任务队列）**：优先级更高，会在处理下一个事件前清空。
- **Event queue（事件队列）**：计时器、I/O、手势和普通 Future 等事件在此排队。

示例：

```dart
import 'dart:async';

void main() {
  print('A');

  scheduleMicrotask(() => print('microtask'));
  Future<void>(() => print('future event'));
  Timer.run(() => print('timer event'));

  print('B');
}
```

核心顺序：同步代码先执行完，然后清空微任务，再处理事件队列中的事件。事件队列中多个事件的细节顺序不要仅凭背诵推断，应结合它们的注册顺序和具体 API。

### 3.2 为什么不能滥用微任务

微任务会在下一个事件前被清空。如果递归添加大量微任务，事件队列中的绘制、计时器和输入可能迟迟得不到执行，造成界面卡顿或饥饿。

业务代码通常不需要主动调用 `scheduleMicrotask`。

### 3.3 Flutter 一帧与事件循环

Flutter 的手势、定时器、平台消息和帧调度最终都需要在 UI Isolate 上执行 Dart 回调。即使任务写成 `Future`，只要其中包含长时间同步计算，仍然会阻塞 UI Isolate，导致掉帧。

```dart
Future<void> badExample() async {
  // async 不会让下面的同步循环自动去其他线程。
  for (var i = 0; i < 1000000000; i++) {
    // CPU 密集计算
  }
}
```

---

## 4. Stream

### 4.1 Future 与 Stream 的区别

- `Future<T>`：将来产生一次值或一次错误。
- `Stream<T>`：随时间产生零到多个数据、错误，最后结束。

```dart
Stream<int> counter() async* {
  for (var i = 1; i <= 3; i++) {
    await Future<void>.delayed(const Duration(seconds: 1));
    yield i;
  }
}
```

消费 Stream：

```dart
await for (final value in counter()) {
  print(value);
}
```

### 4.2 订阅与取消

```dart
late final StreamSubscription<int> subscription;

void start() {
  subscription = counter().listen(
    print,
    onError: (Object error, StackTrace stackTrace) {},
    onDone: () {},
  );
}

Future<void> dispose() async {
  await subscription.cancel();
}
```

Widget 或控制器销毁后仍存在的订阅，可能造成无效回调、重复监听或资源泄漏。创建订阅的一方通常也应负责取消。

### 4.3 单订阅与广播 Stream

- 单订阅 Stream：通常描述一段有开始和结束的数据序列，只允许一个监听者。
- 广播 Stream：允许多个监听者，适合独立事件通知。

广播不代表自动缓存历史事件；监听者通常只能收到订阅之后发生的事件。

### 4.4 背压问题

如果事件产生速度持续快于消费速度，队列和内存压力会增加。可根据场景使用：

- `pause` / `resume`；
- 去抖、节流或采样；
- 丢弃过期事件；
- 分页与批处理。

---

## 5. Isolate

### 5.1 Isolate 与线程的关系

Isolate 是 Dart 的并发隔离单元：

- 拥有独立堆和事件循环；
- 不通过共享可变内存直接通信；
- 主要通过消息传递通信；
- Dart VM 负责把 Isolate 的执行调度到系统线程。

因此不能简单说“一个 Isolate 永远等于一个固定线程”。面试时应强调隔离内存和事件循环，而不是做一一绑定。

### 5.2 什么时候使用 Isolate

适合：

- 大 JSON 解析；
- 图片处理；
- 加密、压缩；
- 大量数据转换或搜索。

不适合：

- 普通网络等待；
- 很小的计算任务；
- 依赖 UI 对象或只能在主 Isolate 使用的 API。

创建和传递消息都有成本，任务太小可能得不偿失。

### 5.3 `Isolate.run`

```dart
import 'dart:isolate';

Future<int> calculateTotal(List<int> values) {
  return Isolate.run(() => values.fold(0, (sum, item) => sum + item));
}
```

在 Flutter 工程中也可根据 SDK 能力和场景使用 `compute`。核心目标都是把重 CPU 同步工作移出 UI Isolate。

### 5.4 长生命周期 Worker

高频提交任务时，每次新建 Isolate 成本较高，可以创建长期存活的 Worker，通过 `SendPort` / `ReceivePort` 反复交换消息。

```text
UI Isolate --任务消息--> Worker Isolate
UI Isolate <--结果消息-- Worker Isolate
```

设计时还要考虑任务编号、异常、超时、取消和关闭协议。

---

## 6. 异常、超时与取消

### 6.1 保留堆栈

```dart
try {
  await fetchName();
} catch (error, stackTrace) {
  Error.throwWithStackTrace(error, stackTrace);
}
```

如果只是记录后继续抛出，使用 `rethrow` 通常比 `throw error` 更好，因为后者可能改变堆栈信息。

### 6.2 超时

```dart
final name = await fetchName().timeout(const Duration(seconds: 5));
```

`timeout` 让等待方超时完成，不一定能终止底层工作。真正取消网络请求通常需要客户端提供取消句柄。

### 6.3 Future 本身没有通用取消

原生 `Future` 没有统一的 `cancel()`。取消应由具体资源实现，例如：

- 取消 Stream 订阅；
- 取消 Dio 请求；
- 停止 Timer；
- 终止或发送停止消息给 Isolate；
- 在回调返回时检查对象是否仍有效。

---

## 7. 高频面试题

### Q1：Dart 是单线程吗？

更准确地说，一个 Isolate 通常按单线程事件循环执行 Dart 代码；应用可以创建多个 Isolate 并发运行。Isolate 之间内存隔离，通过消息通信。

### Q2：`async/await` 会创建线程吗？

不会。它是组织异步控制流的语法。I/O 等待完成后，后续回调重新进入当前 Isolate 的事件循环。CPU 密集任务仍会阻塞当前 Isolate。

### Q3：微任务队列和事件队列谁先执行？

当前同步栈执行完后，先清空微任务队列，再处理下一个事件。滥用微任务可能让事件队列饥饿。

### Q4：Future 和 Stream 如何选择？

一次异步结果用 Future；连续事件或多次数据用 Stream。Stream 还需要考虑订阅生命周期、单订阅/广播和消费速度。

### Q5：网络请求需要放到 Isolate 吗？

普通网络 I/O 不需要，因为等待本身不会持续占用 UI Isolate。若响应后的大 JSON 解析或复杂计算导致卡顿，可把计算部分移到其他 Isolate。

### Q6：为什么 `Future(() => heavyWork())` 仍可能卡 UI？

它只是把 `heavyWork` 放到当前 Isolate 的事件队列稍后执行；执行时依然占用 UI Isolate，并没有转移到其他线程或 Isolate。

---

## 8. 易错点

1. 把异步等同于多线程。
2. 认为函数加上 `async` 就不会阻塞 UI。
3. 无依赖请求全部串行 `await`。
4. 忘记返回 `then` 中创建的新 Future。
5. Widget 销毁时不取消 Stream、Timer 或请求回调。
6. 为很小的工作频繁创建 Isolate，忽略创建和消息复制成本。
7. 认为调用 `timeout` 就一定终止了底层任务。

## 9. 自测清单

- [ ] 能画出同步栈、微任务队列和事件队列的执行关系。
- [ ] 能解释 `await` 为什么不阻塞整个 Isolate。
- [ ] 能区分 Future、Stream 和 Isolate 的职责。
- [ ] 能判断三个请求应该串行还是并发。
- [ ] 能说明什么计算会导致 Flutter 掉帧。
- [ ] 能为 Stream、Timer、请求和 Isolate 设计释放或取消逻辑。

## 关联课程

```text
day03/document/03_彻底搞定Dart的异步.htm
day03/code/DartLearn/05_Dart中库的使用/03_使用第三方库.dart
```
