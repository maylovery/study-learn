# OC 底层详解

《01-OC底层/要点.md》中的每个知识点单独展开为一篇，每篇包含：原理与源码结构 → 可运行的示例（附输出和解释）→ 常见坑 → 高频问法 → 结合掌上大学项目。

| # | 文档 | 核心内容 | 示例 |
|---|---|---|---|
| 01 | [对象、类与元类](01-对象、类与元类.md) | 对象本质、三种对象、isa 走位、isa 位域、class_rw_t/ro_t/rw_ext_t、对象大小、Tagged Pointer | clang 重写、LLDB 解析 isa、runtime 打印类信息、计算对象大小、Tagged Pointer 判断、多线程赋值崩溃 |
| 02 | [消息机制](02-消息机制.md) | objc_msgSend 快速/慢速查找、cache_t、super 本质、动态方法解析、消息转发 | 直接调用 objc_msgSend、动态添加方法、快速/慢速转发、多播代理、NSProxy、unrecognized selector 防护 |
| 03 | [Category、Extension、load 与 initialize](03-Category、Extension、load与initialize.md) | category_t、attachCategories、“覆盖”原理、为什么不能加成员变量、+load/+initialize 时机与顺序 | 调用被覆盖的原方法、+load 顺序、+initialize 多次调用与被分类覆盖 |
| 04 | [关联对象](04-关联对象.md) | API 与策略、两层哈希表结构、设置与释放流程、weak 关联、dealloc 回调 | 埋点属性、扩大点击区域、验证释放时机、weak 关联、hu_onDealloc |
| 05 | [内存管理](05-内存管理.md) | MRC/ARC、所有权修饰符、返回值优化、extra_rc 与 SideTable、weak 实现、dealloc 流程、属性修饰符、深浅拷贝、CF 桥接、Zombie | 内存分区、weak 陷阱、dealloc 中创建 weak 崩溃、dealloc 顺序、atomic 不安全、copy 修饰可变集合崩溃 |
| 06 | [AutoreleasePool](06-AutoreleasePool.md) | 编译结果、AutoreleasePoolPage、push/autorelease/pop、主线程 RunLoop Observer、子线程与 GCD | 打印自动释放池、__autoreleasing 验证、主线程释放时机、循环中的内存峰值 |
| 07 | [RunLoop](07-RunLoop.md) | 与线程的关系、Mode/Source/Timer/Observer、一次循环的流程、与 UI 刷新/GCD 的关系 | 状态监听、调用栈解读、Timer 滑动停止、常驻线程、卡顿监控、空闲任务调度 |
| 08 | [Block](08-Block.md) | 结构、三种类型与 copy、变量捕获、__block 与 __forwarding、循环引用、签名与动态调用 | 类型判断、栈 Block 问题、捕获结果、__block 地址变化、各种循环引用、NSInvocation 调用 Block |
| 09 | [KVO 与 KVC](09-KVO与KVC.md) | isa-swizzling 原理、手动触发、依赖键、集合 KVO、常见崩溃、KVC 查找顺序、集合运算符 | 验证 KVO 子类与方法、will/did 顺序、手写 KVO、验证 KVC 成员变量查找顺序 |
| 10 | [Method Swizzling](10-MethodSwizzling.md) | API、标准写法、6 个坑、保存原 IMP 的安全写法、应用场景、fishhook、Aspects | 页面曝光 hook、交换到父类的崩溃、_cmd 改变、类簇防护、点击埋点、hook NSLog |
| 11 | [类的加载流程](11-类的加载流程.md) | dyld 与 runtime 协作、_objc_init、_read_images、realize、懒加载/非懒加载类、non-fragile ivars、load_images | OBJC_PRINT 环境变量、统计 OC section、ivar 偏移变量、监听镜像加载 |
| 12 | [其他高频点](12-其他高频点.md) | NSTimer 循环引用、NSProxy、野指针与 Zombie、@synchronized、@dynamic、performSelector、协议、nil/NSNull、instancetype | GCD Timer 封装、NSProxy 伪装、Zombie 定位、@synchronized 陷阱、@dynamic 属性、NSInvocation 多参数调用 |

> 源码版本说明：runtime 相关代码以 objc4-818 及之后的版本为主，做了简化以便阅读；不同版本的字段名、细节可能略有差异，面试时说明“以某版本为例”即可。
> 示例中的地址、部分输出与运行环境有关，重点关注规律。
