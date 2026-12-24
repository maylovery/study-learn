# 09 KVO 与 KVC

> KVO（Key-Value Observing）：监听对象属性的变化；KVC（Key-Value Coding）：通过字符串 key 间接访问属性。
> 本篇回答：KVO 的 isa-swizzling 原理（用代码验证）、手动触发与依赖键、常见崩溃；KVC 的查找顺序（用代码验证）、集合运算符、与 KVO 的关系；以及“手写一个 KVO”。

---

# 第一部分：KVO

## 1. 基本用法

```objc
static void *PersonAgeContext = &PersonAgeContext;    // 用唯一地址作为 context，区分父类/子类的观察

@implementation ViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.person = [Person new];
    [self.person addObserver:self
                  forKeyPath:@"age"
                     options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld
                     context:PersonAgeContext];
    self.person.age = 18;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (context == PersonAgeContext) {
        NSLog(@"%@ 从 %@ 变为 %@", keyPath, change[NSKeyValueChangeOldKey], change[NSKeyValueChangeNewKey]);
    } else {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];   // 不是自己的交给父类
    }
}

- (void)dealloc {
    [self.person removeObserver:self forKeyPath:@"age" context:PersonAgeContext];
}
@end
```
输出：
```
age 从 0 变为 18
```
options：
| 选项 | 作用 |
|---|---|
| `New` / `Old` | change 字典中包含新值/旧值 |
| `Initial` | 添加观察时立即回调一次（常用于初始化 UI） |
| `Prior` | 值改变前后各回调一次（改变前的回调中 `NSKeyValueChangeNotificationIsPriorKey` 为 YES） |

---

## 2. KVO 的实现原理：isa-swizzling

### 2.1 结论
当对象的某个属性第一次被观察时：
1. runtime **动态创建**一个原类的子类：`NSKVONotifying_Person`；
2. 把被观察对象的 **isa 指向这个子类**；
3. 子类重写：
   - 被观察属性的 **setter**：改为调用 Foundation 中的 `_NSSetXXXValueAndNotify` 函数（XXX 根据类型：`Int`、`Object`、`Bool`、`Double`……）；
   - **`class`** 方法：返回原类 `Person`，对外隐藏子类的存在；
   - **`dealloc`**：做清理工作；
   - **`_isKVOA`**：返回 YES，标记这是 KVO 生成的类。

`_NSSetIntValueAndNotify` 的逻辑（伪代码）：
```objc
void _NSSetIntValueAndNotify(id self, SEL _cmd, int value) {
    [self willChangeValueForKey:@"age"];          // 记录旧值
    // 调用父类（原类 Person）的 setAge: 实现
    ((void (*)(id, SEL, int))class_getMethodImplementation([Person class], _cmd))(self, _cmd, value);
    [self didChangeValueForKey:@"age"];           // 内部调用观察者的 observeValueForKeyPath:ofObject:change:context:
}
```

### 示例 1：用代码验证 KVO 的原理
```objc
#import <objc/runtime.h>

static void printMethods(Class cls) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    NSMutableArray *names = [NSMutableArray array];
    for (unsigned int i = 0; i < count; i++) {
        [names addObject:NSStringFromSelector(method_getName(methods[i]))];
    }
    free(methods);
    NSLog(@"%@ 的方法：%@", NSStringFromClass(cls), [names componentsJoinedByString:@", "]);
}

Person *p1 = [Person new];
Person *p2 = [Person new];

NSLog(@"观察前 p1：class=%@ isa=%@", [p1 class], object_getClass(p1));
NSLog(@"观察前 setAge: IMP p1=%p p2=%p", [p1 methodForSelector:@selector(setAge:)], [p2 methodForSelector:@selector(setAge:)]);

[p1 addObserver:self forKeyPath:@"age" options:NSKeyValueObservingOptionNew context:nil];

NSLog(@"观察后 p1：class=%@ isa=%@", [p1 class], object_getClass(p1));
NSLog(@"观察后 p2：class=%@ isa=%@", [p2 class], object_getClass(p2));
NSLog(@"观察后 setAge: IMP p1=%p p2=%p", [p1 methodForSelector:@selector(setAge:)], [p2 methodForSelector:@selector(setAge:)]);
printMethods(object_getClass(p1));
NSLog(@"子类的父类：%@", class_getSuperclass(object_getClass(p1)));

[p1 removeObserver:self forKeyPath:@"age"];
NSLog(@"移除后 p1：isa=%@", object_getClass(p1));
```
输出（地址示意）：
```
观察前 p1：class=Person isa=Person
观察前 setAge: IMP p1=0x1026a5e30 p2=0x1026a5e30
观察后 p1：class=Person isa=NSKVONotifying_Person      ← isa 被替换，class 方法被重写后仍返回 Person
观察后 p2：class=Person isa=Person                     ← 只影响被观察的对象，同类的其他对象不受影响
观察后 setAge: IMP p1=0x18a5c1b54 p2=0x1026a5e30        ← p1 的 setter 变成 Foundation 中的函数
NSKVONotifying_Person 的方法：setAge:, class, dealloc, _isKVOA
子类的父类：Person
移除后 p1：isa=Person                                   ← 移除所有观察后 isa 还原
```
在 LLDB 中可以进一步确认：
```
(lldb) p (IMP)0x18a5c1b54
(IMP) $0 = 0x18a5c1b54 (Foundation`_NSSetIntValueAndNotify)
```

### 示例 2：验证 will/did 的调用顺序
```objc
@implementation Person
- (void)setAge:(int)age {
    NSLog(@"2. 原始 setAge:");
    _age = age;
}
- (void)willChangeValueForKey:(NSString *)key {
    NSLog(@"1. willChangeValueForKey: %@", key);
    [super willChangeValueForKey:key];
}
- (void)didChangeValueForKey:(NSString *)key {
    NSLog(@"3. didChangeValueForKey: %@ 开始", key);
    [super didChangeValueForKey:key];      // 在这里内部调用观察者的回调
    NSLog(@"5. didChangeValueForKey: %@ 结束", key);
}
@end

// 观察者回调中打印 "4. observeValueForKeyPath"
p.age = 20;
```
输出：
```
1. willChangeValueForKey: age
2. 原始 setAge:
3. didChangeValueForKey: age 开始
4. observeValueForKeyPath
5. didChangeValueForKey: age 结束
```
结论：**观察者回调是在 `didChangeValueForKey:` 内部同步调用的，并且在修改属性的线程中执行**（后台线程改属性，回调就在后台线程）。

---

## 3. 什么操作会触发 KVO

| 操作 | 是否触发 | 原因 |
|---|---|---|
| `p.age = 10` / `[p setAge:10]` | ✅ | 走被重写的 setter |
| `[p setValue:@10 forKey:@"age"]` | ✅ | KVC 会调用 setter；即使没有 setter 直接改成员变量，KVC 内部也会调用 will/did |
| `p->_age = 10`（直接改成员变量） | ❌ | 没有经过 setter |
| 在 Person 内部 `_age = 10` | ❌ | 同上 |
| 手动 `willChangeValueForKey:` + 修改 + `didChangeValueForKey:` | ✅ | 手动触发 |
| 修改可变数组内容 `[p.items addObject:x]` | ❌ | 数组指针没有变化 |
| `[[p mutableArrayValueForKey:@"items"] addObject:x]` | ✅ | KVC 集合代理会发送集合变化通知 |

### 3.1 手动触发与关闭自动通知
```objc
@implementation Person
// 关闭 age 的自动通知
+ (BOOL)automaticallyNotifiesObserversForKey:(NSString *)key {
    if ([key isEqualToString:@"age"]) return NO;
    return [super automaticallyNotifiesObserversForKey:key];
}

- (void)setAge:(int)age {
    if (_age == age) return;                // 值没变化就不通知（自动 KVO 做不到）
    [self willChangeValueForKey:@"age"];
    _age = age;
    [self didChangeValueForKey:@"age"];
}
@end
```
使用场景：值没有变化时不发通知（减少无效刷新）、批量修改多个属性后只通知一次。

### 3.2 依赖键（一个属性依赖多个属性）
```objc
@interface Person : NSObject
@property (nonatomic, copy) NSString *firstName;
@property (nonatomic, copy) NSString *lastName;
@property (nonatomic, readonly) NSString *fullName;
@end

@implementation Person
- (NSString *)fullName { return [NSString stringWithFormat:@"%@ %@", self.firstName, self.lastName]; }

// 观察 fullName 时，firstName 或 lastName 变化都会触发 fullName 的通知
+ (NSSet<NSString *> *)keyPathsForValuesAffectingFullName {
    return [NSSet setWithObjects:@"firstName", @"lastName", nil];
}
@end

[p addObserver:self forKeyPath:@"fullName" options:NSKeyValueObservingOptionNew context:nil];
p.firstName = @"Tom";      // 回调：fullName → "Tom (null)"
p.lastName = @"Cruise";    // 回调：fullName → "Tom Cruise"
```
方法名规则：`keyPathsForValuesAffecting<Key>`（Key 首字母大写），或重写通用的 `+keyPathsForValuesAffectingValueForKey:`。

### 3.3 集合属性的 KVO
```objc
@property (nonatomic, strong) NSMutableArray *items;

[p addObserver:self forKeyPath:@"items" options:NSKeyValueObservingOptionNew context:nil];
[p.items addObject:@1];                                  // ❌ 不触发
[[p mutableArrayValueForKey:@"items"] addObject:@1];     // ✅ 触发，change 中 kind = NSKeyValueChangeInsertion，indexes = [0]
```

---

## 4. KVO 的常见崩溃与注意事项

1. **移除未注册的观察者 / 重复移除**：
```
Cannot remove an observer <ViewController 0x...> for the key path "age" from <Person 0x...> because it is not registered as an observer.
```
2. **观察者先于被观察对象释放，且没有移除观察**：被观察对象的属性再次变化时，会给已释放的观察者发消息 → 野指针崩溃（观察者不会被 KVO 持有）。
3. **被观察对象释放时仍有观察者**：iOS 11 之前会抛出异常（`An instance ... was deallocated while key value observers were still registered with it`），iOS 11 起苹果放宽了这个要求，不再崩溃；但为了兼容与清晰，仍建议成对添加和移除。
4. **观察者没有实现 `observeValueForKeyPath:`**：会抛出异常（NSObject 的默认实现会抛 `NSInternalInconsistencyException`）。
5. **父类和子类都观察同一个 keyPath**：需要用 `context` 区分，不是自己的要调用 super。
6. **回调线程**：在哪个线程修改，就在哪个线程回调，更新 UI 需要切主线程。
7. **性能**：频繁变化的属性（如 `contentOffset`）的 KVO 回调会很频繁，注意节流。

### 更安全的写法
- Swift：
```swift
private var observation: NSKeyValueObservation?
observation = person.observe(\.age, options: [.new, .old]) { person, change in
    print("age: \(change.oldValue ?? 0) → \(change.newValue ?? 0)")
}
// observation 释放时（例如 self 销毁）自动移除观察，不需要手动 remove
// 被观察的属性需要 @objc dynamic
```
- OC：Facebook 的 `FBKVOController`（观察者生命周期与 controller 绑定，自动移除，block 回调）。
- 掌上大学项目中也可以用 RxCocoa 的 `rx.observe(\.contentOffset)`，订阅随 DisposeBag 释放。

---

## 5. 手写一个简易 KVO（面试加分题）

思路：模仿系统实现——动态创建子类、isa-swizzling、重写 setter，在 setter 中调用原实现并回调 block。
```objc
#import <objc/runtime.h>
#import <objc/message.h>

typedef void (^HUObserveBlock)(id object, id oldValue, id newValue);

static NSString * const kHUKVOPrefix = @"HUKVO_";
static char kHUObserversKey;

@interface HUObserverInfo : NSObject
@property (nonatomic, weak) id observer;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) HUObserveBlock block;
@end
@implementation HUObserverInfo @end

@implementation NSObject (HUKVO)

- (void)hu_addObserver:(id)observer forKey:(NSString *)key block:(HUObserveBlock)block {
    // 1. 检查 setter 是否存在
    SEL setter = NSSelectorFromString([NSString stringWithFormat:@"set%@%@:",
                                       [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]]);
    Method setterMethod = class_getInstanceMethod([self class], setter);
    if (!setterMethod) {
        [NSException raise:NSInvalidArgumentException format:@"%@ 没有 %@ 的 setter", self, key];
        return;
    }

    // 2. 如果当前类不是 KVO 子类，就创建子类并修改 isa
    Class cls = object_getClass(self);
    NSString *clsName = NSStringFromClass(cls);
    if (![clsName hasPrefix:kHUKVOPrefix]) {
        cls = [self hu_makeKVOClassWithOriginalClassName:clsName];
        object_setClass(self, cls);                         // isa-swizzling
    }

    // 3. 如果子类还没有重写这个 setter，就添加
    if (![self hu_hasSelector:setter inClass:cls]) {
        class_addMethod(cls, setter, (IMP)hu_kvo_setter, method_getTypeEncoding(setterMethod));
    }

    // 4. 保存观察者信息
    HUObserverInfo *info = [HUObserverInfo new];
    info.observer = observer; info.key = key; info.block = block;
    NSMutableArray *observers = objc_getAssociatedObject(self, &kHUObserversKey);
    if (!observers) {
        observers = [NSMutableArray array];
        objc_setAssociatedObject(self, &kHUObserversKey, observers, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [observers addObject:info];
}

- (Class)hu_makeKVOClassWithOriginalClassName:(NSString *)originalName {
    NSString *kvoName = [kHUKVOPrefix stringByAppendingString:originalName];
    Class kvoClass = NSClassFromString(kvoName);
    if (kvoClass) return kvoClass;

    Class originalClass = object_getClass(self);
    kvoClass = objc_allocateClassPair(originalClass, kvoName.UTF8String, 0);
    // 重写 class 方法，对外隐藏子类
    Method classMethod = class_getInstanceMethod(originalClass, @selector(class));
    class_addMethod(kvoClass, @selector(class), (IMP)hu_kvo_class, method_getTypeEncoding(classMethod));
    objc_registerClassPair(kvoClass);
    return kvoClass;
}

- (BOOL)hu_hasSelector:(SEL)sel inClass:(Class)cls {
    unsigned int count = 0;
    Method *list = class_copyMethodList(cls, &count);   // 只查找本类，不含父类
    BOOL found = NO;
    for (unsigned int i = 0; i < count; i++) { if (method_getName(list[i]) == sel) { found = YES; break; } }
    free(list);
    return found;
}

static Class hu_kvo_class(id self, SEL _cmd) {
    return class_getSuperclass(object_getClass(self));   // 返回原类
}

// 简化：只支持对象类型的属性（完整实现需要按类型编码分别处理 int/double/BOOL 等）
static void hu_kvo_setter(id self, SEL _cmd, id newValue) {
    NSString *setterName = NSStringFromSelector(_cmd);                    // setName:
    NSString *key = [setterName substringWithRange:NSMakeRange(3, setterName.length - 4)];
    key = [[[key substringToIndex:1] lowercaseString] stringByAppendingString:[key substringFromIndex:1]];   // name

    id oldValue = [self valueForKey:key];

    // 调用父类（原类）的 setter
    struct objc_super superInfo = { .receiver = self, .super_class = class_getSuperclass(object_getClass(self)) };
    ((void (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(&superInfo, _cmd, newValue);

    // 回调观察者
    NSArray *observers = [objc_getAssociatedObject(self, &kHUObserversKey) copy];
    for (HUObserverInfo *info in observers) {
        if ([info.key isEqualToString:key] && info.observer) {
            info.block(self, oldValue, newValue);
        }
    }
}
@end

// 使用
[person hu_addObserver:self forKey:@"name" block:^(id object, id oldValue, id newValue) {
    NSLog(@"name: %@ → %@", oldValue, newValue);
}];
person.name = @"Jerry";      // name: (null) → Jerry
NSLog(@"%@", [person class]);                // Person
NSLog(@"%@", object_getClass(person));       // HUKVO_Person
```
可以继续完善的点（面试时说出来即可）：支持基本类型（根据 `method_getTypeEncoding` 的参数类型分派不同的 IMP，或用 NSInvocation）、移除观察者并在无观察者时还原 isa、线程安全（观察者数组加锁）、观察者释放后自动清理（weak + 定期清理或 dealloc 回调）。

---

# 第二部分：KVC

## 6. 基本用法
```objc
[person setValue:@"Tom" forKey:@"name"];
[person setValue:@18 forKey:@"age"];                       // 基本类型用 NSNumber 包装，KVC 自动拆箱
[person setValue:@"Beijing" forKeyPath:@"address.city"];  // keyPath：逐级访问
NSString *name = [person valueForKey:@"name"];
[person setValuesForKeysWithDictionary:@{@"name": @"Tom", @"age": @18}];   // 字典转模型
NSDictionary *dict = [person dictionaryWithValuesForKeys:@[@"name", @"age"]];
```

## 7. setValue:forKey: 的查找顺序

```
setValue:forKey:@"name"
 1. 按顺序查找方法：setName:  →  _setName:（新系统还会查 setIsName:）
    找到 → 调用，结束
 2. 没有找到方法 → 调用 +accessInstanceVariablesDirectly（默认 YES）
    返回 NO → 跳到 4
 3. 按顺序查找成员变量：_name → _isName → name → isName
    找到 → 直接赋值（并触发 KVO 通知），结束
 4. 调用 setValue:forUndefinedKey: → 默认抛出异常 NSUnknownKeyException
```

### 示例 3：验证成员变量的查找顺序
```objc
@interface Person : NSObject {
    @public
    NSString *_name;
    NSString *_isName;
    NSString *name;
    NSString *isName;
}
@end
@implementation Person @end     // 没有 setter

Person *p = [Person new];
[p setValue:@"Tom" forKey:@"name"];
NSLog(@"_name=%@ _isName=%@ name=%@ isName=%@", p->_name, p->_isName, p->name, p->isName);
```
输出：
```
_name=Tom _isName=(null) name=(null) isName=(null)     ← 优先 _name
```
依次注释掉 `_name`、`_isName`、`name` 再运行，可以看到赋值依次落到 `_isName`、`name`、`isName` 上；四个都注释掉就会崩溃：
```
*** Terminating app due to uncaught exception 'NSUnknownKeyException', reason: '[<Person 0x...> setValue:forUndefinedKey:]: this class is not key value coding-compliant for the key name.'
```

### 示例 4：给基本类型设置 nil
```objc
[p setValue:nil forKey:@"age"];     // age 是 int
// 崩溃：[<Person 0x...> setNilValueForKey]: could not set nil as the value for the key age.
```
防护：
```objc
@implementation Person
- (void)setNilValueForKey:(NSString *)key {
    if ([key isEqualToString:@"age"]) { [self setValue:@0 forKey:key]; return; }
    [super setNilValueForKey:key];
}
- (void)setValue:(id)value forUndefinedKey:(NSString *)key {
    NSLog(@"忽略未定义的 key：%@", key);      // 字典转模型时服务端多返回了字段也不会崩溃
}
- (id)valueForUndefinedKey:(NSString *)key { return nil; }
@end
```

## 8. valueForKey: 的查找顺序
```
valueForKey:@"name"
 1. 按顺序查找方法：getName → name → isName → _name
    找到 → 调用并返回（基本类型自动包装为 NSNumber/NSValue）
 2. 查找集合代理方法：
    countOfName + objectInNameAtIndex: / nameAtIndexes:  → 返回一个 NSArray 代理对象
    countOfName + enumeratorOfName + memberOfName:       → 返回一个 NSSet 代理对象
 3. accessInstanceVariablesDirectly 为 YES 时，按顺序查找成员变量：_name → _isName → name → isName
 4. valueForUndefinedKey: → 默认抛出异常
```

## 9. 集合运算符
```objc
@interface Employee : NSObject
@property (nonatomic, copy) NSString *department;
@property (nonatomic, assign) double salary;
@end

NSArray<Employee *> *employees = ...;
NSNumber *count = [employees valueForKeyPath:@"@count"];
NSNumber *sum   = [employees valueForKeyPath:@"@sum.salary"];
NSNumber *avg   = [employees valueForKeyPath:@"@avg.salary"];
NSNumber *max   = [employees valueForKeyPath:@"@max.salary"];
NSNumber *min   = [employees valueForKeyPath:@"@min.salary"];
NSArray *depts  = [employees valueForKeyPath:@"@distinctUnionOfObjects.department"];   // 去重
NSArray *all    = [employees valueForKeyPath:@"@unionOfObjects.department"];           // 不去重
NSArray *names  = [employees valueForKey:@"name"];    // 对数组调用 valueForKey：返回每个元素的 name 组成的数组
```
写起来简洁，但性能不如直接遍历（字符串解析 + 装箱），且编译期无法检查拼写，大数据量或高频场景不建议使用。

## 10. KVC 与 KVO 的关系
### 示例 5：没有 setter 时，KVC 也会触发 KVO
```objc
@interface Person : NSObject { @public int _age; }    // 没有 setter
@end

[p addObserver:self forKeyPath:@"age" options:NSKeyValueObservingOptionNew context:nil];
[p setValue:@20 forKey:@"age"];     // ✅ 触发 KVO：KVC 在直接给成员变量赋值前后调用了 will/didChangeValueForKey
p->_age = 30;                        // ❌ 不触发
```

## 11. 使用 KVC 访问私有属性的风险
```objc
// 早期常见的写法：修改 UITextField 占位文字颜色
[textField setValue:[UIColor grayColor] forKeyPath:@"_placeholderLabel.textColor"];
```
iOS 13 起系统禁止通过 KVC 访问部分私有成员变量，直接崩溃：
```
Access to UITextField's _placeholderLabel ivar is prohibited. This is an application bug
```
应使用公开 API：`textField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"请输入" attributes:@{NSForegroundColorAttributeName: UIColor.grayColor}];`。结论：**不要用 KVC 访问系统私有属性**，系统升级随时可能失效或崩溃，也有审核风险。

## 12. KVC 的其他细节
- **验证**：`validateValue:forKey:error:` 会调用 `validate<Key>:error:`，可用于统一校验（默认不会自动调用，需要手动调用）。
- **结构体**：`valueForKey:` 返回 `NSValue`，设置时也需要传 `NSValue`。
- **字典转模型**：`setValuesForKeysWithDictionary:` 内部对每个 key 调用 `setValue:forKey:`，服务端字段名与属性名不一致、类型不一致（服务端返回字符串，属性是 int）、嵌套模型都需要额外处理——这也是 MJExtension、YYModel 等框架存在的原因（它们基于 runtime 获取属性列表并做类型转换）。
- **Swift**：Swift 类需要继承 NSObject 且属性标记 `@objc` 才支持 KVC；Swift 中更推荐使用 KeyPath（`\Person.name`），编译期类型安全。

---

## 13. 常见坑
1. KVO 添加与移除不成对，重复移除或移除未注册的观察者 → 崩溃。
2. 观察者释放后仍在观察 → 野指针。
3. 直接修改成员变量或可变集合内容，以为会触发 KVO。
4. 父类子类同时观察同一 keyPath，不使用 context 区分。
5. KVC 的 key 拼写错误 → 运行时崩溃（编译期不检查）。
6. KVC 给基本类型设置 nil → 崩溃。
7. 用 KVC 访问系统私有属性 → iOS 13+ 崩溃。
8. KVO 回调在子线程，直接更新 UI。

## 14. 高频问法
- KVO 的实现原理？如何手动触发 KVO？直接修改成员变量会触发 KVO 吗？
- KVO 生成的子类重写了哪些方法？为什么要重写 class 方法？
- 如何监听可变数组的变化？什么是依赖键？
- KVO 有哪些常见崩溃？如何避免？
- KVC 的赋值和取值查找顺序？`accessInstanceVariablesDirectly` 的作用？
- KVC 会触发 KVO 吗？
- 如何手写一个 KVO？

## 15. 结合项目
- 掌上大学的 IM 模块（TUIKit）依赖 `MJExtension`，底层就是 runtime + KVC 的字典转模型；主工程 Swift 模型使用 ObjectMapper/Codable，可以对比两种思路的优劣（运行时反射 vs 编译期生成）。
- 项目中如果使用 RxCocoa 的 `rx.observe`/`rx.observeWeakly` 监听 `contentOffset`、`frame` 等属性，本质是 KVO；监听的属性需要是 KVO 兼容的（UIKit 中很多属性并未承诺支持 KVO，官方文档中标注了 KVO-compliant 的才可靠）。
- 组件治理中涉及的 OC 老代码若使用 KVC 访问系统私有属性，需要替换为公开 API，避免系统升级后崩溃。
