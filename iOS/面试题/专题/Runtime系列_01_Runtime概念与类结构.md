# Objective-C Runtime 概念与类结构

> Objective-C Runtime 是支撑 Objective-C 动态特性的运行时库。编译器把类、方法、协议、Category 等信息转换成元数据，Runtime 在程序加载和执行期间完成类注册、消息派发、动态解析、方法替换、弱引用和关联对象等工作。

## 一、Runtime 是什么

Objective-C 代码：

```objc
[person sayHello];
```

并不只是编译成一个固定函数地址。其语义更接近：

```objc
objc_msgSend(person, @selector(sayHello));
```

真正执行哪个实现，可以根据接收者的真实类型在运行时确定。

Objective-C 的动态能力主要包括：

- 动态类型：运行时确定对象真实类型。
- 动态绑定：运行时将 Selector 绑定到 IMP。
- 动态添加和替换方法。
- 动态创建类。
- 消息转发。
- KVC/KVO、Target-Action 等 Runtime 能力。
- Category 方法附加。
- weak 自动置空和关联对象。

## 二、为什么需要 Runtime

### 2.1 实现多态

```objc
id object = condition ? [Dog new] : [Cat new];
[object speak];
```

调用方不需要在编译期知道具体类型，Runtime 根据真实对象执行 `Dog` 或 `Cat` 的实现。

### 2.2 提供框架扩展点

UIKit、Foundation 等框架大量依赖：

- Delegate。
- Selector。
- Target-Action。
- KVC/KVO。
- 消息转发。
- NSCoder。
- 动态属性访问。

### 2.3 让框架在不知道业务类型时工作

例如序列化框架可以在运行时读取类的属性和成员变量，不必为每一个 Model 手写完全不同的代码。

### 2.4 兼容和桥接

Runtime API 可以用于：

- Objective-C 与其他语言桥接。
- 动态代理。
- SDK Hook 和调试。
- 老代码兼容层。

## 三、编译器与 Runtime 的分工

### 编译阶段

编译器负责：

- 检查语法和可见类型。
- 将消息表达式转换为消息发送调用。
- 生成类、方法、协议、Category 元数据。
- 生成类型编码、Selector 引用和符号。
- 插入 ARC 所有权代码。

### 加载阶段

dyld 和 Runtime 负责：

- 加载 Mach-O 镜像。
- 读取 Objective-C 元数据段。
- 注册类和协议。
- 处理 Category。
- 修复类引用和 Selector 引用。
- 调用 `+load`。

### 运行阶段

Runtime 负责：

- 消息派发和方法缓存。
- 类的 realization 与初始化。
- 动态方法解析和消息转发。
- 关联对象和 weak。
- 动态修改类和方法。

## 四、对象、类和元类

### 4.1 实例对象

```objc
Person *person = [Person new];
```

可以简化理解为：

```text
Person 实例
├── isa
├── _name
├── _age
└── 其他实例变量
```

实例对象保存：

- `isa`。
- 实例变量。

方法实现不复制到每个实例中，而是由类统一管理。

### 4.2 类对象

类对象保存或关联：

- 类名和父类关系。
- 实例方法。
- 实例变量描述。
- 属性和协议。
- 方法缓存。
- 运行时状态。

```text
person.isa
→ Person Class
```

### 4.3 元类对象

类本身也是对象，类对象的 `isa` 指向元类：

```text
Person Class
→ isa
→ Person Meta-Class
```

类方法保存在元类的方法体系中。

### 4.4 isa 关系

```text
实例对象 isa → 类对象
类对象 isa   → 元类对象
```

根元类最终形成 Runtime 的根部闭环。面试时重点应放在：

- 实例消息从类对象查实例方法。
- 类消息从元类查类方法。

不必死背所有根元类指针细节。

## 五、objc_object 与 objc_class

概念化结构：

```cpp
struct objc_object {
    isa_t isa;
};
```

```cpp
struct objc_class : objc_object {
    Class superclass;
    cache_t cache;
    class_data_bits_t bits;
};
```

可以理解为：

- `superclass`：父类。
- `cache`：方法缓存。
- `bits`：指向类的可读/可写元数据。

这些是帮助理解的模型。objc4 内部结构会随系统和架构变化，业务代码不能依赖私有字段布局。

## 六、class_ro_t 与 class_rw_t

### 6.1 class_ro_t

ro 表示 read-only，主要承载编译期生成的原始类信息，例如：

- 类名。
- 实例大小。
- 编译期方法列表。
- ivar 列表。
- 属性和协议元数据。

它反映类在镜像中的原始定义。

### 6.2 class_rw_t

rw 表示 Runtime 可写状态，类 realized 后用于组织：

- 运行期方法列表。
- Category 附加的方法。
- 协议和属性列表。
- 类状态标记。

概念关系：

```text
编译期 class_ro_t
        ↓ realization
运行期 class_rw_t
├── 引用原始 ro 数据
├── 合并 Category 方法
├── 合并协议/属性
└── 维护运行时状态
```

现代 objc4 版本的内部组织可能继续细分，面试时讲清“原始只读数据”和“运行期可变数据”的职责即可。

## 七、Class Realization

镜像中存在类元数据，不等于所有运行期结构都已完整展开。

类 realization 可以概念化为：

1. 建立类和父类关系。
2. 准备运行时可写数据。
3. 合并基础方法、Category、协议和属性。
4. 准备方法查找和缓存状态。
5. 标记类已经 realized。

Category 如果在目标类 realization 前被发现，会被记录并在 realization 时附加；类已 realized 时则可以直接附加并处理缓存。

## 八、类初始化状态

Realization 和 `+initialize` 不是一回事：

```text
Realization
→ Runtime 让类结构可以工作

+initialize
→ 类第一次接收消息前的业务级懒初始化
```

类可能已经 realized，但还没有执行 `+initialize`。

## 九、Runtime 的主要能力分类

### 类操作

- 获取类和父类。
- 动态创建/注册类。
- 读取实例大小。
- 遍历类列表。

### 方法操作

- 获取 Method、SEL、IMP。
- 添加方法。
- 替换实现。
- 交换实现。
- 读取类型编码。

### 成员变量和属性

- 获取 Ivar。
- 读取偏移。
- 获取 Property 和属性描述。
- 动态访问对象成员。

### 协议

- 查找协议。
- 判断协议遵守关系。
- 读取协议方法描述。

### 对象能力

- 获取或修改对象的类。
- 创建对象。
- 关联对象。
- weak 管理。

## 十、Runtime 常见应用

- Method Swizzling 和埋点。
- KVC/KVO。
- Model 与字典转换。
- 自动归档解档。
- 动态代理与消息转发。
- 关联对象。
- 自动注册路由或插件。
- 测试 Mock。
- 调试和兼容修复。

## 十一、为什么不应滥用 Runtime

- 编译期检查变少。
- 调用关系隐蔽。
- 全局副作用难追踪。
- 同名 Category 和 Swizzling 冲突。
- 依赖私有结构会随系统升级失效。
- 错误常在运行时才暴露。
- 影响静态分析、重构和测试。

选择原则：

```text
普通需求
→ 优先协议、组合、泛型和显式依赖

确实需要动态行为
→ 使用公开 Runtime API，并控制影响范围

依赖 objc4 私有实现
→ 只用于学习、调试或严格版本约束的底层场景
```

## 十二、面试回答

> Objective-C Runtime 是支撑 Objective-C 动态特性的运行时库。编译器会生成类、方法、协议和 Category 元数据，并把消息调用转换为类似 `objc_msgSend` 的动态派发；Runtime 在镜像加载和程序执行过程中完成类注册、realization、方法缓存、动态解析、消息转发、weak 和关联对象等工作。  
>  
> 对象通过 isa 找到类对象，实例方法由类对象管理；类对象的 isa 指向元类，类方法由元类管理。类的编译期原始信息可以理解为 class_ro_t，realization 后由运行期可写结构组织 Category 和动态方法等内容。Runtime 适合框架桥接、动态代理、KVC/KVO、Model 映射和 Swizzling，但会降低静态检查和可维护性，应优先使用公开 API，避免业务代码依赖 objc4 私有布局。

## 参考资料

- [Apple Objective-C Runtime](https://developer.apple.com/documentation/objectivec/objective-c-runtime)
- [Apple Objects Classes and Messaging](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ObjectiveC/Chapters/ocObjectsClasses.html)
- [Apple objc4 源码](https://github.com/apple-oss-distributions/objc4)

