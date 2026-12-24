import Foundation
var pass = 0, fail = 0
func eq<T: Equatable>(_ a: T, _ b: T, _ n: String) { if a == b { pass += 1 } else { fail += 1; print("❌ \(n): got \(a), want \(b)") } }

// ===== 动态规划 =====
// 1 爬楼梯（滚动变量，O(1) 空间）
func climbStairs(_ n: Int) -> Int {
    guard n > 2 else { return max(n, 1) }
    var a = 1, b = 2
    for _ in 3...n { (a, b) = (b, a + b) }
    return b
}
eq(climbStairs(3), 3, "climbStairs"); eq(climbStairs(10), 89, "climbStairs2")

// 2 打家劫舍
func rob(_ nums: [Int]) -> Int {
    var prev = 0, cur = 0
    for v in nums { (prev, cur) = (cur, max(cur, prev + v)) }
    return cur
}
eq(rob([1,2,3,1]), 4, "rob"); eq(rob([2,7,9,3,1]), 12, "rob2")

// 3 买卖股票的最佳时机（只交易一次）
func maxProfit(_ prices: [Int]) -> Int {
    var lowest = Int.max, best = 0
    for p in prices { lowest = min(lowest, p); best = max(best, p - lowest) }
    return best
}
eq(maxProfit([7,1,5,3,6,4]), 5, "maxProfit")

// 3b 买卖股票 II（可多次交易）
func maxProfitII(_ prices: [Int]) -> Int {
    var total = 0
    for i in 1..<prices.count where prices[i] > prices[i-1] { total += prices[i] - prices[i-1] }
    return total
}
eq(maxProfitII([7,1,5,3,6,4]), 7, "maxProfitII")

// 4 不同路径
func uniquePaths(_ m: Int, _ n: Int) -> Int {
    var row = [Int](repeating: 1, count: n)
    for _ in 1..<m { for j in 1..<n { row[j] += row[j-1] } }
    return row[n-1]
}
eq(uniquePaths(3, 7), 28, "uniquePaths")

// 5 零钱兑换（完全背包，求最少个数）
func coinChange(_ coins: [Int], _ amount: Int) -> Int {
    guard amount > 0 else { return 0 }
    var dp = [Int](repeating: amount + 1, count: amount + 1)
    dp[0] = 0
    for i in 1...amount {
        for c in coins where c <= i { dp[i] = min(dp[i], dp[i - c] + 1) }
    }
    return dp[amount] > amount ? -1 : dp[amount]
}
eq(coinChange([1,2,5], 11), 3, "coinChange")
eq(coinChange([2], 3), -1, "coinChange2")

// 6 最长递增子序列（贪心 + 二分，O(n log n)）
func lengthOfLIS(_ nums: [Int]) -> Int {
    var tails = [Int]()
    for v in nums {
        var lo = 0, hi = tails.count
        while lo < hi { let m = lo + (hi - lo) / 2; if tails[m] < v { lo = m + 1 } else { hi = m } }
        if lo == tails.count { tails.append(v) } else { tails[lo] = v }
    }
    return tails.count
}
eq(lengthOfLIS([10,9,2,5,3,7,101,18]), 4, "lengthOfLIS")

// 7 最长公共子序列（滚动一维数组）
func longestCommonSubsequence(_ text1: String, _ text2: String) -> Int {
    let a = Array(text1), b = Array(text2)
    guard !a.isEmpty, !b.isEmpty else { return 0 }
    var dp = [Int](repeating: 0, count: b.count + 1)
    for i in 1...a.count {
        var prevDiag = 0
        for j in 1...b.count {
            let tmp = dp[j]
            dp[j] = a[i-1] == b[j-1] ? prevDiag + 1 : max(dp[j], dp[j-1])
            prevDiag = tmp
        }
    }
    return dp[b.count]
}
eq(longestCommonSubsequence("abcde", "ace"), 3, "lcs")

// 8 编辑距离
func minDistance(_ word1: String, _ word2: String) -> Int {
    let a = Array(word1), b = Array(word2)
    guard !a.isEmpty else { return b.count }
    guard !b.isEmpty else { return a.count }
    var dp = Array(0...b.count)
    for i in 1...a.count {
        var prevDiag = dp[0]
        dp[0] = i
        for j in 1...b.count {
            let tmp = dp[j]
            dp[j] = a[i-1] == b[j-1] ? prevDiag : 1 + min(prevDiag, dp[j], dp[j-1])
            prevDiag = tmp
        }
    }
    return dp[b.count]
}
eq(minDistance("horse", "ros"), 3, "editDistance")
eq(minDistance("intention", "execution"), 5, "editDistance2")

// 9 分割等和子集（01 背包）
func canPartition(_ nums: [Int]) -> Bool {
    let total = nums.reduce(0, +)
    guard total % 2 == 0 else { return false }
    let target = total / 2
    var dp = [Bool](repeating: false, count: target + 1)
    dp[0] = true
    for v in nums {
        guard v <= target else { continue }
        for j in stride(from: target, through: v, by: -1) where dp[j - v] { dp[j] = true }
    }
    return dp[target]
}
eq(canPartition([1,5,11,5]), true, "canPartition")
eq(canPartition([1,2,3,5]), false, "canPartition2")

// ===== 设计题 =====
// 10 LRU 缓存（哈希 + 双向链表，get/put 均 O(1)）
final class LRUCache {
    private final class Node {
        let key: Int
        var value: Int
        var next: Node?
        weak var prev: Node?        // Swift 里必须一侧 weak，否则双向链表循环引用泄漏
        init(_ key: Int, _ value: Int) { self.key = key; self.value = value }
    }
    private let capacity: Int
    private var map = [Int: Node]()
    private let head = Node(0, 0)   // 哨兵，省掉大量边界判断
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
        remove(node); addToFront(node)
        return node.value
    }
    func put(_ key: Int, _ value: Int) {
        if let node = map[key] {
            node.value = value
            remove(node); addToFront(node)
            return
        }
        if map.count == capacity, let lru = tail.prev, lru !== head {
            map[lru.key] = nil
            remove(lru)
        }
        let node = Node(key, value)
        map[key] = node
        addToFront(node)
    }
}
let lru = LRUCache(2)
lru.put(1, 1); lru.put(2, 2)
eq(lru.get(1), 1, "lru get1")
lru.put(3, 3)                       // 淘汰 key 2
eq(lru.get(2), -1, "lru evict2")
lru.put(4, 4)                       // 淘汰 key 1
eq(lru.get(1), -1, "lru evict1")
eq(lru.get(3), 3, "lru get3")
eq(lru.get(4), 4, "lru get4")

// 11 前缀树 Trie（对应路由匹配）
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
        for c in s { guard let next = cur.children[c] else { return nil }; cur = next }
        return cur
    }
    func search(_ word: String) -> Bool { find(word)?.isEnd ?? false }
    func startsWith(_ prefix: String) -> Bool { find(prefix) != nil }
}
let trie = Trie(); trie.insert("apple")
eq(trie.search("apple"), true, "trie search")
eq(trie.search("app"), false, "trie search2")
eq(trie.startsWith("app"), true, "trie prefix")

// ===== iOS 开发里真会遇到的 =====
// 12 版本号比较（灰度、强更判断）
func compareVersion(_ v1: String, _ v2: String) -> Int {
    let a = v1.split(separator: ".").map { Int($0) ?? 0 }
    let b = v2.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(a.count, b.count) {
        let x = i < a.count ? a[i] : 0
        let y = i < b.count ? b[i] : 0
        if x != y { return x < y ? -1 : 1 }
    }
    return 0
}
eq(compareVersion("1.2.10", "1.2.9"), 1, "compareVersion")   // 字符串直接比会错
eq(compareVersion("1.01", "1.001"), 0, "compareVersion2")
eq(compareVersion("1.0", "1.0.0"), 0, "compareVersion3")

// 13 数组去重且保持原顺序（Set 会丢顺序）
func dedup<T: Hashable>(_ a: [T]) -> [T] {
    var seen = Set<T>()
    return a.filter { seen.insert($0).inserted }
}
eq(dedup([3,1,3,2,1,4]), [3,1,2,4], "dedup")

// 14 扁平化嵌套数组（解析多层 JSON 时常用）
func flatten(_ a: [Any]) -> [Any] {
    var res = [Any]()
    for e in a {
        if let sub = e as? [Any] { res.append(contentsOf: flatten(sub)) } else { res.append(e) }
    }
    return res
}
eq(flatten([1, [2, [3, [4]], 5]]) as! [Int], [1,2,3,4,5], "flatten")

// 15 最长有效括号（栈存下标）
func longestValidParentheses(_ s: String) -> Int {
    let a = Array(s); var stack = [-1], best = 0
    for (i, c) in a.enumerated() {
        if c == "(" { stack.append(i) }
        else {
            stack.removeLast()
            if stack.isEmpty { stack.append(i) } else { best = max(best, i - stack.last!) }
        }
    }
    return best
}
eq(longestValidParentheses(")()())"), 4, "longestValidParens")

print("batch4: pass \(pass), fail \(fail)")
