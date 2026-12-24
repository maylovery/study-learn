# Dart 内存管理与垃圾回收

## 一句话结论

Dart 使用自动内存管理：对象通常分配在 Isolate 自己的堆中，垃圾回收器从根对象出发判断可达性并回收不可达对象。GC 只能回收 Dart 对象，不能替你取消监听、关闭控制器或释放原生资源。

> 小马哥 Dart 基础课程主要讲对象模型和 Isolate 异步，本篇是面试所需的原理补充，并与 Flutter 生命周期和性能问题连接起来。

---

## 1. 栈、堆与对象生命周期

理解层面可以先建立这个模型：

- **调用栈**：保存函数调用帧、局部执行状态等，函数返回后相应帧退出。
- **堆**：保存动态创建、生命周期不由单个调用帧决定的对象。
- **根对象**：当前栈、静态字段、活动闭包等能够直接到达的引用起点。

```dart
class User {
  User(this.name);
  final String name;
}

void createUser() {
  final user = User('why');
  print(user.name);
}
```

当 `createUser` 返回，并且没有其他引用持有这个 `User` 时，该对象会变为不可达，之后可以被垃圾回收。

“离开作用域”不等于立刻释放；它只可能让对象变得不可达，具体回收时机由运行时决定。

---

## 2. 可达性与垃圾回收

### 2.1 什么对象可以被回收

垃圾回收关心对象是否还能从根引用到达，而不是开发者是否“还想用它”。

```text
Root → A → B       C → D
```

如果没有根能够到达 `C`，那么即使 `C` 与 `D` 互相引用，它们也可以被回收。自动 GC 能处理不可达的循环引用。

### 2.2 为什么不能依赖立即回收

GC 会综合分配压力、堆状态和运行时策略选择时机。因此：

- 不要依赖某对象在某一行代码后立即销毁；
- 不要把释放数据库、文件、订阅等资源寄托在 GC 时机上；
- 需要确定释放的资源，应提供并调用 `dispose`、`close`、`cancel`。

---

## 3. 分代回收的基本思路

许多对象生命周期很短，例如一次 `build` 中创建的临时 Widget 配置。Dart VM 会利用“多数新对象很快死亡”的特点进行分代管理。

概念上可理解为：

- **新生代**：新对象进入的区域，回收更频繁，重点快速处理短命对象；
- **老生代**：多次存活或生命周期较长的对象，回收频率相对低，但扫描成本更高。

面试中不必死背某个版本的具体算法名，重点说明：

1. GC 通过可达性判断存活；
2. 分代假设让短命对象可以被更高效地处理；
3. GC 工作仍然有成本，频繁大量分配会增加回收压力。

---

## 4. Isolate 的内存隔离

每个 Isolate 通常有独立的堆和事件循环：

```text
UI Isolate                  Worker Isolate
┌──────────────┐            ┌──────────────┐
│ Heap         │  message   │ Heap         │
│ Event Loop   │ ─────────▶ │ Event Loop   │
└──────────────┘            └──────────────┘
```

这种设计避免多个 Isolate 随意修改同一可变对象，降低共享内存并发的复杂度。代价是：

- 通信需要消息传递；
- 可变对象通常不能直接共享；
- 大数据传输可能产生复制和时间成本。

所以将大计算移到 Isolate 时，要同时评估计算收益和数据传输成本。

---

## 5. Dart 对象泄漏与资源泄漏

### 5.1 内存泄漏的本质

在 GC 语言中，“泄漏”通常不是对象永远无法回收，而是**对象仍被意外引用，导致它一直可达**。

常见引用链：

```text
全局单例
  → 监听器列表
    → 页面回调闭包
      → State / BuildContext
        → 页面对象图
```

页面已经退出，但全局对象仍保存监听回调，整个页面相关对象就可能无法回收。

### 5.2 常见来源

- `StreamSubscription` 没有取消；
- `Timer` 周期任务没有停止；
- `AnimationController`、`TextEditingController`、`ScrollController` 没有释放；
- EventBus、ChangeNotifier、原生 SDK 的监听没有移除；
- 全局缓存无限增长；
- 闭包长期捕获 `BuildContext`、`State` 或大对象；
- 异步任务结束后仍尝试更新已销毁页面。

### 5.3 GC 不负责业务资源生命周期

下面这些对象即使最终会被 GC，也应该主动释放：

```dart
class _SearchPageState extends State<SearchPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController animationController;
  late final TextEditingController textController;
  StreamSubscription<String>? subscription;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    textController = TextEditingController();
  }

  @override
  void dispose() {
    timer?.cancel();
    subscription?.cancel();
    textController.dispose();
    animationController.dispose();
    super.dispose();
  }
}
```

创建资源的一方通常负责释放，所有权越清晰，泄漏越少。

---

## 6. 闭包与意外持有

闭包会捕获其实际使用的外部变量。短生命周期闭包通常没有问题，危险在于闭包被长生命周期对象保存。

```dart
void registerCallback(GlobalManager manager, BuildContext context) {
  manager.onEvent = () {
    Navigator.of(context).pop();
  };
}
```

如果 `manager` 是全局单例，这个回调可能长期持有 `context`，进而持有页面 Element 链。

改进思路：

- 页面销毁时注销回调；
- 避免全局对象保存页面级回调；
- 只捕获真正需要的小数据，而不是整个上下文；
- 通过有生命周期约束的状态管理或消息机制传递事件。

---

## 7. 缓存设计

缓存是“有意持有”，也可能成为内存问题。

设计缓存至少要回答：

- 最大条目数或最大字节数是多少？
- 使用 LRU、TTL 还是业务主动失效？
- 收到内存压力信号时是否清理？
- 图片、JSON 模型和页面状态是否重复保存？
- key 是否会无限增长？

```dart
class SimpleCache<K, V> {
  SimpleCache(this.maxEntries);

  final int maxEntries;
  final Map<K, V> _values = <K, V>{};

  void put(K key, V value) {
    if (_values.length >= maxEntries && !_values.containsKey(key)) {
      _values.remove(_values.keys.first);
    }
    _values[key] = value;
  }
}
```

这个例子只表达“缓存必须有边界”，生产环境还要实现真正的访问顺序、并发策略和失效规则。

---

## 8. 内存抖动与性能

对象最终能回收，不代表分配没有成本。短时间创建大量对象会带来：

- 分配成本；
- 更频繁的 GC；
- GC 暂停或后台工作压力；
- 帧预算紧张时的卡顿风险。

优化原则：

1. 先用 DevTools 和 Profile 模式确认问题，不凭感觉优化；
2. 避免在高频路径中制造大量不必要临时对象；
3. 合理使用 `const` 表达稳定不可变配置；
4. 图片按显示尺寸解码，避免远大于屏幕需求；
5. 长列表使用懒构建，控制缓存范围；
6. 不要为减少分配而引入难维护的全局对象池。

Widget 对象通常轻量且设计为频繁创建。不能看到 `build` 创建对象就武断认定是内存问题。

---

## 9. 如何排查内存问题

建议流程：

1. 在 **Profile 模式**复现稳定路径，例如反复进入并退出同一页面；
2. 观察内存曲线是否在 GC 后回落；
3. 对比操作前后的堆快照；
4. 查找目标页面、State、Controller 的存活实例；
5. 查看 retaining path，找出是谁仍在持有它；
6. 修复监听、缓存或闭包引用后重复验证。

仅凭内存曲线上升不能直接认定泄漏。运行时可能保留已申请的堆空间，重点应看活跃对象是否持续增长、页面退出后目标实例是否仍被持有。

---

## 10. 高频面试题

### Q1：Dart 如何判断对象可以回收？

垃圾回收器从根对象出发遍历引用关系，无法从根到达的对象可以被回收。循环引用只要整体不可达，也可以被 GC 处理。

### Q2：有 GC 为什么 Flutter 还会内存泄漏？

GC 只能回收不可达对象。如果全局监听、缓存、Timer 或闭包仍引用页面对象，它们仍然可达，就不会被回收。另外原生句柄和订阅等资源也需要显式释放。

### Q3：`dispose` 和 GC 有什么区别？

`dispose` 是业务或框架定义的确定性资源释放时机，用于取消监听、停止动画、关闭控制器；GC 的时机不确定，负责回收不可达的 Dart 内存，二者职责不同。

### Q4：Isolate 是否共享堆？

通常不共享可变对象堆，每个 Isolate 有独立堆和事件循环，通过消息传递通信。这降低了共享状态竞争，但会引入通信和大数据传输成本。

### Q5：频繁创建 Widget 会导致严重 GC 问题吗？

Widget 是轻量不可变配置，Flutter 设计上允许频繁创建。是否有问题要用性能和内存工具验证；更常见的大头是图片、无限缓存、列表范围、控制器和未释放监听。

---

## 11. 易错点

1. 把变量离开作用域理解成对象立即释放。
2. 认为循环引用一定会泄漏。
3. 认为有 GC 就不需要 `dispose`。
4. 只看进程内存上涨，不分析存活对象和引用链。
5. 缓存没有容量和失效策略。
6. 长生命周期闭包捕获页面 `BuildContext`。
7. 为避免创建轻量 Widget 而过度设计对象池。

## 12. 自测清单

- [ ] 能用可达性解释对象何时可以被回收。
- [ ] 能说清 GC、`dispose` 和资源所有权的区别。
- [ ] 能列出五种 Flutter 常见泄漏来源。
- [ ] 能解释闭包为什么可能持有整个页面对象图。
- [ ] 能说明 Isolate 内存隔离的收益与成本。
- [ ] 能描述一次使用 DevTools 排查页面泄漏的流程。

## 关联课程

```text
day03/code/DartLearn/04_Dart的面向对象
day03/document/03_彻底搞定Dart的异步.htm
```
