# Objective-C load 与 initialize

> `+load` 和 `+initialize` 都是类级别的特殊方法，但前者属于镜像装载阶段，后者属于类第一次使用前的懒初始化阶段。二者的调用时机、顺序和 Category 行为不同。

## 一、load

```objc
+ (void)load {
}
```

特点：

- Runtime 在镜像和类装载阶段调用。
- 通常发生在 `main` 之前。
- 不需要先创建实例或主动发送业务消息。
- 类和 Category 都可以实现。
- 每个实现了 `+load` 的类和 Category 都有独立调用机会。
- Runtime 会以专门的 load 调用流程直接执行对应 IMP。

## 二、load 调用顺序

核心顺序：

```text
父类 +load
→ 子类 +load
→ 类对应 Category 的 +load
```

例如：

```text
NSObject +load
→ Parent +load
→ Child +load
→ Child(CategoryA) +load
→ Child(CategoryB) +load
```

注意：

- 父类在子类之前。
- 类本身一般在其 Category 之前。
- 每个 Category 的 `+load` 都会执行，不会因为同名而只保留一个。
- 同级类、多个动态库和多个 Category 之间的精确顺序不应作为业务依赖。

## 三、load 适合做什么

适合：

- 极少量 Runtime 注册。
- 必须在业务入口之前完成的能力注册。
- 少量、可控的 Method Swizzling。

不适合：

- 网络请求。
- 数据库迁移。
- 文件扫描。
- 大量对象创建。
- 复杂依赖初始化。
- 等待锁或同步任务。

原因是 `+load` 处于 App 启动早期，耗时会增加 pre-main 时间。

## 四、initialize

```objc
+ (void)initialize {
}
```

特点：

- 在类第一次接收消息之前由 Runtime 触发。
- 属于懒初始化。
- 类从未使用时可能永远不调用。
- Runtime 会先确保父类已经初始化。
- 每个类的初始化由 Runtime 同步协调。
- 可能发生在 `main` 之后，也可能发生在任意首次使用该类的线程上下文。

概念流程：

```text
第一次向 Person 发送消息
→ 检查 Person 是否已初始化
→ 先初始化父类
→ 调用 Person 的 +initialize
→ 完成后执行原始消息
```

## 五、initialize 的继承行为

`+initialize` 是类方法，可以被继承。

如果子类没有实现自己的 `+initialize`，可能会执行继承自父类的实现，此时 `self` 是正在初始化的子类。

```objc
+ (void)initialize {
    if (self == [Person class]) {
        // 只初始化 Person 自身
    }
}
```

这个判断可以避免父类初始化逻辑因子类初始化而重复执行。

## 六、initialize 的线程安全与风险

Runtime 会保证一个类的初始化过程被同步协调，其他需要该类的线程可能等待初始化完成。

风险：

- 初始化逻辑耗时导致其他线程阻塞。
- 初始化期间等待另一把锁。
- A 的初始化依赖 B，B 又反向依赖 A。
- 在 `+initialize` 内发送复杂消息导致重入和依赖环。

因此 `+initialize` 应保持简单、确定、无阻塞。

## 七、Category 对两者的影响

### 7.1 Category 的 load

每个 Category 的 `+load` 都会独立执行：

```objc
@implementation Person (A)
+ (void)load { }
@end

@implementation Person (B)
+ (void)load { }
@end
```

A 和 B 的 `+load` 都有调用机会。

### 7.2 Category 的 initialize

`+initialize` 是普通类方法查找体系中的特殊入口。Category 如果实现同名 `+initialize`，可能让类原本的实现被查找优先级遮蔽。

多个 Category 的同名 `+initialize` 生效顺序不可靠，不应把它作为 Category 初始化方案。

## 八、load 与 initialize 对比

| 维度 | `+load` | `+initialize` |
| --- | --- | --- |
| 调用阶段 | 镜像/类装载 | 第一次接收消息前 |
| 是否懒加载 | 否 | 是 |
| 是否通常早于 main | 是 | 不一定 |
| 类未使用 | 仍可能调用 | 可能永不调用 |
| 父子顺序 | 父类先于子类 | 父类先初始化 |
| Category | 每个 `+load` 都会执行 | 同名方法可能遮蔽原实现 |
| 主要性能风险 | 增加 pre-main | 阻塞首次调用线程 |
| 推荐使用 | 极少量 Runtime 注册 | 简单类级懒初始化 |

## 九、与普通 init 的区别

```objc
- (instancetype)init;
```

`-init` 是实例初始化：

- 每创建一个对象可能调用一次。
- 接收者是实例对象。
- 用于设置实例状态。

`+initialize` 是类级初始化：

- Runtime 为每个类协调一次初始化过程。
- 接收者是类对象。
- 用于类级状态。

`+load` 是镜像装载回调：

- 不依赖实例创建或首次业务消息。
- 调用时间最早。

```text
+load：镜像/类装载
+initialize：类首次使用
-init：实例创建
```

## 十、现代替代方式

Objective-C：

- `dispatch_once`。
- 显式注册方法。
- App 启动阶段统一编排。
- 静态局部变量初始化。

Swift：

- `static let` 线程安全懒加载。
- 类型静态属性。
- 显式依赖注入和启动注册。
- App/Scene 生命周期入口。

不应为了“自动执行”而把大量业务塞进 `+load` 或 `+initialize`。

## 十一、常见问答

### load 是否会被继承调用？

Runtime 会分别调用各类和 Category 自己实现的 `+load`，不是普通消息查找意义上的“子类未实现就继承调用”。

### initialize 一定只执行一次吗？

Runtime 对每个类的初始化状态只完成一次，但父类的继承实现可能在不同子类初始化时以不同 `self` 被调用。因此父类实现经常检查 `self == [CurrentClass class]`。

### 哪个更早？

`+load` 通常在镜像装载期间、`main` 前调用；`+initialize` 在类第一次接收消息前懒触发。

### 能否在 load 中做 Swizzling？

可以，但必须轻量、幂等并清楚装载顺序。很多项目也选择显式注册点或 `dispatch_once`，减少隐式全局副作用。

## 十二、面试精简回答

> `+load` 在镜像和类装载阶段由 Runtime 调用，通常早于 main。父类先于子类，类本身一般先于对应 Category，每个实现了 `+load` 的 Category 都会独立执行。它适合极少量 Runtime 注册或 Swizzling，但不应做网络、数据库和耗时初始化，否则增加 pre-main。  
>  
> `+initialize` 在类第一次接收消息之前懒调用，Runtime 会先初始化父类并同步协调初始化过程。类从未使用时可能不调用。因为它是可继承的类方法，子类没有实现时可能执行父类实现且 self 为子类，所以父类常用 `self == [CurrentClass class]` 防止重复逻辑。现代代码通常优先使用显式初始化、`dispatch_once` 或 Swift `static let`。

