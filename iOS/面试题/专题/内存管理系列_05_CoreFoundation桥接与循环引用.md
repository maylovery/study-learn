# Objective-C Core Foundation 桥接与循环引用

> 本篇说明 Core Foundation 的 Create Rule、三种桥接方式、循环引用成因，以及完整所有权判断方法。

## Core Foundation 内存管理

Core Foundation 遵循 Create Rule：

> 函数名包含 `Create` 或 `Copy` 时，调用者拥有返回对象，需要 `CFRelease`。

```objc
CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
CGColorSpaceRelease(colorSpace);
```

### `__bridge`

只转换类型，不转移所有权：

```objc
CFTypeRef cfObject = (__bridge CFTypeRef)objcObject;
```

### `__bridge_retained`

将 OC 对象桥接给 CF，并转移一份所有权给调用方：

```objc
CFTypeRef cfObject = (__bridge_retained CFTypeRef)objcObject;
CFRelease(cfObject);
```

### `__bridge_transfer`

把 CF 对象所有权交给 ARC：

```objc
NSObject *object = (__bridge_transfer NSObject *)cfObject;
```

之后由 ARC 管理，不能再重复 `CFRelease`。

## 循环引用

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

## 完整所有权示例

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

## 容易混淆的结论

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

## 面试回答顺序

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

## 面试精简回答

> Objective-C 对象主要使用引用计数管理。对象被强引用变量、属性、容器或堆 Block 持有时增加一份所有权；强引用离开生命周期、重新赋值、设为 nil、从容器移除或持有者销毁时减少一份所有权。最后一份强所有权消失后，对象进入 dealloc。ARC 不是垃圾回收，而是编译器根据所有权语义自动插入 retain、release、autorelease 和 weak 管理代码。  
>  
> 现代 Runtime 通常把一部分引用计数保存在 non-pointer isa 的 `extra_rc` 中，溢出部分存放到 SideTable。SideTable 还包含 Weak Table。weak 赋值时，Runtime 登记 weak 指针变量的地址；对象销毁时查找所有 weak 地址并置为 nil。  
>  
> Autorelease 表示延迟执行一次 release。每个线程都有自己的 AutoreleasePoolPage 链。`push` 向当前 Hot Page 写入边界标记，autorelease 对象把地址登记到 Page，`pop` 从后向前遍历并发送 release，直到对应边界。Pool 是逻辑区间，Page 是实际存储结构，两者不是一一对应。UIKit 会结合主线程 RunLoop 的事件处理周期维护 Pool；自建线程、长循环和大量临时对象的 GCD 任务应显式使用局部 `@autoreleasepool` 控制内存峰值。  
>  
> 引用计数无法自动解决强引用循环，因此 Delegate 通常使用 weak，Block、Timer、Task 和订阅需要检查持有环并在生命周期结束时主动解除。

