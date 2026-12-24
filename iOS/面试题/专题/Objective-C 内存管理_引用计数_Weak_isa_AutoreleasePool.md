# Objective-C 内存管理机制

> Objective-C 内存管理可以按四条主线理解：**引用计数负责对象所有权，Weak Table 负责弱引用安全，non-pointer isa 与 SideTable 保存引用计数和状态，Autorelease Pool 结合线程与 RunLoop 延迟释放临时对象**。非 Objective-C 内存则使用 `malloc/free` 或 Core Foundation 所有权规则管理。

## 一、内存管理的分类框架

### 1.1 按内存区域分类

| 区域 | 常见内容 | 管理方式 |
| --- | --- | --- |
| 栈 | 局部变量、函数参数、返回地址、对象指针 | 随函数调用自动分配和回收 |
| 堆 | Objective-C 对象、动态分配的数据 | OC 对象使用引用计数，`malloc` 内存使用 `free` |
| 全局和静态区 | 全局变量、`static` 变量、部分常量 | 通常与程序生命周期一致 |
| 代码区 | 编译后的机器指令 | 系统管理 |

```objc
- (void)test {
    NSInteger number = 10;
    NSObject *object = [[NSObject alloc] init];
}
```

- `number` 通常在栈上。
- `object` 这个指针变量通常在栈上。
- `object` 指向的 `NSObject` 实例通常在堆上。

栈内存不使用 Objective-C 引用计数。通过 `malloc` 申请的堆内存也不由 ARC 管理：

```objc
void *buffer = malloc(1024);
// 使用 buffer
free(buffer);
```

### 1.2 按管理机制分类

1. Objective-C 堆对象：引用计数。
2. 临时对象：Autorelease Pool 延迟执行 `release`。
3. 弱引用：Weak Table 登记并在对象销毁时自动置空。
4. Core Foundation 对象：Create/Copy Rule 与 `CFRelease`。
5. C/C++ 内存和系统资源：`malloc/free`、文件句柄、锁等各自释放。

### 1.3 Tagged Pointer

一些体积很小的对象可以把值直接编码到指针中，例如部分小整数和短字符串。

这类对象可能没有独立的堆内存：

- `retain`、`release` 不执行普通堆对象的引用计数操作。
- 指针本身包含对象类型和值。
- 不能把所有 Objective-C 对象指针都理解为普通堆地址。

## 二、引用计数的核心原则

引用计数的本质是管理对象所有权：

```text
获得一份强所有权
→ 对象增加一份有效持有

放弃一份强所有权
→ 对象减少一份有效持有

最后一份强所有权消失
→ 对象进入 dealloc
```

写代码时应该先判断“谁拥有这个对象”，而不是依赖 `retainCount` 机械计数。

## 三、引用计数什么时候增加

### 3.1 `alloc`、`new`、`copy`、`mutableCopy`

MRC 所有权规则中，方法名包含以下关键词时，调用者通常拥有返回对象：

```text
alloc
new
copy
mutableCopy
```

```objc
NSObject *object = [[NSObject alloc] init];
NSArray *array = [sourceArray copy];
```

可以理解为创建后调用者获得一份所有权。

### 3.2 MRC 下调用 `retain`

```objc
[object retain];
```

对象增加一份所有权。ARC 下编译器禁止开发者直接管理 `retain/release`，而是根据所有权语义自动插入。

### 3.3 赋值给强引用变量

```objc
NSObject *object1 = [[NSObject alloc] init];
NSObject *object2 = object1;
```

ARC 下局部对象变量默认通常是 `__strong`，`object1` 和 `object2` 都会强持有同一个对象。

### 3.4 赋值给 `strong` 属性

```objc
@property (nonatomic, strong) NSObject *object;

self.object = value;
```

Setter 的 MRC 语义可以近似理解为：

```objc
- (void)setObject:(NSObject *)newObject {
    if (_object != newObject) {
        [newObject retain];
        [_object release];
        _object = newObject;
    }
}
```

因此：

- 新对象增加一份强所有权。
- 原对象减少一份强所有权。

### 3.5 加入强持有容器

Foundation 容器通常会强持有内部对象：

```objc
[array addObject:object];
[dictionary setObject:object forKey:key];
[set addObject:object];
```

常见容器：

- `NSArray`、`NSMutableArray`。
- `NSDictionary`、`NSMutableDictionary`。
- `NSSet`、`NSMutableSet`。

`NSDictionary` 的 Key 通常会执行复制语义，Value 通常被强持有。

### 3.6 堆 Block 捕获对象

```objc
NSObject *object = [[NSObject alloc] init];

self.block = ^{
    NSLog(@"%@", object);
};
```

堆上的 Block 在 ARC 下通常会强持有捕获对象。如果 Block 使用实例变量，也会隐式捕获并强持有 `self`。

## 四、引用计数什么时候减少

### 4.1 MRC 下调用 `release`

```objc
[object release];
```

对象减少一份所有权，归零后进入 `dealloc`。

### 4.2 强引用变量离开生命周期

```objc
- (void)test {
    NSObject *object = [[NSObject alloc] init];
}
```

方法结束后，编译器会放弃局部强变量的所有权。如果没有其他强引用，对象释放。

ARC 优化可能在对象最后一次使用后提前释放，因此不要依赖对象一定在右花括号处释放。

### 4.3 强引用重新赋值或设为 `nil`

```objc
self.object = anotherObject;
self.object = nil;
```

重新赋值时：

```text
持有新对象
→ 放弃旧对象
```

设置为 `nil` 时，放弃属性原来持有的对象。

### 4.4 从容器中移除

```objc
[array removeObject:object];
[array removeAllObjects];
```

容器放弃对应强引用。容器自身销毁时，也会放弃其内部元素。

### 4.5 持有者销毁

对象 A 通过强属性持有对象 B：

```objc
@interface A : NSObject
@property (nonatomic, strong) B *b;
@end
```

A 销毁时会释放自己的强引用成员，B 失去来自 A 的一份强所有权。

### 4.6 堆 Block 销毁

堆 Block 释放时，会放弃对捕获对象的强引用。

## 五、对象销毁流程

最后一份强引用消失后，大致流程是：

```text
强引用归零
→ 标记对象正在析构
→ 进入 dealloc
→ 清理 weak 引用
→ 释放强引用成员变量
→ 执行父类析构逻辑
→ 回收对象内存
```

ARC 下不能调用：

```objc
[super dealloc];
```

ARC 的 `dealloc` 主要用于清理非 ARC 自动管理的资源：

```objc
- (void)dealloc {
    free(_buffer);
    [_timer invalidate];
}
```

MRC 下通常需要释放成员并调用父类：

```objc
- (void)dealloc {
    [_object release];
    [super dealloc];
}
```

## 六、MRC 与 ARC

### 6.1 MRC

MRC 是 Manual Reference Counting，由开发者手动管理：

```objc
NSObject *object = [[NSObject alloc] init]; // 获得一份所有权
[object retain];                            // 再获得一份
[object release];                           // 放弃一份
[object release];                           // 放弃最后一份，对象销毁
```

基本规则：

- 自己创建、复制或 `retain` 的对象，自己负责 `release`。
- 每次获得所有权都应有对应的放弃动作。
- 不拥有的对象不能随意 `release`。
- `autorelease` 表示将一次 `release` 延迟到 Pool 清理时执行。

### 6.2 ARC

ARC 是 Automatic Reference Counting。

ARC 不是垃圾回收器，也不会定期扫描无用对象。它是编译器根据所有权语义，在合适位置插入：

- `retain`。
- `release`。
- `autorelease`。
- strong 变量清理。
- weak 登记与清理。

ARC 仍然基于引用计数，因此不能自动解决强引用循环。

## 七、ARC 所有权修饰符

### 7.1 `__strong`

```objc
__strong NSObject *object = [[NSObject alloc] init];
```

特点：

- 强持有对象。
- 延长对象生命周期。
- 赋新值时释放旧对象并持有新对象。

局部对象变量默认通常就是 `__strong`。

### 7.2 `__weak`

```objc
__weak NSObject *weakObject = object;
```

特点：

- 不增加强引用计数。
- 不延长对象生命周期。
- 对象销毁后自动置为 `nil`。
- Runtime 需要登记和维护弱引用关系。

### 7.3 `__unsafe_unretained`

```objc
__unsafe_unretained NSObject *unsafeObject = object;
```

特点：

- 不强持有对象。
- 对象销毁后不会自动置为 `nil`。
- 继续访问可能形成野指针。

一般优先使用 `__weak`。

### 7.4 `__autoreleasing`

常用于间接指针和错误返回参数：

```objc
- (BOOL)loadData:(NSError * __autoreleasing *)error;
```

调用：

```objc
NSError *error = nil;
[self loadData:&error];
```

## 八、Weak 的底层原理

### 8.1 为什么 Weak 需要 Runtime 管理

如果 weak 只是普通裸指针，对象销毁后它仍然指向旧地址，就会成为野指针。

Runtime 必须记录：

```text
被引用对象
→ 哪些 weak 变量正在指向它
```

概念结构：

```text
objectA
├── weakPointer1 的存储地址
├── weakPointer2 的存储地址
└── weakPointer3 的存储地址
```

Weak Table 保存的是 weak 指针变量的地址集合，而不是简单保存 weak 对象值。

### 8.2 weak 赋值

```objc
weakObject = object;
```

底层会进入类似 `objc_storeWeak` 的逻辑：

1. 如果 weak 变量原来指向其他对象，从旧对象的 Weak Table 注销。
2. 检查新对象是否允许建立 weak 引用。
3. 在新对象对应的 Weak Table 中登记 weak 变量的存储地址。
4. 把对象地址写入 weak 变量。

### 8.3 对象销毁时自动置空

对象进入销毁流程时，Runtime 会：

```text
查找对象对应的 Weak Table 条目
→ 找到所有指向它的 weak 变量地址
→ 将这些 weak 变量写为 nil
→ 删除弱引用登记
```

这就是 Zeroing Weak Reference。

### 8.4 weak 读取为什么不是普通指针读取

多线程下可能出现：

```text
线程 A：读取 weak
线程 B：对象正在销毁
```

Runtime 需要通过锁和临时生命周期保护，让一次 weak 读取不会返回已经销毁的对象。概念过程：

```text
加锁
→ 检查对象是否仍存活
→ 临时保证本次读取期间对象有效
→ 返回对象
→ 在合适时机放弃临时所有权
```

因此 `weak` 的读写成本高于普通 `unsafe_unretained` 指针。

## 九、SideTable

SideTable 主要协助管理：

- 引用计数溢出部分。
- Weak Table。
- 并发访问所需的锁。

可简化理解为：

```cpp
struct SideTable {
    spinlock_t lock;
    RefcountMap refcnts;
    weak_table_t weak_table;
};
```

真实 Runtime 实现可能随系统版本变化。多个对象会根据地址映射到不同 SideTable，以减少并发竞争。

## 十、isa 的原理

### 10.1 isa 的基本作用

```text
实例对象的 isa
→ 类对象

类对象的 isa
→ 元类对象
```

消息发送时，Runtime 根据 `isa` 找到类，再查找方法缓存和方法列表：

```objc
[object doSomething];
```

### 10.2 non-pointer isa

现代 64 位 Runtime 中，`isa` 通常不是纯 Class 指针，而是一个位域编码结构。除了类信息，还可能保存：

- 是否使用 non-pointer isa。
- 部分类指针位。
- 是否有关联对象。
- 是否有 C++ 析构逻辑。
- 是否正在析构。
- 是否建立过 weak 引用。
- 部分引用计数 `extra_rc`。
- 是否有 SideTable 引用计数。

概念图：

```text
isa
├── class pointer bits
├── extra_rc
├── has_sidetable_rc
├── weakly_referenced
├── deallocating
└── 其他状态位
```

具体位数和布局取决于 CPU 架构及 Runtime 版本，不应死背某一版本位宽。

### 10.3 引用计数如何使用 isa 和 SideTable

执行 `retain`：

```text
优先增加 isa.extra_rc
→ 未溢出，快速完成
→ 溢出时将部分计数转移到 SideTable
→ 设置 has_sidetable_rc
```

执行 `release`：

```text
优先减少 isa.extra_rc
→ isa 中不足时尝试从 SideTable 借回
→ isa 和 SideTable 都没有剩余所有权
→ 进入 dealloc
```

所以引用计数不一定全部存放在 SideTable。现代 Runtime 优先使用 `isa.extra_rc`，溢出部分才使用 SideTable。

### 10.4 isa 与 Weak 的关系

`isa` 中可能包含 `weakly_referenced` 标志。对象销毁时可以先检查这个标志：

```text
没有 weak 记录
→ 跳过 Weak Table 清理

存在 weak 记录
→ 到 SideTable 的 Weak Table 查找
→ 将 weak 指针全部置为 nil
```

## 十一、Autorelease 的语义

`autorelease` 表示：

> 当前不立即执行这一次 `release`，而是把对象登记到当前线程的 Autorelease Pool，等对应 Pool pop 时再发送 `release`。

MRC 示例：

```objc
NSObject *object = [[[NSObject alloc] init] autorelease];
```

引用计数过程：

```text
alloc/init
→ 获得一份所有权

autorelease
→ 不立即减少所有权
→ 预约将来执行一次 release

Pool pop
→ 真正发送 release
→ 如果强引用归零，对象销毁
```

注意：

- `autorelease` 不是引用计数加 1。
- `autorelease` 调用时也不会立即减 1。
- 一个对象可以登记多次 autorelease，对应 pop 时收到多次 `release`。
- Pool pop 只发送 `release`，对象还有其他强引用时不会销毁。

## 十二、Pool、Page、线程和 RunLoop 的关系

### 12.1 四个概念

#### Autorelease Pool

Pool 是逻辑释放范围，表示从一次 `push` 到对应 `pop` 之间登记的对象。

#### AutoreleasePoolPage

Page 是 Runtime 中真正保存 autorelease 对象指针的连续内存结构。

#### 线程

每个线程有自己的 Page 链，不同线程的 autorelease 对象不会登记到同一条 Page 链。

#### RunLoop

RunLoop 负责事件循环。UIKit 利用主线程 RunLoop 的处理周期定期 push/pop Pool，及时清理一轮事件产生的临时对象。

关系图：

```text
线程
├── RunLoop：反复处理事件
└── AutoreleasePoolPage 链：保存该线程的 autorelease 记录
      └── Pool：由边界标记划出的逻辑释放范围
```

### 12.2 Pool 不等于 Page

- Pool 是边界定义的逻辑区间。
- Page 是实际存储边界和对象地址的数据结构。
- 一个 Page 可以包含多个 Pool。
- 一个 Pool 也可以跨越多个 Page。

## 十三、AutoreleasePoolPage

Page 可以简化为：

```text
AutoreleasePoolPage
┌────────────────────────────┐
│ parent / child             │
│ next                       │
│ thread                     │
│ depth                      │
├────────────────────────────┤
│ POOL_BOUNDARY              │
│ 对象 A 的地址              │
│ 对象 B 的地址              │
│ 对象 C 的地址              │
│ next →                     │
└────────────────────────────┘
```

Page 保存的是对象地址，不是对象副本。

### 13.1 Page 链

一个 Page 容量有限，写满后 Runtime 会创建或复用子 Page：

```text
Page 1
  ↕
Page 2
  ↕
Page 3
```

Page 之间形成双向链表。当前正在接收 autorelease 对象的 Page 通常称为 Hot Page。

### 13.2 线程局部存储

Runtime 通过线程局部存储 TLS 找到当前线程的 Hot Page：

```text
当前线程
→ TLS
→ Hot Page
→ Page 的 next 位置
```

所以在后台线程创建的 autorelease 对象会登记到后台线程自己的 Page，而不是主线程 Page。

## 十四、push 做了什么

代码：

```objc
@autoreleasepool {
    // 工作
}
```

编译器大致转换成：

```objc
void *token = objc_autoreleasePoolPush();

// 工作

objc_autoreleasePoolPop(token);
```

执行 `push` 时，Runtime 会向当前线程的 Hot Page 写入特殊标记：

```text
POOL_BOUNDARY
```

然后返回这个边界位置作为 token。

```text
对象 A
对象 B
POOL_BOUNDARY  ← 本次 push 返回的 token
next
```

这个边界表示：接下来登记的 autorelease 对象属于本次 Pool 的管理范围。

## 十五、对象如何入池

严格说不是对象本身进入 Pool，而是对象地址被登记到当前线程的 Hot Page。

```objc
NSObject *object = [[[NSObject alloc] init] autorelease];
```

过程：

```text
alloc/init
→ 对象获得一份所有权

autorelease
→ 查找当前线程 Hot Page
→ 将 object 地址写入 Page 的 next
→ next 后移
```

Page 中可能是：

```text
POOL_BOUNDARY
object 地址
text 地址
array 地址
next
```

每条记录表达的是：

> 对应 Pool pop 时，给这个对象发送一次 `release`。

ARC 和 Runtime 可能通过返回值优化消除实际的 `autorelease/retain` 配对，因此源码语义上是 autorelease 的对象，不一定真的进入 Page。

## 十六、pop 做了什么

执行：

```objc
objc_autoreleasePoolPop(token);
```

Runtime 从当前 Hot Page 的末尾向前遍历：

```text
POOL_BOUNDARY  ← token
对象 A
对象 B
对象 C
next
```

释放顺序：

```text
对象 C → release
对象 B → release
对象 A → release
遇到对应 POOL_BOUNDARY → 停止
```

这是近似后进先出的释放顺序。

### 16.1 Pool 跨多个 Page

```text
Page 1
┌─────────────────┐
│ POOL_BOUNDARY   │
│ 对象 A          │
│ 对象 B          │
└─────────────────┘
        ↓
Page 2
┌─────────────────┐
│ 对象 C          │
│ 对象 D          │
└─────────────────┘
```

pop：

```text
D release
→ C release
→ 回到 Page 1
→ B release
→ A release
→ 遇到 POOL_BOUNDARY
```

### 16.2 pop 不代表对象一定销毁

如果对象还有强引用：

```objc
self.object = object;
```

那么 pop 只执行 autorelease 对应的那一次 `release`，对象仍由属性持有。

## 十七、嵌套 Pool

```objc
@autoreleasepool {                 // 外层 push
    id objectA = ...;

    @autoreleasepool {             // 内层 push
        id objectB = ...;
        id objectC = ...;
    }                              // 内层 pop

    id objectD = ...;
}                                  // 外层 pop
```

Page 中的逻辑结构：

```text
外层 POOL_BOUNDARY
对象 A

内层 POOL_BOUNDARY
对象 B
对象 C

对象 D
```

时间顺序：

```text
外层 push
→ A 入池
→ 内层 push
→ B、C 入池
→ 内层 pop：C release、B release
→ D 进入外层 Pool
→ 外层 pop：D release、A release
```

内层 pop 只处理内层边界之后的对象。

## 十八、主线程 RunLoop 如何管理 Pool

RunLoop 的基本职责：

```text
等待事件
→ 被唤醒
→ 处理 Timer、Source、触摸、主队列任务等
→ 处理完成
→ 再次休眠
```

UIKit 会在主线程事件处理周期中维护 Autorelease Pool。概念流程：

```text
RunLoop 开始处理一轮事件
→ push：准备本轮 Pool
→ 处理触摸、Timer、Source、布局、绘制和回调
→ 临时对象登记到当前线程 Page
→ RunLoop 准备休眠
→ pop：释放本轮登记的对象
→ 为下一轮准备新的 Pool
→ RunLoop 休眠
```

完整时间线：

```text
主线程 RunLoop

push Pool A
→ 处理启动或事件任务
→ 创建临时对象 1、2
→ 对象登记到 Pool A
→ RunLoop 准备休眠
→ pop Pool A
   → 对象 2 release
   → 对象 1 release

RunLoop 休眠

用户点击，RunLoop 被唤醒
→ push/使用下一轮 Pool B
→ 处理点击、主队列任务和布局
→ 创建临时对象 3、4、5
→ RunLoop 再次准备休眠
→ pop Pool B
   → 对象 5 release
   → 对象 4 release
   → 对象 3 release
```

要点：

- RunLoop 和 Autorelease Pool 是不同机制。
- RunLoop 不直接管理引用计数。
- UIKit 借助 RunLoop 的周期定期 push/pop Pool。
- 内部 Observer 的精确顺序属于实现细节，业务代码不应依赖私有顺序。

## 十九、一次点击事件中的例子

```objc
- (void)buttonDidClick {
    NSString *text =
        [NSString stringWithFormat:@"user_%@", self.userId];

    NSArray *items =
        [self.data filteredArrayUsingPredicate:self.predicate];

    NSLog(@"%@ %@", text, items);
}
```

概念过程：

```text
RunLoop 被点击事件唤醒
→ UIKit 已准备当前 Pool
→ 调用 buttonDidClick
→ text、items 具有临时所有权语义
→ 对象地址可能登记到当前线程 Page
→ 方法返回
→ RunLoop 继续处理本轮其他任务
→ RunLoop 准备休眠
→ pop
→ items、text 收到 release
→ 没有其他强引用则销毁
```

所以临时对象不一定在方法返回时立即销毁，而可能在本轮 Pool 清理时释放。

## 二十、为什么循环中需要局部 Pool

```objc
for (NSInteger i = 0; i < 100000; i++) {
    NSString *text =
        [NSString stringWithFormat:@"item_%ld", i];
    [self processText:text];
}
```

如果整个循环发生在同一轮 RunLoop：

```text
外层 Pool
├── text 0
├── text 1
├── text 2
├── ...
└── text 99999
```

这些临时对象可能一直积累到外层 Pool pop，造成内存峰值很高。

改为：

```objc
for (NSInteger i = 0; i < 100000; i++) {
    @autoreleasepool {
        NSString *text =
            [NSString stringWithFormat:@"item_%ld", i];
        [self processText:text];
    }
}
```

变成：

```text
第 1 次：push → 创建 text 0 → pop → release
第 2 次：push → 创建 text 1 → pop → release
第 3 次：push → 创建 text 2 → pop → release
```

如果每次 push/pop 成本需要控制，也可以每批创建一个 Pool。

## 二十一、子线程与 Autorelease Pool

### 21.1 普通自建线程

```objc
NSThread *thread =
    [[NSThread alloc] initWithBlock:^{
        @autoreleasepool {
            NSString *text =
                [NSString stringWithFormat:@"background"];
            NSLog(@"%@", text);
        }
    }];

[thread start];
```

流程：

```text
子线程启动
→ push
→ 执行任务
→ autorelease 对象登记到子线程 Page
→ pop
→ 线程结束
```

### 21.2 长驻线程

错误倾向：

```objc
@autoreleasepool {
    while (!finished) {
        [self processOneTask];
    }
}
```

外层 Pool 可能长期不 pop，临时对象持续积累。

更合适：

```objc
while (!finished) {
    @autoreleasepool {
        [self processOneTask];
    }
}
```

### 21.3 子线程 RunLoop

自建线程即使主动运行 RunLoop，也不能简单假设 UIKit 会像主线程一样为它管理所有 Pool。

应该根据任务或事件周期显式控制：

```text
push
→ 处理一轮任务
→ pop
```

## 二十二、GCD 与 Autorelease Pool

GCD 工作线程通常会进行一定的 Pool 管理，但精确清理时机属于实现细节。大量临时对象的任务应主动控制：

```objc
dispatch_async(queue, ^{
    @autoreleasepool {
        // 大量图片、JSON、文件或字符串处理
    }
});
```

长循环：

```objc
dispatch_async(queue, ^{
    for (NSInteger i = 0; i < 100000; i++) {
        @autoreleasepool {
            NSString *text =
                [NSString stringWithFormat:@"%ld", i];
            [self processText:text];
        }
    }
});
```

## 二十三、为什么方法返回对象后不会立即释放

MRC 工厂方法：

```objc
+ (instancetype)person {
    Person *person = [[Person alloc] init];
    return [person autorelease];
}
```

过程：

```text
创建 person
→ 获得一份所有权

autorelease
→ 预约未来 release

方法返回
→ 当前对象仍然有效
→ 调用者有机会 retain/strong 持有

Pool pop
→ 执行预约的 release
```

调用者：

```objc
self.person = [Person person];
```

```text
工厂方法创建                 +1
autorelease                  预约 -1
strong 属性持有               +1
Pool pop                     -1
属性仍然持有                  保持存活
```

ARC 下编译器和 Runtime 可通过 `objc_autoreleaseReturnValue`、`objc_retainAutoreleasedReturnValue` 等返回值优化消除不必要的入池和持有操作。

## 二十四、Core Foundation 内存管理

Core Foundation 遵循 Create Rule：

> 函数名包含 `Create` 或 `Copy` 时，调用者拥有返回对象，需要 `CFRelease`。

```objc
CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
CGColorSpaceRelease(colorSpace);
```

### 24.1 `__bridge`

只转换类型，不转移所有权：

```objc
CFTypeRef cfObject = (__bridge CFTypeRef)objcObject;
```

### 24.2 `__bridge_retained`

将 OC 对象桥接给 CF，并转移一份所有权给调用方：

```objc
CFTypeRef cfObject = (__bridge_retained CFTypeRef)objcObject;
CFRelease(cfObject);
```

### 24.3 `__bridge_transfer`

把 CF 对象所有权交给 ARC：

```objc
NSObject *object = (__bridge_transfer NSObject *)cfObject;
```

之后由 ARC 管理，不能再重复 `CFRelease`。

## 二十五、循环引用

引用计数只能判断有没有强引用，不能判断一组对象是否已无法从业务入口访问：

```text
A strong → B
B strong → A
```

即使外部不再使用它们，两者仍互相持有，引用计数不会归零。

常见场景：

- Delegate 错误使用 `strong`。
- Block 属性捕获 `self`。
- Timer/CADisplayLink 与 Target 相互持有。
- 对象和子对象相互强持有。
- 网络、Task 或订阅长期不结束。

解决策略：

- Delegate 通常使用 `weak`。
- Block 检查持有环，使用 weak-strong dance。
- Timer、Task、请求和订阅在生命周期结束时主动取消。
- 明确父子对象和拥有方向。

## 二十六、完整所有权示例

```objc
NSObject *a = [[NSObject alloc] init];
NSObject *b = a;

person.object = a;

NSMutableArray *array = [NSMutableArray array];
[array addObject:a];

b = nil;
person.object = nil;
[array removeObject:a];
a = nil;
```

所有权变化：

```text
a 持有
→ b 持有
→ property 持有
→ array 持有
→ b 放弃
→ property 放弃
→ array 放弃
→ a 放弃
→ 最后一份强所有权消失
→ dealloc
```

## 二十七、容易混淆的结论

1. ARC 不是垃圾回收，而是编译器自动插入所有权管理代码。
2. `autorelease` 不会立即执行 `release`，而是登记未来的一次 `release`。
3. Pool pop 只发送 `release`，不保证对象一定销毁。
4. Pool 是逻辑边界，Page 是真正保存对象地址的底层结构。
5. 一个 Page 可以包含多个 Pool，一个 Pool 也可以跨多个 Page。
6. `weak` 不是普通裸指针，需要 Weak Table 登记并自动置空。
7. `__block` 允许修改变量，但在 ARC 下不等于弱引用。
8. non-pointer isa 不只保存类信息，也可能保存引用计数和状态位。
9. 引用计数优先保存在 `isa.extra_rc`，溢出部分才进入 SideTable。
10. 主线程有自动 Pool，但同一轮 RunLoop 中的大循环仍需局部 Pool。
11. 自建线程有 RunLoop，不等于 UIKit 自动管理其 Pool。
12. `retainCount` 受编译器、Runtime、容器和 autorelease 等影响，不能用于业务判断。

## 二十八、面试回答顺序

面试官问“谈谈 Objective-C 内存管理”时，可按以下顺序回答：

1. 先分类：OC 对象、栈内存、`malloc`、Core Foundation。
2. OC 对象使用引用计数，说明所有权增加和减少的时机。
3. 说明 MRC 与 ARC，强调 ARC 不是垃圾回收。
4. 说明 `strong`、`weak`、`unsafe_unretained`、`autoreleasing`。
5. 说明 Weak Table 的登记、读取和自动置空。
6. 说明 non-pointer isa、`extra_rc` 与 SideTable。
7. 说明 Autorelease Pool 的 Page、push、入池和 pop。
8. 将 Pool 与线程、RunLoop、大循环和 GCD 联系起来。
9. 最后说明循环引用、Core Foundation 和非对象资源。

## 二十九、面试精简回答

> Objective-C 对象主要使用引用计数管理。对象被强引用变量、属性、容器或堆 Block 持有时增加一份所有权；强引用离开生命周期、重新赋值、设为 nil、从容器移除或持有者销毁时减少一份所有权。最后一份强所有权消失后，对象进入 dealloc。ARC 不是垃圾回收，而是编译器根据所有权语义自动插入 retain、release、autorelease 和 weak 管理代码。  
>  
> 现代 Runtime 通常把一部分引用计数保存在 non-pointer isa 的 `extra_rc` 中，溢出部分存放到 SideTable。SideTable 还包含 Weak Table。weak 赋值时，Runtime 登记 weak 指针变量的地址；对象销毁时查找所有 weak 地址并置为 nil。  
>  
> Autorelease 表示延迟执行一次 release。每个线程都有自己的 AutoreleasePoolPage 链。`push` 向当前 Hot Page 写入边界标记，autorelease 对象把地址登记到 Page，`pop` 从后向前遍历并发送 release，直到对应边界。Pool 是逻辑区间，Page 是实际存储结构，两者不是一一对应。UIKit 会结合主线程 RunLoop 的事件处理周期维护 Pool；自建线程、长循环和大量临时对象的 GCD 任务应显式使用局部 `@autoreleasepool` 控制内存峰值。  
>  
> 引用计数无法自动解决强引用循环，因此 Delegate 通常使用 weak，Block、Timer、Task 和订阅需要检查持有环并在生命周期结束时主动解除。
