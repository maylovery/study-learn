# 单元测试、Widget 测试与集成测试

## 一句话结论

Flutter 测试应形成金字塔：大量快速的单元测试验证纯逻辑，足够的 Widget 测试验证组件交互，少量集成测试在真实应用环境覆盖关键链路；课程里的 `flutter_driver` 方案已经过时，新项目使用 `integration_test`。

> 课程对应：day22 `test_demo` 包含 Counter 单元测试、Contacts Widget 测试和 flutter_driver 集成测试。

## 1. 三类测试的取舍

| 类型 | 验证范围 | 速度 | 真实度 | 常见对象 |
| --- | --- | --- | --- | --- |
| Unit | 函数、类、ViewModel、Repository | 最快 | 较低 | 业务规则、数据转换 |
| Widget | Widget 子树和交互 | 快 | 中等 | 页面状态、布局、点击 |
| Integration | 完整 App 或大模块 | 慢 | 最高 | 登录、下单、深链、插件 |

集成测试成本高且定位失败原因较慢，不能替代低层测试；单元测试也无法证明真实页面和插件链路可用。

## 2. 单元测试与隔离

```dart
void main() {
  late Counter counter;

  setUp(() {
    counter = Counter();
  });

  test('increment adds one', () {
    counter.increment();
    expect(counter.value, 1);
  });
}
```

课程 Counter 示例用 `setUpAll` 创建同一个可变对象，后面的测试依赖前面测试执行后的值，会产生顺序耦合。应使用 `setUp` 为每个测试创建全新对象，使测试可单独、并行和乱序执行。

测试异步逻辑时显式等待 Future，并用 Fake/Stub 控制依赖结果。优先手写轻量 Fake；交互验证复杂时再使用 Mock 框架。

## 3. Widget 测试

```dart
testWidgets('tap updates counter', (tester) async {
  await tester.pumpWidget(const MaterialApp(home: CounterPage()));

  expect(find.text('0'), findsOneWidget);
  await tester.tap(find.byKey(const Key('increment')));
  await tester.pump();
  expect(find.text('1'), findsOneWidget);
});
```

常用能力：

- `pumpWidget` 建立根 Widget；
- `find` 查找文本、类型、Key 或语义；
- `tap`、`drag`、`enterText` 模拟操作；
- `pump` 推进一帧或指定时间；
- `pumpAndSettle` 等到调度稳定。

无限动画、持续 Timer 或未完成的异步任务会让 `pumpAndSettle` 超时。需要控制推进时间时使用精确 `pump(duration)`，不要把 settle 当万能等待。

## 4. 可测试性设计

- 业务逻辑从 Widget 提取到可注入的对象；
- 时间、随机数、网络、存储通过接口注入；
- Key 用于稳定定位，但不要给每个 Widget 滥加 Key；
- 文案会国际化时，可按 Key、类型或语义查找；
- 测试行为和输出，不要过度绑定内部实现。

测试 Provider/Riverpod/Bloc 时，为容器注入 Fake 依赖，不连接真实生产服务。

## 5. Golden 测试

Golden test 把 Widget 渲染结果与基准图片逐像素比较，适合设计系统、复杂布局和视觉回归：

```dart
await expectLater(
  find.byType(ProfileCard),
  matchesGoldenFile('goldens/profile_card.png'),
);
```

字体、操作系统、渲染器、像素比和 Flutter 版本都可能造成差异，因此应固定测试环境，在评审后更新基准图。Golden 验证视觉，不替代交互、语义和业务测试。

## 6. 当前集成测试写法

```dart
import 'package:integration_test/integration_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('critical purchase flow', (tester) async {
    app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('buy')));
    await tester.pumpAndSettle();
    expect(find.text('Success'), findsOneWidget);
  });
}
```

文件通常放在 `integration_test/`，可以运行在设备或模拟器上，并继续使用 `flutter_test` 的 Finder 和 WidgetTester。

课程使用 `test_driver/`、`enableFlutterDriverExtension()` 和独立 FlutterDriver 进程，这是旧方案；维护旧项目时要识别，新增测试应优先迁移到官方 `integration_test`。

## 7. 测试 Plugin 与平台能力

单元/Widget 测试中可 mock MethodChannel 或把平台能力抽象成接口。真正验证相机、权限、通知和原生 SDK，需要集成测试与目标平台设备。

官方 `integration_test` 能驱动 Flutter UI，但不能直接操作系统权限弹窗等原生 UI；可通过预授权、平台测试框架或设备实验室补齐。

## 8. 覆盖率与测试质量

覆盖率用于发现未测试区域，不代表断言有效。比“追求 100%”更重要的是覆盖：

- 核心业务分支和边界值；
- 错误、超时、取消和重试；
- 状态恢复与重复操作；
- 关键用户路径；
- 曾经发生的缺陷回归。

测试命名应表达条件、行为和结果，失败时无需打开实现就能理解。

## 9. 高频面试题

### Q1：Widget 测试和集成测试有什么区别？

Widget 测试在测试 Binding 管理的环境中验证 Widget 子树，速度快；集成测试构建完整 App 并运行在目标设备环境，能覆盖更真实的跨模块和插件链路。

### Q2：pump 和 pumpAndSettle 有什么区别？

pump 推进一帧或指定虚拟时间；pumpAndSettle 连续 pump 直到不再调度新帧。存在无限动画时后者可能永远无法稳定。

### Q3：为什么测试不能共享可变对象？

共享状态让结果依赖执行顺序，并行或单独运行可能失败。每个测试应自行 Arrange，保持隔离和可重复。

### Q4：Mock 越多越好吗？

不是。过度 Mock 会让测试绑定调用细节且难维护。能用真实纯对象或简单 Fake 时优先使用，只在外部依赖或交互验证必要时 Mock。

## 易错点与自测

- 用 setUpAll 共享会变化的测试对象。
- 所有异步 UI 都无脑 pumpAndSettle。
- 继续为新项目编写 flutter_driver。
- 把覆盖率百分比当成质量结论。
- [ ] 能设计一套测试金字塔。
- [ ] 能解释 Fake、Stub、Mock 的使用取舍。
- [ ] 能把旧 flutter_driver 用例迁到 integration_test。

## 关联课程与官方资料

- 小马哥：`day22/code/test_demo`、`day22/document/Flutter测试.htm`
- [Testing Flutter apps](https://docs.flutter.dev/testing/overview)
- [Integration testing](https://docs.flutter.dev/testing/integration-tests)
