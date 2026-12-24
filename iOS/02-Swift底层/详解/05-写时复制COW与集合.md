# 05 写时复制（COW）与集合

> 值语义意味着“赋值就拷贝”，但如果每次赋值都完整复制一个十万元素的数组，性能无法接受。标准库用**写时复制（Copy-On-Write）**解决：拷贝时共享存储，第一次修改时才真正复制。
> 本篇回答：COW 的原理？如何验证？如何给自定义类型实现 COW？哪些写法会意外触发复制？COW 与线程安全的关系？

---

## 1. COW 的原理

以 `Array` 为例，它的内部结构大致是：
```
struct Array<Element> {
    var _buffer: 一个指向堆上存储（ContiguousArrayStorage，一个类实例）的引用
}
堆上存储：[ 对象头 | count | capacity | 元素1 | 元素2 | ... ]
```
- **赋值 / 传参**：只复制 `_buffer` 这个引用（8 字节），堆上存储的引用计数 +1，两个数组共享同一块存储。
- **修改前检查**：任何修改操作（append、下标赋值、remove……）之前，先检查存储是否被**唯一引用**（`isKnownUniquelyReferenced`）：
  - 是唯一引用 → 直接原地修改；
  - 不是（被其他变量共享）→ 先复制一份新的存储，再修改新的那份。
- 实现 COW 的标准库类型：`Array`、`Dictionary`、`Set`、`String`、`Data`（部分实现）等。

### 示例 1：用存储地址验证 COW
```swift
func address(of array: [Int]) -> UnsafeRawPointer {
    array.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress!) }
}

var a = [1, 2, 3]
var b = a
print(address(of: a) == address(of: b))   // true ：赋值后共享同一块存储

b.append(4)                               // b 修改前发现存储被共享 → 复制
print(address(of: a) == address(of: b))   // false：已分离
print(a, b)                               // [1, 2, 3] [1, 2, 3, 4]

let before = address(of: b)
b.append(5)                               // b 现在是唯一引用 → 原地修改（容量足够时地址不变）
print(before == address(of: b))           // true（若恰好需要扩容，地址也会变化）
```

---

## 2. 为自定义类型实现 COW

自定义的结构体**不会自动拥有 COW**：结构体中如果只有值类型字段，赋值时会直接复制全部字段；如果包含一个类引用，则会出现“假值语义”（共享被修改，见《01-值类型与引用类型》示例 9）。当结构体内部持有较大的数据（例如一张图片的像素缓冲、一个复杂的文档模型）时，就需要手动实现 COW。

### 示例 2：通用的 COW 包装
```swift
final class Ref<T> {
    var value: T
    init(_ value: T) { self.value = value }
}

struct CopyOnWrite<T> {
    private var ref: Ref<T>
    init(_ value: T) { ref = Ref(value) }

    var value: T {
        get { ref.value }
        set {
            if !isKnownUniquelyReferenced(&ref) {     // 被共享：先复制
                ref = Ref(newValue)
                return
            }
            ref.value = newValue                        // 唯一引用：原地修改
        }
    }
}
```

### 示例 3：一个带 COW 的像素缓冲结构体（更贴近实际）
```swift
struct PixelBuffer {
    private final class Storage {
        var pixels: [UInt32]
        let width: Int, height: Int
        init(width: Int, height: Int, pixels: [UInt32]) {
            self.width = width; self.height = height; self.pixels = pixels
        }
        func copy() -> Storage {
            print("⚠️ 复制存储（\(pixels.count) 像素）")
            return Storage(width: width, height: height, pixels: pixels)
        }
    }

    private var storage: Storage

    init(width: Int, height: Int) {
        storage = Storage(width: width, height: height, pixels: Array(repeating: 0, count: width * height))
    }

    // 所有修改操作都先调用这个方法
    private mutating func makeUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            storage = storage.copy()
        }
    }

    subscript(x: Int, y: Int) -> UInt32 {
        get { storage.pixels[y * storage.width + x] }
        set {
            makeUnique()
            storage.pixels[y * storage.width + x] = newValue
        }
    }
}

var img1 = PixelBuffer(width: 1000, height: 1000)
var img2 = img1              // 不复制（只是引用计数 +1）
img1[0, 0] = 0xFF0000FF      // 输出：⚠️ 复制存储（1000000 像素）——img1 与 img2 分离
img1[1, 0] = 0xFF0000FF      // 不再复制：img1 已经是唯一引用
print(img2[0, 0])            // 0：img2 不受影响
```
要点：
1. 存储放在一个 **final class** 中（`isKnownUniquelyReferenced` 只能用于类引用）；
2. **每个修改入口**都要先 `makeUnique()`；
3. `isKnownUniquelyReferenced` 的参数必须是 `inout`，否则传参本身就会让引用计数 +1，永远返回 false。

---

## 3. 意外触发复制的写法

### 3.1 通过类的属性修改数组（getter 返回副本？）
```swift
final class Store {
    var items: [Int] = Array(0..<100_000)
}
let store = Store()
store.items.append(1)      // ✅ 原地修改：Swift 对存储属性使用 modify 访问器（_modify），直接对存储位置修改
```
但是如果属性是**计算属性**，或者通过协议/间接方式访问：
```swift
final class Store2 {
    private var _items: [Int] = Array(0..<100_000)
    var items: [Int] {
        get { _items }                 // 返回一个副本引用（与 _items 共享存储，引用计数 +1）
        set { _items = newValue }
    }
}
let s2 = Store2()
s2.items.append(1)
// 执行过程：get 得到临时数组（与 _items 共享）→ append 时发现不唯一 → 复制 10 万个元素 → set 写回
```
解决：计算属性提供 `_modify` 协程访问器（非公开特性，标准库大量使用），或者直接提供修改方法（`func appendItem(_:)`），或者使用存储属性。

### 3.2 字典中的值原地修改
```swift
var groups: [String: [Int]] = ["a": Array(0..<100_000)]

// ❌ 可能触发复制：先取出一份（与字典中共享）→ 修改时不唯一 → 复制 → 写回
var list = groups["a"]!
list.append(1)
groups["a"] = list

// ✅ 原地修改：带默认值的下标支持 modify 访问
groups["a", default: []].append(1)

// ✅ 也是原地修改（可选链写法）
groups["a"]?.append(1)
```

### 3.3 在持有旧副本时修改
```swift
var arr = Array(0..<1_000_000)
let snapshot = arr          // 例如为了撤销功能保存了快照
arr[0] = 1                  // 触发一次完整复制（这是 COW 的预期行为，但要意识到成本）
```

### 3.4 闭包捕获导致共享
```swift
var data = Array(0..<1_000_000)
let closure = { [data] in print(data.count) }   // 捕获列表复制了引用（共享存储）
data.append(1)                                   // 触发复制
```

---

## 4. COW 与线程安全

COW 解决的是**拷贝性能**，不解决并发问题：
- 多个线程各自持有**自己的变量**（即使共享存储）并修改：安全。`isKnownUniquelyReferenced` + 复制的过程只影响本线程变量。
- 多个线程读写**同一个变量**：不安全，是数据竞争，可能崩溃。

### 示例 4：并发修改同一个数组
```swift
var shared = [Int]()
DispatchQueue.concurrentPerform(iterations: 1000) { i in
    shared.append(i)          // ❌ 数据竞争：可能崩溃（malloc 错误、索引越界）或丢失元素
}
print(shared.count)           // 不确定，往往小于 1000
```
Swift 6 语言模式下，这段代码在编译期就会报错（`@Sendable` 闭包捕获并修改了可变变量）。修复：加锁（`Mutex`、`NSLock`）、串行队列、actor，或者每个任务产生结果后再合并。

### 示例 5：各自持有副本是安全的
```swift
let base = Array(0..<1000)
DispatchQueue.concurrentPerform(iterations: 4) { i in
    var local = base          // 每个线程自己的变量（共享存储）
    local.append(i)           // 各自复制，互不影响 ✅
}
```

---

## 5. 集合的性能要点

### 5.1 数组扩容
数组容量不足时会分配更大的存储（通常翻倍）并拷贝已有元素。已知大小时提前 `reserveCapacity`：
```swift
var result: [Int] = []
result.reserveCapacity(10_000)          // 避免多次扩容和拷贝
for i in 0..<10_000 { result.append(i) }

var arr: [Int] = []
var lastCapacity = -1
for i in 0..<100 {
    arr.append(i)
    if arr.capacity != lastCapacity { print("count \(arr.count) → capacity \(arr.capacity)"); lastCapacity = arr.capacity }
}
// 输出类似：1→1、2→2、3→4、5→8、9→16、17→32、33→64、65→128（具体增长策略以标准库实现为准）
```

### 5.2 ContiguousArray
`Array` 在 Apple 平台上需要兼容 NSArray 桥接，元素是类类型时存储可能是 NSArray；`ContiguousArray` 保证元素连续存储、不做桥接，在元素为类类型或性能关键场景下更快。

### 5.3 lazy 集合操作
```swift
let first = (1...1_000_000)
    .lazy                       // 不创建中间数组
    .map { $0 * 2 }
    .filter { $0 % 3 == 0 }
    .first                      // 找到第一个就停止
```
不加 `lazy` 时，map 和 filter 会各创建一个一百万元素的中间数组。

### 5.4 Dictionary 与 Set
- 基于开放寻址的哈希表，也是 COW。
- 元素需要 `Hashable`；自定义 `hash(into:)` 只组合参与 `==` 比较的字段。
- 预估大小：`Dictionary(minimumCapacity:)`、`reserveCapacity`。
- 分组：`Dictionary(grouping: users, by: \.department)`。

---

## 6. 常见坑
1. 自定义结构体中持有大数据的类引用，没有实现 COW → 假值语义或共享修改。
2. `isKnownUniquelyReferenced` 的参数不是 `inout` 变量 → 永远返回 false，每次都复制。
3. 通过计算属性、先取出再写回的方式修改大集合 → 每次复制（第 3 节）。
4. 以为 COW 能保证并发安全（示例 4）。
5. 频繁 append 大量元素不预留容量。
6. 链式高阶函数处理大数据时产生多个中间数组。

## 7. 高频问法
- 什么是写时复制？标准库哪些类型实现了 COW？
- 如何验证数组是否发生了复制？
- 如何为自定义类型实现 COW？`isKnownUniquelyReferenced` 为什么参数是 inout？
- 什么写法会意外触发复制？字典中的数组如何原地修改？
- COW 能保证线程安全吗？
- `Array` 和 `ContiguousArray` 的区别？

## 8. 结合项目
- 掌上大学 IM 消息列表、商城商品列表的数据源通常是 `[Model]`，放在 ViewModel（class）的属性中：直接 `self.messages.append(...)` 是原地修改；但如果把数组暴露为计算属性或经过 Rx 的 `BehaviorRelay`（`relay.value` 取出副本 → 修改 → `accept` 写回），每次都会复制整个数组——消息量大时要注意，可以批量修改后再 accept 一次。
- 多线程处理消息（后台解析、主线程刷新）时，不要让多个线程同时修改同一个数组变量，应在后台生成新数组、在主线程整体替换。
