# 06 AutoreleasePool（自动释放池）

> autorelease 的含义是“**稍后再 release**”：对象被放入自动释放池，等池子被销毁（pop）时统一 release。
> 本篇回答：@autoreleasepool 编译成了什么？AutoreleasePoolPage 的结构？push/pop 做了什么？主线程和子线程的对象什么时候释放？什么时候需要手动加池子？

---

## 1. @autoreleasepool 编译后是什么

```objc
int main(int argc, char * argv[]) {
    @autoreleasepool {
        NSObject *obj = [[[NSObject alloc] init] autorelease];   // MRC 写法
    }
    return 0;
}
```
`clang -rewrite-objc` 后：
```cpp
struct __AtAutoreleasePool {
    __AtAutoreleasePool() { atautoreleasepoolobj = objc_autoreleasePoolPush(); }   // 构造：push
    ~__AtAutoreleasePool() { objc_autoreleasePoolPop(atautoreleasepoolobj); }      // 析构：pop
    void * atautoreleasepoolobj;
};

int main(int argc, char * argv[]) {
    { __AtAutoreleasePool __autoreleasepool;    // 进入作用域时构造 → push
        NSObject *obj = ((NSObject *(*)(id, SEL))objc_msgSend)(...autorelease...);
    }                                            // 离开作用域时析构 → pop
    return 0;
}
```
结论：`@autoreleasepool {}` = `void *token = objc_autoreleasePoolPush(); ... objc_autoreleasePoolPop(token);`，利用 C++ 对象的作用域自动调用 push/pop。

---

## 2. AutoreleasePoolPage 的结构

```cpp
class AutoreleasePoolPage : private AutoreleasePoolPageData {
    static size_t const SIZE = PAGE_MIN_SIZE;      // 4096 字节
    // ...
};

struct AutoreleasePoolPageData {
    magic_t const magic;            // 16 字节，校验 page 是否完整
    __unsafe_unretained id *next;   //  8 字节，指向下一个可存放对象地址的位置（栈顶）
    pthread_t const thread;         //  8 字节，所属线程
    AutoreleasePoolPage * const parent;  // 8 字节，上一页
    AutoreleasePoolPage *child;          // 8 字节，下一页
    uint32_t const depth;           //  4 字节，链表深度
    uint32_t hiwat;                 //  4 字节，high water mark（最大入栈数量，调试用）
};                                  // 共 56 字节
```
内存布局：
```
一个 page（4096 字节）
┌──────────────────────────┐ ← page 起始地址
│ magic / next / thread /  │  56 字节页头
│ parent / child / depth / │
│ hiwat                    │
├──────────────────────────┤ ← begin()
│ POOL_BOUNDARY（nil）      │  每次 push 放入一个“哨兵”
│ obj1                     │
│ obj2                     │
│ ...                      │
│                          │ ← next（下一个空位）
│ （空闲）                  │
└──────────────────────────┘ ← end()
```
- 每页可以存放 (4096 − 56) / 8 = 505 个指针。
- 多个 page 组成**双向链表**（parent/child），存满一页就创建下一页。
- **每个线程有自己的一组 page**：当前正在使用的页（hotPage）保存在线程局部存储（TLS）中。
- `POOL_BOUNDARY`（哨兵）就是 nil，用来标记每一次 push 的边界。

---

## 3. push、autorelease、pop

### 3.1 push
```cpp
static inline void *push() {
    return autoreleaseFast(POOL_BOUNDARY);    // 放入一个哨兵，并返回哨兵所在的地址（作为 token）
}

static inline id *autoreleaseFast(id obj) {
    AutoreleasePoolPage *page = hotPage();
    if (page && !page->full()) {
        return page->add(obj);                // 当前页没满：直接放在 next 处，next++
    } else if (page) {
        return autoreleaseFullPage(obj, page);// 当前页满了：找到/创建 child 页，设为 hotPage，再放入
    } else {
        return autoreleaseNoPage(obj);        // 还没有任何页：创建第一页
    }
}
```
优化：第一次 push 时如果还没有页，runtime 并不立即创建 page，而是在 TLS 中放一个占位标记（`EMPTY_POOL_PLACEHOLDER`），等真的有对象要 autorelease 时才分配页，避免“空池子”的开销。

### 3.2 autorelease
```cpp
// [obj autorelease] → objc_autorelease(obj) → obj->rootAutorelease() → AutoreleasePoolPage::autorelease(obj)
static inline id autorelease(id obj) {
    id *dest = autoreleaseFast(obj);   // 把对象地址放入当前页
    return obj;
}
```
（新版本 runtime 在 64 位上还做了去重优化：连续 autorelease 同一个对象时，只记录一次并附带计数。）

### 3.3 pop
```cpp
static inline void pop(void *token) {
    AutoreleasePoolPage *page = pageForPointer(token);   // token 所在的页
    id *stop = (id *)token;
    page->releaseUntil(stop);        // 从 hotPage 的 next 开始往回，逐个 objc_release，直到遇到 token（哨兵）
    // 清理多余的空页：如果当前页使用不到一半，删除所有 child 页；否则保留一个空 child 页备用（减少频繁创建/销毁）
    if (page->child) {
        if (page->lessThanHalfFull()) page->child->kill();
        else if (page->child->child) page->child->child->kill();
    }
}
```
**嵌套**：每层 `@autoreleasepool` push 一个哨兵，pop 时只释放到自己的哨兵为止，所以内层池子 pop 不会影响外层池子中的对象。

### 示例 1：打印自动释放池的内容
runtime 提供了一个私有的调试函数，可以直接声明后调用：
```objc
extern void _objc_autoreleasePoolPrint(void);

// 需要在 MRC 文件中（-fno-objc-arc）才能手动调用 autorelease；ARC 下可以用 __autoreleasing 变量
int main(int argc, const char * argv[]) {
    @autoreleasepool {
        NSObject *o1 = [[[NSObject alloc] init] autorelease];
        NSObject *o2 = [[[NSObject alloc] init] autorelease];
        @autoreleasepool {
            NSObject *o3 = [[[NSObject alloc] init] autorelease];
            _objc_autoreleasePoolPrint();
        }
    }
    return 0;
}
```
输出（地址示意）：
```
objc[1234]: ##############
objc[1234]: AUTORELEASE POOLS for thread 0x1000e3dc0
objc[1234]: 5 releases pending.
objc[1234]: [0x10100c000]  ................  PAGE  (hot) (cold)
objc[1234]: [0x10100c038]  ################  POOL 0x10100c038     ← 外层池子的哨兵
objc[1234]: [0x10100c040]       0x100505a30  NSObject             ← o1
objc[1234]: [0x10100c048]       0x100505b80  NSObject             ← o2
objc[1234]: [0x10100c050]  ################  POOL 0x10100c050     ← 内层池子的哨兵
objc[1234]: [0x10100c058]       0x100505c10  NSObject             ← o3
objc[1234]: ##############
```
可以看到：页头占用 0x10100c000 ~ 0x10100c037（56 字节），之后依次是哨兵和对象指针，嵌套池子就是在同一个栈上多放一个哨兵。

---

## 4. ARC 下哪些对象会进入自动释放池

ARC 下不能手动调用 `autorelease`，对象进入池子的情况：
1. **非方法族返回的对象**：`[NSString stringWithFormat:]`、`[NSArray array]` 等返回的对象，理论上会 autorelease；但如果调用方在 ARC 下接收并使用，**返回值优化**（`objc_autoreleaseReturnValue` + `objc_retainAutoreleasedReturnValue`）会跳过 autorelease（见《05-内存管理》2.5）。在 MRC 代码中调用、或者调用方没有按照优化约定接收时，仍然会进入池子。
2. **`__autoreleasing` 修饰的变量**：最典型的是 `NSError **`，方法内部赋值的 error 对象会被 autorelease。
3. 系统框架内部（很多是 OC 实现）产生的临时对象。
4. 早期 ARC 下读取 `__weak` 变量会把对象 autorelease（`objc_loadWeak`），新版本改为 `objc_loadWeakRetained` + release，不再进池子。

### 示例 2：验证 __autoreleasing 对象在池子 pop 时释放
```objc
__weak NSObject *weakRef = nil;
@autoreleasepool {
    NSObject * __autoreleasing obj = [[NSObject alloc] init];   // 强制放入自动释放池
    weakRef = obj;
    NSLog(@"池子内：%@", weakRef);     // <NSObject: 0x...>
}                                       // pop：obj 被 release，引用计数归零
NSLog(@"池子外：%@", weakRef);         // (null)
```
对比不加 `__autoreleasing`（普通 strong 局部变量），对象在作用域结束时就被 release，与池子无关。

---

## 5. 主线程的对象什么时候释放

### 5.1 RunLoop 与自动释放池
App 启动后，主线程 RunLoop 中注册了两个与自动释放池相关的 Observer（回调函数都是 `_wrapRunLoopWithAutoreleasePoolHandler`）：
| Observer | 监听的状态 | order（优先级） | 做什么 |
|---|---|---|---|
| 第一个 | `kCFRunLoopEntry`（0x1） | -2147483647（最高，最先执行） | **push**：进入 RunLoop 时创建池子 |
| 第二个 | `kCFRunLoopBeforeWaiting` \| `kCFRunLoopExit`（0xa0） | 2147483647（最低，最后执行） | BeforeWaiting：**pop 旧池 + push 新池**；Exit：**pop** |

### 示例 3：在控制台中看到这两个 Observer
```objc
NSLog(@"%@", [NSRunLoop mainRunLoop]);
```
在打印内容中搜索 `_wrapRunLoopWithAutoreleasePoolHandler`，可以看到类似：
```
<CFRunLoopObserver ...>{valid = Yes, activities = 0x1, repeats = Yes, order = -2147483647,
    callout = _wrapRunLoopWithAutoreleasePoolHandler (0x18...) ...}
<CFRunLoopObserver ...>{valid = Yes, activities = 0xa0, repeats = Yes, order = 2147483647,
    callout = _wrapRunLoopWithAutoreleasePoolHandler (0x18...) ...}
```
（`0xa0` = `kCFRunLoopBeforeWaiting`(32) | `kCFRunLoopExit`(128)）

### 5.2 结论
主线程中被 autorelease 的对象，会在**当前这一轮 RunLoop 即将进入休眠前**（BeforeWaiting）被释放。也就是说，在一次事件处理（例如一次点击、一次 viewDidLoad）中产生的所有 autorelease 对象，会在这次事件处理完成、RunLoop 准备睡眠时统一释放。

另外，事件回调（例如 UIKit 分发触摸事件、处理 GCD 主队列任务）内部往往也会包裹自己的 autoreleasepool，所以实际释放时机可能更早。

### 示例 4：观察主线程 autorelease 对象的释放时机
```objc
@interface ViewController ()
@end
static __weak NSObject *gWeakRef;

@implementation ViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    NSObject * __autoreleasing obj = [[NSObject alloc] init];
    gWeakRef = obj;
    NSLog(@"viewDidLoad：%@", gWeakRef);            // 有值

    dispatch_async(dispatch_get_main_queue(), ^{
        NSLog(@"下一次主队列任务：%@", gWeakRef);    // (null)：上一轮 RunLoop 休眠前池子已 pop
    });
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    NSLog(@"viewWillAppear：%@", gWeakRef);         // 有值：viewDidLoad 和 viewWillAppear 通常在同一轮 RunLoop 中
}
@end
```
典型输出：
```
viewDidLoad：<NSObject: 0x600000004020>
viewWillAppear：<NSObject: 0x600000004020>
下一次主队列任务：(null)
```
> 具体输出受系统版本和调用路径影响（例如 push 页面与首次启动时的调用栈不同），这个实验用于理解“同一轮 RunLoop 内有效、下一轮前释放”的规律。

---

## 6. 子线程的对象什么时候释放

- **没有开启 RunLoop 的子线程**：第一次 autorelease 时会自动创建池子（`autoreleaseNoPage`），线程退出时，TLS 的析构函数 `tls_dealloc` 会 pop 所有池子，对象随之释放。所以 ARC 下在 NSThread 中不写 @autoreleasepool 也不会泄漏，只是释放时机推迟到线程结束（长时间运行的线程需要手动加池子）。
- **开启了 RunLoop 的子线程**：RunLoop 本身不会自动为子线程注册上面那两个 Observer（那是 UIKit 为主线程注册的），所以常驻线程中需要在每次任务外包一层 @autoreleasepool。
- **GCD**：libdispatch 的工作线程在执行任务时会自动管理自动释放池（可以通过 `dispatch_queue_attr_make_with_autorelease_frequency` 设置为每个任务 drain 一次：`DISPATCH_AUTORELEASE_FREQUENCY_WORK_ITEM`）。在一个 GCD 任务中大量产生临时对象时，仍然建议在循环内加池子。
- **NSOperationQueue**：每个 operation 执行时有自己的池子。

---

## 7. 什么时候需要手动添加 @autoreleasepool

### 场景：循环中大量产生临时对象
```objc
// 例如：批量压缩上传的图片（掌上大学发帖/短视频封面上传前的图片压缩）
- (NSArray<NSData *> *)compressImagesAtPaths:(NSArray<NSString *> *)paths {
    NSMutableArray *result = [NSMutableArray array];
    for (NSString *path in paths) {
        @autoreleasepool {                                   // 每次循环结束就释放本次产生的临时对象
            UIImage *image = [UIImage imageWithContentsOfFile:path];          // 解码后的位图可能几十 MB
            UIImage *scaled = [self scaleImage:image toMaxSide:1080];
            NSData *data = UIImageJPEGRepresentation(scaled, 0.7);            // 返回的 NSData 是 autorelease 的
            if (data) [result addObject:data];
        }
    }
    return result;
}
```
### 示例 5：对比有无 @autoreleasepool 的内存峰值
```objc
- (void)testWithoutPool {
    for (int i = 0; i < 100000; i++) {
        NSString *s = [NSString stringWithFormat:@"%d - 这是一段比较长的字符串用于占用内存 %d", i, i];
        NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
        (void)d;
    }
}
- (void)testWithPool {
    for (int i = 0; i < 100000; i++) {
        @autoreleasepool {
            NSString *s = [NSString stringWithFormat:@"%d - 这是一段比较长的字符串用于占用内存 %d", i, i];
            NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
            (void)d;
        }
    }
}
```
用 Xcode 的 Memory Report 或 Instruments Allocations 观察：`testWithoutPool` 执行过程中内存持续上涨，直到方法返回、RunLoop 进入休眠才回落（峰值可能达到几十 MB）；`testWithPool` 内存基本平稳。
> 注意：因为返回值优化，纯 ARC 代码中的很多对象并不会进池子，所以峰值差异在不同写法下可能不明显；涉及 Foundation/UIKit 内部产生的对象（如 `UIImage`、`NSData`、`NSDateFormatter` 相关调用）时差异最明显。

### 其他需要的场景
- 长时间运行的子线程/常驻线程中的任务；
- 命令行工具 main 函数（没有 RunLoop）；
- 在一个方法中产生大量临时对象后，还要继续执行耗时操作（希望尽早释放）。

### 相关知识：遍历方式
- `enumerateObjectsUsingBlock:` 的实现中，每次迭代外层都包裹了 autoreleasepool；
- `for-in`、普通 `for` 循环没有，需要自己加。

---

## 8. Swift 中的自动释放池
```swift
for path in paths {
    autoreleasepool {                    // 标准库提供的函数，本质也是 push/pop
        let image = UIImage(contentsOfFile: path)
        _ = image?.jpegData(compressionQuality: 0.7)
    }
}
```
纯 Swift 对象不使用自动释放池，但调用 OC 框架（UIKit/Foundation）返回的对象仍可能被 autorelease，所以在 Swift 中处理大量图片、文件时同样需要。

---

## 9. 常见坑
1. 以为 ARC 下不需要关心自动释放池 → 循环中处理大量图片导致内存峰值过高甚至 OOM。
2. 常驻子线程不加池子 → autorelease 对象一直不释放，内存持续增长。
3. 在 @autoreleasepool 块内创建的对象，想在块外使用（需要在块外声明强引用变量接收）。
4. 误认为主线程对象“方法结束就释放”——autorelease 对象要等 RunLoop 本轮结束。
5. 嵌套过深或每次循环都创建池子的开销：池子 push/pop 本身很轻量，一般不是问题，但极小循环体中可以每 N 次迭代 drain 一次。

## 10. 高频问法
- @autoreleasepool 的底层实现？AutoreleasePoolPage 的结构？
- POOL_BOUNDARY 是什么？嵌套池子如何实现？
- autorelease 对象什么时候释放？（主线程 / 子线程 / GCD）
- 主线程 RunLoop 中自动释放池相关的 Observer 有几个？分别在什么时机做什么？
- ARC 下还需要手动写 @autoreleasepool 吗？举例。
- 返回值优化是什么？

## 11. 结合项目
- 掌上大学的社区发帖、短视频封面、商城评价等场景会批量处理和上传图片（七牛上传前压缩），批处理循环中需要 @autoreleasepool 控制内存峰值。
- IM 批量处理消息（例如一次同步上千条离线消息，解析、构建富文本、写数据库）时，在批次循环中加池子，可以避免内存峰值导致的卡顿或 OOM。
