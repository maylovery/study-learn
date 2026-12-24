# 算法（Swift 实现）

> iOS 面试常考的算法题，按题型分类。每题包含：题目 → 思路 → Swift 代码 → 复杂度 → 关键点/追问。
> **所有代码都在 Swift 6.4 上实测通过**（121 条断言，0 失败），可直接拷进 Playground 跑。

| # | 文档 | 题数 | 覆盖 |
|---|---|---:|---|
| 01 | [数组与双指针](01-数组与双指针.md) | 14 | 两数之和、三数之和、接雨水、盛水容器、最大子数组和、除自身乘积、荷兰国旗、螺旋矩阵、旋转图像 |
| 02 | [滑动窗口与字符串](02-滑动窗口与字符串.md) | 9 | 无重复最长子串、最小覆盖子串、最短子数组、异位词、最长回文子串、大数相加、异位词分组 |
| 03 | [链表](03-链表.md) | 11 | 反转、判环与入环点、合并、倒数第 N 个、两数相加、相交、回文、K 个一组、排序、合并 K 个 |
| 04 | [栈与队列](04-栈与队列.md) | 6 | 有效括号、最小栈、单调栈（每日温度、柱状图最大矩形）、单调队列（滑动窗口最大值）、栈实现队列 |
| 05 | [二叉树](05-二叉树.md) | 13 | 三种遍历的递归与迭代、层序、深度、对称、翻转、验证 BST、LCA、右视图、路径和、最大路径和、前中序建树、第 K 小 |
| 06 | [二分与排序](06-二分与排序.md) | 10 | 标准二分与左边界、搜索范围、旋转数组、平方根、快排、归并、快速选择 TopK、桶排序高频元素 |
| 07 | [回溯与 DFS](07-回溯与DFS.md) | 5 | 全排列、子集、组合总和、括号生成、岛屿数量 |
| 08 | [动态规划](08-动态规划.md) | 10 | 爬楼梯、打家劫舍、股票 I/II、不同路径、零钱兑换、LIS、LCS、编辑距离、分割等和子集 |
| 09 | [设计题与 iOS 实战](09-设计题与iOS实战.md) | 6 | **LRU 缓存**、Trie 前缀树、版本号比较、有序去重、嵌套扁平化、最长有效括号 |

---

## Swift 刷题必知的坑（比题目本身更容易翻车）

### 1. String 不能用整数下标 ⭐ 最高频

```swift
let s = "hello"
// s[0]                      ❌ 编译不过，String.Index 不是 Int
let a = Array(s)             // ✅ 转成 [Character]，O(1) 随机访问
let c = a[0]
```

**所有字符串题第一行都应该是 `let a = Array(s)`。** 直接用 `s.index(s.startIndex, offsetBy: i)` 是 O(n)，套在循环里就变 O(n²)。

纯 ASCII 场景更快的做法是 `Array(s.utf8)`，拿到 `[UInt8]`，做数字转换时省掉 Character 的开销：

```swift
let digits = Array(num.utf8).map { Int($0) - 48 }   // '0' 的 ASCII 是 48
```

### 2. `[Int]` 和 `[Int]()` 是两回事

```swift
var stack = [Int]      // ❌ 这是「类型」本身，不是空数组
var stack = [Int]()    // ✅
var stack: [Int] = []  // ✅
```

而且**多变量同行声明时不能省略初始化**：

```swift
private var stack = [Int], mins = [Int]()   // ❌ 第一个会被当成类型
private var stack = [Int]()                 // ✅ 分两行写
private var mins = [Int]()
```

### 3. `removeFirst()` 是 O(n)，BFS 里会退化

```swift
// ❌ 队列用 removeFirst，整体变 O(n²)
while !queue.isEmpty { let node = queue.removeFirst() }

// ✅ 用下标游标
var head = 0
while head < queue.count { let node = queue[head]; head += 1 }

// ✅ 或者按层整批替换（层序遍历特别适合）
while !queue.isEmpty {
    var next = [TreeNode]()
    for node in queue { /* ... */ }
    queue = next
}
```

### 4. 字典计数用 `default` 下标

```swift
freq[c, default: 0] += 1        // ✅ 一行搞定
// 而不是 if freq[c] == nil { freq[c] = 0 }; freq[c]! += 1
```

### 5. 倒序遍历用 `stride`

```swift
for i in stride(from: n - 1, through: 0, by: -1) { }   // 含 0
for i in stride(from: n - 1, to: -1, by: -1) { }       // 同上，不含 -1
for i in (0..<n).reversed() { }                        // 最简洁
```

**注意**：`for i in n-1...0` 会**运行时崩溃**（Range 要求 lower <= upper）。

### 6. 二分的中点要防溢出

```swift
let mid = lo + (hi - lo) / 2    // ✅
// let mid = (lo + hi) / 2      ⚠️ 大数会溢出；Swift 溢出是直接崩溃，不是回绕
```

Swift 的整数溢出默认 **trap 崩溃**（不像 C 那样静默回绕），所以这个写法在 Swift 里更重要。

### 7. 双向链表必须有一侧 `weak` ⭐ LRU 必考点

```swift
final class Node {
    var next: Node?
    weak var prev: Node?    // ✅ 否则 prev/next 互相强引用，整条链表泄漏
}
```

**这是 Swift 版 LRU 相比 Java/C++ 版本的额外考点**，面试官问「你这个实现有没有内存问题」时就是在等这句。

### 8. `===` 和 `==` 不要混

```swift
if slow === fast { }    // ✅ 判断是不是同一个对象（链表判环、LCA 必须用这个）
if slow == fast { }     // ❌ 除非类型实现了 Equatable，否则编译不过；实现了也是比值
```

### 9. `popLast()` 安全，`removeLast()` 会崩

```swift
while let node = stack.popLast() { }     // ✅ 空了返回 nil
let x = stack.removeLast()               // ⚠️ 空数组直接崩溃
if stack.popLast() != someValue { }      // ✅ 括号匹配这类题很好用
```

### 10. 嵌套函数可以递归，闭包不行

```swift
func solve() {
    func dfs(_ i: Int) { dfs(i + 1) }    // ✅ 嵌套函数能递归调用自己
    let f: (Int) -> Void = { i in f(i) } // ❌ 闭包里引用自己编译不过
    dfs(0)
}
```

回溯题都用**嵌套函数 + 捕获外部 `var`** 的写法，比传一堆参数干净。

---

## 复杂度速查

| 操作 | Array | Dictionary / Set |
|---|---|---|
| 随机访问 | O(1) | — |
| 按 key 查 | — | O(1) 均摊 |
| 尾部追加 / 删除 | O(1) 均摊 | — |
| 头部插入 / 删除 | **O(n)** | — |
| 中间插入 / 删除 | O(n) | — |
| 查找（无序） | O(n) | O(1) |
| `contains` | O(n) | **O(1)** ← 这就是为什么要用 Set |
| `sorted()` | O(n log n) | — |

**递归的空间复杂度别忘了算调用栈**：树的递归是 O(h)，h 是树高，最坏 O(n)。

---

## 白板/面试现场策略

1. **先问清楚边界**：数组会不会空、有没有重复、数值范围、能不能改原数组、要不要考虑 Unicode。**问边界本身就是加分项。**
2. **先说思路再写码**。说清"我用双指针，左右往中间收，每次移动矮的那边"，面试官会提前纠正方向，比写完再推翻省时间。
3. **先给暴力解 + 复杂度，再优化**。"暴力是 O(n²)，用哈希可以降到 O(n)" —— 这句话本身就是在展示分析能力。
4. **写完主动跑一个例子**，口述中间状态。iOS 岗很少要求一次写对，但**能自己发现 bug** 比写对更重要。
5. **主动说复杂度和取舍**：时间、空间、有没有改原数组、能不能进一步优化。
6. **13 年经验被问算法，考的不是难题**。大概率是中等难度 + 能否讲清思路 + 代码风格是否干净。**变量名别用 a/b/c，边界判断别漏，这些比 AC 更能体现工程素养。**

> 对应的工程类高频难答题（Router、组件化颗粒度、包体积、编译、流畅度）在 [常问/高频难答题.md](../常问/高频难答题.md)。
