# Objective-C Runtime 常用 API 与应用

> Runtime API 可以按类、对象、方法、成员变量、属性、协议和关联对象分类。面试时不应只背函数名，还要说明每类 API 解决什么问题、有什么边界和风险。

## 一、头文件

```objc
#import <objc/runtime.h>
#import <objc/message.h>
```

- `runtime.h`：类、方法、Ivar、Property、Protocol 等 API。
- `message.h`：消息发送相关声明。

直接调用 `objc_msgSend` 时必须按真实签名进行函数指针转换，错误签名可能产生 ABI 问题。

## 二、类操作 API

### 获取类

```objc
Class cls1 = objc_getClass("Person");
Class cls2 = NSClassFromString(@"Person");
Class cls3 = object_getClass(object);
```

区别：

- `objc_getClass`：按 C 字符串取得已注册类。
- `NSClassFromString`：Foundation 封装。
- `object_getClass`：取得对象的 `isa` 指向；对实例得到类，对类对象得到元类。

### 父类和类名

```objc
Class superCls = class_getSuperclass(cls);
const char *name = class_getName(cls);
size_t size = class_getInstanceSize(cls);
```

### 动态创建类

```objc
Class dynamicClass =
    objc_allocateClassPair([NSObject class],
                           "DynamicPerson",
                           0);

class_addIvar(dynamicClass,
              "_name",
              sizeof(id),
              log2(sizeof(id)),
              "@\"");

class_addMethod(dynamicClass,
                @selector(sayHello),
                (IMP)dynamicSayHello,
                "v@:");

objc_registerClassPair(dynamicClass);
```

注意：

- Ivar 必须在注册类之前添加。
- 类注册后不能再任意改变实例内存布局。
- 类名必须唯一。
- 销毁未注册类可以使用 `objc_disposeClassPair`，已被使用的类不能随意销毁。

## 三、对象操作 API

```objc
Class cls = object_getClass(object);
Class oldClass = object_setClass(object, newClass);
```

`object_setClass` 可以改变对象的 `isa`，但风险非常高：

- 新旧类实例布局必须兼容。
- 方法和生命周期语义可能改变。
- 破坏静态类型假设。

KVO 的经典实现会动态创建子类并改变被观察对象的 `isa`，但普通业务不应随意仿造。

## 四、方法查询 API

### 获取实例方法和类方法

```objc
Method instanceMethod =
    class_getInstanceMethod(cls, @selector(doWork));

Method classMethod =
    class_getClassMethod(cls, @selector(createObject));
```

`class_getClassMethod` 本质上围绕元类方法查找。

### Method 信息

```objc
SEL selector = method_getName(method);
IMP imp = method_getImplementation(method);
const char *types = method_getTypeEncoding(method);
unsigned int count = method_getNumberOfArguments(method);
```

### 获取类的直接方法列表

```objc
unsigned int count = 0;
Method *methods = class_copyMethodList(cls, &count);

for (unsigned int i = 0; i < count; i++) {
    SEL sel = method_getName(methods[i]);
    NSLog(@"%@", NSStringFromSelector(sel));
}

free(methods);
```

`class_copyMethodList` 返回需要调用方 `free` 的数组，并且通常只列出当前类直接拥有的方法，不自动列出全部继承方法。

## 五、添加替换和交换方法

### class_addMethod

```objc
BOOL added = class_addMethod(cls,
                             @selector(run),
                             (IMP)runIMP,
                             "v@:");
```

语义：

- 当前类没有该方法时新增。
- 可以为当前类添加一个覆盖父类实现的方法。
- 不会替换当前类已经存在的同名实现。

### class_replaceMethod

```objc
IMP oldIMP = class_replaceMethod(cls,
                                 @selector(run),
                                 (IMP)newRunIMP,
                                 "v@:");
```

语义：

- 当前类已有方法时替换实现。
- 当前类没有时可以起到添加作用。
- 返回旧 IMP，具体含义要结合该类是否原本拥有方法判断。

### method_setImplementation

```objc
IMP oldIMP = method_setImplementation(method, newIMP);
```

直接替换某个 Method 的 IMP。

### method_exchangeImplementations

```objc
method_exchangeImplementations(methodA, methodB);
```

交换两个 Method 对应的 IMP。

## 六、Ivar API

```objc
Ivar ivar = class_getInstanceVariable(cls, "_name");
const char *name = ivar_getName(ivar);
const char *type = ivar_getTypeEncoding(ivar);
ptrdiff_t offset = ivar_getOffset(ivar);
```

读取和写入：

```objc
id value = object_getIvar(object, ivar);
object_setIvar(object, ivar, newValue);
```

注意：

- 不应绕过类的不变量和线程安全约束。
- 对非对象类型 Ivar 不能简单使用 `object_setIvar`。
- 直接按偏移访问会依赖内存布局，风险更高。
- KVC 通常比手动 Ivar 操作具有更完整的语义。

## 七、Property API

```objc
objc_property_t property =
    class_getProperty(cls, "name");

const char *name = property_getName(property);
const char *attrs = property_getAttributes(property);
```

遍历：

```objc
unsigned int count = 0;
objc_property_t *properties =
    class_copyPropertyList(cls, &count);

for (unsigned int i = 0; i < count; i++) {
    // 读取属性元数据
}

free(properties);
```

Property 元数据不等于一定存在同名 Ivar，也不代表访问器一定由编译器自动生成，Category 属性就是典型例子。

## 八、Protocol API

```objc
Protocol *protocol = objc_getProtocol("UITableViewDelegate");
BOOL conforms = class_conformsToProtocol(cls, protocol);
```

可以读取协议的方法描述、属性和继承协议，适合：

- 插件注册。
- Delegate 能力检测。
- 框架自动发现。

不要把协议遍历结果直接当作对象一定能执行的所有方法，还需要结合 required/optional、实例/类方法以及实际实现。

## 九、关联对象 API

```objc
static const void *NameKey = &NameKey;

objc_setAssociatedObject(object,
                         NameKey,
                         value,
                         OBJC_ASSOCIATION_COPY_NONATOMIC);

id value = objc_getAssociatedObject(object, NameKey);

objc_removeAssociatedObjects(object);
```

策略：

- `ASSIGN`。
- `RETAIN_NONATOMIC`。
- `COPY_NONATOMIC`。
- `RETAIN`。
- `COPY`。

注意：

- Key 必须稳定且唯一。
- 关联对象可能造成循环引用。
- `objc_removeAssociatedObjects` 会清除对象的全部关联，不适合作为普通模块的局部清理手段。
- atomic 策略不代表完整业务线程安全。

## 十、Selector API

```objc
SEL sel1 = @selector(doWork:);
SEL sel2 = NSSelectorFromString(@"doWork:");

NSString *name = NSStringFromSelector(sel1);
BOOL same = sel_isEqual(sel1, sel2);
```

Selector 标识方法名，不标识某个类的具体实现。同名实例方法和类方法也可以具有同一 Selector，但查找域不同。

## 十一、动态调用方式

### performSelector

```objc
[object performSelector:@selector(doWork:)
              withObject:value];
```

限制：

- 参数数量和类型能力有限。
- ARC 下对未知返回值所有权可能产生警告。
- 不适合任意签名。

### NSInvocation

适合动态参数、返回值和延迟调用：

```objc
NSMethodSignature *signature =
    [object methodSignatureForSelector:selector];

NSInvocation *invocation =
    [NSInvocation invocationWithMethodSignature:signature];
```

### objc_msgSend

调用前必须转换成准确函数签名：

```objc
void (*sendMessage)(id, SEL, id) =
    (void (*)(id, SEL, id))objc_msgSend;

sendMessage(object, @selector(doWork:), value);
```

签名错误可能导致寄存器、返回值和参数解释错误。

## 十二、常见应用设计

### Model 映射

```text
遍历 Property
→ 读取名称和类型
→ 从字典取值
→ 转换类型
→ KVC 或 Setter 写入
```

要处理：

- 父类属性。
- Nullability。
- 容器元素类型。
- key 映射。
- `NSNull`。
- 安全白名单。

### 自动归档

遍历 Ivar/Property 实现统一 encode/decode，但要处理版本兼容、敏感字段和父类数据。

### 路由注册

可以通过协议或显式宏注册。扫描全类表虽然动态，但会增加启动和隐式依赖，通常应优先显式注册或构建期生成。

### 埋点

Swizzling 可以统一拦截生命周期，但优先考虑基类、协议、事件总线或编译期方案，避免全局 Hook 冲突。

## 十三、使用边界

- Runtime API 解决动态问题，不应替代正常面向对象设计。
- 优先使用公开 API，不直接依赖私有结构字段。
- 遍历类和反射可能影响启动性能。
- 动态修改必须考虑线程、缓存、继承和装载顺序。
- 写操作应集中在确定的初始化阶段。
- Runtime 获取出来的 C 数组通常需要 `free`。

## 十四、面试回答

> Runtime API 可以按类、对象、方法、Ivar、Property、Protocol 和关联对象分类。类相关 API 可以查询或动态创建类；方法相关 API 可以取得 SEL、Method、IMP，添加、替换或交换实现；Ivar 和 Property API 用于反射；关联对象用于在不改变实例布局的情况下附加状态。  
>  
> `class_addMethod` 只在当前类不存在该方法时新增，也可以给当前类添加一个覆盖父类实现的方法，但不会替换当前类已有实现。替换应使用 `class_replaceMethod` 或 `method_setImplementation`。使用 Runtime 时必须注意继承、方法缓存、类型编码、内存所有权和加载时机，优先使用公开 API，不让动态行为扩散到普通业务。

## 参考资料

- [Apple Objective-C Runtime API](https://developer.apple.com/documentation/objectivec/objective-c-runtime)
- [Apple class addMethod](https://developer.apple.com/documentation/objectivec/class_addmethod(_:_:_:_:))
- [Apple objc4 runtime.h](https://github.com/apple-oss-distributions/objc4/blob/main/runtime/runtime.h)

