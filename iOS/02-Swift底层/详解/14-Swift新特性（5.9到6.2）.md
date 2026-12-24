# 14 Swift 新特性（5.9 → 6.2）

> 面试官问“最近几个 Swift 版本有什么新东西、你用过哪些”，考察的是**技术敏感度和是否在跟进语言演进**。
> 本篇按版本整理最值得掌握的特性，每个都配示例；并发相关的细节（async/await、Actor、Sendable、Swift 6 迁移）见《03-多线程与并发》。
> 版本与 Xcode 的对应：Swift 5.9 ↔ Xcode 15，5.10 ↔ Xcode 15.3，6.0 ↔ Xcode 16，6.1 ↔ Xcode 16.3，6.2 ↔ Xcode 26。具体特性以官方发布说明为准。

---

## 1. 总览

| 版本 | 重点特性 |
|---|---|
| 5.9 | **Macro**、if/switch 表达式、**参数包（Parameter Packs）**、**非可复制类型 ~Copyable**、`consume` 操作符、`borrowing`/`consuming` 参数、`package` 访问级别 |
| 5.10 | 完整的数据竞争检查（complete strict concurrency）可用、`nonisolated(unsafe)` |
| 6.0 | **Swift 6 语言模式（编译期数据竞争安全）**、**Typed throws**、非可复制类型的泛型支持、region-based isolation、`sending`、**Synchronization 模块（Mutex、Atomic）**、`count(where:)`、参数包迭代、import 访问级别、**Swift Testing** |
| 6.1 | `nonisolated` 可用于类型和扩展、TaskGroup 子任务类型推断、更多位置支持尾随逗号、OC 类的 `@implementation` |
| 6.2 | **Approachable Concurrency**（默认 MainActor 隔离、`nonisolated(nonsending)`、`@concurrent`）、**InlineArray**、**Span**、严格内存安全检查（可选）、原始标识符、`weak let`、`Observations` 异步序列 |

---

## 2. Swift 5.9

### 2.1 if / switch 表达式（SE-0380）
```swift
let score = 85
let level = if score >= 90 { "优秀" } else if score >= 60 { "及格" } else { "不及格" }

let icon: String = switch networkState {
case .wifi: "wifi"
case .cellular: "antenna.radiowaves.left.and.right"
case .none: "wifi.slash"
}
```
以前需要写三元表达式嵌套或者 `let x: String` + 分支赋值，现在更简洁，且保证每个分支都有值。

### 2.2 参数包（Parameter Packs，SE-0393）
解决“泛型参数数量可变”的问题。以前标准库/SwiftUI 只能为 1~10 个参数分别写重载（例如 `TupleView`、`zip` 最多支持几个参数）。
```swift
// 接受任意数量、任意类型的参数，返回它们组成的元组
func makeTuple<each T>(_ value: repeat each T) -> (repeat each T) {
    (repeat each value)
}
let t = makeTuple(1, "a", true)        // (Int, String, Bool)

// 判断任意数量的值是否都非 nil
func allPresent<each T>(_ values: repeat (each T)?) -> Bool {
    for value in repeat each values {   // Swift 6 起支持直接迭代参数包（SE-0408）
        if value == nil { return false }
    }
    return true
}
print(allPresent(1 as Int?, "a" as String?, nil as Double?))   // false

// 比较两组值是否逐个相等
func allEqual<each T: Equatable>(_ lhs: repeat each T, to rhs: repeat each T) -> Bool {
    for (l, r) in repeat (each lhs, each rhs) {      // 两个参数包逐个配对迭代
        if l != r { return false }
    }
    return true
}
print(allEqual(1, "a", to: 1, "a"))    // true
print(allEqual(1, "a", to: 2, "a"))    // false
// 注意：第二个参数包必须用参数标签（to:）分隔，否则编译器无法判断哪些实参属于哪个包
```
- `each T`：类型参数包；`repeat each value`：展开；
- SwiftUI 的 `ViewBuilder` 在新版本中已用参数包去掉了“最多 10 个子视图”的限制。

### 2.3 非可复制类型 ~Copyable（SE-0390）
Swift 的所有类型默认都是可复制的（Copyable）。`~Copyable` 表示“不能被隐式复制”，值只能被**移动**，同一时刻只有一个所有者——适合表示独占资源（文件句柄、锁、一次性令牌）。
```swift
import Darwin

struct FileHandleBox: ~Copyable {
    private let fd: Int32

    init(path: String) throws {
        fd = open(path, O_RDONLY)
        if fd < 0 { throw POSIXError(.ENOENT) }
    }

    borrowing func readByte() -> UInt8? {       // borrowing：只读借用，不获取所有权
        var byte: UInt8 = 0
        return read(fd, &byte, 1) == 1 ? byte : nil
    }

    consuming func close() {                     // consuming：调用后 self 被消耗，不能再使用
        Darwin.close(fd)
        discard self                             // 已经手动关闭，不再执行 deinit
    }

    deinit { Darwin.close(fd) }                  // 结构体也可以有 deinit：离开作用域自动释放资源
}

func demo() throws {
    let file = try FileHandleBox(path: "/etc/hosts")
    _ = file.readByte()
    let moved = file                             // 所有权转移给 moved
    // _ = file.readByte()                       // ❌ 编译错误：'file' used after consume
    moved.close()
    // moved.readByte()                          // ❌ 编译错误：'moved' used after consume
}
```
价值：在编译期保证资源不会被重复释放、不会在释放后使用，并且没有引用计数的开销（不需要用 class 来管理资源）。

### 2.4 consume 操作符与 borrowing/consuming 参数
```swift
func process(_ data: consuming [Int]) { }        // 函数获得参数的所有权
var big = Array(0..<1_000_000)
process(consume big)                              // 显式结束 big 的生命周期，把它“移动”进去，避免一次拷贝
// print(big.count)                               // ❌ 'big' used after consume
```

### 2.5 package 访问级别（SE-0386）
同一个 Swift Package 中的多个模块之间可以访问，但对 Package 外不可见——适合组件内部拆分成多个 target 又不想暴露为 public 的情况。

### 2.6 Macro
见《13-反射与元编程》第 6 节。`@Observable`、`#Preview`、`#expect`、SwiftData 的 `@Model` 都是宏。

---

## 3. Swift 5.10
- 编译器可以在 `complete` 并发检查下保证完整的数据竞争安全，为 Swift 6 语言模式做准备。
- `nonisolated(unsafe)`：告诉编译器“这个全局/静态变量的并发安全由我自己保证”，用于迁移期（SE-0412）：
```swift
nonisolated(unsafe) var legacyCache: [String: Any] = [:]    // 迁移期的逃生舱，需要注释说明如何保证安全
```

---

## 4. Swift 6.0

### 4.1 Swift 6 语言模式
- 数据竞争从运行时隐患变为**编译错误**；可以按模块逐个开启（`SWIFT_VERSION = 6`）。
- 配套：region-based isolation（编译器能证明值不再被原作用域使用时，允许传递非 Sendable 值）、`sending` 参数。
- 详细迁移策略见《03-多线程与并发》第 7.8 节。

### 4.2 Typed throws（SE-0413）
```swift
enum ValidationError: Error { case empty, tooLong(max: Int) }

func validate(_ name: String) throws(ValidationError) {
    if name.isEmpty { throw .empty }
    if name.count > 20 { throw .tooLong(max: 20) }
}

do { try validate("") }
catch { print(error) }       // error 的类型就是 ValidationError，可以直接 switch
```
详见《09-错误处理》第 6 节。

### 4.3 Synchronization 模块：Mutex 与 Atomic（iOS 18+）
```swift
import Synchronization

final class RequestCounter: Sendable {           // 内部用 Mutex 保护，整个类可以安全地标记为 Sendable
    private let counts = Mutex<[String: Int]>([:])

    func record(_ api: String) {
        counts.withLock { $0[api, default: 0] += 1 }   // 在锁内直接修改被保护的值
    }
    func count(of api: String) -> Int {
        counts.withLock { $0[api] ?? 0 }
    }
}

let flag = Atomic<Bool>(false)                      // 无锁原子操作
let (exchanged, _) = flag.compareExchange(expected: false, desired: true, ordering: .acquiringAndReleasing)
print(exchanged)                                    // true：只有第一个调用者能成功（适合“只执行一次”的逻辑）
```
Mutex 是非可复制类型，保证锁不会被意外复制（Swift 中直接使用 `os_unfair_lock` 结构体可能因为复制导致锁失效，见《03-多线程与并发》）。

### 4.4 其他
```swift
let passed = scores.count(where: { $0 >= 60 })     // SE-0220：比 filter(...).count 少一个中间数组

internal import Alamofire                            // SE-0409：import 也可以有访问级别，避免依赖“泄漏”给使用方
```
- 非可复制类型可以用于泛型（`Optional<FileHandleBox>`、自定义泛型容器）。
- **Swift Testing**：`@Test`、`#expect`、参数化测试（见《10-工程效能与测试》）。

---

## 5. Swift 6.1
```swift
// nonisolated 可以标注整个类型或扩展（SE-0449）：避免从上下文中推断出 MainActor 隔离
nonisolated struct ImageCacheKey: Hashable { let url: URL; let size: CGSize }

// TaskGroup 可以推断子任务的结果类型（SE-0442）
let results = await withTaskGroup { group in         // 不再必须写 of: Data.self
    for url in urls { group.addTask { await load(url) } }
    return await group.reduce(into: []) { $0.append($1) }
}

// 更多位置允许尾随逗号（SE-0439）：泛型参数、元组、函数参数列表……方便增删和 diff
func configure(
    title: String,
    subtitle: String,
) {}
```
- `@objc @implementation`（SE-0436）：可以用 Swift 为 OC 头文件中声明的类提供实现，便于把 OC 类逐步迁移到 Swift 而不改动其 OC 接口——对混编项目的渐进迁移很有用。

---

## 6. Swift 6.2

### 6.1 Approachable Concurrency
- **默认 MainActor 隔离**（SE-0466）：App target 可以把默认隔离设置为 MainActor（Xcode 26 新建项目的默认设置），没有显式标注的代码都运行在主 actor 上，大部分 UI 代码无需到处写 `@MainActor`，也不会因为隔离问题产生大量编译错误。
- **`nonisolated(nonsending)`**（SE-0461）：nonisolated 的 async 函数默认在**调用者的隔离域**中运行，而不是自动切换到全局并发执行器；需要真正在后台并发执行时，显式标注 **`@concurrent`**：
```swift
struct ImageProcessor {
    @concurrent
    func resize(_ data: Data) async -> Data { /* 耗时的 CPU 工作，明确放到后台 */ data }
}
```
- 理念：“**默认单线程，显式引入并发**”，降低 Swift 并发的上手门槛。

### 6.2 InlineArray（SE-0453）
```swift
var rgba: InlineArray<4, UInt8> = [255, 128, 0, 255]     // 固定大小，元素内联存储，不分配堆内存
rgba[3] = 128
// 类型语法糖（SE-0483）：[4 of UInt8]
```
与 `Array` 相比：大小编译期固定、没有堆分配、没有引用计数和 COW 开销，适合性能敏感的小型固定长度数据（像素、矩阵、固定大小缓冲区）。

### 6.3 Span（SE-0447）
安全、高效地访问一段连续内存的“视图”，替代很多原本需要 `withUnsafeBufferPointer` 的场景：
```swift
func checksum(_ bytes: Span<UInt8>) -> UInt8 {
    var sum: UInt8 = 0
    for i in bytes.indices { sum &+= bytes[i] }        // 有边界检查，且编译器保证 Span 不会逃逸出原数据的生命周期
    return sum
}
let data: [UInt8] = [1, 2, 3]
print(checksum(data.span))                              // 标准库集合提供 span 属性（以当前 SDK 为准）
```
价值：获得接近 unsafe 指针的性能，同时保持内存安全（Span 是非可逃逸的类型）。

### 6.4 其他
```swift
// 原始标识符（SE-0451）：函数名可以包含空格等字符，适合测试用例命名
@Test func `登录密码为空时提示请输入密码`() { }

// weak let（SE-0481）：不会被重新赋值的弱引用可以声明为 let，便于满足 Sendable
final class Coordinator: Sendable {
    weak let parent: ParentCoordinator?
    init(parent: ParentCoordinator?) { self.parent = parent }
}
```
- **严格内存安全检查**（SE-0458，可选开启）：标记并要求显式确认使用 unsafe 构造的代码（`unsafe` 表达式），适合安全要求高的代码库。
- **`Observations`**（SE-0475）：把 `@Observable` 对象的变化转换为 AsyncSequence，UIKit/非 SwiftUI 代码可以方便地监听：
```swift
for await count in Observations({ cart.count }) {
    badgeLabel.text = "\(count)"
}
```

---

## 7. 如何在面试中讲“跟进新特性”
1. **说出版本脉络**：5.5 引入 async/await → 5.9 Macro 与 ~Copyable → 6.0 编译期数据竞争安全 → 6.2 降低并发门槛。
2. **结合项目讲用过的**：例如“新代码使用 async/await + `@MainActor`；网络层提供 async 接口；准备按模块推进 Swift 6 严格并发；SwiftUI 新页面在 iOS 17+ 使用 `@Observable`；测试开始迁移到 Swift Testing”。
3. **说明取舍**：例如 `@Observable` 需要 iOS 17、`Mutex` 需要 iOS 18，项目最低 iOS 15，所以需要 `if #available` 或等待提升最低版本；typed throws 只在内部模块使用。
4. **展示方法**：通过 Swift Evolution 提案、WWDC、Swift 论坛跟进；在 Demo 中试验新特性后再引入项目；把规范写进团队的代码生成 Skill，让新特性以统一方式落地。

## 8. 高频问法
- Swift 5.9 之后有哪些你印象深刻的新特性？你在项目中用了哪些？
- 什么是参数包？解决了什么问题？
- 什么是 ~Copyable？适合什么场景？borrowing 和 consuming 的区别？
- Swift 6 语言模式带来了什么？你们项目迁移了吗？
- Mutex 和 os_unfair_lock、NSLock 相比有什么优势？
- Swift 6.2 的 Approachable Concurrency 是什么？
- InlineArray 和 Array 的区别？Span 是什么？

## 9. 结合项目
- 掌上大学最低 iOS 15：Swift 语言层面的特性（if 表达式、参数包、~Copyable、typed throws）只要 Xcode 版本足够就能使用；依赖新运行时/新框架的特性（`@Observable` iOS 17、`Mutex` iOS 18、`InlineArray`/`Span` 需要较新的标准库）需要版本判断。
- 项目目前 `@MainActor` 使用较多、`Sendable` 很少，可以规划：先在基础组件开启 complete 检查 → 逐模块切 Swift 6 → 评估 6.2 的默认 MainActor 隔离对 App target 的简化效果。
- `@objc @implementation` 可以作为 TUIKit 等 OC 代码渐进迁移到 Swift 的一种路径（保留 OC 接口不变）。
