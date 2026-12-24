# Flutter 面试知识体系

> 目标：把零散课程代码和笔记整理成一套可复习、可口述、可追问的 Flutter 面试资料。

## 使用方式

每篇文档统一包含以下部分：

1. **一句话结论**：先建立面试回答的主干。
2. **核心知识**：解释概念、使用场景和关键代码。
3. **高频面试题**：提供可直接口述的参考答案。
4. **追问链路**：从基础问题延伸到原理和工程实践。
5. **易错点**：集中记录容易混淆或写错的内容。
6. **自测清单**：复习后检查是否真正掌握。

## 文档规划

### 01. Dart 语言基础

- [x] [Dart 语言基础与面向对象](01_Dart语言基础/01_Dart语言基础与面向对象.md)
- [x] [Dart 空安全、泛型与类型系统](01_Dart语言基础/02_Dart空安全泛型与类型系统.md)
- [x] [Future、Stream、事件循环与 Isolate](01_Dart语言基础/03_Future_Stream事件循环与Isolate.md)
- [x] [Dart 内存管理与垃圾回收](01_Dart语言基础/04_Dart内存管理与垃圾回收.md)

### 02. Flutter 基础

- [x] [Flutter 环境、工程结构与运行模式](02_Flutter基础/01_Flutter环境工程结构与运行模式.md)
- [x] [StatelessWidget 与 StatefulWidget](02_Flutter基础/02_StatelessWidget与StatefulWidget.md)
- [x] [State 生命周期与 BuildContext](02_Flutter基础/03_State生命周期与BuildContext.md)
- [x] [Key 的分类、作用与使用场景](02_Flutter基础/04_Key的分类作用与使用场景.md)

### 03. Widget 与布局

- [x] [常用基础 Widget](03_Widget与布局/01_常用基础Widget.md)
- [x] [Flutter 约束布局模型](03_Widget与布局/02_Flutter约束布局模型.md)
- [x] [Row、Column、Flex、Stack 与 Wrap](03_Widget与布局/03_Flex_Stack与Wrap布局.md)
- [x] [ListView、GridView、CustomScrollView 与 Sliver](03_Widget与布局/04_滚动组件与Sliver.md)
- [x] [滚动冲突、懒加载与列表性能优化](03_Widget与布局/05_滚动监听冲突与性能优化.md)

### 04. 状态管理与数据流

- [x] [setState 的机制与边界](04_状态管理与数据流/01_setState机制与边界.md)
- [x] [InheritedWidget 与依赖传播](04_状态管理与数据流/02_InheritedWidget与依赖传播.md)
- [x] [Provider、Riverpod、Bloc 的思路与选型](04_状态管理与数据流/03_Provider_Riverpod_Bloc思路与选型.md)
- [x] [页面状态保存与 AutomaticKeepAliveClientMixin](04_状态管理与数据流/04_页面状态保存与保活.md)

### 05. 路由与应用能力

- [x] [Navigator 命令式路由与页面传值](05_路由与应用能力/01_Navigator命令式路由与页面传值.md)
- [x] [声明式路由与深度链接](05_路由与应用能力/02_声明式路由与深度链接.md)
- [x] [主题、国际化和无障碍](05_路由与应用能力/03_主题国际化与无障碍.md)
- [x] [屏幕适配、键盘与安全区域](05_路由与应用能力/04_屏幕适配键盘与安全区域.md)

### 06. 网络、序列化与存储

- [x] [HTTP、Dio、拦截器与请求取消](06_网络序列化与存储/01_HTTP_Dio拦截器与请求取消.md)
- [x] [JSON 序列化与数据模型](06_网络序列化与存储/02_JSON序列化与数据模型.md)
- [x] [Key-Value、文件与数据库](06_网络序列化与存储/03_KeyValue文件与数据库.md)
- [x] [缓存设计、错误处理与弱网策略](06_网络序列化与存储/04_缓存错误处理与弱网策略.md)

### 07. Flutter 核心原理

- [x] [Widget、Element、RenderObject 三棵树](07_Flutter核心原理/01_Widget_Element_RenderObject三棵树.md)
- [x] [build、layout、paint 与 compositing](07_Flutter核心原理/02_构建布局绘制与合成.md)
- [x] [setState 到界面刷新的完整链路](07_Flutter核心原理/03_setState到界面刷新的完整链路.md)
- [x] [一帧的产生、VSync 与性能指标](07_Flutter核心原理/04_一帧的产生_VSync与性能指标.md)
- [x] [Flutter Engine、Dart VM 与线程模型](07_Flutter核心原理/05_FlutterEngine_DartVM与线程模型.md)

### 08. 平台交互与混合开发

- [x] [Platform Channel 与消息编解码](08_平台交互与混合开发/01_PlatformChannel与消息编解码.md)
- [x] [Plugin 的结构与注册流程](08_平台交互与混合开发/02_Plugin结构与注册流程.md)
- [x] [Flutter 与 Android/iOS 混合开发](08_平台交互与混合开发/03_Flutter与Android_iOS混合开发.md)
- [x] [PlatformView 的原理、模式与性能问题](08_平台交互与混合开发/04_PlatformView原理模式与性能.md)

### 09. 动画与自定义绘制

- [x] [隐式动画与显式动画](09_动画与自定义绘制/01_隐式动画与显式动画.md)
- [x] [AnimationController、Ticker 与生命周期](09_动画与自定义绘制/02_AnimationController_Ticker与生命周期.md)
- [x] [Hero、交错动画与路由转场](09_动画与自定义绘制/03_Hero交错动画与路由转场.md)
- [x] [CustomPainter 与自定义 RenderObject](09_动画与自定义绘制/04_CustomPainter与自定义RenderObject.md)

### 10. 工程化、测试与发布

- [x] [工程分层、模块化与依赖管理](10_工程化测试与发布/01_工程分层模块化与依赖管理.md)
- [x] [单元测试、Widget 测试与集成测试](10_工程化测试与发布/02_单元Widget与集成测试.md)
- [x] [性能分析、内存泄漏与常见优化](10_工程化测试与发布/03_性能分析内存泄漏与优化.md)
- [x] [多环境配置、打包、签名与发布](10_工程化测试与发布/04_多环境配置打包签名与发布.md)
- [x] [CI/CD、代码规范与质量保障](10_工程化测试与发布/05_CI_CD代码规范与质量保障.md)

### 11. 面试冲刺

- [x] [Flutter 高频面试速答](11_面试冲刺/01_高频面试速答.md)
- [x] [Flutter 源码原理追问链](11_面试冲刺/02_源码原理追问链.md)
- [x] [Flutter 场景设计与故障排查](11_面试冲刺/03_场景设计与故障排查.md)
- [x] [Flutter 七天冲刺与模拟面试](11_面试冲刺/04_七天冲刺与模拟面试.md)

## 推荐学习顺序

```text
Dart 基础
  → Widget 与生命周期
  → 布局与滚动
  → 状态管理、路由、网络和存储
  → 三棵树、渲染与线程模型
  → 平台交互、性能和工程化
  → 高频速答、追问链和模拟面试
```

## 内容状态

- `[x]` 已完成
- `[ ]` 待整理

