# 08 Block

> Block 是“**带有自动变量（局部变量）的匿名函数**”，本质是一个封装了函数指针和捕获变量的 OC 对象。
> 本篇回答：Block 的内存结构？三种类型与 copy？如何捕获各种变量？__block 的原理？循环引用的各种情况与正确写法？

---

## 1. Block 的本质

### 1.1 编译结果
```objc
int main(int argc, const char * argv[]) {
    int age = 10;
    void (^block)(int) = ^(int n) {
        NSLog(@"age = %d, n = %d", age, n);
    };
    block(5);
    return 0;
}
```
`clang -rewrite-objc` 后（简化）：
```cpp
struct __block_impl {
    void *isa;          // 指向 Block 的类：_NSConcreteStackBlock / MallocBlock / GlobalBlock
    int Flags;          // 标志位：是否有 copy/dispose 函数、是否全局、是否有签名、引用计数等
    int Reserved;
    void *FuncPtr;      // 指向 Block 中代码编译成的函数
};

struct __main_block_impl_0 {             // 这个 Block 的具体结构体
    struct __block_impl impl;
    struct __main_block_desc_0 *Desc;    // 描述信息（大小、copy/dispose 函数）
    int age;                             // 捕获的变量成为结构体的成员！

    __main_block_impl_0(void *fp, struct __main_block_desc_0 *desc, int _age, int flags = 0) : age(_age) {
        impl.isa = &_NSConcreteStackBlock;
        impl.Flags = flags;
        impl.FuncPtr = fp;
        Desc = desc;
    }
};

// Block 中的代码被编译成一个 C 函数，第一个参数是 Block 自身
static void __main_block_func_0(struct __main_block_impl_0 *__cself, int n) {
    int age = __cself->age;              // 从 Block 结构体中取出捕获的值
    NSLog(..., age, n);
}

static struct __main_block_desc_0 {
    size_t reserved;
    size_t Block_size;
} __main_block_desc_0_DATA = { 0, sizeof(struct __main_block_impl_0) };

int main(int argc, const char * argv[]) {
    int age = 10;
    // 创建 Block：用函数指针、描述、捕获的值构造结构体
    void (*block)(int) = &__main_block_impl_0(__main_block_func_0, &__main_block_desc_0_DATA, age);
    // 调用 Block：取出 FuncPtr 并传入 Block 自身
    ((void (*)(__block_impl *, int))((__block_impl *)block)->FuncPtr)((__block_impl *)block, 5);
    return 0;
}
```
结论：
- Block 是一个结构体，**第一个成员是 isa，所以它是 OC 对象**（可以 retain、copy、放进数组）。
- Block 中的代码被编译成独立的 C 函数，调用 Block 就是调用 `FuncPtr(block, 参数...)`。
- **捕获的变量成为 Block 结构体的成员**。

### 1.2 runtime（libclosure）中的定义
```cpp
struct Block_layout {
    void *isa;
    volatile int32_t flags;       // BLOCK_NEEDS_FREE(1<<24)、BLOCK_HAS_COPY_DISPOSE(1<<25)、
                                  // BLOCK_IS_GLOBAL(1<<28)、BLOCK_HAS_SIGNATURE(1<<30)、低位是引用计数
    int32_t reserved;
    BlockInvokeFunction invoke;   // 函数指针
    struct Block_descriptor_1 *descriptor;   // 后面可能跟 descriptor_2（copy/dispose）、descriptor_3（签名）
    // 捕获的变量...
};
```

---

## 2. 三种 Block

| 类型 | 条件 | 存储位置 | copy 后 |
|---|---|---|---|
| `__NSGlobalBlock__` | 没有捕获 **auto 局部变量**（只用了全局/静态变量或什么都没捕获） | 数据段 | 什么都不做，返回自身 |
| `__NSStackBlock__` | 捕获了 auto 局部变量，且没有被 copy | 栈 | 复制到堆，变成 MallocBlock |
| `__NSMallocBlock__` | StackBlock 调用 copy 后 | 堆 | 引用计数 +1 |

### 示例 1：观察三种类型（ARC 环境）
```objc
int globalNum = 1;

- (void)blockTypes {
    // 1. 不捕获局部变量 → Global
    void (^b1)(void) = ^{ NSLog(@"%d", globalNum); };
    NSLog(@"b1: %@", [b1 class]);                               // __NSGlobalBlock__

    int a = 10;
    // 2. 捕获局部变量，赋值给 strong 变量 → ARC 自动 copy → Malloc
    void (^b2)(void) = ^{ NSLog(@"%d", a); };
    NSLog(@"b2: %@", [b2 class]);                               // __NSMallocBlock__

    // 3. 捕获局部变量，但没有赋值给 strong 变量 → 仍在栈上
    NSLog(@"b3: %@", [^{ NSLog(@"%d", a); } class]);            // __NSStackBlock__

    // 4. 赋值给 weak 变量 → 不会 copy → 栈上
    __weak void (^b4)(void) = ^{ NSLog(@"%d", a); };
    NSLog(@"b4: %@", [b4 class]);                               // __NSStackBlock__（编译器会给出警告）
}
```

### 2.1 为什么要把 Block 从栈拷贝到堆
栈上的 Block 在函数返回后就被销毁了。如果它被保存下来稍后调用（作为属性、异步回调），就会访问已经销毁的栈内存：

### 示例 2：MRC 下栈 Block 的问题
```objc
// MRC 环境（-fno-objc-arc）
typedef void (^Callback)(void);
Callback gCallback;

void setup(void) {
    int age = 10;
    gCallback = ^{ NSLog(@"age = %d", age); };   // 栈 Block
}   // 函数返回，栈帧销毁，Block 结构体所在的栈内存被回收

int main(void) {
    setup();
    gCallback();         // 访问已失效的栈内存：打印出乱码或崩溃
    return 0;
}
// 正确做法（MRC）：gCallback = [^{ ... } copy];
```

### 2.2 ARC 下自动 copy 的情况
1. Block 作为函数/方法的**返回值**；
2. Block 赋值给 **`__strong` 指针**（包括属性、局部变量）；
3. Block 作为 Cocoa API 中方法名含有 **`usingBlock`** 的参数；
4. Block 作为 **GCD API** 的参数。
所以 ARC 下 Block 属性用 `strong` 和 `copy` 效果相同，习惯上用 `copy` 表达语义。

### 2.3 _Block_copy 做了什么（简化）
```cpp
void *_Block_copy(const void *arg) {
    struct Block_layout *aBlock = (struct Block_layout *)arg;
    if (aBlock->flags & BLOCK_NEEDS_FREE) {           // 已经在堆上：引用计数 +1
        latching_incr_int(&aBlock->flags);
        return aBlock;
    }
    if (aBlock->flags & BLOCK_IS_GLOBAL) return aBlock;  // 全局 Block：直接返回
    // 栈 Block：在堆上分配同样大小的内存，逐字节拷贝
    struct Block_layout *result = (struct Block_layout *)malloc(aBlock->descriptor->size);
    memmove(result, aBlock, aBlock->descriptor->size);
    result->flags &= ~(BLOCK_REFCOUNT_MASK | BLOCK_DEALLOCATING);
    result->flags |= BLOCK_NEEDS_FREE | 2;            // 标记为堆 Block，引用计数为 1
    _Block_call_copy_helper(result, aBlock);          // 调用 copy 辅助函数：retain 捕获的对象、拷贝 __block 变量
    result->isa = _NSConcreteMallocBlock;
    return result;
}
```

---

## 3. 变量捕获

| 变量类型 | 是否捕获 | 捕获方式 | Block 内能否修改 |
|---|---|---|---|
| auto 局部变量（基本类型） | 捕获 | **值捕获**（复制一份值） | 不能（编译错误） |
| auto 局部变量（对象） | 捕获 | 捕获**指针值**，并按所有权修饰符持有对象 | 不能修改指针指向，可以修改对象内容 |
| static 局部变量 | 捕获 | **指针捕获**（捕获变量的地址） | 能 |
| 全局变量 / 静态全局变量 | 不捕获 | 直接访问 | 能 |
| self | 捕获 | self 是方法的第一个隐式参数（局部变量），值捕获 | — |
| 成员变量 `_name` | 捕获 self | `_name` 等价于 `self->_name` | — |

### 示例 3：各种变量的捕获结果
```objc
int gNum = 1;                  // 全局变量
static int gStaticNum = 1;     // 静态全局变量

- (void)captureDemo {
    int autoNum = 1;           // auto 局部变量
    static int staticNum = 1;  // 静态局部变量

    void (^block)(void) = ^{
        NSLog(@"auto=%d static=%d global=%d globalStatic=%d", autoNum, staticNum, gNum, gStaticNum);
    };
    autoNum = 2; staticNum = 2; gNum = 2; gStaticNum = 2;
    block();
}
```
输出：
```
auto=1 static=2 global=2 globalStatic=2
```
编译后的 Block 结构体中：
```cpp
struct __Demo_block_impl_0 {
    struct __block_impl impl;
    struct __Demo_block_desc_0 *Desc;
    int autoNum;        // 值
    int *staticNum;     // 地址
    // 全局变量不出现在结构体中
};
```
为什么 auto 用值捕获、static 用指针捕获：auto 变量在作用域结束后就销毁了，Block 可能在之后才执行，只能复制一份值；static 变量一直存在，捕获地址即可。

### 3.1 捕获对象时的所有权
```objc
Person *p = [Person new];
__weak Person *wp = p;
void (^block)(void) = ^{ NSLog(@"%@ %@", p, wp); };
```
编译后：
```cpp
struct __block_impl_0 {
    ...
    Person *__strong p;     // 强引用：堆 Block 会 retain p
    Person *__weak wp;      // 弱引用：不会 retain
};
// 捕获了对象的 Block 描述中多了 copy/dispose 函数：
static void __block_copy_0(struct __block_impl_0 *dst, struct __block_impl_0 *src) {
    _Block_object_assign(&dst->p, src->p, BLOCK_FIELD_IS_OBJECT);   // 根据修饰符 retain 或弱引用
    _Block_object_assign(&dst->wp, src->wp, BLOCK_FIELD_IS_OBJECT | BLOCK_FIELD_IS_WEAK);
}
static void __block_dispose_0(struct __block_impl_0 *src) {
    _Block_object_dispose(src->p, BLOCK_FIELD_IS_OBJECT);           // Block 销毁时 release
}
```
要点：**栈 Block 不会持有捕获的对象**；只有 copy 到堆时，才通过 copy 函数对 strong 对象 retain。

### 示例 4：Block 延长对象的生命周期
```objc
void (^block)(void);
{
    Person *p = [Person new];
    p.name = @"Tom";
    block = ^{ NSLog(@"%@", p.name); };   // 堆 Block 强引用 p
}                                          // p 这个变量销毁了，但对象被 Block 持有
block();                                   // Tom
block = nil;                               // Block 释放 → release p → Person dealloc
```

---

## 4. __block 修饰符

### 4.1 为什么 Block 内不能修改 auto 变量
Block 捕获的是值的副本，修改副本对外部无意义，编译器直接禁止（`Variable is not assignable (missing __block type specifier)`）。

### 4.2 __block 的实现
```objc
__block int age = 10;
void (^block)(void) = ^{ age = 20; };
block();
NSLog(@"%d", age);     // 20
```
编译后：
```cpp
struct __Block_byref_age_0 {             // __block 变量被包装成一个对象（结构体）
    void *__isa;
    __Block_byref_age_0 *__forwarding;   // 指向自身（或堆上的副本）
    int __flags;
    int __size;
    int age;                             // 真正的值
};

struct __main_block_impl_0 {
    struct __block_impl impl;
    struct __main_block_desc_0 *Desc;
    __Block_byref_age_0 *age;            // Block 捕获的是这个结构体的指针
};

static void __main_block_func_0(struct __main_block_impl_0 *__cself) {
    __Block_byref_age_0 *age = __cself->age;
    (age->__forwarding->age) = 20;       // 通过 __forwarding 访问
}

int main() {
    __Block_byref_age_0 age = {0, &age, 0, sizeof(__Block_byref_age_0), 10};   // __forwarding 指向自己
    block = &__main_block_impl_0(..., &age, 570425344);
    ...
    NSLog(@"%d", (age.__forwarding->age));   // 外部访问 age 也被改写为通过 __forwarding
}
```

### 4.3 __forwarding 的作用
```
Block 被 copy 到堆之前：
   栈上 byref ── __forwarding ──→ 栈上 byref（自己）

Block 被 copy 到堆之后：
   栈上 byref ── __forwarding ──┐
                               ↓
   堆上 byref ── __forwarding ──→ 堆上 byref（自己）
```
Block copy 时，`__block` 变量（byref 结构体）也会被复制到堆上，并把**栈上结构体的 `__forwarding` 改为指向堆上的副本**。之后无论代码访问的是栈上的结构体（Block 外部的代码）还是堆上的结构体（Block 内部），都通过 `->__forwarding->age` 访问到**同一份堆上的数据**，保证修改一致。

### 示例 5：验证 __block 变量的地址变化
```objc
__block int num = 1;
NSLog(@"copy 前：%p", &num);          // 栈地址，例如 0x16fdff2b8
void (^block)(void) = ^{ num++; };    // ARC 下赋值给 strong 变量 → 自动 copy
NSLog(@"copy 后：%p", &num);          // 堆地址，例如 0x600000c0c0d8（&num 实际访问的是 __forwarding 指向的堆上 byref 中的值）
block();
NSLog(@"num = %d", num);              // 2
```

### 4.4 __block 修饰对象
```objc
__block Person *p = [Person new];
```
byref 结构体中会多出两个辅助函数（`__Block_byref_id_object_copy_131`/`dispose_131`），用于在 byref 被复制到堆时 retain 对象、销毁时 release 对象：
- **ARC 下**：`__block` 修饰的对象会被 byref 结构体**强引用**（`__block __weak` 则弱引用）；
- **MRC 下**：`__block` 修饰的对象**不会被 retain**——所以 MRC 时代常用 `__block` 打破循环引用，而 ARC 下这招不再有效。

---

## 5. 循环引用

### 5.1 典型场景
```objc
@interface DetailVC : UIViewController
@property (nonatomic, copy) void (^completion)(void);
@property (nonatomic, copy) NSString *name;
@end

@implementation DetailVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.completion = ^{
        NSLog(@"%@", self.name);   // ❌ self → completion → self
    };
    self.completion = ^{
        NSLog(@"%@", _name);       // ❌ 同样循环：_name 就是 self->_name，捕获的是 self
    };
}
- (void)dealloc { NSLog(@"DetailVC dealloc"); }   // 不会被调用
@end
```

### 5.2 解决方案一：__weak（最常用）
```objc
__weak typeof(self) weakSelf = self;
self.completion = ^{
    NSLog(@"%@", weakSelf.name);
};
```

### 5.3 weak-strong dance：为什么内部还要 strong 一次
```objc
__weak typeof(self) weakSelf = self;
self.completion = ^{
    __strong typeof(weakSelf) strongSelf = weakSelf;
    if (!strongSelf) return;                // self 已释放，直接返回
    [strongSelf.dataSource removeAll];
    [strongSelf.tableView reloadData];      // 保证整个 Block 执行期间 self 都存在
};
```
如果不 strong：Block 在后台线程执行，执行到一半时 self 在主线程被释放，前一行 `weakSelf.dataSource` 有值、后一行 `weakSelf.tableView` 变成 nil，逻辑不一致；而且每次访问 weakSelf 都要 `objc_loadWeakRetained`（加锁），性能也更差。strongSelf 是 Block 内的局部变量，Block 执行结束就释放，**不会造成循环引用**。

常见的宏封装（ReactiveObjC/libextobjc 的 `@weakify`/`@strongify`）：
```objc
@weakify(self);
self.completion = ^{
    @strongify(self);          // 在 Block 内部重新定义了一个名为 self 的 strong 局部变量，遮蔽外部的 self
    [self doSomething];        // 可以继续写 self，不会循环引用
};
```

### 5.4 解决方案二：__block + 手动置 nil
```objc
__block DetailVC *blockSelf = self;
self.completion = ^{
    NSLog(@"%@", blockSelf.name);
    blockSelf = nil;              // 执行后打断引用环
};
self.completion();                // 前提：Block 必须被执行，否则一直循环引用
```
优点：执行期间 self 一定存在；缺点：依赖 Block 一定被调用。

### 5.5 解决方案三：把 self 作为参数传入
```objc
@property (nonatomic, copy) void (^completion)(DetailVC *vc);
self.completion = ^(DetailVC *vc) { NSLog(@"%@", vc.name); };   // Block 不捕获 self
self.completion(self);
```

### 5.6 什么时候不需要 weakSelf
循环引用的前提是“self 直接或间接持有 Block，Block 又持有 self”。以下情况 **self 并不持有 Block**，不会形成环：
```objc
[UIView animateWithDuration:0.3 animations:^{ self.view.alpha = 0; }];   // Block 由 UIKit 临时持有，执行完释放
dispatch_async(dispatch_get_main_queue(), ^{ [self reload]; });           // 队列临时持有
[self.view mas_makeConstraints:^(MASConstraintMaker *make) { make.left.equalTo(self.view); }];   // 同步执行，不保存
[array enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL *stop) { [self handle:obj]; }];
```
但要注意“**延长生命周期**”的问题：例如网络请求回调强引用 self，页面退出后 self 要等请求结束才释放，期间回调仍会执行（可能刷新已不显示的界面、弹出提示）。这类场景虽然不是循环引用，也建议使用 weakSelf。

### 5.7 容易忽略的间接循环
```objc
// ① 通知的 block 形式：NotificationCenter 持有 observer token（及 block），self 持有 token
self.token = [[NSNotificationCenter defaultCenter] addObserverForName:@"Login" object:nil queue:nil
                                                           usingBlock:^(NSNotification *n) {
    [self refresh];     // ❌ self → token → block → self
}];

// ② 嵌套 Block：外层用了 weakSelf，内层直接写 self
__weak typeof(self) weakSelf = self;
self.completion = ^{
    [weakSelf.manager loadWithBlock:^{
        [self reload];  // ❌ 内层 Block 捕获了 self，外层 Block 为了持有内层 Block 也会捕获 self → 仍然循环
    }];
};

// ③ Block 中使用了宏里的 self，例如 NSAssert（宏展开包含 self）
self.completion = ^{
    NSAssert(weakSelf.name, @"name 不能为空");   // NSAssert 展开后引用了 self → 可以改用 NSCAssert
};
```

---

## 6. Block 的签名与动态调用（进阶）
Block 的描述结构中可以带有**类型签名**（`BLOCK_HAS_SIGNATURE`），这让我们能在运行时知道一个 Block 的参数与返回值类型——Aspects、JSPatch、一些路由框架都利用了这一点来动态调用 Block。

### 示例 6：获取 Block 签名并用 NSInvocation 调用
```objc
struct HUBlockLiteral {
    void *isa;
    int flags;
    int reserved;
    void (*invoke)(void *, ...);
    struct { unsigned long reserved; unsigned long size;
             void (*copy)(void *dst, void *src); void (*dispose)(void *);   // 只有 HAS_COPY_DISPOSE 时才存在
             const char *signature; } *descriptor;
};
enum { HUBlockHasCopyDispose = (1 << 25), HUBlockHasSignature = (1 << 30) };

static NSMethodSignature *HUBlockSignature(id block) {
    struct HUBlockLiteral *layout = (__bridge struct HUBlockLiteral *)block;
    if (!(layout->flags & HUBlockHasSignature)) return nil;
    char *desc = (char *)layout->descriptor;
    desc += 2 * sizeof(unsigned long);                                  // 跳过 reserved、size
    if (layout->flags & HUBlockHasCopyDispose) desc += 2 * sizeof(void *);   // 跳过 copy、dispose
    const char *signature = *(const char **)desc;
    return [NSMethodSignature signatureWithObjCTypes:signature];
}

// 使用
int (^add)(int, int) = ^int(int a, int b) { return a + b; };
NSMethodSignature *sig = HUBlockSignature(add);
NSLog(@"签名：返回值 %s，参数个数 %lu", sig.methodReturnType, (unsigned long)sig.numberOfArguments);   // i，3（第 0 个是 Block 自身）

NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
int a = 3, b = 4;
[inv setArgument:&a atIndex:1];        // Block 的第 0 个参数是 Block 自己，业务参数从 1 开始
[inv setArgument:&b atIndex:2];
[inv invokeWithTarget:add];
int result = 0;
[inv getReturnValue:&result];
NSLog(@"结果：%d", result);             // 7
```

---

## 7. Block 与 Swift 闭包
- Swift 闭包传给 OC 的 Block 参数时会自动桥接；需要显式声明为 Block 时用 `@convention(block)`：
```swift
let block: @convention(block) (Int) -> Void = { print($0) }
```
- Swift 的 `@escaping` 闭包对应“会被保存/异步执行”的 Block，捕获规则和循环引用问题与 Block 相同，用 `[weak self]` 解决。

---

## 8. 常见坑
1. 以为使用了 `_name` 就没有捕获 self。
2. 嵌套 Block 中内层直接用 self（5.7 ②）。
3. Block 属性为 nil 时直接调用 → 崩溃（`EXC_BAD_ACCESS`，调用了 NULL 函数指针）：调用前判断 `if (self.completion) self.completion();`。
4. MRC 下保存栈 Block 没有 copy。
5. 过度使用 weakSelf：同步执行的 Block 中没必要，反而让代码难读。
6. 在 Block 中使用 `NSAssert`（隐式引用 self）。
7. 通知 block 形式导致的循环引用（5.7 ①）。

## 9. 高频问法
- Block 的本质是什么？有哪几种类型？如何区分？
- ARC 下哪些情况会自动 copy？Block 属性用 copy 还是 strong？
- Block 如何捕获 auto 变量、static 变量、全局变量、self？
- `__block` 的原理？`__forwarding` 的作用？
- ARC 和 MRC 下 `__block` 修饰对象有什么区别？
- 如何解决 Block 的循环引用？weak-strong dance 为什么需要 strong？
- 哪些 Block 不需要 weakSelf？
- 如何获取 Block 的签名并动态调用？

## 10. 结合项目
- 掌上大学的 `HURouter` 使用 URL + block 注册（`registerWithHandler`），handler block 常驻在路由表中（全局持有），**如果 handler 捕获了某个 VC，会导致该 VC 永远不释放**——注册时只应捕获必要的数据，在 block 内部创建页面。
- TUIKit（OC）中大量使用 Masonry、ReactiveObjC 的 Block，ReactiveObjC 的 `@weakify/@strongify` 就是第 5.3 节的宏。
- 网络层回调、IM SDK 回调、弹窗组件的按钮回调是循环引用和“延长生命周期”问题的高发区，结合 MLeaksFinder 思路在 Debug 下检测页面释放情况。
