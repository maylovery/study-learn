# 07 回溯与 DFS

> 5 题。回溯 = **DFS + 状态撤销**。所有回溯题都是同一个骨架，区别只在**剪枝条件**和**去重方式**。
> Swift 写法优势：**嵌套函数 + 捕获外部 `var`**，不用传一堆参数（闭包不能递归引用自己，必须用嵌套函数，见 [README 第 10 条](README.md)）。

---

## 回溯通用骨架

```swift
func solve(_ input: [Int]) -> [[Int]] {
    var res = [[Int]]()
    var path = [Int]()                 // 当前路径

    func backtrack(/* 当前状态 */) {
        if /* 满足结束条件 */ {
            res.append(path)           // Swift 数组是值类型，直接 append 就是快照，不用 copy
            return
        }
        for /* 每个候选 */ {
            if /* 剪枝条件 */ { continue }   // 或 break
            path.append(候选)           // 做选择
            backtrack(/* 新状态 */)
            path.removeLast()          // 撤销选择 ← 回溯的本质
        }
    }
    backtrack()
    return res
}
```

**三个要素**：**路径**（已做的选择）、**候选列表**（还能做什么）、**结束条件**。

> **Swift 的便利**：`res.append(path)` 因为数组是值类型，自动就是深拷贝快照。在 Java/C++ 里必须手动 `new ArrayList<>(path)`，这是 Swift 值语义的实际好处，面试可以顺带提一句。

---

## 1. 全排列

给不含重复数字的数组，返回所有排列。

**思路**：用 `used` 数组标记已选元素。

```swift
func permute(_ nums: [Int]) -> [[Int]] {
    var res = [[Int]](), path = [Int]()
    var used = [Bool](repeating: false, count: nums.count)

    func dfs() {
        if path.count == nums.count { res.append(path); return }
        for i in nums.indices where !used[i] {
            used[i] = true; path.append(nums[i])
            dfs()
            path.removeLast(); used[i] = false      // 两个状态都要撤销
        }
    }
    dfs()
    return res
}
// [1,2,3] -> 6 种排列
```

时间 O(n · n!)，空间 O(n)。

**关键点**：排列问题**每层都从 0 开始遍历**（靠 `used` 排除已选），这是它和组合问题的根本区别。

**追问：有重复数字怎么去重？**（全排列 II）→ 先排序，然后加一句"同层跳过重复"：

```swift
let a = nums.sorted()
// 循环里加：
if i > 0 && a[i] == a[i-1] && !used[i-1] { continue }
```

`!used[i-1]` 的含义是：**前一个相同元素还没被用，说明我们在同一层，会产生重复分支**。这个条件是全排列去重的标准写法。

---

## 2. 子集

返回所有子集（幂集）。

**思路**：**`res.append(path)` 放在函数开头**（每进入一次就是一个合法子集），用 `start` 保证组合不重复。

```swift
func subsets(_ nums: [Int]) -> [[Int]] {
    var res = [[Int]](), path = [Int]()

    func dfs(_ start: Int) {
        res.append(path)                       // 每个节点都是答案，不是只有叶子
        for i in start..<nums.count {
            path.append(nums[i])
            dfs(i + 1)                         // i+1：每个元素最多选一次
            path.removeLast()
        }
    }
    dfs(0)
    return res
}
// [1,2,3] -> 8 个子集（含空集）
```

时间 O(n · 2ⁿ)，空间 O(n)。

**关键点**：
- **`start` 参数是组合类问题的标志**，它保证了 `[1,2]` 和 `[2,1]` 只出现一次
- **收集答案的位置决定题型**：放开头 = 所有子集；放 `path.count == k` 判断里 = 组合

**追问**：另一种解法？→ **位运算**。`n` 个元素有 `2ⁿ` 个子集，用 `0..<(1<<n)` 的每个二进制位表示"选不选"：

```swift
for mask in 0..<(1 << nums.count) {
    var sub = [Int]()
    for i in nums.indices where mask & (1 << i) != 0 { sub.append(nums[i]) }
    res.append(sub)
}
```

---

## 3. 组合总和

候选数组无重复，**每个数可以选无限次**，求和为 target 的所有组合。

```swift
func combinationSum(_ candidates: [Int], _ target: Int) -> [[Int]] {
    let a = candidates.sorted()                // 排序才能用 break 剪枝
    var res = [[Int]](), path = [Int]()

    func dfs(_ start: Int, _ rest: Int) {
        if rest == 0 { res.append(path); return }
        for i in start..<a.count {
            if a[i] > rest { break }           // 排序后，后面只会更大，直接 break
            path.append(a[i])
            dfs(i, rest - a[i])                // 注意是 i 不是 i+1：可以重复选自己
            path.removeLast()
        }
    }
    dfs(0, target)
    return res
}
// [2,3,6,7], target=7 -> [[2,2,3],[7]]
```

时间 O(n^(target/min))，空间 O(target/min)。

**关键点**：
1. **`dfs(i)` 而不是 `dfs(i + 1)`** —— 这一个字符决定了"能否重复选同一个数"
2. **`break` 而不是 `continue`** —— 排序后当前数已经超了，后面的更超，整层都不用试了。这是重要的剪枝

**追问：组合总和 II**（候选有重复，每个数只能用一次）→ 两处改动：`dfs(i + 1)`，并加同层去重 `if i > start && a[i] == a[i-1] { continue }`。

> 注意这里是 **`i > start`** 而不是 `i > 0` —— 只跳过"同一层"的重复，不影响"不同层选到相同值"。

---

## 4. 括号生成

生成 n 对括号的所有有效组合。

**思路**：不用生成后再验证。**在生成过程中就保证有效** —— 左括号不超过 n，右括号不超过已用的左括号数。

```swift
func generateParenthesis(_ n: Int) -> [String] {
    var res = [String](), path = [Character]()

    func dfs(_ open: Int, _ close: Int) {
        if path.count == 2 * n { res.append(String(path)); return }
        if open < n {                          // 还能放左括号
            path.append("("); dfs(open + 1, close); path.removeLast()
        }
        if close < open {                      // 右括号数必须小于左括号数
            path.append(")"); dfs(open, close + 1); path.removeLast()
        }
    }
    dfs(0, 0)
    return res
}
// n=3 -> 5 种：((())) (()()) (())() ()(()) ()()()
```

时间 O(4ⁿ / √n)（卡特兰数），空间 O(n)。

**关键点**：`close < open` 是本题唯一的约束，它天然保证了"任意前缀中右括号不多于左括号"—— 这正是括号有效的充要条件。**生成时剪枝远优于生成后过滤**，这个思路值得强调。

---

## 5. 岛屿数量

二维网格中 `"1"` 是陆地、`"0"` 是水，求岛屿数量。

**思路**：**DFS 沉岛**。扫到陆地就计数 +1，然后把整块连通的陆地全部改成水（避免重复计数）。

```swift
func numIslands(_ grid: [[Character]]) -> Int {
    var g = grid, count = 0
    let rows = g.count, cols = g[0].count

    func sink(_ r: Int, _ c: Int) {
        guard r >= 0, r < rows, c >= 0, c < cols, g[r][c] == "1" else { return }
        g[r][c] = "0"                          // 标记已访问，就地改而不用额外 visited 数组
        sink(r + 1, c); sink(r - 1, c)
        sink(r, c + 1); sink(r, c - 1)
    }

    for r in 0..<rows {
        for c in 0..<cols where g[r][c] == "1" {
            count += 1
            sink(r, c)
        }
    }
    return count
}
// [["1","1","0","0","0"],
//  ["1","1","0","0","0"],
//  ["0","0","1","0","0"],
//  ["0","0","0","1","1"]]  -> 3
```

时间 O(m·n)，空间 O(m·n)（最坏递归深度，全是陆地时）。

**关键点**：
- **把边界检查放进递归函数开头**（用 `guard` 一次判完），比在调用处判四次干净得多 —— 这是代码风格分
- **就地改 `"1"` 为 `"0"`** 省掉 `visited` 数组。但要注意这**修改了输入**，工程上应该说明或者拷贝一份（这里 `var g = grid` 已经是拷贝，因为 Swift 数组是值类型）

**追问**：
- **网格很大会栈溢出怎么办？** → 改用 BFS + 显式队列，或者并查集
- **不能修改输入？** → 用 `visited` 二维布尔数组
- **求最大岛屿面积？** → `sink` 改成有返回值，返回 `1 + 四个方向的和`
- **这类题还有哪些变形？** → 被围绕的区域、太平洋大西洋水流、腐烂的橘子（BFS 多源扩散）

---

## 小结：怎么快速判断用哪种

| 特征 | 用什么 | 关键参数 |
|---|---|---|
| 求**排列**（顺序有意义） | 回溯 + `used` 数组 | 每层从 0 开始 |
| 求**组合/子集**（顺序无意义） | 回溯 + `start` 参数 | `dfs(i + 1)` |
| 元素**可重复选** | 回溯 + `start` | `dfs(i)` |
| 候选**有重复值**要去重 | 先排序 + 同层跳过 | `i > start && a[i] == a[i-1]` |
| **网格连通块** | DFS 沉岛 / BFS | 就地标记 |
| **最短路径/层级** | **BFS**（不是 DFS） | 队列 + 层计数 |
