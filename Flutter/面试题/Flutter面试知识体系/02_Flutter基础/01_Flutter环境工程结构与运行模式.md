# Flutter 环境、工程结构与运行模式

## 一句话结论

Flutter 工程由 Dart 业务代码、资源配置和各平台宿主工程组成；开发阶段使用 Debug，性能分析使用 Profile，正式交付使用 Release。Hot Reload 保留运行状态并更新代码，Hot Restart 会重新启动 Dart 应用状态。

> 课程对应：day04 的第一个 Flutter 程序，从 `main`、`runApp`、`MaterialApp`、`Scaffold` 开始建立应用。

---

## 1. 最小 Flutter 应用

```dart
import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(child: Text('Hello Flutter')),
      ),
    );
  }
}
```

启动主线：

```text
main()
  → runApp(rootWidget)
  → 框架把根 Widget 挂到视图
  → 创建并更新 Element / RenderObject
  → layout、paint、composite
  → 屏幕显示
```

- `runApp` 接收根 Widget。
- `MaterialApp` 提供主题、路由、本地化等 Material 应用能力。
- `Scaffold` 提供页面级结构，如 AppBar、body、浮动按钮和抽屉。
- Widget 是不可变配置，不等同于最终绘制对象。

---

## 2. 常见工程目录

```text
project/
├── lib/                 Dart/Flutter 主代码
│   └── main.dart        常见入口
├── test/                单元测试和 Widget 测试
├── integration_test/    集成测试
├── assets/              自定义资源目录，名称可自定
├── android/             Android 宿主工程
├── ios/                 iOS 宿主工程
├── web/                 Web 宿主资源
├── macos/ windows/ linux/
├── pubspec.yaml         包信息、依赖、资源、字体
├── pubspec.lock         已解析依赖版本
└── analysis_options.yaml 静态分析规则
```

实际项目中的 `lib` 推荐按业务规模组织，而不是机械套模板：

```text
lib/
├── app/          应用入口、路由、主题
├── core/         网络、存储、错误、通用能力
├── features/     按业务功能分模块
└── shared/       跨业务复用组件
```

面试时重点说明依赖方向和职责边界，而不是背目录名。

---

## 3. `pubspec.yaml`

```yaml
name: interview_app
environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter

flutter:
  uses-material-design: true
  assets:
    - assets/images/
```

它主要负责：

- Dart SDK 约束；
- 普通依赖和开发依赖；
- Flutter 资源与字体声明；
- 包名称、版本等元数据。

`pubspec.lock` 锁定实际解析版本；应用项目通常应提交它，以保证团队和 CI 使用一致依赖。

---

## 4. 三种运行模式

| 模式 | 用途 | 主要特点 |
| --- | --- | --- |
| Debug | 日常开发 | 断言和调试能力开启，支持 Hot Reload，不适合性能结论 |
| Profile | 性能分析 | 接近 Release，保留性能追踪能力 |
| Release | 上线交付 | 优化启动、执行和包体，关闭调试服务与断言 |

常见命令：

```bash
flutter run
flutter run --profile
flutter run --release
flutter test
flutter analyze
```

性能问题必须优先在真机 Profile 模式验证。Debug 模式包含断言、调试服务和不同编译策略，卡顿数据不具有发布代表性。

---

## 5. Hot Reload、Hot Restart 与重新运行

### Hot Reload

- 将更新后的 Dart 代码注入运行中的 VM；
- 通常保留 State 和当前页面；
- 触发 Widget 树重建；
- 不会重新执行 `main` 和 `initState`。

### Hot Restart

- 重新启动 Dart 应用；
- 丢失当前 Dart 状态；
- 重新执行 `main`。

### Full Restart

- 原生宿主与 Flutter 引擎整体重新启动；
- 修改原生代码、插件注册或部分启动配置时需要。

不能热重载成功的典型情况：修改原生代码、静态字段初始化预期、枚举/泛型结构发生不兼容变化等。

---

## 6. AOT 与 JIT 的面试表达

移动端 Debug 模式需要快速开发循环和 Hot Reload，因此运行时保留 VM 调试能力；Release 模式通常将 Dart 代码 AOT 编译为目标平台机器码，以获得更好的启动与执行表现。

回答时不要把所有平台都简化成完全相同的产物；Flutter Web 的编译和运行环境与移动端不同。

---

## 7. 高频面试题

### Q1：为什么不能用 Debug 模式测性能？

Debug 模式开启断言、调试和服务扩展，并针对开发迭代而非执行效率优化。应在真机 Profile 模式使用 DevTools 分析，最终用 Release 验证交付表现。

### Q2：Hot Reload 为什么能保留页面状态？

它更新运行中 Isolate 的代码并触发重建，已有 Element 和 State 通常仍保留；因此 `main`、`initState` 不会重新执行。结构变化超出可热更新范围时要 Hot Restart。

### Q3：`MaterialApp` 和 `Scaffold` 有什么区别？

`MaterialApp` 是应用级配置入口，管理主题、路由和本地化等；`Scaffold` 是单个 Material 页面结构。两者层级与职责不同。

### Q4：`pubspec.yaml` 和 `pubspec.lock` 的作用？

前者声明依赖约束和资源，后者记录解析后的确定版本。应用提交 lock 文件可增强构建可重复性。

## 8. 易错点与自测

- 不要用 Debug 帧率得出线上性能结论。
- Hot Reload 不会重新执行 `initState`。
- `build/`、`.dart_tool/` 是生成内容，不是业务源码。
- 不要把所有共享代码都堆进 `utils`。

- [ ] 能写出最小 Flutter 启动代码。
- [ ] 能解释 Debug、Profile、Release 的用途。
- [ ] 能区分 Hot Reload、Hot Restart 和完整重启。
- [ ] 能说明 `pubspec.yaml` 的四项职责。

## 关联课程与官方资料

- 小马哥：`day04`、`_01_helloflutter`
- [Flutter build modes](https://docs.flutter.dev/testing/build-modes)

