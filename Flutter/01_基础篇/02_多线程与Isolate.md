# 多线程与Isolate

面对耗时任务，先判断主要开销在等待 I/O 还是执行 Dart 计算，再决定是否引入工作 isolate。

## Dart 如何并行执行多个任务？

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

## Dart 是不是单线程模型？它是如何运行的？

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

延伸阅读：[Future、Stream、事件循环与 Isolate](../面试题/Flutter面试知识体系/01_Dart语言基础/03_Future_Stream事件循环与Isolate.md)
