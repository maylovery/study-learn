# objc_msgForward 与完整消息转发

> `objc_msgForward` 可以理解为 Runtime 的特殊转发入口 IMP。当方法查找无法得到正常实现，或某个 Selector 被人为指向转发入口时，调用会进入消息转发流程。它不是普通业务 API，直接调用或依赖私有符号存在 ABI 和系统版本风险。

## 一、先区分三个概念

### 消息发送

```objc
objc_msgSend(receiver, selector, ...)
```

负责根据接收者和 Selector 查找正常 IMP。

### 转发入口

`objc_msgForward` 或相关架构入口代表“当前消息没有正常 IMP，需要进入转发机制”。

### 完整消息转发

NSObject 层面主要表现为：

```objc
-methodSignatureForSelector:
-forwardInvocation:
```

三者不是同一个函数。

## 二、正常消息转发流程

```text
objc_msgSend
→ Cache 和方法列表查找失败
→ 动态方法解析
→ 快速转发
→ 进入转发入口
→ 获取 NSMethodSignature
→ 构造 NSInvocation
→ forwardInvocation:
→ 无法处理则 doesNotRecognizeSelector:
```

上层通常只需要实现公开的 NSObject 转发方法，不需要直接接触 `objc_msgForward`。

## 三、为什么需要方法签名

Runtime 要把原消息封装成 `NSInvocation`，必须知道：

- 返回值大小和类型。
- 参数数量。
- 参数类型。
- 参数在调用约定中的布局。

所以完整转发必须提供：

```objc
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel;
```

Apple 文档明确说明，处理未知消息时需要同时重写方法签名和 `forwardInvocation:`。

## 四、完整示例

```objc
@interface MessageProxy : NSObject
@property (nonatomic, strong) id target;
@end

@implementation MessageProxy

- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel {
    NSMethodSignature *signature =
        [super methodSignatureForSelector:sel];

    if (!signature) {
        signature =
            [self.target methodSignatureForSelector:sel];
    }

    return signature;
}

- (void)forwardInvocation:(NSInvocation *)invocation {
    if ([self.target respondsToSelector:invocation.selector]) {
        [invocation invokeWithTarget:self.target];
        return;
    }

    [super forwardInvocation:invocation];
}

@end
```

## 五、直接把 IMP 设置为转发入口

某些代理或 Hook 技术会把方法 IMP 替换为转发入口，迫使调用进入 `forwardInvocation:`：

```text
SEL method
→ 原 IMP

替换后
→ 转发入口 IMP
→ methodSignatureForSelector:
→ forwardInvocation:
```

这样可以统一拦截任意消息和参数。

但这比普通 Swizzling 风险更高：

- 转发符号和 ABI 可能因架构变化。
- 结构体和浮点返回的历史调用约定不同。
- 需要维护正确方法签名。
- 与已有消息转发链冲突。
- 性能明显低于正常 IMP 调用。

## 六、直接调用会发生什么

如果把 `objc_msgForward` 当普通函数直接调用，理论意图是进入转发流程，但实际结果依赖：

- 符号是否公开和可用。
- 当前 CPU 架构。
- 函数指针转换是否正确。
- 返回值 ABI。
- Runtime 具体实现。

错误调用可能：

- 进入 `forwardInvocation:`。
- 最终触发 `doesNotRecognizeSelector:`。
- 因签名不匹配直接 Crash。
- 在不同架构表现不同。

因此：

> 业务代码不要直接调用 `objc_msgForward`。需要转发时，使用 NSObject 提供的动态解析和消息转发接口。

## 七、objc_msgForward 与 forwardingTarget 的区别

### 快速转发

```objc
- (id)forwardingTargetForSelector:(SEL)sel;
```

- 只更换接收者。
- 不创建完整 NSInvocation。
- 成本较低。
- 不适合修改参数和返回值。

### 完整转发

```objc
-methodSignatureForSelector:
-forwardInvocation:
```

- 可以查看和修改参数。
- 可以修改返回值。
- 可以转发给多个对象。
- 成本更高。

## 八、objc_msgForward 与 Swizzling 的区别

### Swizzling

```text
SEL → 替换后的普通 IMP
```

调用仍是普通方法执行路径。

### 转发入口

```text
SEL → forwarding IMP
→ 构造 NSInvocation
→ forwardInvocation:
```

适合动态代理和统一转发，但开销和复杂度更高。

## 九、NSProxy

`NSProxy` 是 Foundation 提供的抽象代理基类，适合构建消息代理。

核心通常实现：

```objc
-methodSignatureForSelector:
-forwardInvocation:
```

适用场景：

- 多目标代理。
- 弱代理。
- 远程调用抽象。
- AOP 风格消息拦截。

使用代理时还要正确处理：

- `respondsToSelector:`。
- `isKindOfClass:` 等反射行为。
- `conformsToProtocol:`。
- `description`。

## 十、常见坑

### 返回 nil 方法签名

Runtime 无法构造 Invocation，最终进入无法识别消息。

### 签名与实际方法不一致

参数或返回值解析错误，可能造成内存破坏或 Crash。

### forwardInvocation 中再次发送给自己

```objc
[invocation invokeWithTarget:self];
```

如果 self 仍没有实现该方法，可能形成递归转发。

### respondsToSelector 不一致

对象实际上能转发方法，却报告不能响应，导致框架提前放弃调用。代理通常需要同步实现能力检测。

### 吞掉未知消息

如果无法处理却不调用 `[super forwardInvocation:]`，可能隐藏真实 Bug，甚至返回未初始化结果。

## 十一、性能

大致开销顺序：

```text
Cache 命中的普通消息
< 方法列表慢速查找
< 快速转发
< NSInvocation 完整转发
```

消息转发不适合高频渲染、循环或性能敏感路径。

## 十二、面试回答

> `objc_msgForward` 可以理解为 Runtime 的特殊转发入口 IMP，不是 `forwardInvocation:` 本身。正常消息查找失败后，Runtime 经过动态解析和快速转发，最终需要根据 `methodSignatureForSelector:` 构造 NSInvocation，再交给 `forwardInvocation:` 处理。  
>  
> 某些代理框架会把一个 Selector 的 IMP 设置为转发入口，从而统一拦截消息，但这依赖调用 ABI、方法签名和 Runtime 具体实现。直接把 `objc_msgForward` 当普通函数调用可能进入转发，也可能因为签名或架构不匹配 Crash，所以业务代码应使用公开的 NSObject 消息转发接口。无法处理时要调用 super，最终由 `doesNotRecognizeSelector:` 抛出 unrecognized selector。

## 参考资料

- [Apple forwardInvocation](https://developer.apple.com/documentation/objectivec/nsobject-swift.class/forwardinvocation:)
- [Apple Objective-C Runtime](https://developer.apple.com/documentation/objectivec/objective-c-runtime)
- [Apple Selectors and Message Forwarding](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ObjectiveC/Chapters/ocSelectors.html)

