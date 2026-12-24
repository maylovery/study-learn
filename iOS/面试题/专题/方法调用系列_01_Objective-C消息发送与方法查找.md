# Objective-C 消息发送与方法查找

> Objective-C 方法调用的核心不是“编译期直接绑定函数”，而是向接收者发送消息。Runtime 根据对象的 `isa`、方法缓存、方法列表和父类链，在运行时找到 Selector 对应的 IMP 并执行。

## 一、为什么叫消息发送

```objc
[person sayHello];
```

编译后可近似理解为：

```objc
objc_msgSend(person, @selector(sayHello));
```

带参数：

```objc
[person sendMessage:@"Hello" count:2];
```

近似为：

```objc
objc_msgSend(person,
             @selector(sendMessage:count:),
             @"Hello",
             2);
```

一条消息包含：

- 接收者：`person`。
- Selector：`sayHello` 或 `sendMessage:count:`。
- 参数。

Objective-C 在运行时根据接收者真实类型决定执行哪段实现，因此具有较强动态性。

## 二、SEL、IMP 和 Method

### 2.1 SEL

SEL 是方法名称在 Runtime 中的标识：

```objc
SEL selector = @selector(sayHello);
```

SEL 表示“要调用哪个名字的方法”，不包含具体实现。

### 2.2 IMP

IMP 是方法实现对应的函数指针，可简化理解为：

```objc
typedef id (*IMP)(id self, SEL _cmd, ...);
```

每个 Objective-C 方法都隐含两个参数：

- `self`：消息接收者。
- `_cmd`：当前方法的 Selector。

### 2.3 Method

Method 是 Runtime 对一个方法的描述，主要关联：

```text
Method
├── SEL：方法名称
├── IMP：具体函数实现
└── Type Encoding：返回值和参数类型
```

可以记成：

```text
SEL 决定找谁
IMP 决定执行什么
Method 将名称、实现和类型信息关联起来
```

## 三、实例方法和类方法存在哪里

### 3.1 实例方法

```objc
[person sayHello];
```

查找关系：

```text
person 实例对象
→ person.isa
→ Person 类对象
→ 实例方法列表
```

实例方法保存在类对象中。

### 3.2 类方法

```objc
[Person createPerson];
```

类本身也是对象：

```text
Person 类对象
→ Person.isa
→ Person 元类对象
→ 类方法列表
```

类方法本质上是元类对象的实例方法。

## 四、objc_msgSend 查找流程

```text
[object method]
→ objc_msgSend
→ 根据接收者取得类
→ 查方法缓存
→ 查当前类方法列表
→ 查父类链
→ 找到 IMP 并执行
→ 全部找不到则进入消息转发
```

### 4.1 接收者为 nil

```objc
Person *person = nil;
[person sayHello];
```

向 `nil` 发送普通消息通常不会 Crash，指针、对象和常见标量返回值表现为零值：

- 对象：`nil`。
- BOOL：`NO`。
- 整数：`0`。
- 指针：`NULL`。

复杂返回类型和特殊 ABI 不应依赖这种行为设计业务。

### 4.2 查找 isa

实例对象通过 `isa` 找到类对象。Tagged Pointer 等特殊对象则根据指针编码取得类信息。

### 4.3 查方法缓存

类内部维护类似以下映射的缓存：

```text
SEL → IMP
```

如果 Cache 命中，Runtime 可以快速调用 IMP：

```text
消息发送
→ Cache 命中
→ 调用 IMP
```

### 4.4 查当前类方法列表

Cache 未命中时，Runtime 查找当前类的方法列表。找到后：

1. 取得 IMP。
2. 将结果写入缓存。
3. 执行 IMP。

### 4.5 查父类链

当前类没有实现，则沿 superclass 查找：

```text
当前类
→ 父类
→ 更上层父类
→ NSObject
```

找到父类实现后，结果也可以缓存到最初接收消息的类中。

### 4.6 进入消息转发

如果整个继承链都找不到 Selector，则进入：

```text
动态方法解析
→ 快速消息转发
→ 完整消息转发
→ 无法识别消息异常
```

## 五、方法缓存为什么重要

第一次调用：

```text
Cache 未命中
→ 查方法列表和父类
→ 找到 IMP
→ 写入 Cache
```

后续调用：

```text
SEL 哈希查找
→ Cache 命中
→ 直接执行 IMP
```

当 Category、Method Swizzling 或 Runtime 动态方法修改发生时，相关缓存需要失效或刷新，否则可能继续调用旧实现。

## 六、self 与 super

### 6.1 self

```objc
[self sayHello];
```

方法查找从 `self` 的真实类型开始。

### 6.2 super

```objc
[super sayHello];
```

`super` 不是一个父类对象，也不会改变消息接收者。

```text
接收者：仍然是 self
方法查找起点：当前类的父类
```

编译器生成类似 `objc_msgSendSuper` 的调用。

因此父类实现中访问的 `self` 仍是原来的子类对象：

```objc
@implementation Parent

- (void)test {
    NSLog(@"%@", [self class]);
}

@end
```

子类执行 `[super test]` 时，父类方法里的 `self` 仍指向子类实例。

## 七、直接调用 IMP

可以从 Runtime 取得 IMP 后直接调用：

```objc
SEL selector = @selector(doWork:);
IMP imp = [object methodForSelector:selector];

void (*function)(id, SEL, id) = (void *)imp;
function(object, selector, value);
```

优点：大量重复调用时可以减少消息查找成本。

风险：

- 函数指针签名必须与方法签名完全一致。
- Runtime 替换方法后，旧 IMP 变量不会自动更新。
- 普通业务不应为了微小性能收益牺牲可维护性。

## 八、方法调用总流程

```text
实例消息
→ 实例 isa 找到类对象
→ Cache
→ 实例方法列表
→ 父类链
→ 消息转发

类消息
→ 类对象 isa 找到元类
→ Cache
→ 类方法列表
→ 元类父类链
→ 消息转发
```

## 九、容易混淆的结论

1. Objective-C 方法调用的核心是消息发送。
2. SEL 是名称，IMP 是函数实现，Method 关联名称、实现和类型。
3. 实例方法存放在类对象，类方法存放在元类。
4. 方法缓存保存 SEL 到 IMP 的快速映射。
5. `super` 不改变接收者，只改变方法查找起点。
6. 向 `nil` 发送普通消息通常不 Crash，但不应滥用。
7. 只有继承链完全找不到方法时，才进入消息转发。

## 十、面试精简回答

> Objective-C 方法调用本质上是消息发送。`[object method]` 会转换为类似 `objc_msgSend(object, @selector(method))`。SEL 是方法名称，IMP 是具体函数实现，Method 将 SEL、IMP 和类型编码关联起来。实例对象通过 isa 找到类对象，实例方法保存在类对象；类对象再通过 isa 找到元类，类方法保存在元类。  
>  
> Runtime 先查类的方法缓存，未命中再查当前类方法列表和父类链；找到后将 SEL 和 IMP 写入缓存并执行。`super` 不代表父类对象，消息接收者仍是 self，只是从父类开始查找。整个继承链都找不到方法时，才进入动态方法解析和消息转发。

