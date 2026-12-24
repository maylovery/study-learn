# Objective-C Autorelease Pool 与 RunLoop 线程

> 本篇把 Autorelease Pool 与主线程 RunLoop、自建线程、长循环、GCD 和方法返回值的生命周期串联起来。

## 主线程 RunLoop 如何管理 Pool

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

## 一次点击事件中的例子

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

## 为什么循环中需要局部 Pool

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

## 子线程与 Autorelease Pool

### 普通自建线程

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

### 长驻线程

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

### 子线程 RunLoop

自建线程即使主动运行 RunLoop，也不能简单假设 UIKit 会像主线程一样为它管理所有 Pool。

应该根据任务或事件周期显式控制：

```text
push
→ 处理一轮任务
→ pop
```

## GCD 与 Autorelease Pool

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

## 为什么方法返回对象后不会立即释放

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

