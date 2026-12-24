# Provider、Riverpod、Bloc 的思路与选型

## 一句话结论

Provider 偏向基于 Widget 树的依赖提供与监听；Riverpod 把 Provider 变成独立于 BuildContext、可组合和可覆盖的状态节点；Bloc/Cubit 强调事件或方法输入、不可变 State 输出。选型应依据团队熟悉度、状态复杂度、可测试性和约束需求，而不是热度。

> 课程对应：`_09_state_manager/02_provider_basic.dart`、`main.dart` 与 viewmodel 示例。

## 1. 先区分状态类型

- 临时 UI 状态：选中、展开、动画进度，优先局部 State。
- 共享应用状态：用户、购物车、全局筛选，需要作用域共享。
- 服务端状态：加载、错误、缓存、刷新、分页和并发。
- 持久化状态：需要跨进程保存，状态管理不能代替数据库/存储。

## 2. Provider + ChangeNotifier

```dart
class CounterModel extends ChangeNotifier {
  int _value = 0;
  int get value => _value;

  void increment() {
    _value++;
    notifyListeners();
  }
}
```

```dart
ChangeNotifierProvider(
  create: (_) => CounterModel(),
  child: const App(),
)
```

现代读取语义：

- `context.watch<T>()`：读取并监听，变化时当前 Widget 重建。
- `context.read<T>()`：只读取，不建立重建依赖，常用于回调。
- `context.select<T, R>()`：只监听选出的 R。
- `Consumer<T>` / `Selector`：显式缩小 builder 重建范围。

课程的 Provider.of、Consumer、Selector、MultiProvider 主线仍成立。应避免公开可随意修改的字段，使用意图明确的方法更新并统一 notify。

## 3. Riverpod

核心思路：状态声明为可读取、监听、组合、缓存和覆盖的 provider 节点，使用 `ref` 而非 BuildContext 交互。

优势通常体现在：

- 状态依赖可组合；
- Future/Stream 状态有统一表达；
- 测试中容易覆盖依赖；
- 生命周期可自动释放；
- 同类型的多个 provider 不依赖类型唯一查找。

代价是概念、Provider 类型和可能的代码生成学习成本；团队应统一写法，避免同一项目多套范式混用。

## 4. Bloc 与 Cubit

```text
UI ──event/method──▶ Bloc/Cubit ──state──▶ UI
```

- Cubit：调用方法产生新 State，流程直接。
- Bloc：Event 经处理器转换为 State，事件轨迹更显式。
- BlocBuilder：状态驱动 UI。
- BlocListener：导航、Toast 等一次性副作用。
- BlocSelector/buildWhen：控制重建。

它适合复杂业务流、多人团队、需要明确状态机和可追踪事件的项目；简单页面若机械创建 Event/State/Bloc 可能样板过多。

## 5. 选择参考

| 场景 | 倾向方案 |
| --- | --- |
| 单组件临时状态 | setState / ValueNotifier |
| 中小项目、团队熟悉 Flutter 树模型 | Provider |
| 异步组合多、强调测试覆盖和依赖覆盖 | Riverpod |
| 复杂流程、严格单向数据流、事件审计 | Bloc/Cubit |

这不是硬性规则。更重要的问题：

1. 状态所有者是谁？
2. 谁能修改，通过什么方法？
3. UI 监听的最小切片是什么？
4. 异步加载、取消和错误如何表达？
5. 生命周期与资源由谁释放？
6. 是否能脱离 Widget 做单元测试？

## 6. 不可变状态与副作用

复杂状态建议用不可变快照：新状态用新对象表达，便于比较、回放和测试。不要在 builder 中导航、弹窗或发请求；UI 构建与一次性副作用应分离。

```text
State: loading / data / error
Effect: navigation / dialog / analytics
```

## 7. 高频面试题

### Q1：watch/read/select 有什么区别？

watch 建立依赖并重建当前 Widget；read 一次性取值，不监听；select 只监听选中字段，字段相等时避免无关重建。

### Q2：ChangeNotifier 有什么问题？

简单易用，但 notifyListeners 粒度较粗，可变对象若直接暴露也难追踪修改。可通过小模型、不可变对外视图、Selector 和明确更新方法控制；复杂状态再考虑更强约束方案。

### Q3：为什么状态管理不能替代分层？

状态库解决状态传播和更新组织，不应让 UI 直接承担网络、数据库和业务规则。Repository、UseCase 等职责仍需按项目复杂度分离。

## 易错点与自测

- 全局放置所有状态，扩大生命周期。
- watch 放在页面根导致整页重建。
- builder 中处理导航等副作用。
- ViewModel 直接耦合具体 Widget。
- [ ] 能比较三种方案的状态定位方式。
- [ ] 能说明一次状态更新的最小监听切片。
- [ ] 能根据团队和业务给出选型理由。

## 关联课程与官方资料

- 小马哥：`_09_state_manager`
- [Flutter simple state management](https://docs.flutter.dev/data-and-backend/state-mgmt/simple)
- [Riverpod providers](https://riverpod.dev/docs/concepts2/providers)
- [Flutter Bloc concepts](https://bloclibrary.dev/flutter-bloc-concepts/)

