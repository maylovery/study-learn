## 补充

### 1. 哪些情况下使用kvo会崩溃，怎么防护崩溃

### 2. NSNotification相关

- 实现原理（结构设计、通知如何存储的、name&observer&SEL之间的关系等）
- 通知的发送时同步的，还是异步的
- NSNotificationCenter接受消息和发送消息是在一个线程里吗？如何异步发送消息
- NSNotificationQueue是异步还是同步发送？在哪个线程响应
- NSNotificationQueue和runloop的关系
- 如何保证通知接收的线程在主线程
- 页面销毁时不移除通知会崩溃吗
- 多次添加同一个通知会是什么结果？多次移除通知呢
- 下面的方式能接收到通知吗？为什么

```objc
// 发送通知
[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleNotification:) name:@"TestNotification" object:@1];
// 接收通知
[NSNotificationCenter.defaultCenter postNotificationName:@"TestNotification" object:nil];
```

### 3. 一个`int`变量被 `__block` 修饰与否的区别？block的变量截获
### 4. `Block`访问对象类型的`auto变量`时，在`ARC和MRC`下有什么区别
### 1. 源码的学习

- AFN
- SDWebImage
- JSPatch、Aspects(虽然一个不可用、另一个不维护，但是这两个库都很精炼巧妙，很适合学习)
- Weex/RN, 笔者认为这种前端和客户端紧密联系的库是必须要知道其原理的
- CTMediator、其他router库，这些都是常见的路由库，开发中基本上都会用到

### 2. 架构设计

- 手动埋点、自动化埋点、可视化埋点
- MVC、MVP、MVVM设计模式
- 常见的设计模式
- 单例的弊端
- 常见的路由方案，以及优缺点对比
- 如果保证项目的稳定性
- 设计一个图片缓存框架(LRU)
- 如何设计一个git diff
- 设计一个线程池？画出你的架构图
- 你的app架构是什么，有什么优缺点、为什么这么做、怎么改进

### 3. 其他问题

- PerformSelector & NSInvocation优劣对比
- oc怎么实现多继承？怎么面向切面（可以参考Aspects深度解析-iOS面向切面编程）
- 哪些bug会导致崩溃，如何防护崩溃
- 怎么监控崩溃
- app的启动过程（考察LLVM编译过程、静态链接、动态链接、runtime初始化）
- 沙盒目录的每个文件夹划分的作用
- 简述下match-o文件结构

### 4. 描述一个ViewController的生命周期

### 5. 如何解决TableView卡的问题？

### 6. Swfit和Objective-C的联系，Swift比Objective-C有什么优势？

### 7. 举例说明Swfit里面有哪些是Objective-C中没有的？

### 8. 请在1000万个整型数据中以最快的速度找出其中最大的1000个数？

## 小码哥底层

### 1 / NSObject内存问题

- Objective-C的对象、类主要是基于C\C++的什么数据结构实现的？
- 一个NSObject对象占用多少内存？
- 一个OC对象在内存中是如何布局的？
- 思考：Studuent继承自Person 一个Person对象、一个Student对象占用多少内存空间？
- 创建一个实例对象，至少需要多少内存？`class_getInstanceSize([NSObject class]);`
- 创建一个实例对象，实际上分配了多少内存？`malloc_size((__bridge const void *)obj);`

### 2 / OC对象的分类

- 对象的isa指针指向哪里？类的isa ;元类的isa指向
- instance对象在内存中存储的信息包括
- OC的类信息存放在哪里？
- class对象在内存中存储的信息主要包括?

### 3 / OC对象的数据类型

- struct objc_class的结构
- iOS用什么方式实现对一个对象的KVO？(KVO的本质是什么？)
- 如何手动触发KVO？
- 直接修改成员变量会触发KVO么？
- 通过KVC修改属性会触发KVO么？
- KVC的赋值和取值过程是怎样的？原理是什么？
  - setValueforkey查找方法的顺序，查找成员变量的顺序
  - valueForKey的查找顺序

### 4 / Category相关

- Category的底层结构
- Category的加载处理过程
- Category的使用场合是什么？
- Category的实现原理
- Category和Class Extension的区别是什么？
- Category中有load方法吗？
  - load的过程
  - load方法是什么时候调用的？
  - load 方法能继承吗？
- load、initialize方法的区别什么？
  - 它们在category中的调用的顺序？
  - 以及出现继承时他们之间的调用过程？
- Category能否添加成员变量？
  - 如果可以，如何给Category添加成员变量？
- 关联对象的原理（数据结构）

### 5 / Block相关

- block的原理是怎样的？本质是什么？数据结构
- block的变量捕获
- block的类型
- block的copy
- __block的作用是什么？有什么使用注意点？
  - __block的内存管理： 引用变量的 retain release时机
  - block的__forwarding指针
- block的属性修饰词为什么是copy？使用block有哪些使用注意？
- block在修改NSMutableArray，需不需要添加__block？
- block上如何解决循环引用问题？

### 6 / Runtime

- 讲一下 OC 的消息机制
- 什么是Runtime？平时项目中有用过么？
- Runtime项目中的具体应用
- isa / 共用体（union）/ 位域
- Class的结构 object-class的数据结构
  - class_rw_t 中成员
  - class_ro_t 中成员
  - method_t 中成员
- objc_msgSend执行流程
  - 消息发送
  - 动态方法解析
  - 消息转发
- 如何动态添加方法
- Runtime的应用
  - 01 – 查看私有成员变量
  - 02 – 字典转模型
  - 替换方法实现
  - 关联对象
  - 消息异常处理
- 简易描述一下 类 的 Runtime API
- 简易描述一下 成员变量 的 Runtime API
- 简易描述一下 属性 的 Runtime API
- 简易描述一下 方法 的 Runtime API

### 7 / Runloop相关

- 讲讲 RunLoop，项目中有用到吗？
- 获取RunLoop对象 （Foundation / Core Foundation）
- runloop内部实现逻辑？
  - RunLoop相关的类（5个）
- runloop和线程的关系？
- timer 与 runloop 的关系？
- 程序中添加每3秒响应一次的NSTimer，当拖动tableview时timer可能无法响应要怎么解决？
- runloop 是怎么响应用户操作的， 具体流程是什么样的？
- 说说runLoop的几种状态
- runloop的mode作用是什么？
- RunLoop在实际开中的应用
  - 控制线程生命周期（线程保活）
  - 解决NSTimer在滑动时停止工作的问题
  - 监控应用卡顿
  - 性能优化

### 8 / 多线程

- 同步/异步；你理解的多线程？
- iOS的多线程方案有哪几种？你更倾向于哪一种？
- 你在项目中用过 GCD 吗？
- GCD 的队列类型
- (A,B,C )执行之后再执行D任务
- 如何实现多读单写？
- 说一下 OperationQueue 和 GCD 的区别，以及各自的优势
- 线程安全的处理手段有哪些？
- OC你了解的锁有哪些？在你回答基础上进行二次提问；
  - 自旋和互斥对比？
  - 哪些是可以实现递归锁
  - 使用以上锁需要注意哪些？
  - 用C/OC/C++，任选其一，实现自旋或互斥？口述即可！

### 9 / 内存优化

- 使用CADisplayLink、NSTimer有什么注意点？
- NSTimer准时吗？ 用过GCD定时器吗？
- iOS程序的内存布局 / 介绍下内存的几大区域
- 讲一下你对 iOS 内存管理的理解
  - 内存管理的方案有哪些
  - 如何判断一个指针是否为Tagged Pointer？
- OC对象的内存管理
  - 引用计数的存储
  - 简单描述下对象 dealloc 的过程
- ARC 都帮我们做了什么？ LLVM + Runtime
- weak指针的实现原理
- autorelease对象在什么时机会被调用release
  - autoreleasepool的 底层数据结构？
- 方法里有局部对象， 出了方法后会立即释放吗
  - iOS在主线程的Runloop中注册的2个Observer

### 10 / 性能优化

- iOS 中CUP / GPU的作用
- 列表卡顿的原因可能有哪些？你平时是怎么优化的？
- 什么是离屏渲染
- 如何卡顿检测？
- 你在项目中是怎么优化内存的？
- 优化你是从哪几方面着手？
- 遇到tableView卡顿嘛？会造成卡顿的原因大致有哪些？
- 如何进行耗电优化
- 怎样App启动优化
- 你们app包大小是多少，做过包优化吗？怎么优化的？

### 11 / 设计模式与架构

- 讲讲 MVC、MVVM、MVP，以及你在项目里具体是怎么写的？
- 你自己用过哪些设计模式？
- 一般开始做一个项目，你的架构是如何思考的？

## 慕课网面试题

### 1 / UI相关

- UITableView的重用机制
- 如何保持数据源同步
- UIView 和CAlayer关系
- UI事件传递机制是什么
- UI绘制原理
- 异步绘制原理
- 什么是离屏渲染？为何避免离屏渲染？

### 2 / Runtime相关

- 如果调用了一个类方法，没有对应的实现，但是有同名的实例方法的实现， 会不会发生崩溃? 会不会调用实例方法？
- 能否向编译后的类中 增加实例变量？
- Runtime是如何通过@selector找到对应的IMP的

### 3 / OC 相关

- 分类做了些什么；
- 分类的特点
- 为什么会后编译的分类方法会覆盖前编译的类，为什么会覆盖原类方法
- 扩展能做什么？
- 如何实现通知机制
- 属性关键字
- weak修饰的变量为什么释放的时候会置为nil ?
- assign/weak区别
- MRC下如何重写Retain修饰变量的setter方法
- copy 修饰 nsmutableArray 会引起什么样的后果
- 需不需要再对象释放的时候手动释放关联对象？

### 4 / 内存 相关

- 内存管理方案
- ARC 下是 有LLVM + Runtime协作；runtime做了什么？
- 弱引用变量是怎样添加到弱引用表中的；
- 当一个变量释放的时候， weak变量是怎么样处理，
- autorealsepool实现原理是什么？
- autoRealsePool为什么能嵌套
- 是否有遇到循环引用；如何解决；

### 5 / Block 相关

Block的内存管理？ 什么时候用copy; 栈Block/堆Block

_forwarding指针的意义

怎样理解Block截获变量的特性

### 6 / 多线程相关

线程保活 / 常驻线程

NSRunLoop / CFRunloop实现实现

NSThread 执行原理是怎样的

### 7 / Runloop相关

- Source source1 source0 的区别
  - source1 具备唤醒线程的能力，处理用户事件
  - source0 需要手动唤醒线程。 捕获用户事件
- timer是如何添加commode上的 （源码实现）

### 8 / 网络相关

- Http 超文本传输协议 结构
- Get/Post的区别
- 三次握手/ 四次挥手
- Http 的特点
  - 无连接 / 怎样持久连接 设置header信息
  - 无状态 / 怎么记录状态Cookie/ Session
- Charse 抓包原理是怎样？
- http:https的区别是什么？
- Https的连接建立流程
- UDP 用户数据报协议
  - 特点 无连接，面向报文，尽最大努力交付
  - 功能
- TCP 传输控制协议
  - 特点 面向连接，可靠传输，面向字节流 流量控制，拥塞控制
  - 功能
- 请简述TCP慢开始过程
- NDS解析查询方式
- DNS 解析常见的问题
  - 如何解决DNS劫持
- Session / Cookie 区别？

### 9 / 设计模式相关

- 设计原则 SLOIDD
  - 单一
  - 里氏替换
  - 开放封闭
  - 借口隔离
  - 依赖倒置
  - 迪米特原则
- 设计模式
  - 责任链模式
  - 单例模式
  - 桥接模式
  - 适配器模式
  - 命令模式

### 10 / 框架架构相关

- 如何设计图片缓存框架
- 设计一个阅读时长统计框架？ 记录上传器时机？
- MVVM 的理解
- 客户端整体架构
  1. 通用层
  2. 时长统计
     - 网络第三方库
     - 崩溃统计
  3. 通用业务层
  4. 根据业务封装的通用组建
  5. 中间层
  6. 协调解耦
  7. 各业务解耦
  8. openUrl
     - 依赖注入
       - 通过中间层做业务 A 和业务C 解耦
         - 在中间层 实现一个策略，可以让一个业务方C 注册 协议到中间层中
         - 同时要实现 给中间层的代理方法，返回给中间层一个对象，目的是知道 谁注册的协议
           - 在业务A 使用的时候，从中间层 拿到遵守这个协议的实例，

### 11 / 算法

- 实现字符串反转
- 链表反转
- 有序算法合并
- Hash算法 在一个字符串中找到第一个只出现一次的字符
- 查找两个子视图的共同父视图
- 求无序数组中的中位数

### 12 / 第三方源码

- AFNetworking
- SDWebImage
- ReactiveCocoa
- AsyncDisplayKit
- Alamofire
- Kingfisher
- RxSwift
