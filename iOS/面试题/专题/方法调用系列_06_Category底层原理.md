# Objective-C Category 底层原理

> Category 会被编译成独立 Runtime 元数据。dyld 加载 Mach-O 后，Objective-C Runtime 读取 Category 列表，并把它的方法、协议和属性描述附加到目标类。Category 不改变原有实例内存布局，因此不能直接增加实例变量。

## 一、Category 能做什么

```objc
@interface Person (Tracking)

- (void)trackEvent;

@end
```

Category 可以添加：

- 实例方法。
- 类方法。
- 协议列表。
- 属性声明。
- 通过关联对象模拟的属性存储。

常见用途：

- 拆分大型类。
- 添加工具方法。
- 给系统类增加行为。
- 实现协议。
- Method Swizzling。

## 二、编译后的 category_t

Category 编译后会形成类似结构：

```c
struct category_t {
    const char *name;
    classref_t cls;
    method_list_t *instanceMethods;
    method_list_t *classMethods;
    protocol_list_t *protocols;
    property_list_t *instanceProperties;
};
```

主要保存：

- Category 名称。
- 目标类引用。
- 实例方法列表。
- 类方法列表。
- 协议列表。
- 属性描述列表。

这些信息会进入 Mach-O 的 Objective-C 元数据段。Category 不是简单把源码复制到原类实现中，而是生成独立数据，等待 Runtime 组装。

## 三、什么时候组装到类中

整体过程：

```text
dyld 加载 Mach-O 镜像
→ Objective-C Runtime 读取镜像中的类和 Category 元数据
→ 找到 Category 对应的目标类
→ 将 Category 的方法、协议和属性列表附加到类
→ 处理相关方法缓存
```

### 3.1 类已经 realized

Runtime 可以将 Category 列表附加到已存在的类对象和元类对象。

### 3.2 类尚未 realized

Runtime 保存待处理 Category，等目标类 realized 时再完成附加。

所以可以概括为：

> Category 在镜像被 Runtime 读取后登记；目标类可用或 realized 时，其方法列表被附加到类。Category 实现的 `+load` 则在 Runtime 的 load 调用阶段单独执行。

## 四、实例方法和类方法如何附加

- 实例方法列表附加到目标类对象。
- 类方法列表附加到目标类的元类对象。
- 协议和属性元数据附加到对应类结构。

```text
Person Category 实例方法
→ Person Class

Person Category 类方法
→ Person Meta-Class
```

## 五、Category 为什么能遮蔽原方法

原类：

```objc
@implementation Person

- (void)sayHello {
    NSLog(@"Person");
}

@end
```

Category：

```objc
@implementation Person (Test)

- (void)sayHello {
    NSLog(@"Category");
}

@end
```

Category 的方法列表会在查找顺序上获得较高优先级，可概念化为：

```text
Category Method List
├── sayHello → Category IMP
└── ...

Original Class Method List
├── sayHello → Original IMP
└── ...
```

消息查找先命中 Category 的同名 Selector，因此表现为“覆盖”。

严格来说它不是继承意义的 override：

- 原始方法通常仍存在于原方法列表。
- 只是查找顺序先命中 Category。
- 不能用普通 `super` 调用同一类的原始实现。

多个 Category 实现同一 Selector 时，哪个最终生效受编译、链接、镜像和装载顺序影响，不应依赖。

## 六、方法缓存处理

如果目标类在 Category 附加前已经缓存某个 Selector 对应的 IMP，Runtime 必须处理相关缓存失效，否则后续调用可能继续命中旧实现。

可以理解为：

```text
Category 方法列表附加
→ 旧 Cache 可能失效
→ Runtime 清理或更新相关缓存
→ 下一次消息重新查找
```

## 七、为什么不能增加实例变量

对象内存布局在类编译阶段已经确定：

```text
Person 实例
├── isa
├── _name
├── _age
└── ...
```

Category 可能在类已经编译、甚至对象已经创建后才被 Runtime 附加。如果此时增加 `_address`：

```text
已有 Person 对象没有为 _address 预留空间
```

这会破坏实例大小、偏移和现有对象布局，因此 Category 不能直接添加实例变量。

## 八、Category 属性

Category 可以声明属性：

```objc
@interface Person (Tracking)

@property (nonatomic, copy) NSString *traceID;

@end
```

但通常不会自动生成：

- 实例变量。
- Getter。
- Setter。

必须手动实现访问器。

## 九、关联对象

```objc
static const void *TraceIDKey = &TraceIDKey;

- (void)setTraceID:(NSString *)traceID {
    objc_setAssociatedObject(
        self,
        TraceIDKey,
        traceID,
        OBJC_ASSOCIATION_COPY_NONATOMIC
    );
}

- (NSString *)traceID {
    return objc_getAssociatedObject(self, TraceIDKey);
}
```

关联对象由 Runtime 在对象外部的关联表中管理，不改变实例自身的内存布局。

常见策略：

- `OBJC_ASSOCIATION_ASSIGN`。
- `OBJC_ASSOCIATION_RETAIN_NONATOMIC`。
- `OBJC_ASSOCIATION_COPY_NONATOMIC`。
- `OBJC_ASSOCIATION_RETAIN`。
- `OBJC_ASSOCIATION_COPY`。

这里的 atomic 策略只描述单次关联设置访问的同步语义，不代表围绕该属性的完整业务线程安全。

## 十、关联对象的生命周期

概念关系：

```text
对象地址
→ Association Map
→ Key
→ Associated Value
```

对象销毁过程中，Runtime 会清理其关联对象。关联策略决定 Value 是 retain、copy 还是 assign。

风险：

- Key 冲突。
- 无意延长对象生命周期。
- Block 关联对象捕获宿主形成循环引用。
- 大量关联对象增加全局 Runtime 管理成本。

Key 推荐使用唯一静态地址：

```objc
static const void *TraceIDKey = &TraceIDKey;
```

## 十一、Category 的 load

类和每个 Category 的 `+load` 都会被 Runtime 分别调用：

```objc
@implementation Person (A)
+ (void)load { }
@end

@implementation Person (B)
+ (void)load { }
@end
```

A、B 的 `+load` 都有调用机会，不会像普通同名方法那样只执行查找优先级最高的一个。

`+load` 常被用来执行 Swizzling，但要避免耗时和顺序依赖。

## 十二、Category 与 Method Swizzling

Category 常作为 Swizzling 容器：

```objc
@implementation UIViewController (Tracking)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // 交换方法
    });
}

@end
```

风险：

- 多个 Category 交换同一方法。
- 原方法来自父类，直接 exchange 影响继承关系。
- 重复交换导致调用链反转。
- 系统实现变化。
- Category 装载次序不可依赖。

更稳妥的通用思路：

1. 取得原方法和目标方法。
2. 优先尝试 `class_addMethod`。
3. 如果添加成功，用 `class_replaceMethod` 保存原实现。
4. 否则再交换。
5. 使用 `dispatch_once`。

## 十三、Category 与 Class Extension

| 维度 | Category | Class Extension |
| --- | --- | --- |
| 名称 | 有名称 | 通常匿名 |
| 文件位置 | 可独立文件 | 通常与类实现接近 |
| 增加方法 | 可以 | 可以声明私有方法 |
| 增加实例变量 | 不可以 | 与原类一起编译时可以 |
| 属性自动合成 | 通常不可以 | 可以 |
| 扩展未知源码类 | 可以 | 通常不可以 |
| 主要用途 | 横向扩展、拆分能力 | 私有接口和私有状态 |

Class Extension 与原类一起参与编译，编译器可以把新增实例变量计入对象布局；Category 是运行时附加，不能改变布局。

## 十四、Category 继承与组合怎么选

### Category

适合：

- 给现有类增加少量无状态行为。
- 按职责拆分大型类。
- 实现协议。

风险：方法冲突、全局影响、关联对象滥用。

### 继承

适合稳定 is-a 关系、生命周期重写和共享状态。

风险：层级过深、父子类强耦合、脆弱基类。

### 组合

适合独立职责、替换实现和单元测试。

通常优先组合和协议，只有确实需要横向给已有类增加行为时才使用 Category。

## 十五、容易混淆的结论

1. Category 是独立 Runtime 元数据，不是把源码复制进原类。
2. Category 方法在镜像加载、Runtime 读取并实现类后附加。
3. 实例方法附加到类对象，类方法附加到元类。
4. Category 同名方法是查找优先级遮蔽，不是真正 override。
5. 多个 Category 的同名方法顺序不能依赖。
6. Category 不能添加实例变量，因为不能改变已有对象布局。
7. Category 属性不会自动生成存储和访问器。
8. 关联对象保存在对象外部 Runtime 关联表中。
9. 每个 Category 的 `+load` 都会被分别调用。
10. Category 附加方法时需要处理旧方法缓存。

## 十六、面试精简回答

> Category 会被编译成独立的 `category_t` 元数据，包含目标类、实例方法、类方法、协议和属性列表。dyld 加载 Mach-O 后，Objective-C Runtime 读取 Category 数据；目标类已经 realized 时立即附加，未 realized 时暂存并在类 realized 时处理。实例方法列表附加到类对象，类方法列表附加到元类，同时处理相关方法缓存。  
>  
> Category 同名方法会因为方法列表查找优先级而先于原类方法命中，但这不是正常 override，原 IMP 通常还在原方法列表中，多个 Category 的同名方法生效顺序不能依赖。Category 不能添加实例变量，因为类的实例大小和 ivar 偏移已经确定；属性需要手动实现 Getter/Setter，常使用 Associated Object 将值保存在 Runtime 外部关联表中。每个 Category 的 `+load` 都有独立调用机会，因此常被用于 Swizzling，但要严格控制耗时、冲突和顺序依赖。
