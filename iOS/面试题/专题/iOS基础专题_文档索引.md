# iOS 基础专题文档索引

> 本索引汇总 Objective-C Block、内存管理、iOS 多线程、Swift Concurrency、SwiftUI、Objective-C Runtime、方法调用、应用启动、性能优化和架构设计专题。已有大专题保留完整版，并提供适合逐题复习的拆分版。

## Block 系列

- [Block 语法本质与变量捕获](Block系列_01_语法本质与变量捕获.md)
- [Block 对象捕获 self 与循环引用](Block系列_02_对象捕获_self与循环引用.md)
- [Block 类型 copy ARC 与 MRC](Block系列_03_Block类型_copy_ARC与MRC.md)
- [Block 完整版](Objective-C%20Block_捕获规则与内存管理.md)

## 内存管理系列

- [内存区域 引用计数 ARC 与 MRC](内存管理系列_01_内存区域_引用计数_ARC与MRC.md)
- [Weak isa 与 SideTable](内存管理系列_02_Weak_isa与SideTable.md)
- [Autorelease Pool Page push 与 pop](内存管理系列_03_AutoreleasePool_Page_push与pop.md)
- [Autorelease Pool 与 RunLoop 线程](内存管理系列_04_AutoreleasePool与RunLoop线程.md)
- [Core Foundation 桥接与循环引用](内存管理系列_05_CoreFoundation桥接与循环引用.md)
- [内存管理完整版](Objective-C%20内存管理_引用计数_Weak_isa_AutoreleasePool.md)

## 多线程系列

- [线程模型与并发工具选型](多线程系列_01_线程模型与并发工具选型.md)
- [数据竞争 atomic 与锁](多线程系列_02_数据竞争_atomic与锁.md)
- [串行队列 多读单写与 Barrier](多线程系列_03_串行队列_多读单写与Barrier.md)
- [Actor MainActor 与 SwiftUI](多线程系列_04_Actor_MainActor与SwiftUI.md)
- [死锁诊断与线程安全实践](多线程系列_05_死锁诊断与线程安全实践.md)
- [多线程完整版](iOS%20多线程与线程安全_GCD_锁_Actor_SwiftUI.md)

## Swift Concurrency 系列

- [Swift Concurrency 与 Sendable 项目实践](Swift并发系列_01_Concurrency与Sendable项目实践.md)

## SwiftUI 系列

- [SwiftUI 状态管理 Observation 与 ObservableObject](SwiftUI系列_01_状态管理_Observation与ObservableObject.md)

## Objective-C Runtime 系列

- [Runtime 概念与类结构](Runtime系列_01_Runtime概念与类结构.md)
- [Runtime 常用 API 与应用](Runtime系列_02_Runtime常用API与应用.md)
- [SEL Method IMP 与类型编码](Runtime系列_03_SEL_Method_IMP与类型编码.md)
- [Method Swizzling 原理应用与坑](Runtime系列_04_MethodSwizzling原理应用与坑.md)
- [objc_msgForward 与完整消息转发](Runtime系列_05_objc_msgForward与完整消息转发.md)
- [Weak 自动置空底层原理](Runtime系列_06_Weak自动置空底层原理.md)

## 方法调用与 Runtime 系列

- [Objective-C 消息发送与方法查找](方法调用系列_01_Objective-C消息发送与方法查找.md)
- [Objective-C 消息转发与动态解析](方法调用系列_02_Objective-C消息转发与动态解析.md)
- [Swift 派发 继承 协议 泛型](方法调用系列_03_Swift派发_继承_协议_泛型.md)
- [Objective-C 与 Swift 互相调用](方法调用系列_04_Objective-C与Swift互相调用.md)
- [load 与 initialize 区别](方法调用系列_05_load与initialize区别.md)
- [Category 底层原理](方法调用系列_06_Category底层原理.md)

## 应用启动与优化系列

- [点击图标到首帧的启动原理](启动优化系列_01_点击图标到首帧的启动原理.md)
- [启动测量与优化实践](启动优化系列_02_启动测量与优化实践.md)

## 综合性能优化系列

- [启动 卡顿 包体积与 WebView 优化](性能优化系列_01_启动卡顿包体积与WebView优化.md)

## 架构设计系列

- [iOS 设计模式与 SOLID 原则](架构设计系列_01_设计模式与SOLID原则.md)

## 推荐复习顺序

1. Block 语法与变量捕获。
2. 引用计数、Weak、isa 和 SideTable。
3. Autorelease Pool 与 RunLoop。
4. 线程模型、数据竞争和多读单写。
5. Actor、MainActor 与 SwiftUI。
6. Runtime 概念、类结构和常用 API。
7. SEL、Method、IMP 和 Method Swizzling。
8. Objective-C 消息发送、objc_msgForward 和消息转发。
9. Swift 派发、协议和泛型。
10. OC/Swift 混编、load/initialize 与 Category。
11. 点击图标后的系统、dyld、Runtime、main 与首帧流程。
12. 启动指标、性能定位与分阶段优化实践。
13. Swift Concurrency、Actor、MainActor、Sendable 与任务取消。
14. 卡顿、包体积和 WebView 综合性能优化。
15. SwiftUI 状态所有权、Observation 与 ObservableObject。
16. 常用设计模式、iOS 架构模式与 SOLID 原则。
