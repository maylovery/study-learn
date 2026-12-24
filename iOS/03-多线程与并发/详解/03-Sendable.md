# 03 Sendable

> `Sendable` 是一个**标记协议**：表示类型的值可以**安全地在并发域之间传递**（任务之间、actor 之间），不会因此产生数据竞争。它没有任何方法要求，**只用于编译期检查，运行时没有开销**。
> 本篇回答：为什么有了 actor 还需要 Sendable？哪些类型自动满足、哪些需要声明？`@Sendable` 闭包有什么限制？编译器在哪些地方检查？Swift 6 放宽了什么？`@unchecked Sendable` 什么时候能用？

---

## 1. 为什么需要 Sendable

《[01 Actor](01-Actor.md)》讲过，actor 能保护**自己内部的状态**。但有一个漏洞：

```swift
final class UserInfo {            // 普通 class，属性可变
    var name = ""
}

actor ProfileStore {
    private var info: UserInfo?
    func save(_ info: UserInfo) { self.info = info }
    func currentName() -> String { info?.name ?? "" }
}

let info = UserInfo()
await store.save(info)            // 引用被传进了 actor
info.name = "张三"                 // ⚠️ 外面还持有同一个对象，还能改
```

actor 里保存的和外面拿着的是**同一个对象**。actor 在内部读 `name`，外面同时在改，照样是数据竞争，**actor 的隔离被绕过去了**。

**Sendable 堵的就是这个口子：跨越任务、actor 边界的值，必须能证明是安全的。** 上面的代码在 Swift 6 语言模式下直接编译报错，因为 `UserInfo` 不是 Sendable。

---

## 2. 哪些类型是 Sendable

| 类型 | 条件 |
|---|---|
| **值类型**（struct、enum） | 所有存储属性（关联值）都是 Sendable。模块内部的非 public 类型由编译器**自动推断**；`public` 的类型需要**显式声明** |
| **基础类型** | `Int`、`Double`、`Bool`、`String` 等 |
| **集合与可选** | `Array`、`Dictionary`、`Set`、`Optional` 在元素是 Sendable 时才是（条件遵循） |
| **actor** | 永远是，内部有隔离保护 |
| **class** | 必须 `final`；所有存储属性都是 `let` 且类型为 Sendable；没有父类或父类是 `NSObject`；**必须显式声明** |
| **内部自己保证线程安全的 class** | 用 `@unchecked Sendable`，表示由开发者负责，编译器不检查 |

```swift
// ✅ 值类型，所有属性都是 Sendable
struct User: Sendable {
    let id: String
    var name: String              // var 也可以：值类型传递时会复制
}

// ✅ final class，只有不可变的 Sendable 属性
final class AppConfig: Sendable {
    let baseURL: URL
    let timeout: TimeInterval
    init(baseURL: URL, timeout: TimeInterval) {
        self.baseURL = baseURL
        self.timeout = timeout
    }
}

// ❌ class 有可变属性
final class Counter: Sendable {
    var count = 0                 // 编译错误：可变存储属性不能满足 Sendable
}

// ❌ struct 里有非 Sendable 的属性
struct Wrapper: Sendable {
    let info: UserInfo            // 编译错误：UserInfo 不是 Sendable
}
```

### 2.1 为什么值类型的 var 可以，class 的 var 不行

- 值类型**传递时复制**：发送方和接收方各有一份，各改各的，互不影响
- class **传递的是引用**：两边改的是同一个对象，这就是数据竞争

### 2.2 为什么 class 必须是 final

不是 final 的话，子类可以添加可变属性，父类声明的 Sendable 保证就被破坏了。

---

## 3. @unchecked Sendable

编译器无法验证"内部用锁保护"这类情况，只能由开发者声明：

```swift
final class SafeCounter: @unchecked Sendable {
    // 线程安全保证：所有对 count 的读写都在 lock 内完成
    private var count = 0
    private let lock = NSLock()

    func increment() {
        lock.lock(); defer { lock.unlock() }
        count += 1
    }

    var value: Int {
        lock.lock(); defer { lock.unlock() }
        return count
    }
}
```

### 3.1 示例：`@unchecked` 标错的后果

```swift
final class UnsafeCounter: @unchecked Sendable {    // 故意没有加锁
    var count = 0
}

let counter = UnsafeCounter()
await withTaskGroup(of: Void.self) { group in
    for _ in 0..<1000 {
        group.addTask { counter.count += 1 }
    }
}
print(counter.count)
```

输出（每次运行不同）：
```
973
```

期望 1000，实际通常更少，偶尔还会崩溃。**编译器完全没有报错**，因为 `@unchecked` 告诉它"我保证是安全的"。在 Scheme 里开启 Thread Sanitizer 运行，会直接报告数据竞争。

**`@unchecked Sendable` 关掉的是检查，不是问题本身。** 使用时必须：
1. 确认所有可变状态都被锁、原子操作或串行队列保护，**读和写都要**
2. 在类型上写注释说明靠什么保证安全
3. Code Review 时重点看

合理的场景：内部确实有完整的同步保护；或者对象创建后不再修改，只是编译器看不出来。

---

## 4. @Sendable 闭包

闭包也会跨并发域执行，所以有对应的规则：

```swift
var count = 0
Task.detached {
    count += 1                    // ❌ 不能捕获可变的局部变量
}

let limit = 10
Task.detached {
    print(limit)                  // ✅ 捕获不可变的值
}

let info = UserInfo()
Task.detached {
    print(info.name)              // ❌ 捕获的值必须是 Sendable
}
```

`@Sendable` 闭包的两条规则：
1. **捕获的值必须是 Sendable**
2. **不能捕获可变的局部变量（var）**，否则闭包在另一个线程执行时，会和原来的代码同时读写这个变量

需要在闭包里用某个值时，可以用捕获列表复制一份：

```swift
var count = 0
let snapshot = count
Task.detached { [snapshot] in
    print(snapshot)               // ✅ 捕获的是不可变的副本
}
```

函数类型也可以标注：`func run(_ work: @escaping @Sendable () -> Void)`，表示这个闭包会被并发执行。

---

## 5. 编译器在哪里检查

| 位置 | 检查什么 |
|---|---|
| 调用 actor 的方法 | 传入的参数、返回的值 |
| `Task`、`Task.detached`、`TaskGroup.addTask` | 闭包捕获的值 |
| `@MainActor` 与其他 actor 之间 | 传递的值 |
| **全局变量、静态变量** | 可变的全局 / 静态变量被视为并发不安全，因为任何线程都能访问 |
| 遵守 Sendable 的类型本身 | 属性是否都满足条件 |

**Swift 5 语言模式**下，这些大多是警告（需要开启严格并发检查才会显示）；**Swift 6 语言模式**下是编译错误。

### 5.1 全局变量的改法

```swift
var currentUserID: String?                  // ❌ Swift 6：可变全局变量不安全

// 改法 1：不需要变就改成 let
let appVersion = "1.0.0"

// 改法 2：隔离到主线程
@MainActor var currentUserID: String?

// 改法 3：放进 actor
actor Session {
    static let shared = Session()
    var currentUserID: String?
}

// 改法 4（最后手段）：自己保证不会并发访问
nonisolated(unsafe) var currentUserID: String?
```

---

## 6. Swift 6 放宽的地方

早期的检查太严格，很多实际安全的代码也报错。Swift 6 引入了两项改进。

### 6.1 基于区域的隔离分析

如果编译器能证明一个**非 Sendable 的值传过去之后，原来的地方不再使用它**，就允许传递：

```swift
func makeAndSave() async {
    let info = UserInfo()         // 非 Sendable
    info.name = "张三"
    await store.save(info)        // ✅ Swift 6 允许：之后这里再也没用 info
    // info.name = "李四"          // 如果加上这行，就会报错
}
```

值被**转移**过去了，原来的地方没有引用，就不存在两边同时访问。

### 6.2 sending 关键字

在函数签名里声明"这个参数（或返回值）会被转移给另一个并发域，调用方之后不能再用"：

```swift
func enqueue(_ job: sending Job) async { ... }
```

`Task` 的初始化方法接收闭包时，也用了这种语义，所以很多以前报错的写法在 Swift 6 下可以通过。

---

## 7. Sendable 不等于"线程安全"

两者相关，但不完全一样：

- **值类型**是 Sendable，靠的是**传递时复制**，不是它能被多个线程同时修改同一份（同一个 `var` 数组被两个线程同时改，照样有问题）
- **引用类型**是 Sendable，才要求**并发访问本身是安全的**（不可变，或者内部有同步）
- Sendable 管的是"**跨边界传递**"这一件事，不能替代对共享状态本身的保护

---

## 8. 迁移旧项目的思路

1. **先开警告不开错误**：在 Swift 5 模式下打开完整的严格并发检查，看报错分布
2. **自底向上**：先改基础库（网络、存储、工具），再改业务模块
3. **模型层**：能改成 struct 的改成 struct；改不动的可变 class，确认创建后不再修改再考虑 `@unchecked Sendable`
4. **UI 层**：统一 `@MainActor`
5. **单例和全局状态**：调用方已经是 async 的改 actor；被大量同步调用的保留锁 + `@unchecked Sendable`，写清楚保护方式
6. **还没适配的三方库**：`@preconcurrency import`，把相关错误降级为警告，等上游适配
7. **最后切到 Swift 6 语言模式**

---

## 9. 常见坑

1. **一报错就加 `@unchecked Sendable`**：报错消失了，数据竞争还在（3.1）。
2. **以为 struct 一定是 Sendable**：属性里有非 Sendable 的类型就不是；`public` 的 struct 还需要显式声明。
3. **以为值类型是 Sendable 就可以随便被多线程改**：Sendable 管的是传递，不是同一份数据的并发修改（第 7 节）。
4. **在 `@Sendable` 闭包里捕获 `var` 局部变量**。
5. **`@unchecked Sendable` 的类只锁了写没锁读**：看似有锁，实际仍有竞争。
6. **滥用 `nonisolated(unsafe)` 消除全局变量的报错**。
7. **`@preconcurrency` 导入后就不管了**：它只是降级提示，不代表那部分代码是安全的。

---

## 10. 高频面试题（附答案）

### Q1：Sendable 是什么？
一个标记协议，表示类型的值可以安全地跨并发域传递，比如在任务之间、actor 之间传递。它没有方法要求，只用于编译期检查，没有运行时开销。

### Q2：有了 actor 为什么还需要 Sendable？
actor 只保护自己内部的状态。如果把一个可变的 class 对象传进 actor，外面仍然持有同一个引用，actor 里读、外面改，照样是数据竞争，隔离就被绕过了。Sendable 要求跨边界传递的值必须是安全的，补上了这个漏洞。

### Q3：哪些类型自动是 Sendable？
所有属性都是 Sendable 的值类型（模块内非 public 的由编译器自动推断）；基础类型；元素是 Sendable 的集合和 Optional；actor。class 需要满足 final、属性都是 let 且为 Sendable，并且显式声明。

### Q4：struct 一定是 Sendable 吗？
不一定。struct 的属性里有非 Sendable 的类型（比如持有一个可变 class 的引用），它就不是。另外 `public` 的 struct 不会被自动推断，需要显式声明。

### Q5：为什么值类型的 var 属性可以，class 的 var 属性不行？
值类型传递时是复制，发送方和接收方各有一份；class 传递的是引用，两边访问的是同一个对象，修改会互相影响，形成数据竞争。

### Q6：class 要满足 Sendable 为什么必须是 final？
否则子类可以添加可变属性，破坏父类的 Sendable 保证。

### Q7：`@unchecked Sendable` 是什么？什么时候可以用？
告诉编译器"这个类型的线程安全由我自己保证，不要检查"。合理的场景：类型内部用锁、原子操作或串行队列保护了**所有**可变状态的读和写；或者对象创建后不再修改，只是编译器看不出来。使用时要写注释说明保护方式。它关掉的是检查，如果实际没有保护好，数据竞争依然存在。

### Q8：`@Sendable` 闭包有什么限制？
捕获的值必须是 Sendable；不能捕获可变的局部变量。因为闭包可能在另一个线程执行，捕获可变变量会导致两边同时读写。需要时可以用捕获列表复制一份不可变的值。

### Q9：编译器在哪些地方检查 Sendable？
调用 actor 方法时的参数和返回值；传给 `Task`、`Task.detached`、`TaskGroup.addTask` 的闭包捕获的值；MainActor 与其他 actor 之间传递的值；全局变量和静态变量；声明遵守 Sendable 的类型本身。

### Q10：Swift 6 下为什么可变的全局变量会报错？怎么改？
任何线程都能访问全局可变变量，编译器无法保证它不被并发读写。改法：不需要变的改成 `let`；隔离到 `@MainActor`；放进 actor；或者内部加锁。最后手段是 `nonisolated(unsafe)`，由开发者保证不会并发访问。

### Q11：Swift 6 对 Sendable 检查做了哪些放宽？
一是基于区域的隔离分析：如果能证明非 Sendable 的值传过去之后原来的地方不再使用，就允许传递。二是 `sending` 关键字：在函数签名里声明参数或返回值会被转移，调用方之后不能再用。这两项让很多实际安全、以前却报错的写法可以通过编译。

### Q12：Sendable 等于线程安全吗？
不完全等于。值类型是 Sendable，是因为传递时复制，而不是它能被多个线程同时修改同一份。引用类型是 Sendable，才要求并发访问本身安全。Sendable 管的是跨边界传递这件事，不能替代对共享状态本身的保护。

### Q13：Sendable 有运行时开销吗？
没有，它只影响编译期检查。

### Q14：旧项目迁移到 Swift 6，Sendable 相关的问题怎么处理？
先在 Swift 5 模式下打开完整的严格并发检查，只看警告；自底向上改，先改基础库再改业务；模型尽量改成 struct；UI 层统一 `@MainActor`；单例根据调用方式选择 actor 或锁 + `@unchecked Sendable`；还没适配的三方库用 `@preconcurrency import`；全部处理完再切 Swift 6 语言模式。原则是不要一报错就加 `@unchecked`。

---

## 11. 结合项目

**1. 数据模型大多是可变 class，是迁移 Swift 6 的主要工作量**

```swift
class StoreGoodsCategoryModel: Mappable {
    var uuid = ""
    var name = ""
    var category2s: [StoreGoodsCategoryModel]?
    // ...
}
```

项目里基于 ObjectMapper 的模型基本都是 `class` + `var`，**不是 Sendable**。一旦在后台线程解析、再交给 `@MainActor` 的 ViewModel，Swift 6 下就会报错。

改造方向：新写的模型用 struct + Codable；存量模型能改 struct 的改 struct；改不动的，确认解析完成后不再修改，再考虑 `@unchecked Sendable`。

**2. `RouterServiceManager` 不能直接标 `@unchecked Sendable`**（HURouter）

它内部用 `NSRecursiveLock` 保护，看起来是标 `@unchecked Sendable` 的典型候选。但它**写入加了锁，读取（`makeDestination`）没加锁**（见《01 Actor》第 11 节）。这种情况下标 `@unchecked Sendable` 等于对编译器说了假话。**正确顺序是先把读取也加锁，再标注。**

面试时用这个例子，能说明你理解 `@unchecked` 的真实含义：它是开发者的承诺，不是消除报错的开关。

**3. 全局配置 `KVM`**

`KVM.deviceToken`、`KVM.isLogin` 这类全局可变状态，Swift 6 下会被当作不安全的全局状态报错。根据访问方式选择：主要在 UI 层读写的标 `@MainActor`；多线程访问的内部加锁或放进 actor。
