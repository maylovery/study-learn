# Objective-C Block 语法本质与变量捕获

> 本篇聚焦 Block 的声明、本质，以及普通局部变量、参数、全局变量、静态变量和 `__block` 变量的捕获规则。

## Block 基本语法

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

## Block 的本质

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

## 变量捕获分类

### 普通局部变量：按值捕获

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

### Block 参数：不属于捕获变量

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

### 全局变量：不捕获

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

### `static` 局部变量：通过原存储位置访问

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

### `__block` 变量：通过 byref 结构共享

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

