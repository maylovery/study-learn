# Objective-C 消息转发与动态解析

> Objective-C 在继承链中找不到方法时不会立即 Crash，而是依次提供动态方法解析、快速转发和完整转发三次处理机会。全部未处理后才触发 `unrecognized selector`。

## 一、完整流程

假设执行：

```objc
[person run];
```

但 `Person` 及父类都没有实现 `run`：

```text
Cache 和方法列表查找失败
→ 动态方法解析
→ 快速消息转发
→ 完整消息转发
→ doesNotRecognizeSelector
→ Crash
```

## 二、第一阶段：动态方法解析

实例方法：

```objc
+ (BOOL)resolveInstanceMethod:(SEL)sel;
```

类方法：

```objc
+ (BOOL)resolveClassMethod:(SEL)sel;
```

示例：

```objc
void dynamicRun(id self, SEL _cmd) {
    NSLog(@"Dynamic run");
}

+ (BOOL)resolveInstanceMethod:(SEL)sel {
    if (sel == @selector(run)) {
        class_addMethod(self,
                        sel,
                        (IMP)dynamicRun,
                        "v@:");
        return YES;
    }

    return [super resolveInstanceMethod:sel];
}
```

过程：

```text
找不到 run
→ Runtime 调用 resolveInstanceMethod:
→ class_addMethod 动态添加方法
→ 返回 YES
→ Runtime 再次尝试发送 run
→ 执行 dynamicRun
```

类型编码 `"v@:"` 可简化理解为：

- `v`：返回 `void`。
- `@`：`self` 是对象。
- `:`：`_cmd` 是 Selector。

适用场景：

- Runtime 动态生成方法。
- `@dynamic` 属性。
- Core Data 动态访问器。
- 动态模型或消息框架。

普通业务不应大量依赖动态添加方法，否则会削弱可读性和编译期检查。

## 三、第二阶段：快速消息转发

```objc
- (id)forwardingTargetForSelector:(SEL)aSelector;
```

示例：

```objc
- (id)forwardingTargetForSelector:(SEL)aSelector {
    if (aSelector == @selector(run)) {
        return self.runner;
    }

    return [super forwardingTargetForSelector:aSelector];
}
```

过程：

```text
Person 不能处理 run
→ 返回 runner
→ Runtime 改为向 runner 发送 run
```

特点：

- 只替换消息接收者。
- Selector 和参数保持不变。
- 比完整转发简单。
- 不能返回 `self`，否则会重复进入相同流程。

适用场景：

- 代理对象。
- 简单职责转交。
- 组合对象承接部分能力。

## 四、第三阶段：完整消息转发

完整转发包含两个步骤。

### 4.1 提供方法签名

```objc
- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector;
```

```objc
- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector {
    if (aSelector == @selector(run)) {
        return [self.runner methodSignatureForSelector:aSelector];
    }

    return [super methodSignatureForSelector:aSelector];
}
```

方法签名描述：

- 返回值类型。
- 参数数量。
- 参数类型。

如果返回 `nil`，Runtime 无法构造 `NSInvocation`，最终进入无法识别消息处理。

### 4.2 处理 NSInvocation

```objc
- (void)forwardInvocation:(NSInvocation *)invocation {
    if ([self.runner respondsToSelector:invocation.selector]) {
        [invocation invokeWithTarget:self.runner];
        return;
    }

    [super forwardInvocation:invocation];
}
```

`NSInvocation` 封装：

- Selector。
- 消息接收者。
- 参数。
- 返回值。
- 方法签名。

完整转发能够：

- 修改接收者。
- 修改参数。
- 修改返回值。
- 同时发送给多个目标。
- 记录、缓存或延迟执行调用。

## 五、转发失败

三个阶段都未处理时，最终调用：

```objc
- (void)doesNotRecognizeSelector:(SEL)aSelector;
```

抛出类似异常：

```text
-[Person run]: unrecognized selector sent to instance
```

这表示对象收到一个无法找到实现、也没有被成功转发的 Selector。

## 六、三阶段对比

| 阶段 | 核心方法 | 能做什么 | 成本与灵活性 |
| --- | --- | --- | --- |
| 动态解析 | `resolveInstanceMethod:` | 给原类动态添加方法 | 快，改变类的方法表 |
| 快速转发 | `forwardingTargetForSelector:` | 更换接收者 | 简单、成本较低 |
| 完整转发 | `methodSignature...`、`forwardInvocation:` | 修改目标、参数、返回值 | 最灵活、开销更高 |

## 七、respondsToSelector 与转发

一个对象能转发某方法，不代表默认的：

```objc
[object respondsToSelector:@selector(run)]
```

一定返回 `YES`。

代理类如果希望正确暴露能力，可能需要同时重写：

```objc
- (BOOL)respondsToSelector:(SEL)aSelector;
```

并结合实际转发目标判断。

这对 Delegate、反射、序列化和框架能力检测很重要。

## 八、Method Swizzling

Method Swizzling 交换两个 Selector 对应的 IMP：

```objc
Method originalMethod =
    class_getInstanceMethod(self, @selector(viewDidAppear:));

Method swizzledMethod =
    class_getInstanceMethod(self, @selector(xx_viewDidAppear:));

method_exchangeImplementations(originalMethod, swizzledMethod);
```

交换前：

```text
viewDidAppear: → IMP A
xx_viewDidAppear: → IMP B
```

交换后：

```text
viewDidAppear: → IMP B
xx_viewDidAppear: → IMP A
```

用途：

- 埋点。
- 框架级监控。
- 系统兼容修复。
- 横切逻辑。

风险：

- 多个框架重复交换同一方法。
- Category 命名冲突。
- 继承关系处理错误。
- 调用链难以理解。
- 系统版本变化。
- 方法缓存与装载时机问题。

如果必须使用：

- 使用 `dispatch_once` 保证只执行一次。
- 方法使用唯一前缀。
- 先尝试 `class_addMethod`，再决定 replace 或 exchange。
- 明确原始 IMP 和继承关系。
- 不在普通业务中滥用。

## 九、消息转发与代理模式的区别

普通代理/组合是显式调用：

```objc
[self.runner run];
```

消息转发是原接收者无法处理后，由 Runtime 隐式改变处理路径。

优先使用显式组合和协议；只有确实需要透明代理、动态行为或框架能力时才使用消息转发。

## 十、完整流程图

```text
[object method]
      ↓
objc_msgSend
      ↓
查 Cache、当前类、父类链
      ↓ 未找到
resolveInstanceMethod:
      ↓ 未处理
forwardingTargetForSelector:
      ↓ 未处理
methodSignatureForSelector:
      ↓ 返回签名
forwardInvocation:
      ↓ 未处理
doesNotRecognizeSelector:
      ↓
unrecognized selector Crash
```

## 十一、面试精简回答

> Objective-C 在方法缓存、当前类和父类链中找不到 Selector 后，不会立即 Crash，而是提供三阶段处理机会。第一阶段是动态方法解析，可以通过 `resolveInstanceMethod:` 和 `class_addMethod` 给原类添加实现；第二阶段是快速转发，通过 `forwardingTargetForSelector:` 更换消息接收者；第三阶段是完整转发，先由 `methodSignatureForSelector:` 提供签名，再通过 `forwardInvocation:` 修改目标、参数或返回值。全部未处理后才会调用 `doesNotRecognizeSelector:`，产生 `unrecognized selector` 异常。

