# Method Swizzling 原理应用与常见陷阱

> Method Swizzling 的本质是修改 Method 与 IMP 的对应关系。它可以实现埋点、兼容修复和框架级横切逻辑，但具有全局副作用，最容易在继承、重复交换、Category 顺序和多框架冲突中出错。

## 一、Swizzling 的本质

交换前：

```text
SEL viewDidAppear:    → IMP A
SEL xx_viewDidAppear: → IMP B
```

执行：

```objc
method_exchangeImplementations(originalMethod,
                               swizzledMethod);
```

交换后：

```text
SEL viewDidAppear:    → IMP B
SEL xx_viewDidAppear: → IMP A
```

Selector 名称没有交换，交换的是两个 Method 对应的 IMP。

## 二、基础实现

```objc
@implementation UIViewController (Tracking)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = [self class];

        SEL originalSelector = @selector(viewDidAppear:);
        SEL swizzledSelector = @selector(xx_viewDidAppear:);

        Method originalMethod =
            class_getInstanceMethod(cls, originalSelector);

        Method swizzledMethod =
            class_getInstanceMethod(cls, swizzledSelector);

        method_exchangeImplementations(originalMethod,
                                       swizzledMethod);
    });
}

- (void)xx_viewDidAppear:(BOOL)animated {
    [self xx_viewDidAppear:animated];
    NSLog(@"track: %@", NSStringFromClass(self.class));
}

@end
```

交换后，`xx_viewDidAppear:` 指向原始 IMP，所以方法内部再次调用自身名称，实际执行的是原实现，不会无限递归。

## 三、为什么基础写法可能有继承问题

假设子类没有直接实现原方法，只是从父类继承：

```text
Parent 实现 originalMethod
Child 没有直接实现
Child Category 实现 swizzledMethod
```

`class_getInstanceMethod(Child, originalSelector)` 可能返回父类的 Method。

如果直接 exchange，可能修改父类 Method，导致：

- 父类和其他子类也被影响。
- Swizzling 范围超过预期。
- 多次交换时链路混乱。

## 四、更稳妥的 add replace 模式

```objc
static void SwizzleInstanceMethod(Class cls,
                                  SEL originalSelector,
                                  SEL swizzledSelector) {
    Method originalMethod =
        class_getInstanceMethod(cls, originalSelector);

    Method swizzledMethod =
        class_getInstanceMethod(cls, swizzledSelector);

    if (!originalMethod || !swizzledMethod) {
        return;
    }

    BOOL added = class_addMethod(
        cls,
        originalSelector,
        method_getImplementation(swizzledMethod),
        method_getTypeEncoding(swizzledMethod)
    );

    if (added) {
        class_replaceMethod(
            cls,
            swizzledSelector,
            method_getImplementation(originalMethod),
            method_getTypeEncoding(originalMethod)
        );
    } else {
        method_exchangeImplementations(originalMethod,
                                       swizzledMethod);
    }
}
```

逻辑：

### 当前类没有直接实现原方法

```text
class_addMethod 成功
→ 给当前类添加 originalSelector
→ originalSelector 指向 swizzled IMP
→ swizzledSelector 替换为继承来的原 IMP
```

这样不会直接修改父类 Method。

### 当前类已经实现原方法

```text
class_addMethod 失败
→ 说明当前类已有该 Selector
→ 正常交换两个 IMP
```

## 五、为什么使用 dispatch_once

Swizzling 必须只执行一次。

重复交换两次：

```text
第一次：A ↔ B
第二次：B ↔ A
```

会回到原状态，或者在多模块环境中形成更复杂的链。

```objc
static dispatch_once_t onceToken;
dispatch_once(&onceToken, ^{
    // 交换
});
```

`+load` 本身由 Runtime 管理调用，但 `dispatch_once` 仍能明确表达幂等要求，也能防止代码被其他入口重复调用。

## 六、Swizzle 类方法

类方法保存在元类：

```objc
Class metaClass = object_getClass(cls);
```

可以在元类上使用实例方法操作 API：

```objc
Method originalMethod =
    class_getInstanceMethod(metaClass, originalSelector);
```

或者使用 `class_getClassMethod` 取得 Method，但修改继承关系时仍要清楚真正操作的是元类方法表。

## 七、多个框架同时 Swizzle

假设：

```text
原实现 A
框架 1 实现 B
框架 2 实现 C
```

不同装载顺序可能得到：

```text
C → B → A
```

也可能是：

```text
B → C → A
```

如果其中一个实现：

- 没有调用原实现。
- 调用错误 Selector。
- 重复交换。
- 假设自己永远是第一层。

整个调用链就会中断或递归。

所以多框架共享系统生命周期方法时，Swizzling 风险非常高。

## 八、Category 顺序问题

多个 Category 实现同名替换方法或都在 `+load` 中交换同一方法时，顺序受到编译、链接和镜像装载影响。

不能依赖：

```text
Category A 一定先于 Category B
```

建议：

- 方法名增加唯一模块前缀。
- 将交换集中到统一注册器。
- 明确链路和幂等。
- 避免多个独立模块交换同一个 Selector。

## 九、类型签名必须一致

交换方法必须具有兼容的调用签名：

```text
返回值类型一致
self/_cmd 一致
显式参数数量和类型一致
```

如果签名不一致，交换后可能出现：

- 参数寄存器解释错误。
- 返回值错误。
- ARC 所有权错误。
- 随机 Crash。

可以比较：

```objc
method_getTypeEncoding(originalMethod)
method_getTypeEncoding(swizzledMethod)
```

## 十、方法缓存

方法调用通常先查 Cache。通过公开 Runtime 方法添加、替换或交换实现时，Runtime 会处理必要的方法状态和缓存一致性。

不要直接修改 objc4 私有缓存结构，也不要假设手工写入 Method 后旧缓存会自动正确。

## 十一、Swizzling 与 Swift

纯 Swift 静态派发或 V-Table 方法不能简单用 Objective-C Swizzling 处理。

通常需要方法：

- 继承 NSObject 或进入 Objective-C Runtime。
- 使用 `@objc`。
- 在需要保证动态派发时使用 `dynamic`。

即使能够交换，也要考虑 Swift 编译器优化、可见性和系统版本。

## 十二、常见应用

### 埋点

统一拦截页面生命周期或点击行为。

更安全的替代：

- 基类。
- 协议和组合。
- 统一路由。
- UIControl 事件层。
- 编译期代码生成。

### Crash 防护

对数组、字典或转发机制做 Hook。

风险：

- 吞掉真实问题。
- 改变系统语义。
- 系统私有类名变化。
- 数据错误比 Crash 更难发现。

### 兼容修复

用于无法修改源码的第三方类，但应该限制版本和作用范围，并在上游修复后移除。

## 十三、不适合 Swizzling 的场景

- 可以通过继承或组合解决。
- 需要稳定、清晰的业务调用链。
- 不知道其他 SDK 是否也在交换。
- 方法签名或系统实现不稳定。
- 只为减少几行重复代码。
- 对核心交易、安全或数据链路造成隐式影响。

## 十四、排查 Swizzling 问题

1. 打印当前 IMP：

```objc
IMP imp = class_getMethodImplementation(cls, selector);
```

2. 检查方法是否属于当前类还是继承而来。
3. 检查交换是否执行多次。
4. 检查多个 Category 和 SDK。
5. 检查替换方法是否调用原链路。
6. 检查方法签名。
7. 对比装载顺序和镜像。

## 十五、面试回答

> Method Swizzling 的本质是改变 Method 与 IMP 的对应关系，Selector 本身不变。基础实现可以使用 `method_exchangeImplementations`，但如果当前类没有直接实现原方法，`class_getInstanceMethod` 可能取得父类 Method，直接交换会意外影响父类。因此更稳妥的做法是先 `class_addMethod`：添加成功说明原实现来自父类，再用 `class_replaceMethod` 保存继承来的原 IMP；添加失败才直接交换。  
>  
> Swizzling 要保证只执行一次、方法签名一致、替换方法能正确调用原链路，并考虑 Category 和多个 SDK 的装载顺序。它适合少量框架级横切逻辑，但全局副作用大，普通业务优先使用协议、组合、基类或显式注册。

## 参考资料

- [Apple method exchangeImplementations](https://developer.apple.com/documentation/objectivec/method_exchangeimplementations(_:_:))
- [Apple class addMethod](https://developer.apple.com/documentation/objectivec/class_addmethod(_:_:_:_:))
- [Apple Objective-C Runtime](https://developer.apple.com/documentation/objectivec/objective-c-runtime)

