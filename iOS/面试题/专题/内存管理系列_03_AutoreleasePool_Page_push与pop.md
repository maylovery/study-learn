# Objective-C Autorelease Pool Page push 与 pop

> 本篇聚焦 Autorelease 的延迟释放语义，以及 Pool、Page、线程、边界标记、对象入池和 pop 的底层流程。

## Autorelease 的语义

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

## Pool、Page、线程和 RunLoop 的关系

### 四个概念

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

### Pool 不等于 Page

- Pool 是边界定义的逻辑区间。
- Page 是实际存储边界和对象地址的数据结构。
- 一个 Page 可以包含多个 Pool。
- 一个 Pool 也可以跨越多个 Page。

## AutoreleasePoolPage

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

### Page 链

一个 Page 容量有限，写满后 Runtime 会创建或复用子 Page：

```text
Page 1
  ↕
Page 2
  ↕
Page 3
```

Page 之间形成双向链表。当前正在接收 autorelease 对象的 Page 通常称为 Hot Page。

### 线程局部存储

Runtime 通过线程局部存储 TLS 找到当前线程的 Hot Page：

```text
当前线程
→ TLS
→ Hot Page
→ Page 的 next 位置
```

所以在后台线程创建的 autorelease 对象会登记到后台线程自己的 Page，而不是主线程 Page。

## push 做了什么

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

## 对象如何入池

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

## pop 做了什么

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

### Pool 跨多个 Page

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

### pop 不代表对象一定销毁

如果对象还有强引用：

```objc
self.object = object;
```

那么 pop 只执行 autorelease 对应的那一次 `release`，对象仍由属性持有。

## 嵌套 Pool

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

