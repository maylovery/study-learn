# Objective-C 内存区域 引用计数 ARC 与 MRC

> 本篇从内存区域和对象所有权出发，说明引用计数何时增加、何时减少、对象如何销毁，以及 ARC/MRC 和所有权修饰符的区别。

## 内存管理的分类框架

### 按内存区域分类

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

### 按管理机制分类

1. Objective-C 堆对象：引用计数。
2. 临时对象：Autorelease Pool 延迟执行 `release`。
3. 弱引用：Weak Table 登记并在对象销毁时自动置空。
4. Core Foundation 对象：Create/Copy Rule 与 `CFRelease`。
5. C/C++ 内存和系统资源：`malloc/free`、文件句柄、锁等各自释放。

### Tagged Pointer

一些体积很小的对象可以把值直接编码到指针中，例如部分小整数和短字符串。

这类对象可能没有独立的堆内存：

- `retain`、`release` 不执行普通堆对象的引用计数操作。
- 指针本身包含对象类型和值。
- 不能把所有 Objective-C 对象指针都理解为普通堆地址。

## 引用计数的核心原则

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

## 引用计数什么时候增加

### `alloc`、`new`、`copy`、`mutableCopy`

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

### MRC 下调用 `retain`

```objc
[object retain];
```

对象增加一份所有权。ARC 下编译器禁止开发者直接管理 `retain/release`，而是根据所有权语义自动插入。

### 赋值给强引用变量

```objc
NSObject *object1 = [[NSObject alloc] init];
NSObject *object2 = object1;
```

ARC 下局部对象变量默认通常是 `__strong`，`object1` 和 `object2` 都会强持有同一个对象。

### 赋值给 `strong` 属性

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

### 加入强持有容器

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

### 堆 Block 捕获对象

```objc
NSObject *object = [[NSObject alloc] init];

self.block = ^{
    NSLog(@"%@", object);
};
```

堆上的 Block 在 ARC 下通常会强持有捕获对象。如果 Block 使用实例变量，也会隐式捕获并强持有 `self`。

## 引用计数什么时候减少

### MRC 下调用 `release`

```objc
[object release];
```

对象减少一份所有权，归零后进入 `dealloc`。

### 强引用变量离开生命周期

```objc
- (void)test {
    NSObject *object = [[NSObject alloc] init];
}
```

方法结束后，编译器会放弃局部强变量的所有权。如果没有其他强引用，对象释放。

ARC 优化可能在对象最后一次使用后提前释放，因此不要依赖对象一定在右花括号处释放。

### 强引用重新赋值或设为 `nil`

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

### 从容器中移除

```objc
[array removeObject:object];
[array removeAllObjects];
```

容器放弃对应强引用。容器自身销毁时，也会放弃其内部元素。

### 持有者销毁

对象 A 通过强属性持有对象 B：

```objc
@interface A : NSObject
@property (nonatomic, strong) B *b;
@end
```

A 销毁时会释放自己的强引用成员，B 失去来自 A 的一份强所有权。

### 堆 Block 销毁

堆 Block 释放时，会放弃对捕获对象的强引用。

## 对象销毁流程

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

## MRC 与 ARC

### MRC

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

### ARC

ARC 是 Automatic Reference Counting。

ARC 不是垃圾回收器，也不会定期扫描无用对象。它是编译器根据所有权语义，在合适位置插入：

- `retain`。
- `release`。
- `autorelease`。
- strong 变量清理。
- weak 登记与清理。

ARC 仍然基于引用计数，因此不能自动解决强引用循环。

## ARC 所有权修饰符

### `__strong`

```objc
__strong NSObject *object = [[NSObject alloc] init];
```

特点：

- 强持有对象。
- 延长对象生命周期。
- 赋新值时释放旧对象并持有新对象。

局部对象变量默认通常就是 `__strong`。

### `__weak`

```objc
__weak NSObject *weakObject = object;
```

特点：

- 不增加强引用计数。
- 不延长对象生命周期。
- 对象销毁后自动置为 `nil`。
- Runtime 需要登记和维护弱引用关系。

### `__unsafe_unretained`

```objc
__unsafe_unretained NSObject *unsafeObject = object;
```

特点：

- 不强持有对象。
- 对象销毁后不会自动置为 `nil`。
- 继续访问可能形成野指针。

一般优先使用 `__weak`。

### `__autoreleasing`

常用于间接指针和错误返回参数：

```objc
- (BOOL)loadData:(NSError * __autoreleasing *)error;
```

调用：

```objc
NSError *error = nil;
[self loadData:&error];
```

