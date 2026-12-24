# 02 引用计数：strong / weak / unowned

> Swift 同样使用 ARC，但实现与 OC 不同：引用计数存放在对象头部的 64 位 `refCounts` 中，weak 通过 **side table** 实现，对象有明确的生命周期状态机。
> 本篇回答：refCounts 的位布局？weak 和 unowned 的底层区别？对象什么时候真正释放内存？Swift 中对象的释放时机为什么和 OC 不一样？

---

## 1. Swift 的 ARC

- 编译器在 SIL 层插入 `strong_retain`/`strong_release`（最终调用运行时函数 `swift_retain`/`swift_release`），并在优化阶段消除成对的多余操作。
- 与 OC 一样只管理**引用类型**（class、actor、闭包上下文、装箱的值）。
- 与 OC 的一个重要差异：**Swift 对象的生命周期在“最后一次使用”之后就可能结束**，而不是保证持续到变量作用域末尾（见第 6 节）。

---

## 2. refCounts 的结构（InlineRefCounts）

64 位平台上的位布局（Swift 运行时 `RefCount.h`，不同版本可能略有差异）：
```
bit 0        PureSwiftDealloc / IsImmortal   是否为纯 Swift 释放（快速路径）
bit 1~31     UnownedRefCount                  unowned 引用计数
bit 32       IsDeiniting                      是否正在 deinit
bit 33~62    StrongExtraRefCount              额外的 strong 引用计数（实际 strong 计数 = 该值 + 1）
bit 63       UseSlowRC                        是否使用 side table（慢速路径）
```
关键设计：
- **对象创建时 strong 计数为 1，unowned 计数也为 1**——unowned 多出来的这 1 代表“所有 strong 引用作为一个整体”对对象内存的持有。只有 strong 归零（执行 deinit、去掉这 1）且所有 unowned 引用也消失后，内存才会被释放。
- strong 计数存的是“额外计数”（extra），所以新对象该字段为 0。

### 示例 1：观察 refCounts 的变化
```swift
final class Person {
    let name: String
    init(name: String) { self.name = name }
    deinit { print("\(name) deinit") }
}

func refCounts(_ obj: AnyObject) -> String {
    let ptr = Unmanaged.passUnretained(obj).toOpaque()
    return "0x" + String(ptr.load(fromByteOffset: 8, as: UInt64.self), radix: 16)
}

let p = Person(name: "Tom")
print(refCounts(p))            // 0x3：PureSwiftDealloc(1) + unowned 计数 1（1 << 1）

let p2 = p
print(refCounts(p))            // 0x200000003：strong extra = 1（1 << 33）→ strong 计数为 2

unowned let u = p
print(refCounts(p))            // 0x200000005：unowned 计数变为 2（2 << 1 = 4，加上 bit0）

weak var w = p
print(refCounts(p))            // 0xc0000000xxxxxxxx：最高两位置 1，其余位存 side table 的地址
_ = (p2, u, w)
```
> 在 Debug（-Onone）下运行才能稳定观察到；Release 下编译器可能优化掉部分 retain，数值会不同。这类代码只用于学习。

---

## 3. weak 的实现：Side Table

### 3.1 什么时候创建 side table
- 对象**第一次被 weak 引用**时；
- strong 或 unowned 计数**溢出**内联位数时。
创建后，对象的 `refCounts` 不再存计数，而是改为存 side table 的指针（最高位 UseSlowRC 置 1），所有计数迁移到 side table 中：
```cpp
class HeapObjectSideTableEntry {
    std::atomic<HeapObject *> object;   // 指回对象
    SideTableRefCounts refCounts;       // strong、unowned、weak 三种计数 + 标志位
};
```

### 3.2 weak 变量指向哪里
- `weak var w = obj`：**weak 变量存的是 side table 的地址**，而不是对象地址。
- 读取 weak 变量（`swift_weakLoadStrong`）：通过 side table 找到对象，检查对象是否已经开始 deinit——是则返回 nil，否则 strong retain 后返回。
- 对象 deinit 后，side table 仍然存在（因为 weak 计数不为 0），weak 变量读到的就是 nil。
- 所有 weak 引用都消失后，side table 才被释放。

### 3.3 与 OC weak 的对比
| | Swift weak | OC weak |
|---|---|---|
| 数据结构 | 每个对象一个 side table（按需创建） | 全局 SideTables 中的 weak_table |
| weak 变量存什么 | side table 地址 | 对象地址 |
| 对象释放时 | **不遍历**，什么都不用做（懒置 nil） | 遍历所有 weak 指针逐个置 nil |
| 读取时 | 通过 side table 判断对象是否已 deinit | 加锁查表 + retain |
| 首次 weak 的代价 | 分配 side table | 查找/创建 weak_entry |

### 示例 2：weak 自动变为 nil
```swift
weak var weakRef: Person?
do {
    let p = Person(name: "A")
    weakRef = p
    print(weakRef?.name ?? "nil")     // A
}                                       // 输出：A deinit
print(weakRef?.name ?? "nil")         // nil
```

### 3.4 weak 的使用限制
- 必须是 `var`（Swift 6.2 起允许 `weak let`，以当前工具链为准）并且是**可选类型**（因为可能变成 nil）。
- 只能用于类类型。协议类型的 weak 属性，协议必须限定为类（`AnyObject`）：
```swift
protocol ListDelegate { func didSelect(_ index: Int) }
final class ListView {
    // weak var delegate: ListDelegate?     // ❌ 'weak' must not be applied to non-class-bound 'any ListDelegate'
}

protocol ListDelegateFixed: AnyObject { func didSelect(_ index: Int) }
final class ListViewFixed {
    weak var delegate: ListDelegateFixed?   // ✅
}
```

---

## 4. unowned 的实现

- `unowned let u = obj`：**不增加 strong 计数，而是增加 unowned 计数**。
- unowned 变量直接存对象地址（不经过 side table），读取时调用 `swift_unownedRetainStrong`：检查对象是否已经 deinit，**是则直接崩溃**，否则 retain 后返回。
- 为什么能“确定性崩溃”：因为 unowned 计数不为 0 时，对象内存不会被释放（只是 deinit 执行完了），运行时还能读取对象头判断状态，而不会访问到被复用的内存。

### 示例 3：unowned 访问已释放的对象
```swift
final class Customer {
    let name: String
    var card: CreditCard?
    init(name: String) { self.name = name }
    deinit { print("Customer deinit") }
}
final class CreditCard {
    unowned let owner: Customer        // 信用卡不会比持卡人活得更久
    init(owner: Customer) { self.owner = owner }
    deinit { print("Card deinit") }
}

var customer: Customer? = Customer(name: "Tom")
let card = CreditCard(owner: customer!)
customer = nil                         // Customer deinit（card 用 unowned，不阻止其释放）
print(card.owner.name)                 // 💥 Fatal error: Attempted to read an unowned reference but object 0x... was already deallocated
```

### 4.1 unowned(unsafe)
不增加任何计数、不做任何检查，等价于 OC 的 `__unsafe_unretained`：对象释放后访问是**未定义行为**（可能读到垃圾值、可能崩溃、可能“正常”）。只在性能极度敏感且能严格保证生命周期时使用。

### 4.2 weak 与 unowned 如何选择
| | weak | unowned |
|---|---|---|
| 类型 | 可选（`T?`） | 非可选（`T`） |
| 对象释放后 | 变为 nil | 访问即崩溃 |
| 开销 | 首次需要创建 side table，读取需要检查 | 较小 |
| 适用 | 被引用对象的生命周期**可能更短**（delegate、闭包中的 self） | 被引用对象的生命周期**相同或更长**（子对象引用父对象、对象自身属性中的闭包引用自身） |
不确定时用 weak。

---

## 5. 对象的生命周期状态机

```
      strong > 0
Live ─────────────→ strong 归零 → Deiniting（执行 deinit）
                                   │
                  ┌────────────────┴──────────────────────┐
                  │ 没有 unowned 和 weak 引用               │ 还有 unowned 引用
                  ↓                                         ↓
                Dead（直接释放内存）                     Deinited：deinit 执行完，但内存保留
                                                           │ unowned 归零
                                                           ↓
                                                  （有 weak）Freed：对象内存释放，side table 保留
                                                           │ weak 归零
                                                           ↓
                                                         Dead：side table 也释放
```
各状态下的访问结果：
| 状态 | strong 访问 | weak 读取 | unowned 读取 |
|---|---|---|---|
| Live | 正常 | 返回对象 | 返回对象 |
| Deiniting | —（不能再 retain） | nil | 崩溃 |
| Deinited | — | nil | 崩溃 |
| Freed | — | nil | —（此时已没有 unowned 引用） |

### 示例 4：观察 deinit 与内存释放的分离
```swift
final class Big {
    var buffer = [UInt8](repeating: 0, count: 10_000_000)   // 10MB
    deinit { print("Big deinit") }
}

var big: Big? = Big()
unowned let u = big!
big = nil          // 输出 Big deinit：deinit 执行，buffer 属性被释放（10MB 回收）
                   // 但 Big 对象本身的 16 字节头 + 属性空间仍保留，直到 u 离开作用域
                   // 此后任何对 u 的读取（包括 _ = u）都会崩溃
```
因为存储属性在 deinit 阶段就会被销毁，所以“unowned 让对象内存延迟释放”只保留了对象本身那一小块内存，影响很小。

---

## 6. 对象什么时候被释放：最后一次使用之后

OC 中局部变量持有的对象通常活到作用域结束；**Swift 只保证对象活到最后一次使用**，优化后可能更早释放：

### 示例 5：Debug 与 Release 行为不同
```swift
final class Resource {
    deinit { print("Resource deinit") }
}

func test() {
    let r = Resource()
    weak var weakR = r
    print("创建完成")
    // r 在这之后不再被使用
    print("weakR 是否为 nil：\(weakR == nil)")
}
test()
```
- Debug（-Onone）：`创建完成 → weakR 是否为 nil：false → Resource deinit`
- Release（-O）：可能输出 `Resource deinit → 创建完成 → weakR 是否为 nil：true`（编译器发现 r 不再使用，提前 release）

这会导致的真实问题：
- 单元测试中用 weak 变量检测对象是否被正确持有，Release 下结果不同；
- 某个对象（例如一个 token、观察者、定时器持有者）只被局部变量持有，想让它“活到函数结束”，却被提前释放。

解决：用 `withExtendedLifetime` 明确延长生命周期：
```swift
func test() {
    let r = Resource()
    withExtendedLifetime(r) {
        // 在这个闭包执行期间，r 保证存活
        doSomething()
    }
}
```

---

## 7. deinit

```swift
class Base {
    deinit { print("Base deinit") }
}
final class Sub: Base {
    let child = Child()
    deinit { print("Sub deinit") }
}
final class Child { deinit { print("Child deinit") } }

var s: Sub? = Sub()
s = nil
```
输出：
```
Sub deinit       ← 先执行子类 deinit
Base deinit      ← 再自动执行父类 deinit（不需要也不能手动调用 super.deinit）
Child deinit     ← 最后销毁存储属性
```
注意：
- deinit 中可以访问 self 和属性，但**不要让 self 逃逸**（例如把 self 传给异步回调），对象即将被销毁。
- deinit 在**最后一次 release 发生的线程**执行（和 OC dealloc 一样）。
- 结构体、枚举没有 deinit（`~Copyable` 类型除外，见《14-Swift新特性》）。

---

## 8. 循环引用与解决

### 8.1 对象之间
```swift
final class Parent {
    var children: [Child2] = []
    deinit { print("Parent deinit") }
}
final class Child2 {
    weak var parent: Parent?          // 子对象对父对象使用 weak（或 unowned）
    deinit { print("Child deinit") }
}
```

### 8.2 闭包
```swift
final class ViewModel {
    var onUpdate: (() -> Void)?
    var title = ""
    func bind() {
        onUpdate = { [weak self] in
            guard let self else { return }      // Swift 5.8+ 简写，之后可以直接使用 self
            print(self.title)
        }
    }
    deinit { print("ViewModel deinit") }
}
```
闭包的捕获细节与更多循环引用场景见《06-闭包》。

### 8.3 检测
- Xcode Memory Graph Debugger：查看对象引用关系，自动标记疑似泄漏。
- Instruments Leaks / Allocations。
- 单元测试中检测：
```swift
func assertNoMemoryLeak(_ instance: AnyObject, file: StaticString = #filePath, line: UInt = #line) {
    addTeardownBlock { [weak instance] in
        XCTAssertNil(instance, "对象可能发生了内存泄漏", file: file, line: line)
    }
}
```

---

## 9. 与 C/OC API 交互：Unmanaged
当需要把 Swift 对象作为 `void *` 传给 C 回调（例如 CFRunLoopObserver、C 库的 context 参数）时，需要手动管理引用计数：
```swift
final class Monitor {
    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()   // 不 retain：调用方要保证 self 活着
        // let context = Unmanaged.passRetained(self).toOpaque()   // retain +1：之后必须对应 release
        var ctx = CFRunLoopObserverContext(version: 0, info: context, retain: nil, release: nil, copyDescription: nil)
        let observer = CFRunLoopObserverCreate(nil, CFRunLoopActivity.allActivities.rawValue, true, 0, { _, activity, info in
            let monitor = Unmanaged<Monitor>.fromOpaque(info!).takeUnretainedValue()   // 还原对象
            monitor.handle(activity)
        }, &ctx)
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }
    func handle(_ activity: CFRunLoopActivity) {}
}
```
- `passRetained` / `takeRetainedValue`：转移所有权（+1 / 消耗 +1）；
- `passUnretained` / `takeUnretainedValue`：不影响计数。
- 用错会导致泄漏或过度释放。

---

## 10. 常见坑
1. 协议类型的 delegate 用 weak 时忘记给协议加 `AnyObject` 约束。
2. 生命周期不确定时使用 unowned → 崩溃。
3. 依赖“局部变量活到作用域结束”，Release 下对象被提前释放（示例 5）。
4. 在 deinit 中让 self 逃逸（异步回调中使用 self）。
5. 使用 `Unmanaged.passRetained` 后忘记 release。
6. 以为 weak 没有开销：首次 weak 引用要分配 side table，大量对象被 weak 引用时有额外内存。

## 11. 高频问法
- Swift 的引用计数存放在哪里？refCounts 的结构？
- Swift weak 的实现原理？和 OC 有什么区别？
- unowned 访问已释放对象为什么会确定性崩溃？unowned(unsafe) 呢？
- weak 和 unowned 如何选择？
- 描述 Swift 对象的生命周期状态。
- 为什么 Swift 对象可能在作用域结束前被释放？如何避免？
- deinit 的调用顺序？

## 12. 结合项目
- 掌上大学的 RxSwift 订阅中大量使用 `[weak self]`，可以讲 `subscribe(with:)` 与 `[weak self]` 的区别（见 04-RxSwift）。
- 组件中的 delegate 协议（例如自定义 TabBar、分页视图的代理）要声明为 `AnyObject` 约束才能用 weak；组件治理迁移控件到 HUUIKit 时可以顺便检查。
- 与 C/CF API 交互的代码（例如卡顿监控用的 RunLoop Observer）需要正确使用 `Unmanaged`。
