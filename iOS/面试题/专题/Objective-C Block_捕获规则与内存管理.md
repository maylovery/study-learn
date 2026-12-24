# Objective-C Block 捕获规则与内存管理

> Block 是一段可以保存、传递和延迟执行的代码。它不仅保存代码本身，还会按照规则捕获执行代码所需的外部变量。面试时应围绕四条主线回答：**底层本质、变量捕获、Block 类型、循环引用**。

## 一、Block 基本语法

```objc
NSInteger (^sumBlock)(NSInteger, NSInteger) =
^NSInteger(NSInteger a, NSInteger b) {
    return a + b;
};

NSInteger result = sumBlock(1, 2);
```

Block 类型声明可以拆成：

```text
返回值类型 (^变量名)(参数列表)
```

使用 `typedef` 可以提高可读性：

```objc
typedef void (^CompletionBlock)(BOOL success, NSError *error);

@property (nonatomic, copy) CompletionBlock completion;
```

## 二、Block 的本质

Block 底层是一个 Objective-C 对象，核心内容包括：

- `isa`：表示 Block 的对象类型。
- 函数指针：指向真正执行 Block 代码的函数。
- 描述信息：Block 大小、复制函数、销毁函数等。
- 捕获的外部变量。
- `__block` 变量对应的 byref 结构。

可以简化理解为：

```c
struct Block {
    Class isa;
    int flags;
    void (*invoke)(void *);
    struct BlockDescriptor *descriptor;
    // 捕获的外部变量
};
```

编译器会把 Block 内的代码转换为函数，并把需要捕获的变量保存在 Block 结构体中。因此，Block 可以理解为“函数指针 + 执行环境”。

## 三、变量捕获分类

### 3.1 普通局部变量：按值捕获

普通局部变量，也就是自动变量，会在 Block 创建时复制一份值。

```objc
NSInteger number = 10;

void (^block)(void) = ^{
    NSLog(@"%ld", number);
};

number = 20;
block(); // 输出 10
```

这里的 `number` 在创建 Block 时被复制进 Block。之后修改外部的 `number`，不会改变 Block 内保存的值。

Block 内默认不能修改普通局部变量：

```objc
NSInteger number = 10;

void (^block)(void) = ^{
    number = 20; // 编译错误
};
```

捕获后的局部变量在 Block 内可以理解为只读值。

结论：

- 创建 Block 时捕获。
- 按值复制。
- 外部后续修改不会影响 Block 内的副本。
- Block 内不能直接给该变量重新赋值。

### 3.2 Block 参数：不属于捕获变量

Block 自己的参数在调用时传入，不属于外部变量捕获。

```objc
void (^block)(NSInteger) = ^(NSInteger value) {
    NSLog(@"%ld", value);
};

block(10);
block(20);
```

下面的例子同时包含 Block 参数和捕获变量：

```objc
NSInteger base = 10;

NSInteger (^block)(NSInteger) = ^NSInteger(NSInteger value) {
    return base + value;
};
```

- `value` 是调用时传入的参数。
- `base` 是外部局部变量，会被按值捕获。

### 3.3 全局变量：不捕获

```objc
NSInteger globalNumber = 10;

void (^block)(void) = ^{
    globalNumber = 20;
};
```

全局变量本身就能被函数直接访问，所以不需要复制进 Block 结构体。

特点：

- Block 内可以修改。
- Block 外能够看到修改结果。
- Block 执行时直接访问全局存储区中的变量。

### 3.4 `static` 局部变量：通过原存储位置访问

```objc
static NSInteger number = 10;

void (^block)(void) = ^{
    number = 20;
};

block();
NSLog(@"%ld", number); // 20
```

Block 不会像普通局部变量那样复制 `static` 变量的值，而是通过原变量的存储位置访问。

特点：

- Block 内可以修改。
- 外部能够看到修改结果。
- Block 和外部访问的是同一份变量。

### 3.5 `__block` 变量：通过 byref 结构共享

如果需要在 Block 内修改普通局部变量，可以添加 `__block`：

```objc
__block NSInteger number = 10;

void (^block)(void) = ^{
    number = 20;
};

block();
NSLog(@"%ld", number); // 20
```

`__block` 不只是简单地去掉只读限制。编译器会把变量包装成一个 byref 结构：

```c
struct BlockByref {
    void *isa;
    struct BlockByref *forwarding;
    int flags;
    int size;
    NSInteger number;
};
```

访问变量时，底层类似于：

```c
number->__forwarding->number
```

#### 为什么需要 `forwarding` 指针？

Block 最初可能位于栈中，后续复制到堆上。对应的 `__block` 变量也可能从栈迁移到堆。

迁移后：

- 栈上的 byref 结构通过 `forwarding` 指向堆上的结构。
- 堆上的 byref 结构通过 `forwarding` 指向自己。
- Block 内外最终都访问堆上的同一份变量。

因此，无论变量当前位于栈还是堆，访问代码都不需要变化。

结论：

- `__block` 变量可以在 Block 内修改。
- Block 内外共享同一份逻辑变量。
- 底层通过 byref 结构和 `forwarding` 指针实现。
- Block 复制到堆时，`__block` 变量可能一起迁移到堆。

## 四、对象变量的捕获

### 4.1 ARC 下，堆 Block 默认强引用捕获的对象

```objc
NSObject *object = [[NSObject alloc] init];

void (^block)(void) = ^{
    NSLog(@"%@", object);
};
```

普通局部对象变量本质上也是一个局部指针变量。Block 会复制这个指针；当 Block 位于堆上时，ARC 会根据所有权规则强引用捕获的对象。

因此，只要堆 Block 还存在，被捕获对象通常就不会释放。

### 4.2 为什么可以修改对象内容，却不能修改对象变量？

```objc
NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    [array addObject:@"A"];              // 可以
    array = [NSMutableArray array];      // 编译错误
};
```

原因是：

- `array` 指针变量按值捕获，不能在 Block 中重新赋值。
- 捕获后的指针仍然指向原来的可变数组。
- 调用 `addObject:` 是修改对象内容，不是修改捕获的指针变量。

如果确实需要重新给 `array` 变量赋值，可以使用 `__block`：

```objc
__block NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    array = [NSMutableArray array];
};
```

### 4.3 `__weak` 捕获

```objc
__weak typeof(object) weakObject = object;

void (^block)(void) = ^{
    NSLog(@"%@", weakObject);
};
```

Block 捕获的是弱引用，不会因为 Block 而延长对象生命周期。对象释放后，`weakObject` 会自动变成 `nil`。

### 4.4 Weak Strong Dance

```objc
__weak typeof(self) weakSelf = self;

self.completionBlock = ^{
    __strong typeof(weakSelf) strongSelf = weakSelf;
    if (!strongSelf) {
        return;
    }

    [strongSelf updateUI];
};
```

作用分为两步：

1. `weakSelf` 避免 Block 与 `self` 形成循环引用。
2. `strongSelf` 保证对象在本次 Block 执行期间不会突然释放。

`strongSelf` 是 Block 执行期间的局部强引用，执行结束后会释放。只要没有其他持有关系，通常不会因为这一写法重新形成长期循环引用。

## 五、实例变量和 `self` 的捕获

在 Block 内访问实例变量，会隐式访问 `self`：

```objc
void (^block)(void) = ^{
    NSLog(@"%@", _name);
};
```

底层语义类似于：

```objc
NSLog(@"%@", self->_name);
```

因此，下面两种写法都会捕获 `self`：

```objc
NSLog(@"%@", self.name);
NSLog(@"%@", _name);
```

不能通过省略 `self.` 来避免对 `self` 的捕获。

## 六、Block 循环引用

### 6.1 典型循环引用

```objc
@interface Person ()
@property (nonatomic, copy) void (^completionBlock)(void);
@end

self.completionBlock = ^{
    [self doSomething];
};
```

引用关系：

```text
self
  └── 强引用 completionBlock
          └── 强引用 self
```

双方互相强引用，导致都不能释放。

解决方式：

```objc
__weak typeof(self) weakSelf = self;

self.completionBlock = ^{
    [weakSelf doSomething];
};
```

### 6.2 捕获 `self` 不一定形成循环引用

```objc
dispatch_async(dispatch_get_global_queue(0, 0), ^{
    [self doSomething];
});
```

这个 Block 会暂时强引用 `self`，但队列执行完成后会释放 Block。只要 `self` 没有反向长期持有该 Block，一般不会形成永久循环引用，只会延长 `self` 的生命周期。

判断是否循环引用，关键不是“Block 有没有使用 self”，而是：

> `self` 是否直接或间接长期持有这个 Block，同时 Block 又强引用 `self`？

### 6.3 常见循环引用场景

- 对象的 Block 属性捕获 `self`。
- `NSTimer` 的 Block 捕获创建 Timer 的对象，而对象又持有 Timer。
- 对象持有网络请求或任务，任务的回调 Block 捕获对象。
- UIView 动画或异步 API 通常只是临时持有，但如果任务不会结束，也可能造成长期生命周期问题。
- Block 捕获另一个对象，另一个对象再间接持有原对象。

解决循环引用不能只机械添加 `weakSelf`，还要在合适的生命周期取消 Timer、Task、网络请求、通知和 SDK 回调。

## 七、Block 的三种类型

### 7.1 `__NSGlobalBlock__`

不捕获局部自动变量的 Block 通常是全局 Block：

```objc
void (^block)(void) = ^{
    NSLog(@"Hello");
};
```

特点：

- 存储在全局数据区。
- 生命周期贯穿整个程序。
- 不依赖当前函数栈帧。
- 执行 `copy` 后通常仍然是全局 Block。

只访问全局变量或静态变量的 Block，通常也不需要保存局部执行环境，因此可能属于全局 Block。

### 7.2 `__NSStackBlock__`

捕获局部变量后，Block 初始概念上可能位于栈中：

```objc
NSInteger number = 10;

void (^block)(void) = ^{
    NSLog(@"%ld", number);
};
```

特点：

- 依赖当前函数的栈帧。
- 函数结束后栈空间会被回收。
- MRC 下跨作用域使用必须手动复制到堆。

现代 ARC 会在赋值、返回或传递等逃逸场景自动执行必要的复制，因此调试时不一定能稳定观察到 Stack Block。

### 7.3 `__NSMallocBlock__`

栈 Block 执行 `copy` 后会被复制到堆上：

```objc
void (^heapBlock)(void) = [stackBlock copy];
```

特点：

- 存储在堆上。
- 可以脱离原函数作用域长期存在。
- 会管理捕获对象和 `__block` 变量的生命周期。
- ARC 下自动释放。
- MRC 下需要手动 `release`。

类型关系可以概括为：

```text
不捕获局部自动变量
→ Global Block

捕获局部自动变量
→ 初始可能为 Stack Block

Stack Block 执行 copy 或发生逃逸
→ Malloc Block
```

## 八、Block 属性为什么使用 `copy`

推荐声明：

```objc
@property (nonatomic, copy) void (^completionBlock)(BOOL success);
```

历史原因是 Block 创建时可能在栈上。如果需要跨出当前作用域使用，必须复制到堆上。

使用 `copy` 可以保证：

- 栈 Block 被复制到堆上。
- 堆 Block 再执行 `copy` 通常只增加引用计数。
- 全局 Block 执行 `copy` 仍然安全。

ARC 下 `strong` 在许多场景也能让 Block 正常工作，但 `copy` 更准确地表达 Block 需要复制到堆的所有权语义，也是行业标准写法。

不能使用 `assign` 保存需要长期使用的 Block，因为 `assign` 不负责其生命周期，可能留下无效引用。

## 九、ARC 与 MRC 的区别

### 9.1 ARC

- Block 逃逸时通常自动复制到堆。
- 堆 Block 默认强引用捕获的对象。
- 使用 `__weak` 避免对象和 Block 的循环引用。
- 堆 Block 自动释放。
- `__block` 不等同于弱引用。

### 9.2 MRC

- 栈 Block 跨作用域使用时需要手动 `copy`。
- 堆 Block 使用完成后需要 `release`。
- 可以使用 `Block_copy` 和 `Block_release` 管理生命周期。
- MRC 下 `__block` 对对象的持有语义与 ARC 不完全相同。

常见面试陷阱：

> `__block` 能不能解决循环引用？

在 ARC 下，不能把 `__block` 当成弱引用。避免循环引用应明确使用 `__weak`，或者在合适时机主动断开持有关系，例如将 Block 属性置为 `nil`。

## 十、变量捕获规则总结

| 变量类型 | 是否复制进 Block | 能否在 Block 内修改 | 访问方式 |
| --- | --- | --- | --- |
| 普通局部基本变量 | 是 | 否 | 创建时按值复制 |
| 普通局部对象变量 | 是 | 不能修改指针变量本身 | 堆 Block 默认强引用对象 |
| Block 参数 | 否 | 可以 | 调用 Block 时传入 |
| `static` 局部变量 | 不按普通局部变量复制 | 可以 | 访问原存储位置 |
| 全局变量 | 否 | 可以 | 直接访问全局存储 |
| `__block` 变量 | 捕获 byref 结构 | 可以 | 通过 `forwarding` 间接访问 |
| `__weak` 对象变量 | 捕获弱引用 | 可以读取 | 不延长对象生命周期 |
| 实例变量 | 实际捕获 `self` | 可以 | 通过 `self` 访问 |

## 十一、常见面试追问

### 11.1 Block 什么时候会从栈复制到堆？

常见场景：

- 主动调用 `copy`。
- 赋值给 `copy` 或 `strong` 属性。
- 作为函数返回值返回。
- 传入会长期持有 Block 的异步 API。
- ARC 判断 Block 发生逃逸并进行自动复制。

### 11.2 `weakSelf` 在 Block 执行期间会不会变成 `nil`？

会。弱引用不会延长对象生命周期。

如果本次执行需要对象稳定存在，可以转换为局部强引用：

```objc
__strong typeof(weakSelf) strongSelf = weakSelf;
if (!strongSelf) {
    return;
}
```

### 11.3 `__weak` 和 `__unsafe_unretained` 有什么区别？

- `__weak`：对象释放后自动置为 `nil`。
- `__unsafe_unretained`：不持有对象，对象释放后不会自动置空，继续访问可能产生野指针。

正常情况下优先使用 `__weak`。

### 11.4 为什么 `__block` 变量需要 `forwarding` 指针？

为了保证 `__block` 变量从栈迁移到堆后，原作用域和所有 Block 仍能访问同一份最新变量。栈上的 byref 结构会通过 `forwarding` 指向堆结构，堆结构的 `forwarding` 指向自己。

### 11.5 Block 捕获的是变量还是变量的值？

不能统一回答，需要分类：

- 普通局部变量：捕获创建 Block 时的值。
- `__block` 局部变量：捕获 byref 结构，通过它访问共享变量。
- 全局和静态变量：不按普通局部变量捕获，直接访问原存储位置。
- 对象变量：复制对象指针，堆 Block 在 ARC 下通常强引用其指向的对象。

### 11.6 使用 `weakSelf` 后是否一定不会泄漏？

不一定。`weakSelf` 只解决 Block 对 `self` 的强引用问题。Timer、Task、通知、网络请求和 SDK 可能还有其他持有关系，也可能需要主动取消、移除或置空。

### 11.7 Block 的 `copy` 会复制捕获对象本身吗？

不会深拷贝捕获的对象。Block 复制到堆时，通常只是按照所有权规则持有对象。Block 和外部仍然访问同一个对象实例。

### 11.8 捕获可变局部对象后，Block 看到的是创建时内容还是执行时内容？

Block 按值复制的是对象指针，不是对象内容。如果外部修改同一个可变对象的内容，Block 执行时能够看到最新内容；如果外部让变量重新指向另一个对象，Block 仍然持有创建时捕获的原对象指针。

```objc
NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    NSLog(@"%@", array);
};

[array addObject:@"A"];
block(); // 可以看到 A
```

## 十二、面试回答精简版

> Block 是 Objective-C 中可以保存、传递和延迟执行的一段代码，底层本质是一个对象，内部包含函数指针、描述信息和捕获的外部变量。普通局部变量在 Block 创建时按值捕获，Block 内默认不能修改；全局变量和 `static` 变量不进行普通的值复制，而是访问原存储位置；使用 `__block` 后，变量会被包装成带 `forwarding` 指针的 byref 结构，因此 Block 内外可以修改同一份变量。  
>  
> 堆上的 Block 在 ARC 下会强引用捕获的对象，包括隐式捕获的 `self`。如果对象持有 Block，而 Block 又捕获对象，就可能形成循环引用，通常使用 `__weak` 配合执行期间的 `__strong` 解决。Block 按存储类型可分为 Global、Stack 和 Malloc Block，Block 属性一般使用 `copy`，确保可能位于栈上的 Block 被复制到堆中并安全地跨作用域使用。

## 十三、回答顺序建议

面试官问“谈谈 Block”时，可以按以下顺序回答：

1. Block 的用途：保存、传递和延迟执行代码。
2. Block 的本质：对象，包含函数指针和捕获环境。
3. 捕获规则：普通局部变量、全局/static、`__block`、对象和 `self`。
4. Block 类型：Global、Stack、Malloc。
5. 内存管理：`copy`、ARC/MRC 和对象持有。
6. 循环引用：判断持有环，使用 weak-strong dance，并及时取消长期任务。

这个顺序能够先讲全貌，再深入底层，最后落到工程中的内存问题，逻辑最清楚。
