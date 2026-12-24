# Objective-C Block 类型 copy ARC 与 MRC

> 本篇聚焦 Global、Stack、Malloc 三类 Block，属性为什么使用 `copy`，以及 ARC/MRC 下的所有权差异和高频追问。

## Block 的三种类型

### `__NSGlobalBlock__`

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

### `__NSStackBlock__`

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

### `__NSMallocBlock__`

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

## Block 属性为什么使用 `copy`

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

## ARC 与 MRC 的区别

### ARC

- Block 逃逸时通常自动复制到堆。
- 堆 Block 默认强引用捕获的对象。
- 使用 `__weak` 避免对象和 Block 的循环引用。
- 堆 Block 自动释放。
- `__block` 不等同于弱引用。

### MRC

- 栈 Block 跨作用域使用时需要手动 `copy`。
- 堆 Block 使用完成后需要 `release`。
- 可以使用 `Block_copy` 和 `Block_release` 管理生命周期。
- MRC 下 `__block` 对对象的持有语义与 ARC 不完全相同。

常见面试陷阱：

> `__block` 能不能解决循环引用？

在 ARC 下，不能把 `__block` 当成弱引用。避免循环引用应明确使用 `__weak`，或者在合适时机主动断开持有关系，例如将 Block 属性置为 `nil`。

## 变量捕获规则总结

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

## 常见面试追问

### Block 什么时候会从栈复制到堆？

常见场景：

- 主动调用 `copy`。
- 赋值给 `copy` 或 `strong` 属性。
- 作为函数返回值返回。
- 传入会长期持有 Block 的异步 API。
- ARC 判断 Block 发生逃逸并进行自动复制。

### `weakSelf` 在 Block 执行期间会不会变成 `nil`？

会。弱引用不会延长对象生命周期。

如果本次执行需要对象稳定存在，可以转换为局部强引用：

```objc
__strong typeof(weakSelf) strongSelf = weakSelf;
if (!strongSelf) {
    return;
}
```

### `__weak` 和 `__unsafe_unretained` 有什么区别？

- `__weak`：对象释放后自动置为 `nil`。
- `__unsafe_unretained`：不持有对象，对象释放后不会自动置空，继续访问可能产生野指针。

正常情况下优先使用 `__weak`。

### 为什么 `__block` 变量需要 `forwarding` 指针？

为了保证 `__block` 变量从栈迁移到堆后，原作用域和所有 Block 仍能访问同一份最新变量。栈上的 byref 结构会通过 `forwarding` 指向堆结构，堆结构的 `forwarding` 指向自己。

### Block 捕获的是变量还是变量的值？

不能统一回答，需要分类：

- 普通局部变量：捕获创建 Block 时的值。
- `__block` 局部变量：捕获 byref 结构，通过它访问共享变量。
- 全局和静态变量：不按普通局部变量捕获，直接访问原存储位置。
- 对象变量：复制对象指针，堆 Block 在 ARC 下通常强引用其指向的对象。

### 使用 `weakSelf` 后是否一定不会泄漏？

不一定。`weakSelf` 只解决 Block 对 `self` 的强引用问题。Timer、Task、通知、网络请求和 SDK 可能还有其他持有关系，也可能需要主动取消、移除或置空。

### Block 的 `copy` 会复制捕获对象本身吗？

不会深拷贝捕获的对象。Block 复制到堆时，通常只是按照所有权规则持有对象。Block 和外部仍然访问同一个对象实例。

### 捕获可变局部对象后，Block 看到的是创建时内容还是执行时内容？

Block 按值复制的是对象指针，不是对象内容。如果外部修改同一个可变对象的内容，Block 执行时能够看到最新内容；如果外部让变量重新指向另一个对象，Block 仍然持有创建时捕获的原对象指针。

```objc
NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    NSLog(@"%@", array);
};

[array addObject:@"A"];
block(); // 可以看到 A
```

## 面试回答精简版

> Block 是 Objective-C 中可以保存、传递和延迟执行的一段代码，底层本质是一个对象，内部包含函数指针、描述信息和捕获的外部变量。普通局部变量在 Block 创建时按值捕获，Block 内默认不能修改；全局变量和 `static` 变量不进行普通的值复制，而是访问原存储位置；使用 `__block` 后，变量会被包装成带 `forwarding` 指针的 byref 结构，因此 Block 内外可以修改同一份变量。  
>  
> 堆上的 Block 在 ARC 下会强引用捕获的对象，包括隐式捕获的 `self`。如果对象持有 Block，而 Block 又捕获对象，就可能形成循环引用，通常使用 `__weak` 配合执行期间的 `__strong` 解决。Block 按存储类型可分为 Global、Stack 和 Malloc Block，Block 属性一般使用 `copy`，确保可能位于栈上的 Block 被复制到堆中并安全地跨作用域使用。

## 回答顺序建议

面试官问“谈谈 Block”时，可以按以下顺序回答：

1. Block 的用途：保存、传递和延迟执行代码。
2. Block 的本质：对象，包含函数指针和捕获环境。
3. 捕获规则：普通局部变量、全局/static、`__block`、对象和 `self`。
4. Block 类型：Global、Stack、Malloc。
5. 内存管理：`copy`、ARC/MRC 和对象持有。
6. 循环引用：判断持有环，使用 weak-strong dance，并及时取消长期任务。

这个顺序能够先讲全貌，再深入底层，最后落到工程中的内存问题，逻辑最清楚。

