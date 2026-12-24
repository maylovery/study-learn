# Objective-C SEL Method IMP 与类型编码

> SEL 表示方法名，IMP 表示可执行函数地址，Method 是 Runtime 中将方法名、实现和类型编码关联起来的描述。消息发送的核心就是根据接收者和 SEL 找到正确 IMP。

## 一、SEL

```objc
SEL selector = @selector(setName:);
```

SEL 的核心特点：

- 标识方法名称。
- 不绑定具体类和具体实现。
- 同名方法共享相同 Selector 语义。
- 冒号是方法名的一部分，表示参数位置。

```objc
@selector(setName:)
@selector(setName:age:)
```

它们是两个不同 Selector。

### 实例方法与类方法同名

实例方法和类方法可以使用同一个 SEL，因为查找域不同：

```text
实例消息 → 类对象实例方法表
类消息   → 元类方法表
```

## 二、IMP

IMP 是方法实现函数指针：

```objc
typedef id (*IMP)(id self, SEL _cmd, ...);
```

真实返回值和参数由具体方法决定，上述声明只是概念形式。

Objective-C 方法：

```objc
- (void)setName:(NSString *)name {
    _name = [name copy];
}
```

底层函数可理解为：

```c
void setNameIMP(id self, SEL _cmd, NSString *name) {
}
```

隐式参数：

- `self`：消息接收者。
- `_cmd`：当前 Selector。

## 三、Method

```objc
Method method =
    class_getInstanceMethod([Person class],
                            @selector(setName:));
```

Method 提供：

```objc
SEL sel = method_getName(method);
IMP imp = method_getImplementation(method);
const char *types = method_getTypeEncoding(method);
```

关系：

```text
Method
├── SEL setName:
├── IMP 0x...
└── Type Encoding v@:@
```

## 四、三者关系

```text
消息接收者 + SEL
→ Runtime 在类中查 Method
→ 从 Method 取得 IMP
→ 按 Type Encoding 对应的调用约定执行
```

同一个 SEL 在不同类中可以对应不同 Method 和 IMP：

```text
Dog speak SEL → Dog Method → Dog IMP
Cat speak SEL → Cat Method → Cat IMP
```

这就是动态多态的基础。

## 五、Type Encoding

Objective-C Runtime 用字符串描述方法返回值和参数类型。

常见编码：

| 编码 | 类型 |
| --- | --- |
| `v` | void |
| `@` | 对象 |
| `#` | Class |
| `:` | SEL |
| `c` | char |
| `i` | int |
| `q` | long long/NSInteger 在常见 64 位环境中的相关表示 |
| `B` | BOOL/bool 相关表示 |
| `f` | float |
| `d` | double |
| `^` | 指针 |
| `{}` | 结构体 |

无参数实例方法：

```objc
- (void)run;
```

基础编码：

```text
v@:
```

- `v`：返回 void。
- `@`：self。
- `:`：_cmd。

带一个对象参数：

```objc
- (void)setValue:(id)value;
```

基础编码：

```text
v@:@
```

实际 `method_getTypeEncoding` 可能包含参数偏移等额外数字，不应只用固定字符串做所有签名比较。

## 六、为什么签名必须正确

动态添加：

```objc
class_addMethod(cls,
                @selector(run),
                (IMP)runFunction,
                "v@:");
```

如果函数实际需要参数，但类型编码或函数指针声明错误，可能导致：

- 参数从错误寄存器或栈位置读取。
- 返回值解释错误。
- ARC 所有权约定错误。
- 随机数据或 Crash。

## 七、直接调用 IMP

```objc
Method method =
    class_getInstanceMethod([Person class],
                            @selector(setName:));

IMP imp = method_getImplementation(method);

void (*function)(id, SEL, NSString *) =
    (void (*)(id, SEL, NSString *))imp;

function(person, @selector(setName:), @"Tom");
```

直接调用的优点：

- 避免重复消息查找。
- 某些高频底层循环中可能有性能价值。

缺点：

- 必须保证签名完全正确。
- 绕过后续动态替换。
- 旧 IMP 不会因 Swizzling 自动更新。
- 可维护性较差。

普通业务优先正常消息发送。

## 八、methodForSelector

```objc
IMP imp = [person methodForSelector:@selector(setName:)];
```

它返回如果当前向对象发送该消息会调用的实现指针，包含当前继承和动态状态的解析结果。

仍需用正确函数签名调用。

## 九、SEL 与字符串

```objc
SEL sel = NSSelectorFromString(@"setName:");
NSString *name = NSStringFromSelector(sel);
```

动态字符串转换适合配置和桥接，但风险是编译器无法检查拼写和签名。

调用前可以检查：

```objc
if ([object respondsToSelector:sel]) {
    // 调用
}
```

即使 `respondsToSelector:` 返回 YES，也要确保调用参数和返回值签名正确。

## 十、class_addMethod 的关系

```objc
BOOL added = class_addMethod(cls,
                             selector,
                             implementation,
                             typeEncoding);
```

四个参数分别表示：

```text
哪个类
→ 哪个 SEL
→ 绑定哪个 IMP
→ 采用什么函数签名
```

如果当前类已经拥有该 SEL，`class_addMethod` 返回 NO；替换当前类已有实现应使用其他 API。

## 十一、方法交换本质

```text
Method A：SEL A → IMP A
Method B：SEL B → IMP B
```

交换后：

```text
Method A：SEL A → IMP B
Method B：SEL B → IMP A
```

Selector 没变，变化的是 Method 关联的 IMP。

## 十二、面试回答

> SEL 是方法名在 Runtime 中的标识，不绑定某个类的具体实现；IMP 是真正执行的 C 函数指针，隐含接收 self 和 _cmd；Method 是把 SEL、IMP 和 Type Encoding 组织在一起的方法描述。消息发送时，Runtime 根据接收者的类和 SEL 找到 Method，再取得 IMP 执行。  
>  
> 同一个 SEL 在不同类中可以对应不同 IMP，这是动态多态的基础。Type Encoding 描述返回值和参数，动态添加方法或直接调用 IMP 时必须保证编码和函数指针签名正确，否则可能出现 ABI 错误和 Crash。Method Swizzling 的本质不是交换 SEL，而是交换两个 Method 关联的 IMP。

## 参考资料

- [Apple Selectors](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ObjectiveC/Chapters/ocSelectors.html)
- [Apple class addMethod](https://developer.apple.com/documentation/objectivec/class_addmethod(_:_:_:_:))
- [Apple Objective-C Runtime Working with Methods](https://developer.apple.com/documentation/objectivec/objective-c-runtime)
