# 03 Category、Extension、+load 与 +initialize

> 本篇回答：分类是怎么“附加”到类上的？为什么能“覆盖”原方法？为什么不能加成员变量？+load 和 +initialize 分别在什么时候、以什么顺序被调用？

---

## 1. Category 的底层结构

### 1.1 编译后的样子
```objc
@interface Person (Eat) <NSCopying>
@property (nonatomic, copy) NSString *favoriteFood;
- (void)eat;
+ (void)eatTogether;
@end

@implementation Person (Eat)
- (void)eat { NSLog(@"eat"); }
+ (void)eatTogether { NSLog(@"eatTogether"); }
- (id)copyWithZone:(NSZone *)zone { return self; }
@end
```
`clang -rewrite-objc` 后可以看到：
```cpp
struct _category_t {
    const char *name;                             // "Eat"
    struct _class_t *cls;                         // 指向 Person
    const struct _method_list_t *instance_methods;// eat、copyWithZone:
    const struct _method_list_t *class_methods;   // eatTogether
    const struct _protocol_list_t *protocols;     // NSCopying
    const struct _prop_list_t *properties;        // favoriteFood（只有属性描述，没有 ivar、没有 setter/getter 实现）
};

static struct _category_t _OBJC_$_CATEGORY_Person_$_Eat = { "Eat", 0, &实例方法列表, &类方法列表, &协议列表, &属性列表 };

// 所有分类的地址被放进 Mach-O 的 __objc_catlist 段
static struct _category_t *L_OBJC_LABEL_CATEGORY_$[1] __attribute__((used, section("__DATA, __objc_catlist,regular,no_dead_strip"))) = {
    &_OBJC_$_CATEGORY_Person_$_Eat,
};
```
runtime 中对应：
```cpp
struct category_t {
    const char *name;
    classref_t cls;
    WrappedPtr<method_list_t, PtrauthStrip> instanceMethods;
    WrappedPtr<method_list_t, PtrauthStrip> classMethods;
    struct protocol_list_t *protocols;
    struct property_list_t *instanceProperties;
    struct property_list_t *_classProperties;   // 类属性（@property (class)）
};
```
结论：**分类在编译期只是一个描述结构体**，并没有修改类本身；方法、协议、属性要在运行时由 runtime 附加到类上。

### 1.2 运行时如何附加
流程（objc4-818 简化）：
```
dyld 加载镜像 → map_images → _read_images
   └─ 读取 __objc_catlist 中的每个 category_t
        ├─ 所属类已经 realize（例如非懒加载类）→ 立即 attachCategories
        └─ 所属类还没 realize（懒加载类）      → 先记录在 unattachedCategories 中，
                                               等类第一次使用、realize 时（methodizeClass）再附加
```
`attachCategories` 的核心：
```cpp
static void attachCategories(Class cls, const locstamped_category_t *cats_list, uint32_t cats_count, int flags) {
    constexpr uint32_t ATTACH_BUFSIZ = 64;
    method_list_t   *mlists[ATTACH_BUFSIZ];
    property_list_t *proplists[ATTACH_BUFSIZ];
    protocol_list_t *protolists[ATTACH_BUFSIZ];
    uint32_t mcount = 0, ...;

    auto rwe = cls->data()->extAllocIfNeeded();   // 需要附加时才创建 class_rw_ext_t（产生 dirty memory）

    for (uint32_t i = 0; i < cats_count; i++) {
        auto& entry = cats_list[i];
        method_list_t *mlist = entry.cat->methodsForMeta(isMeta);
        if (mlist) {
            if (mcount == ATTACH_BUFSIZ) {         // 攒满 64 个就先附加一批
                prepareMethodLists(cls, mlists, mcount, NO, fromBundle, __func__);
                rwe->methods.attachLists(mlists, mcount);
                mcount = 0;
            }
            mlists[ATTACH_BUFSIZ - ++mcount] = mlist;   // 从数组尾部往前放 → 后加载的分类排在更前面
        }
        // 属性、协议同理
    }
    if (mcount > 0) {
        prepareMethodLists(cls, mlists + ATTACH_BUFSIZ - mcount, mcount, NO, fromBundle, __func__);
        rwe->methods.attachLists(mlists + ATTACH_BUFSIZ - mcount, mcount);
        if (flags & ATTACH_EXISTING) flushCaches(cls, __func__, ...);   // 清空方法缓存
    }
}
```
`attachLists` 的关键：**把原有的方法列表往后挪，新列表放在最前面**：
```cpp
// 附加前 methods：[ 本类方法列表 ]
// 附加后 methods：[ 分类B方法列表, 分类A方法列表, 本类方法列表 ]
memmove(array()->lists + addedCount, array()->lists, oldCount * sizeof(array()->lists[0]));  // 旧的后移
memcpy(array()->lists, addedLists, addedCount * sizeof(array()->lists[0]));                  // 新的放前面
```

### 1.3 “覆盖”的真相
- 方法查找时按方法列表数组的顺序遍历，**先找到的是分类的方法**，所以看起来原方法被“覆盖”了。
- 原方法**依然存在**于方法列表中，只是排在后面找不到。
- 多个分类有同名方法：**最后参与编译（最后加载）的分类生效**，因为它的方法列表被放在最前面。顺序由 Xcode 的 Build Phases → Compile Sources 决定——这是不可靠的行为，工程中要避免分类同名。

### 示例 1：分类覆盖后，仍然调用原类的方法
```objc
@interface Person : NSObject - (void)run; @end
@implementation Person - (void)run { NSLog(@"原类 run"); } @end

@interface Person (A) @end
@implementation Person (A) - (void)run { NSLog(@"分类 A run"); } @end

#import <objc/runtime.h>
// 找到方法列表中【最后一个】同名方法，就是原类的实现
static void callOriginalMethod(id obj, SEL sel) {
    unsigned int count = 0;
    Method *list = class_copyMethodList([obj class], &count);
    IMP originalIMP = NULL;
    for (unsigned int i = 0; i < count; i++) {
        if (method_getName(list[i]) == sel) {
            originalIMP = method_getImplementation(list[i]);   // 不断覆盖，最后留下的是排在最后的（原类）
        }
    }
    free(list);
    if (originalIMP) ((void (*)(id, SEL))originalIMP)(obj, sel);
}

Person *p = [Person new];
[p run];                                   // 分类 A run
callOriginalMethod(p, @selector(run));     // 原类 run
```
> 调试技巧：在 Scheme 的环境变量中设置 `OBJC_PRINT_REPLACED_METHODS = YES`，运行时会打印所有被分类“覆盖”的方法，可用于排查分类冲突（尤其是多个三方库给同一个系统类加了同名分类方法）。

---

## 2. 分类为什么不能添加成员变量

### 示例 2：尝试在分类中添加成员变量
```objc
@interface Person (Test) {
    int _weight;          // ❌ 编译错误：Instance variables may not be placed in categories
}
@end
```
原因：
1. 类的实例大小 `instanceSize` 和成员变量布局（每个 ivar 的偏移）在编译期写入 `class_ro_t`，是**只读**的。
2. 分类在运行时才附加，此时可能已经创建了该类的实例（它们已按原大小分配内存），如果再添加成员变量，已有对象的内存布局就错了。
3. 同理，`class_addIvar` 只能在 `objc_allocateClassPair` 之后、`objc_registerClassPair` 之前调用（也就是只能给“正在创建”的类添加）。

### 2.1 分类中的 @property
分类中声明 `@property` 只会生成 setter/getter 的**声明**，不会合成成员变量和方法实现。直接调用会崩溃（unrecognized selector）。需要用**关联对象**实现：
```objc
#import <objc/runtime.h>

@implementation Person (Eat)
- (void)setFavoriteFood:(NSString *)favoriteFood {
    objc_setAssociatedObject(self, @selector(favoriteFood), favoriteFood, OBJC_ASSOCIATION_COPY_NONATOMIC);
}
- (NSString *)favoriteFood {
    return objc_getAssociatedObject(self, _cmd);    // _cmd 就是 @selector(favoriteFood)，与 setter 的 key 一致
}
@end
```
关联对象的原理与注意事项见《04-关联对象》。

---

## 3. Extension（类扩展）

```objc
// Person.m
@interface Person ()                     // 没有名字的“分类”就是类扩展
@property (nonatomic, copy) NSString *secret;   // 会合成 _secret 成员变量和存取方法
- (void)privateMethod;
@end

@implementation Person {
    int _privateCount;                  // 也可以直接在 @implementation 中声明私有成员变量
}
- (void)privateMethod {}
@end
```
| | Category | Extension |
|---|---|---|
| 决议时机 | 运行时附加 | **编译期**，是类定义的一部分 |
| 成员变量 | 不能添加 | 可以添加 |
| 需要源码 | 不需要（可以给系统类加分类） | 需要（必须在类的 .m 中或与类一起编译） |
| 用途 | 拆分大类、给系统类/三方类扩展方法、声明私有方法 | 声明私有属性、私有方法、把 readonly 属性在内部改为 readwrite |

常见用法：头文件中 `@property (nonatomic, readonly) NSString *name;`，类扩展中重新声明 `@property (nonatomic, readwrite, copy) NSString *name;`，对外只读、对内可写。

---

## 4. +load

### 4.1 调用时机与方式
- 在 dyld 加载镜像后、runtime 的 `load_images` 回调中调用，**早于 main 函数**。
- 每个实现了 `+load` 的**类和分类都会被调用一次**，互不覆盖（因为不是通过 objc_msgSend 调用）。
- 调用方式是**直接函数指针调用**：
```cpp
// call_class_loads
(*load_method)(cls, @selector(load));     // load_method 是从类的方法列表中直接取出的 IMP
```
- 调用前 runtime 会在外层创建 autoreleasepool。

### 4.2 调用顺序
```
prepare_load_methods：
   1. 遍历所有非懒加载类（__objc_nlclslist），schedule_class_load 递归地【先安排父类】，再安排自己
   2. 遍历所有非懒加载分类（__objc_nlcatlist），按编译顺序加入分类列表
call_load_methods：
   do {
       先调用所有类的 +load（父类 → 子类；同级按编译顺序）
       再调用所有分类的 +load（按编译顺序）
   } while (还有新加载的类或分类);
```
总结：**父类先于子类，类先于分类；同一级别按编译顺序（Compile Sources 顺序）**。子类的 +load 不需要也不应该调用 `[super load]`（父类的已经被 runtime 调用过了）。

### 示例 3：验证 +load 的顺序
```objc
@implementation Person          + (void)load { NSLog(@"Person load"); } @end
@implementation Student         + (void)load { NSLog(@"Student load"); } @end     // Student : Person
@implementation Person (A)      + (void)load { NSLog(@"Person(A) load"); } @end
@implementation Student (B)     + (void)load { NSLog(@"Student(B) load"); } @end
@implementation Teacher         + (void)load { NSLog(@"Teacher load"); } @end     // Teacher : Person
```
假设 Compile Sources 顺序为：`Student.m, Teacher.m, Student+B.m, Person+A.m, Person.m`，输出：
```
Person load          ← Student 先编译，但会先安排父类 Person
Student load
Teacher load         ← Person 已经安排过，不重复
Student(B) load      ← 分类按编译顺序
Person(A) load
```
> 可以在 Scheme 中设置环境变量 `OBJC_PRINT_LOAD_METHODS = YES`，runtime 会打印每一个 +load 的调用。

### 4.3 +load 的影响与使用建议
- 实现了 +load 的类会被放入非懒加载列表，**启动时就被 realize**（本来可以等第一次使用时再处理），并且 +load 中的代码直接增加 pre-main 耗时。
- +load 中常见的逻辑：Method Swizzling、注册路由/服务。
- 建议：能不用就不用；必须用时保持极简；Swizzling 用 `dispatch_once` 包裹；耗时逻辑延迟到启动后。
- 检测新增 +load：
```bash
# 查看主二进制中实现了 +load 的类和分类所在的段（新链接器下多位于 __DATA_CONST）
otool -l YourApp | grep -A5 "__objc_nlclslist\|__objc_nlcatlist"
```
- Swift：Swift 类不能实现 `+load`（Swift 5 起直接编译报错）；需要启动时执行的逻辑应显式注册或放在 OC 文件中。

---

## 5. +initialize

### 5.1 调用时机与方式
- 类**第一次接收到消息**时调用（在消息发送的慢速查找中，`realizeAndInitializeIfNeeded_locked` → `initializeNonMetaClass`）。
- 调用方式是 **objc_msgSend**，因此遵循正常的消息规则：
  - 分类实现了 +initialize，会**覆盖**类本身的 +initialize（只调用分类的）；
  - 子类没有实现，会沿继承链调用**父类的实现**（此时 self 是子类）。
- 父类先于子类初始化：`initializeNonMetaClass` 中会先递归确保父类已初始化。
- 线程安全：runtime 用锁保证每个类只初始化一次；初始化期间其他线程给该类发消息会**阻塞等待**（所以 +initialize 中不要做耗时操作，更不要等待其他线程访问同一个类，否则可能死锁）。

### 示例 4：父类的 +initialize 被调用多次
```objc
@implementation Person
+ (void)initialize { NSLog(@"Person initialize, self = %@", self); }
@end
@implementation Student      // Student : Person，没有实现 +initialize
@end
@implementation Teacher      // Teacher : Person，没有实现 +initialize
@end

[Student new];
[Teacher new];
[Person new];
```
输出：
```
Person initialize, self = Person     ← 初始化 Student 之前，先初始化父类 Person
Person initialize, self = Student    ← Student 没实现，沿继承链调用父类实现
Person initialize, self = Teacher    ← 同理
                                      ← [Person new] 时 Person 已初始化，不再调用
```
正确写法：
```objc
+ (void)initialize {
    if (self == [Person class]) {       // 只在 Person 自己初始化时执行
        // 初始化静态变量等
    }
}
```

### 示例 5：分类覆盖 +initialize
```objc
@implementation Person
+ (void)initialize { NSLog(@"Person initialize"); }
@end
@implementation Person (A)
+ (void)initialize { NSLog(@"Person(A) initialize"); }
@end

[Person new];
```
输出：
```
Person(A) initialize                    ← 只有分类的被调用，原类的被“覆盖”
```
这是用 +initialize 做初始化的风险：任何人给这个类加个分类并实现 +initialize，原来的初始化逻辑就不执行了。

### 5.2 +load 与 +initialize 对比
| | +load | +initialize |
|---|---|---|
| 调用时机 | 镜像加载时（main 之前） | 类第一次收到消息时 |
| 调用方式 | 直接调用函数指针 | objc_msgSend |
| 是否一定调用 | 实现了就调用 | 类从未被使用则不调用 |
| 调用顺序 | 父类 → 子类 → 分类，按编译顺序 | 父类 → 子类 |
| 分类的实现 | 类和每个分类都会调用 | 分类覆盖类的实现 |
| 子类未实现 | 不调用父类的 | 调用父类的（可能调用多次） |
| 对启动的影响 | 直接增加 pre-main 耗时 | 分摊到首次使用时 |
| 线程 | 主线程、单线程环境 | 首次发消息的线程，有锁 |
| Swift | 不支持 | 不可靠（已被弃用/禁止） |

---

## 6. 分类的其他细节
- **分类与协议**：分类可以让类遵守新协议；分类中的协议方法同样在运行时附加。
- **类属性**：分类可以声明 `@property (class)`，同样需要自己实现存取（通常用静态变量）。
- **分类中调用 super**：分类方法中的 `[super foo]` 调用的是**原类的父类**的方法，而不是原类的方法（分类不是子类）。
- **给系统类加分类要加前缀**：`hu_` 前缀避免与系统私有方法或其他三方库冲突（系统未来新增同名方法时，你的分类会“覆盖”系统实现，导致难以排查的问题）。
- **静态库中的分类需要 `-ObjC`**：只包含分类的目标文件不会被链接器链接，运行时报 unrecognized selector（见《06-组件化》）。

---

## 7. 常见坑
1. 分类同名方法（尤其是给系统类、给三方库类加分类），覆盖顺序不确定 → 统一前缀 + `OBJC_PRINT_REPLACED_METHODS` 排查。
2. 在分类中重写原类方法，想调用原实现却调用了 `super`（调用到的是父类，不是原类）。
3. 在 +initialize 中不判断 `self == [XXX class]`，导致逻辑执行多次。
4. 在 +load 中做耗时工作或依赖其他类已初始化的逻辑（此时其他类的 +load 可能还没执行，C++ 静态对象可能还没初始化）。
5. 静态库分类不生效（缺少 `-ObjC`）。

## 8. 高频问法
- Category 的实现原理？为什么分类方法会“覆盖”原方法？原方法还在吗？如何调用原方法？
- 为什么分类不能添加成员变量？如何给分类添加属性？
- 多个分类同名方法调用哪个？
- Category 与 Extension 的区别？
- +load 与 +initialize 的区别（时机、方式、顺序、覆盖、次数）？
- 子类没有实现 +initialize，父类的会被调用几次？
- 分类的 +load 会覆盖类的 +load 吗？

## 9. 结合项目
- 掌上大学的 `HUCrashProtect` 中有 `NSArray+Crash`、`NSDictionary+Crash`、`NSString+Crash`、`NSTimer+Crash` 等十余个分类，都在 `+load` 中进行 Method Swizzling——可以讲它们对启动时间的影响（非懒加载 + Swizzling 清缓存）以及如何控制。
- 组件化项目中大量“给系统类加分类”的扩展（UIView、UIColor、NSString），组件治理把 HUTools 中的扩展迁移到 HUFoundationKit/HUUIKit 时，要特别注意**同名分类方法在多个组件中重复定义**的问题（迁移期旧库保留转发层时尤其容易出现），可以用 `OBJC_PRINT_REPLACED_METHODS` 检查。
- 项目以 Swift 为主，Swift 模块不能用 +load 做自动注册，所以路由采用 plist 配置 + 反射注册（见《06-组件化》）。
