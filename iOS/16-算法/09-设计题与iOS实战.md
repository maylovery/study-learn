# 09 设计题与 iOS 实战

> 6 题。**LRU 是 iOS 面试出现频率最高的一道算法题**，因为它直接对应图片缓存、`NSCache`、磁盘缓存淘汰。
> 后面几道是实际开发里真会写的，讲的时候可以带上项目场景，比纯刷题更有说服力。

---

## 1. LRU 缓存 ⭐⭐⭐ 必考

`get` 和 `put` 都要 O(1)，容量满时淘汰最久未使用的。

**思路**：**哈希表 + 双向链表**。
- 哈希表：O(1) 定位节点
- 双向链表：O(1) 移动节点到头部、O(1) 删除尾部
- **头部 = 最近使用，尾部 = 最久未使用**

为什么必须是**双向**链表：删除节点时需要修改它前驱的 `next`，单向链表拿不到前驱（除非再遍历一次，那就是 O(n)）。

```swift
final class LRUCache {
    private final class Node {
        let key: Int
        var value: Int
        var next: Node?
        weak var prev: Node?        // ⭐ Swift 里必须一侧 weak，否则双向链表循环引用泄漏
        init(_ key: Int, _ value: Int) { self.key = key; self.value = value }
    }

    private let capacity: Int
    private var map = [Int: Node]()
    private let head = Node(0, 0)   // 哨兵节点，省掉大量 nil 判断
    private let tail = Node(0, 0)

    init(_ capacity: Int) {
        self.capacity = capacity
        head.next = tail
        tail.prev = head
    }

    private func remove(_ node: Node) {
        node.prev?.next = node.next
        node.next?.prev = node.prev
        node.next = nil; node.prev = nil
    }

    private func addToFront(_ node: Node) {
        node.next = head.next
        node.prev = head
        head.next?.prev = node
        head.next = node
    }

    func get(_ key: Int) -> Int {
        guard let node = map[key] else { return -1 }
        remove(node); addToFront(node)          // 命中就提到最前
        return node.value
    }

    func put(_ key: Int, _ value: Int) {
        if let node = map[key] {                // 已存在：更新值并提前
            node.value = value
            remove(node); addToFront(node)
            return
        }
        if map.count == capacity, let lru = tail.prev, lru !== head {
            map[lru.key] = nil                  // ⭐ 所以 Node 要存 key
            remove(lru)
        }
        let node = Node(key, value)
        map[key] = node
        addToFront(node)
    }
}
```

实测：

```
let lru = LRUCache(2)
lru.put(1, 1); lru.put(2, 2)
lru.get(1)      // 1      此时顺序：1 -> 2
lru.put(3, 3)   // 淘汰 key 2
lru.get(2)      // -1
lru.put(4, 4)   // 淘汰 key 1
lru.get(1)      // -1
lru.get(3)      // 3
lru.get(4)      // 4
```

`get`/`put` 均 O(1)，空间 O(capacity)。

### 三个必答的追问

**① 为什么 Node 里要存 key？**
淘汰时拿到的是尾部**节点**，需要用它的 key 去哈希表里删除对应条目。不存 key 就找不到该删哪个。

**② Swift 里这个实现有内存问题吗？** ⭐ iOS 面试专属考点
有 —— **双向链表的 `prev` 和 `next` 互相强引用会形成循环引用，整条链表都释放不掉**。解法是一侧用 `weak`（这里 `prev` 用 weak）。节点由哈希表和 `next` 链条持有，不会被提前释放。

> 另一种做法是在 `deinit` 或清空时手动断开所有 `next`。但 `weak prev` 更简洁，而且**说出这一点基本就过了这道题**。

**③ 和 `NSCache` 有什么区别？**
- `NSCache` 是线程安全的，且**会在内存压力下自动清理**（响应系统 memory warning）
- `NSCache` 的淘汰策略**不保证是严格 LRU**，由系统决定
- `NSCache` 的 key 不要求 `Hashable`（用 `NSCopying`）
- 自己实现 LRU 是为了**淘汰策略可控**；线程安全需要自己加锁

**④ 怎么做成线程安全？**
用 `NSLock` 或 `os_unfair_lock` 包住 `get`/`put`；或者整个缓存做成 `actor`。**但要注意** actor 会让所有调用方变成 `async`，对被大量同步调用的缓存不一定合适 —— 这个取舍详见 [03-多线程与并发/详解/01-Actor.md](../03-多线程与并发/详解/01-Actor.md)。

**⑤ LFU 呢？**
按访问**频次**淘汰。实现是"频次 → 双向链表"的哈希表 + 维护最小频次，比 LRU 复杂一档。**面试一般只要求讲清思路。**

---

## 2. 实现 Trie（前缀树）

支持 `insert`、`search`、`startsWith`。

**思路**：每个节点持有"字符 → 子节点"的映射 + 一个 `isEnd` 标记。

```swift
final class Trie {
    private final class Node {
        var children = [Character: Node]()
        var isEnd = false
    }
    private let root = Node()

    init() {}

    func insert(_ word: String) {
        var cur = root
        for c in word {
            if cur.children[c] == nil { cur.children[c] = Node() }
            cur = cur.children[c]!
        }
        cur.isEnd = true
    }

    private func find(_ s: String) -> Node? {
        var cur = root
        for c in s {
            guard let next = cur.children[c] else { return nil }
            cur = next
        }
        return cur
    }

    func search(_ word: String) -> Bool { find(word)?.isEnd ?? false }
    func startsWith(_ prefix: String) -> Bool { find(prefix) != nil }
}
// insert("apple") -> search("apple") = true, search("app") = false, startsWith("app") = true
```

时间：插入/查询都是 O(L)（L 为串长），空间 O(节点总数)。

**关键点**：`isEnd` 用来区分"apple 是一个完整的词"和"app 只是前缀"。没有它 `search("app")` 会错误返回 true。

### 结合项目讲（这题有天然的加分点）

> **我们的路由就是用前缀树实现的**。把注册的 URL 按 path 段拆开建树（`/store/goods/detail` → `store` → `goods` → `detail`），匹配时逐段下降。相比字典存全路径的好处是**支持前缀匹配和通配段**（比如 `/user/:id` 这种动态段可以作为一个特殊子节点）。

详细内容见 [常问/高频难答题.md 第 01 题](../常问/高频难答题.md)。**这是把算法题和项目经验连起来讲的最佳例子**，比单纯写出 Trie 分量重得多。

---

## 3. 版本号比较

判断 `"1.2.10"` 和 `"1.2.9"` 哪个更新。灰度下发、强制更新判断都要用。

**思路**：按 `.` 分段，**逐段转成整数比较**。缺失的段补 0。

```swift
/// 返回 -1: v1 < v2, 0: 相等, 1: v1 > v2
func compareVersion(_ v1: String, _ v2: String) -> Int {
    let a = v1.split(separator: ".").map { Int($0) ?? 0 }
    let b = v2.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(a.count, b.count) {
        let x = i < a.count ? a[i] : 0      // 缺失段补 0
        let y = i < b.count ? b[i] : 0
        if x != y { return x < y ? -1 : 1 }
    }
    return 0
}
// compareVersion("1.2.10", "1.2.9")  ->  1   ⚠️ 字符串直接比会得到相反结果
// compareVersion("1.01", "1.001")    ->  0   前导零要按数字处理
// compareVersion("1.0", "1.0.0")     ->  0   位数不同但相等
```

时间 O(n)，空间 O(n)。

**这题的价值在于三个坑**，都是线上真出过问题的：

1. **`"1.2.10" < "1.2.9"` 如果按字符串比较** —— 因为 `'1' < '9'`。**直接用 `<` 比较版本号字符串是线上事故的经典来源**
2. **`"1.01"` 和 `"1.001"` 应该相等** —— 必须转整数，不能比字符串
3. **`"1.0"` 和 `"1.0.0"` 应该相等** —— 缺失段要补 0，不能按长度判定

> **不要自己手写系统比较**：如果只是比较两个版本字符串，`v1.compare(v2, options: .numeric)` 就能正确处理。手写的价值在于**需要自定义规则时**（比如带 `-beta` 后缀、或者只比较前两段）。面试时主动说出系统 API 的存在，再说明为什么这里要手写，是很好的工程判断体现。

---

## 4. 数组去重且保持原顺序

```swift
func dedup<T: Hashable>(_ a: [T]) -> [T] {
    var seen = Set<T>()
    return a.filter { seen.insert($0).inserted }   // insert 返回 (inserted: Bool, memberAfterInsert: T)
}
// dedup([3,1,3,2,1,4]) -> [3,1,2,4]
```

时间 O(n)，空间 O(n)。

**关键点**：
- **`Array(Set(a))` 会丢失顺序**，这是最常见的错误做法。列表数据去重用它会导致 UI 顺序乱跳
- `Set.insert` 的返回值 `inserted` 直接告诉你是不是第一次出现，**一行搞定**，不用先 `contains` 再 `insert`（那是两次哈希）

**追问**：按对象的某个属性去重？→ 泛型加个 `keyPath`：

```swift
extension Array {
    func dedup<K: Hashable>(by key: (Element) -> K) -> [Element] {
        var seen = Set<K>()
        return filter { seen.insert(key($0)).inserted }
    }
}
// goods.dedup { $0.id }
```

---

## 5. 扁平化嵌套结构

解析多层嵌套 JSON、处理树形分类数据时常用。

```swift
func flatten(_ a: [Any]) -> [Any] {
    var res = [Any]()
    for e in a {
        if let sub = e as? [Any] {
            res.append(contentsOf: flatten(sub))   // 递归展开
        } else {
            res.append(e)
        }
    }
    return res
}
// flatten([1, [2, [3, [4]], 5]]) -> [1,2,3,4,5]
```

时间 O(n)（n 为所有叶子节点数），空间 O(深度)。

**追问**：
- **限制展开层数？** → 加个 `depth` 参数，到 0 就不再递归
- **嵌套很深会栈溢出？** → 改成显式栈的迭代版本
- **实际项目里的对应场景？** → 多级分类树拍平成一维列表给 `UITableView`、把嵌套的楼层数据拍平成 cell 数组。**这个联系可以主动讲**

---

## 6. 最长有效括号

给含 `(` 和 `)` 的字符串，求最长有效括号子串的长度。

**思路**：**栈里存下标**，栈底放一个 `-1` 作为"上一个不匹配位置"的哨兵。

```swift
func longestValidParentheses(_ s: String) -> Int {
    let a = Array(s)
    var stack = [-1]                      // 哨兵：上一个无法匹配的位置
    var best = 0
    for (i, c) in a.enumerated() {
        if c == "(" {
            stack.append(i)
        } else {
            stack.removeLast()
            if stack.isEmpty {
                stack.append(i)           // 这个 ) 无法匹配，成为新的分界点
            } else {
                best = max(best, i - stack.last!)   // 当前位置到分界点的距离
            }
        }
    }
    return best
}
// ")()())" -> 4     "(()" -> 2
```

时间 O(n)，空间 O(n)。

**关键点**：
- **栈底的 `-1` 哨兵**是精髓。它让"从头开始就有效"的情况不用特判（`i - (-1) = i + 1` 正好是长度）
- 弹空后要**把当前下标压进去当新分界点**，这是本题最容易漏的一步

**对比 [04-栈与队列](04-栈与队列.md) 第 1 题**：那题只判断有效性（栈存字符），这题要算长度（栈存下标）。**"要算距离就存下标"是栈类题的通用判断。**

---

## 小结：这类题怎么讲才加分

| 题 | 除了写对，还要说什么 |
|---|---|
| **LRU** | `weak prev` 防循环引用、和 `NSCache` 的区别、怎么做线程安全 |
| **Trie** | **我们的路由就是这么实现的**，支持前缀匹配和动态段 |
| **版本号比较** | 字符串直接比是线上事故来源；系统有 `.numeric` 选项，手写是为了自定义规则 |
| **数组去重** | `Array(Set())` 丢顺序会让 UI 顺序乱跳 |
| **扁平化** | 对应多级分类拍平成 cell 数组 |

> 13 年经验的候选人做算法题，**面试官真正在看的是"你会不会把它和工程联系起来"**。同样写对一道 LRU，能顺口说出"这就是图片缓存的淘汰逻辑，不过实际项目里我们用的是 `NSCache`，因为它会响应内存警告"，分量完全不同。
