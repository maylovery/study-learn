# Swift 底层详解

《02-Swift底层/要点.md》中的每个知识点单独展开为一篇，每篇包含：原理与底层实现 → 可运行的示例（附输出和解释）→ 常见坑 → 高频问法 → 结合掌上大学项目。

| # | 文档 | 核心内容 | 示例 |
|---|---|---|---|
| 01 | [值类型与引用类型](01-值类型与引用类型.md) | 两种语义、mutating、存储位置、类实例内存布局、MemoryLayout、Optional 与枚举的内存 | 直接读取对象内存、结构体字段顺序与大小、Optional/枚举大小、“假”值语义 |
| 02 | [引用计数：strong/weak/unowned](02-引用计数与strong-weak-unowned.md) | refCounts 位布局、side table、weak/unowned 实现、生命周期状态机、提前释放、deinit、Unmanaged | 观察 refCounts 变化、unowned 崩溃、Debug/Release 释放时机差异、C 回调传递对象 |
| 03 | [方法派发](03-方法派发.md) | 静态派发、V-Table、Witness Table、消息派发、去虚化、@inlinable | 查看 SIL 中的 vtable/witness table、协议扩展陷阱、继承 + 默认实现陷阱、@objc 与 dynamic |
| 04 | [协议与泛型](04-协议与泛型.md) | 存在容器、VWT/PWT、泛型实现与特化、some/any、PAT 与类型擦除、POP | 容器大小、内联与装箱的内存对比、两种类型擦除写法、协议组合替代基类 |
| 05 | [写时复制与集合](05-写时复制COW与集合.md) | COW 原理、自定义 COW、意外复制的写法、线程安全、集合性能 | 验证共享存储、像素缓冲 COW、字典原地修改、并发修改崩溃 |
| 06 | [闭包](06-闭包.md) | 内存结构、按引用捕获与捕获列表、逃逸/非逃逸、循环引用、@autoclosure、@Sendable、defer | 共享上下文、循环中捕获、隐式循环引用、延迟求值 |
| 07 | [属性](07-属性.md) | 存储/计算、lazy、属性观察器、static、Property Wrapper（常见用途、线程安全的坑、Codable 缺字段、与宏对比）、访问控制；包装器面试题附答案 | lazy 重复初始化、观察器不触发的场景、static let 线程安全、类型安全的存储包装、加锁包装器丢失更新、class 包装器破坏值语义 |
| 08 | [初始化](08-初始化.md) | 两段式初始化、四项安全检查、指定/便利构造器、继承规则、required、可失败构造器 | 每项安全检查对应的编译错误、构造器自动继承、required init?(coder:) |
| 09 | [错误处理](09-错误处理.md) | throws 的底层实现、try/try?/try!、rethrows、defer、typed throws、NSError 桥接、assert/precondition | defer 与返回值、typed throws、网络层错误模型设计 |
| 10 | [字符串](10-字符串.md) | 内存布局与小字符串、Unicode 视图、String.Index、Substring、与 NSString 的差异、插值 | 小字符串字节、各视图长度、规范等价、emoji 导致的富文本越界、Substring 内存滞留 |
| 11 | [Swift 与 OC 互操作](11-Swift与OC互操作.md) | 暴露给 OC 的条件、-Swift.h、可空性与命名宏、类型桥接、运行时类名、混编工程问题 | 可空性崩溃、桥接成本、NSClassFromString 与模块名 |
| 12 | [编译流程与 ABI 稳定](12-编译流程与ABI稳定.md) | 编译流程与 SIL、名称修饰、优化级别与 WMO、ABI 稳定、模块稳定、Library Evolution、元数据 section | 各阶段产物命令、读懂 SIL、符号还原、.swiftinterface |
| 13 | [反射与元编程](13-反射与元编程.md) | Mirror、HandyJSON 风险、Codable 与容错、KeyPath、Result Builder、Macro | 模型转字典、@Default/LossyArray/多态解析、富文本 Result Builder、编译期校验 URL 的宏 |
| 14 | [Swift 新特性（5.9→6.2）](14-Swift新特性（5.9到6.2）.md) | if/switch 表达式、参数包、~Copyable、Swift 6、typed throws、Mutex/Atomic、6.1/6.2 新特性 | 参数包、非可复制文件句柄、Mutex 计数器、InlineArray、Span |
| 15 | [性能编码实践](15-性能编码实践.md) | final/private、泛型 vs any、集合、inout、字符串、引用计数、@objc、@inlinable、并发、编译性能 | 基准测试工具、各项优化的对比测量、检查清单 |
| 16 | [泛型与关联类型](16-泛型与关联类型.md) | 泛型写法、关联类型、两者区别、primary associated type、where 与条件遵循、some/any/泛型选型、常用场景；面试题附答案 | 条件遵循、类型安全的 UserDefaults、类型安全的 cell 配置、泛型网络请求 |

> 说明：
> - 运行时细节（refCounts 位布局、存在容器布局、字符串内部表示）来自 Swift 运行时源码和公开资料，不同版本可能略有差异；直接读取内存的示例只用于学习和调试。
> - 性能对比请在 Release（-O）、真机下测量，Debug 下的结果没有参考意义。
> - 并发（async/await、Actor、Sendable、Swift 6 迁移）的详细内容在《03-多线程与并发》中。
