# 10 Method Swizzling（方法交换）

> Method Swizzling 是利用 runtime 在运行时替换方法实现的技术，常用于 AOP：无痕埋点、崩溃防护、性能监控、调试工具。
> 本篇从 API 讲起，通过示例逐个演示**必须知道的 6 个坑**，再给出更安全的写法，以及 fishhook（C 函数）、Aspects 的原理。

---

## 1. 相关 runtime API

| API | 作用 |
|---|---|
| `class_getInstanceMethod(cls, sel)` | 获取实例方法（**会沿继承链查找父类**） |
| `class_getClassMethod(cls, sel)` | 获取类方法（在元类中查找） |
| `method_getImplementation(m)` / `method_setImplementation(m, imp)` | 获取 / 设置 IMP，set 返回旧 IMP |
| `method_exchangeImplementations(m1, m2)` | 交换两个 Method 的 IMP |
| `class_addMethod(cls, sel, imp, types)` | 给类添加方法；**类自身已经有该方法（不含父类）时返回 NO** |
| `class_replaceMethod(cls, sel, imp, types)` | 替换方法实现；没有则添加 |
| `imp_implementationWithBlock(block)` | 用 block 生成 IMP |

本质：**Method 结构体中 SEL 与 IMP 的对应关系是可以在运行时修改的**，修改后会清空方法缓存。

---

## 2. 基本写法

### 示例 1：hook viewWillAppear: 做页面曝光埋点
```objc
// UIViewController+HUTrack.m
#import <objc/runtime.h>

@implementation UIViewController (HUTrack)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = [self class];
        SEL originalSel = @selector(viewWillAppear:);
        SEL swizzledSel = @selector(hu_viewWillAppear:);
        Method originalMethod = class_getInstanceMethod(cls, originalSel);
        Method swizzledMethod = class_getInstanceMethod(cls, swizzledSel);

        // 先尝试把新实现添加到 originalSel 上（防止交换到父类的方法，见坑 2）
        BOOL didAdd = class_addMethod(cls, originalSel,
                                      method_getImplementation(swizzledMethod),
                                      method_getTypeEncoding(swizzledMethod));
        if (didAdd) {
            // 添加成功：说明本类原来没有实现 originalSel（实现在父类），把 swizzledSel 指向原实现
            class_replaceMethod(cls, swizzledSel,
                                method_getImplementation(originalMethod),
                                method_getTypeEncoding(originalMethod));
        } else {
            // 本类已实现 originalSel：直接交换
            method_exchangeImplementations(originalMethod, swizzledMethod);
        }
    });
}

- (void)hu_viewWillAppear:(BOOL)animated {
    [self hu_viewWillAppear:animated];         // 看起来是递归，实际上调用的是【原始的 viewWillAppear:】
    NSLog(@"页面曝光：%@", NSStringFromClass([self class]));
}
@end
```
交换前后的对应关系：
```
交换前：viewWillAppear:     → IMP_原始实现
       hu_viewWillAppear:  → IMP_埋点实现
交换后：viewWillAppear:     → IMP_埋点实现      ← 系统调用 viewWillAppear: 时执行埋点代码
       hu_viewWillAppear:  → IMP_原始实现      ← 埋点代码中 [self hu_viewWillAppear:] 执行原始逻辑
```

---

## 3. 必须知道的 6 个坑

### 坑 1：交换两次等于没交换
`+load` 一般只会被 runtime 调用一次，但如果有人手动调用 `[UIViewController load]`，或者在子类的 `+load` 中调用 `[super load]`，交换逻辑会再执行一次，IMP 被换回来。解决：**`dispatch_once` 包裹**。

### 坑 2：子类没有实现被 hook 的方法，交换到了父类
### 示例 2：直接交换导致父类行为被修改
```objc
@interface Person : NSObject - (void)run; @end
@implementation Person - (void)run { NSLog(@"Person run"); } @end

@interface Student : Person @end          // 没有重写 run
@implementation Student
+ (void)load {
    Method m1 = class_getInstanceMethod(self, @selector(run));          // 找到的是【Person 的 run】
    Method m2 = class_getInstanceMethod(self, @selector(stu_run));
    method_exchangeImplementations(m1, m2);                              // ❌ 交换的是 Person 的 run
}
- (void)stu_run {
    NSLog(@"Student hook");
    [self stu_run];
}
@end

[[Student new] run];     // Student hook → Person run（看起来正常）
[[Person new] run];      // Student hook → 崩溃！unrecognized selector -[Person stu_run]
```
原因：`class_getInstanceMethod` 沿继承链找到的是 Person 的 `run` Method，交换后 **Person 的 run 也指向了 stu_run 的实现**；Person 实例调用 run 时执行 stu_run 的代码，里面的 `[self stu_run]` 在 Person 中不存在 → 崩溃。
解决：示例 1 中的“先 `class_addMethod` 再决定 replace 还是 exchange”写法——子类没实现时，给子类**添加**一个 run，只影响子类。

### 坑 3：_cmd 被改变
### 示例 3：原实现中依赖 _cmd 的代码出错
```objc
@implementation Person
- (void)run {
    NSLog(@"原始 run 中的 _cmd = %@", NSStringFromSelector(_cmd));
}
@end
// hook 后：
- (void)hu_run {
    [self hu_run];      // 通过 hu_run 这个 SEL 调用了原始实现
}
[[Person new] run];
```
输出：
```
原始 run 中的 _cmd = hu_run      ← 原实现拿到的 _cmd 不再是 run
```
如果原实现中用 `_cmd` 作为关联对象的 key、做消息转发、打日志或做 `[super xxx]` 之外的判断，就会出错。一些系统方法内部也可能依赖 `_cmd`。解决：使用**保存原 IMP、以原 SEL 调用**的方式（见第 4 节）。

### 坑 4：类簇需要 hook 真实的私有类
### 示例 4：数组越界防护
```objc
@implementation NSArray (HUSafe)
+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // [NSArray class] 是抽象类，真正的实现在私有子类中
        NSArray<NSString *> *classNames = @[@"__NSArrayI", @"__NSArrayM", @"__NSArray0", @"__NSSingleObjectArrayI"];
        for (NSString *name in classNames) {
            Class cls = NSClassFromString(name);
            hu_swizzle(cls, @selector(objectAtIndex:), @selector(hu_objectAtIndex:));
            hu_swizzle(cls, @selector(objectAtIndexedSubscript:), @selector(hu_objectAtIndexedSubscript:));  // 下标语法 arr[i] 调用的是这个
        }
    });
}
- (id)hu_objectAtIndex:(NSUInteger)index {
    if (index >= self.count) {
        NSLog(@"数组越界：index %lu，count %lu", (unsigned long)index, (unsigned long)self.count);   // 实际项目中上报
        return nil;
    }
    return [self hu_objectAtIndex:index];
}
- (id)hu_objectAtIndexedSubscript:(NSUInteger)index {
    if (index >= self.count) return nil;
    return [self hu_objectAtIndexedSubscript:index];
}
@end
```
注意：私有类名随系统版本可能变化（例如 `__NSSingleObjectArrayI` 是 iOS 10 引入的），需要在每个新系统上回归；`__NSArrayM`（可变数组）还要 hook `insertObject:atIndex:`、`removeObjectAtIndex:` 等。

### 坑 5：hook 类方法要在元类上操作
```objc
Class metaClass = object_getClass([Person class]);
Method m1 = class_getClassMethod([Person class], @selector(sharedInstance));   // 等价于在元类中取实例方法
Method m2 = class_getClassMethod([Person class], @selector(hu_sharedInstance));
// class_addMethod 等操作的目标要用 metaClass，而不是 [Person class]
```

### 坑 6：多方 hook 同一个方法
多个库（埋点 SDK、APM SDK、崩溃防护、调试工具）都 hook `viewWillAppear:` 或 `sendAction:to:from:forEvent:` 时：
- 执行顺序取决于 +load 的调用顺序（编译/链接顺序），不可控；
- 如果某个库的实现没有调用原实现，其他库的逻辑就断了；
- 某个库用“交换”，另一个库用“替换 IMP”，混用时容易互相覆盖。
- 掌上大学的真实情况：Sentry SDK 自身会 swizzle UIViewController 的生命周期方法（性能追踪）和 `sendAction:` 等（面包屑记录），项目自己的埋点、HUCrashProtect 也会 hook，出现问题时需要排查 hook 链。
排查方法：在 LLDB 中查看某个方法当前的 IMP 属于哪个镜像/函数：
```
(lldb) p (IMP)class_getMethodImplementation([UIViewController class], @selector(viewWillAppear:))
(IMP) $0 = 0x0000000104a5c2f8 (HandUniversity`-[UIViewController(HUTrack) hu_viewWillAppear:] at UIViewController+HUTrack.m:30)
```

---

## 4. 更安全的写法：保存原 IMP，用原 SEL 调用

```objc
static void (*hu_original_viewWillAppear)(id, SEL, BOOL);

static void hu_swizzled_viewWillAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    hu_original_viewWillAppear(self, _cmd, animated);    // 用原来的 _cmd 调用原实现，解决坑 3
    NSLog(@"页面曝光：%@", NSStringFromClass([self class]));
}

@implementation UIViewController (HUTrackSafe)
+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = [UIViewController class];
        SEL sel = @selector(viewWillAppear:);
        Method method = class_getInstanceMethod(cls, sel);
        IMP newIMP = (IMP)hu_swizzled_viewWillAppear;
        // 本类没有实现时先添加（解决坑 2），class_addMethod 返回 NO 说明已存在，再替换
        if (!class_addMethod(cls, sel, newIMP, method_getTypeEncoding(method))) {
            hu_original_viewWillAppear = (void *)method_setImplementation(method, newIMP);
        } else {
            // 添加成功说明原实现在父类：原 IMP 取父类的实现
            hu_original_viewWillAppear = (void *)method_getImplementation(class_getInstanceMethod(class_getSuperclass(cls), sel));
        }
    });
}
@end
```
优点：不引入新的 SEL（不会与其他分类的 `hu_xxx` 冲突），原实现拿到正确的 `_cmd`，逻辑清晰。成熟的开源实现：**RSSwizzle**（还处理了多线程并发 swizzle 和“原实现动态查找父类”的问题）、**JRSwizzle**。

### 用 block 作为新实现
```objc
Method m = class_getInstanceMethod([UIViewController class], @selector(viewDidLoad));
__block IMP originalIMP = method_getImplementation(m);
IMP newIMP = imp_implementationWithBlock(^(UIViewController *vc) {     // block 参数不含 _cmd
    CFTimeInterval start = CACurrentMediaTime();
    ((void (*)(id, SEL))originalIMP)(vc, @selector(viewDidLoad));
    NSLog(@"%@ viewDidLoad 耗时 %.2fms", NSStringFromClass([vc class]), (CACurrentMediaTime() - start) * 1000);
});
method_setImplementation(m, newIMP);
```
这就是“页面加载耗时监控”的基本思路。

---

## 5. 应用场景（结合示例）

### 5.1 无痕埋点：hook 点击事件
```objc
@implementation UIApplication (HUTrack)
+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        hu_swizzle([UIApplication class], @selector(sendAction:to:from:forEvent:), @selector(hu_sendAction:to:from:forEvent:));
    });
}
- (BOOL)hu_sendAction:(SEL)action to:(id)target from:(id)sender forEvent:(UIEvent *)event {
    if ([sender isKindOfClass:[UIView class]]) {
        UIView *view = (UIView *)sender;
        NSString *trackId = view.hu_trackId ?: [self hu_viewPath:view];   // 优先使用显式设置的埋点 ID，其次视图路径
        NSLog(@"点击：%@ action:%@ target:%@", trackId, NSStringFromSelector(action), NSStringFromClass([target class]));
    }
    return [self hu_sendAction:action to:target from:sender forEvent:event];
}
// 视图路径：VC 类名 / 父视图类名[同类兄弟中的索引] / ... / 控件类名[索引]
- (NSString *)hu_viewPath:(UIView *)view {
    NSMutableArray *path = [NSMutableArray array];
    UIView *v = view;
    while (v && ![v.nextResponder isKindOfClass:[UIViewController class]]) {
        NSInteger idx = 0;
        for (UIView *sub in v.superview.subviews) {
            if (sub == v) break;
            if ([sub isKindOfClass:[v class]]) idx++;
        }
        [path insertObject:[NSString stringWithFormat:@"%@[%ld]", NSStringFromClass([v class]), (long)idx] atIndex:0];
        v = v.superview;
    }
    if (v) [path insertObject:NSStringFromClass([v.nextResponder class]) atIndex:0];
    return [path componentsJoinedByString:@"/"];
}
@end
```
（`hu_swizzle` 为第 2 节中安全交换逻辑的封装函数。）

### 5.2 其他常见 hook 点
| 目的 | hook 的方法 |
|---|---|
| 页面曝光/停留时长 | `viewDidAppear:` / `viewDidDisappear:` |
| 页面加载耗时 | `viewDidLoad`、`viewDidAppear:` |
| 列表点击埋点 | `UITableView setDelegate:` 后动态 hook 代理类的 `tableView:didSelectRowAtIndexPath:` |
| 手势埋点 | `UIGestureRecognizer initWithTarget:action:` / `addTarget:action:` |
| 容器防崩溃 | 类簇私有类的 `objectAtIndex:`、`setObject:forKey:` 等 |
| 网络监控 | `NSURLSession` 的 task 创建方法 / `NSURLSessionConfiguration` |
| 字体适配/主题 | `UILabel setFont:` 等（不推荐大范围 hook） |
| 调试工具 | `UIViewController dealloc`（泄漏检测）、`UIView setNeedsLayout`（布局监控） |

---

## 6. hook C 函数：fishhook

Method Swizzling 只能处理 OC 方法。要 hook C 函数（例如 `NSLog`、`open`、`malloc`、`objc_msgSend`），可以用 Facebook 的 **fishhook**。

### 原理
- 调用系统动态库中的 C 函数时，代码中并不直接写函数地址，而是跳到一个“桩”，桩从 `__DATA` 段的**符号指针表**（`__la_symbol_ptr` 懒绑定、`__nl_symbol_ptr`/`__got` 非懒绑定）中取出真正的地址再跳转，这些指针由 dyld 在加载/首次调用时填充。
- fishhook 遍历 Mach-O 的 Load Commands，找到这些指针表，借助间接符号表和字符串表找到每个指针对应的符号名，把目标符号的指针**改写为自定义函数**，并返回原地址供调用。

### 示例 5：hook NSLog
```objc
#import "fishhook.h"

static void (*orig_NSLog)(NSString *format, ...);

void hu_NSLog(NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    orig_NSLog(@"[HU] %@", msg);      // 加前缀后调用原函数
}

// 在合适时机（例如 main 函数开头）执行
rebind_symbols((struct rebinding[1]){{"NSLog", hu_NSLog, (void **)&orig_NSLog}}, 1);
NSLog(@"hello");     // 输出：[HU] hello
```
限制：**只能 hook 通过符号指针表调用的外部函数**（调用其他镜像中的函数）。自己工程内部定义的 C 函数在编译链接时就确定了地址（直接 `bl` 跳转），无法用 fishhook 替换。

---

## 7. Aspects 的原理（了解）
Aspects 提供“在方法前/后/替换”插入 block 的 API，原理：
1. 把被 hook 方法的 IMP 替换为 `_objc_msgForward`，让任何调用都直接进入**消息转发**；
2. 替换类的 `forwardInvocation:` 实现，在其中根据 NSInvocation 找到对应的 block，按 before/instead/after 调用，并通过保存的原 IMP（重命名为 `aspects__xxx` 的方法）调用原实现；
3. 对单个实例 hook 时，类似 KVO 动态创建子类。
缺点：每次调用都走消息转发、构造 NSInvocation，**性能差**，不适合高频方法；与其他同样依赖 `forwardInvocation:` 的库（如 JSPatch、部分 Rx 实现）冲突。适合调试和低频 hook。

---

## 8. Swift 中的方法交换
- 纯 Swift 类的方法不走 objc_msgSend，Method Swizzling 无效；需要是 `NSObject` 子类且方法标记 `@objc dynamic`。
- Swift 原生的替换机制：`@_dynamicReplacement(for:)`（私有特性，要求原方法标记 `dynamic`，主要用于 SwiftUI 预览等场景，不建议业务使用）。
- Swift 中没有 `+load`（Swift 5 起禁止），swizzle 需要在明确的时机（例如 AppDelegate 启动时）显式调用。

---

## 9. 使用原则
1. **集中管理**：所有 hook 放在少数几个模块中，有文档说明 hook 了哪些方法、为什么。
2. **最小化**：只 hook 必要的方法，hook 的实现尽量轻量（它会影响所有调用）。
3. **必须调用原实现**（除非明确要替换行为）。
4. **可开关**：可以通过配置关闭，出问题时止损。
5. **不 hook 系统私有方法**（审核风险和兼容风险）。
6. **每个系统大版本回归**：私有类名、调用路径可能变化。
7. Debug 下可以提供工具打印当前 hook 链，便于排查冲突。

## 10. 高频问法
- Method Swizzling 的原理？有哪些注意事项？
- 为什么要在 +load 中交换？为什么用 dispatch_once？
- 子类没有实现父类方法时直接交换会有什么问题？如何解决？
- 交换后 `_cmd` 为什么变了？有什么影响？
- 如何 hook NSArray 的 objectAtIndex:？
- 如何 hook 类方法？如何 hook C 函数？fishhook 能 hook 自己写的 C 函数吗？
- 多个库 hook 同一个方法会怎样？
- Aspects 的原理和缺点？

## 11. 结合项目
- 掌上大学的 `HUCrashProtect`（`NSObject+Swizzle` 封装 + 各容器/字符串/Timer 分类）和 `HUStatisticTrackModule`（埋点）都依赖 Method Swizzling；Sentry SDK 也会 swizzle 生命周期方法和 `sendAction:`。面试时可以讲：多方 hook 的执行顺序问题、如何排查 hook 链（第 3 节坑 6）、以及防护组件的开关和上报设计。
- 这些分类都在 `+load` 中执行交换，会增加启动耗时并使相关类成为非懒加载类（见《03-Category、Extension、load与initialize》），可以考虑把非必须的 hook 延迟到启动完成后执行。
