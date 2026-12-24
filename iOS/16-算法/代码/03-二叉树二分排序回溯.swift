import Foundation
var pass = 0, fail = 0
func eq<T: Equatable>(_ a: T, _ b: T, _ n: String) { if a == b { pass += 1 } else { fail += 1; print("❌ \(n): got \(a), want \(b)") } }

final class TreeNode {
    var val: Int; var left: TreeNode?; var right: TreeNode?
    init(_ val: Int, _ left: TreeNode? = nil, _ right: TreeNode? = nil) { self.val = val; self.left = left; self.right = right }
}
// 按层序数组建树，nil 用 Int?.none
func buildTree(_ a: [Int?]) -> TreeNode? {
    guard !a.isEmpty, let rv = a[0] else { return nil }
    let root = TreeNode(rv)
    var queue = [root], i = 1
    while i < a.count && !queue.isEmpty {
        let node = queue.removeFirst()
        if i < a.count { if let v = a[i] { node.left = TreeNode(v); queue.append(node.left!) }; i += 1 }
        if i < a.count { if let v = a[i] { node.right = TreeNode(v); queue.append(node.right!) }; i += 1 }
    }
    return root
}

// 1 中序遍历（递归 + 迭代）
func inorderTraversal(_ root: TreeNode?) -> [Int] {
    var res = [Int]()
    func dfs(_ n: TreeNode?) { guard let n else { return }; dfs(n.left); res.append(n.val); dfs(n.right) }
    dfs(root); return res
}
func inorderIterative(_ root: TreeNode?) -> [Int] {
    var res = [Int](), stack = [TreeNode](), cur = root
    while cur != nil || !stack.isEmpty {
        while let c = cur { stack.append(c); cur = c.left }
        let node = stack.removeLast()
        res.append(node.val)
        cur = node.right
    }
    return res
}
let t1 = buildTree([1, nil, 2, 3])
eq(inorderTraversal(t1), [1,3,2], "inorder")
eq(inorderIterative(t1), [1,3,2], "inorderIter")

// 2 前序 / 后序（迭代）
func preorderIterative(_ root: TreeNode?) -> [Int] {
    guard let root else { return [] }
    var res = [Int](), stack = [root]
    while let node = stack.popLast() {
        res.append(node.val)
        if let r = node.right { stack.append(r) }
        if let l = node.left { stack.append(l) }
    }
    return res
}
func postorderIterative(_ root: TreeNode?) -> [Int] {
    guard let root else { return [] }
    var res = [Int](), stack = [root]
    while let node = stack.popLast() {
        res.append(node.val)
        if let l = node.left { stack.append(l) }
        if let r = node.right { stack.append(r) }
    }
    return res.reversed()
}
let t2 = buildTree([1,2,3,4,5,6,7])
eq(preorderIterative(t2), [1,2,4,5,3,6,7], "preorderIter")
eq(postorderIterative(t2), [4,5,2,6,7,3,1], "postorderIter")

// 3 层序遍历
func levelOrder(_ root: TreeNode?) -> [[Int]] {
    guard let root else { return [] }
    var res = [[Int]](), queue = [root]
    while !queue.isEmpty {
        var level = [Int](), next = [TreeNode]()
        for node in queue {
            level.append(node.val)
            if let l = node.left { next.append(l) }
            if let r = node.right { next.append(r) }
        }
        res.append(level); queue = next
    }
    return res
}
eq(levelOrder(t2), [[1],[2,3],[4,5,6,7]], "levelOrder")

// 4 最大深度
func maxDepth(_ root: TreeNode?) -> Int {
    guard let root else { return 0 }
    return 1 + max(maxDepth(root.left), maxDepth(root.right))
}
eq(maxDepth(t2), 3, "maxDepth")

// 5 对称二叉树
func isSymmetric(_ root: TreeNode?) -> Bool {
    func same(_ a: TreeNode?, _ b: TreeNode?) -> Bool {
        if a == nil && b == nil { return true }
        guard let a, let b, a.val == b.val else { return false }
        return same(a.left, b.right) && same(a.right, b.left)
    }
    return same(root?.left, root?.right)
}
eq(isSymmetric(buildTree([1,2,2,3,4,4,3])), true, "isSymmetric")
eq(isSymmetric(buildTree([1,2,2,nil,3,nil,3])), false, "isSymmetric2")

// 6 翻转二叉树
func invertTree(_ root: TreeNode?) -> TreeNode? {
    guard let root else { return nil }
    let l = invertTree(root.left)
    root.left = invertTree(root.right)
    root.right = l
    return root
}
eq(levelOrder(invertTree(buildTree([4,2,7,1,3,6,9]))), [[4],[7,2],[9,6,3,1]], "invertTree")

// 7 验证二叉搜索树
func isValidBST(_ root: TreeNode?) -> Bool {
    func check(_ n: TreeNode?, _ lo: Int?, _ hi: Int?) -> Bool {
        guard let n else { return true }
        if let lo, n.val <= lo { return false }
        if let hi, n.val >= hi { return false }
        return check(n.left, lo, n.val) && check(n.right, n.val, hi)
    }
    return check(root, nil, nil)
}
eq(isValidBST(buildTree([2,1,3])), true, "isValidBST")
eq(isValidBST(buildTree([5,1,4,nil,nil,3,6])), false, "isValidBST2")

// 8 最近公共祖先
func lowestCommonAncestor(_ root: TreeNode?, _ p: TreeNode?, _ q: TreeNode?) -> TreeNode? {
    guard let root else { return nil }
    if root === p || root === q { return root }
    let l = lowestCommonAncestor(root.left, p, q)
    let r = lowestCommonAncestor(root.right, p, q)
    if l != nil && r != nil { return root }
    return l ?? r
}
let lcaRoot = buildTree([3,5,1,6,2,0,8])!
let np = lcaRoot.left!, nq = lcaRoot.right!
eq(lowestCommonAncestor(lcaRoot, np, nq)?.val, 3, "lca")

// 9 二叉树的右视图
func rightSideView(_ root: TreeNode?) -> [Int] {
    levelOrder(root).compactMap { $0.last }
}
eq(rightSideView(buildTree([1,2,3,nil,5,nil,4])), [1,3,4], "rightSideView")

// 10 路径总和 III 之基础版：是否存在根到叶等于目标
func hasPathSum(_ root: TreeNode?, _ targetSum: Int) -> Bool {
    guard let root else { return false }
    if root.left == nil && root.right == nil { return targetSum == root.val }
    let rest = targetSum - root.val
    return hasPathSum(root.left, rest) || hasPathSum(root.right, rest)
}
eq(hasPathSum(buildTree([5,4,8,11,nil,13,4,7,2]), 22), true, "hasPathSum")

// 11 二叉树中的最大路径和
func maxPathSum(_ root: TreeNode?) -> Int {
    var best = Int.min
    @discardableResult
    func gain(_ n: TreeNode?) -> Int {
        guard let n else { return 0 }
        let l = max(gain(n.left), 0), r = max(gain(n.right), 0)
        best = max(best, n.val + l + r)
        return n.val + max(l, r)
    }
    gain(root)
    return best
}
eq(maxPathSum(buildTree([-10,9,20,nil,nil,15,7])), 42, "maxPathSum")

// 12 从前序与中序遍历序列构造二叉树
func buildFromPreIn(_ preorder: [Int], _ inorder: [Int]) -> TreeNode? {
    var idx = [Int: Int]()
    for (i, v) in inorder.enumerated() { idx[v] = i }
    var p = 0
    func build(_ lo: Int, _ hi: Int) -> TreeNode? {
        guard lo <= hi else { return nil }
        let val = preorder[p]; p += 1
        let node = TreeNode(val)
        let mid = idx[val]!
        node.left = build(lo, mid - 1)
        node.right = build(mid + 1, hi)
        return node
    }
    return build(0, inorder.count - 1)
}
eq(levelOrder(buildFromPreIn([3,9,20,15,7], [9,3,15,20,7])), [[3],[9,20],[15,7]], "buildFromPreIn")

// 13 二叉搜索树中第 K 小的元素
func kthSmallest(_ root: TreeNode?, _ k: Int) -> Int {
    var count = 0, result = 0, stack = [TreeNode](), cur = root
    while cur != nil || !stack.isEmpty {
        while let c = cur { stack.append(c); cur = c.left }
        let node = stack.removeLast()
        count += 1
        if count == k { result = node.val; break }
        cur = node.right
    }
    return result
}
eq(kthSmallest(buildTree([5,3,6,2,4,nil,nil,1]), 3), 3, "kthSmallest")

// ===== 二分查找 =====
// 14 标准二分
func binarySearch(_ nums: [Int], _ target: Int) -> Int {
    var lo = 0, hi = nums.count - 1
    while lo <= hi {
        let mid = lo + (hi - lo) / 2          // 防溢出写法
        if nums[mid] == target { return mid }
        if nums[mid] < target { lo = mid + 1 } else { hi = mid - 1 }
    }
    return -1
}
eq(binarySearch([-1,0,3,5,9,12], 9), 4, "binarySearch")
eq(binarySearch([-1,0,3,5,9,12], 2), -1, "binarySearch2")

// 15 搜索插入位置（左边界）
func searchInsert(_ nums: [Int], _ target: Int) -> Int {
    var lo = 0, hi = nums.count
    while lo < hi { let mid = lo + (hi - lo) / 2; if nums[mid] < target { lo = mid + 1 } else { hi = mid } }
    return lo
}
eq(searchInsert([1,3,5,6], 5), 2, "searchInsert")
eq(searchInsert([1,3,5,6], 2), 1, "searchInsert2")

// 16 查找元素的第一个和最后一个位置
func searchRange(_ nums: [Int], _ target: Int) -> [Int] {
    func lowerBound(_ t: Int) -> Int {
        var lo = 0, hi = nums.count
        while lo < hi { let m = lo + (hi - lo) / 2; if nums[m] < t { lo = m + 1 } else { hi = m } }
        return lo
    }
    let first = lowerBound(target)
    guard first < nums.count, nums[first] == target else { return [-1, -1] }
    return [first, lowerBound(target + 1) - 1]
}
eq(searchRange([5,7,7,8,8,10], 8), [3,4], "searchRange")
eq(searchRange([5,7,7,8,8,10], 6), [-1,-1], "searchRange2")

// 17 搜索旋转排序数组
func searchRotated(_ nums: [Int], _ target: Int) -> Int {
    var lo = 0, hi = nums.count - 1
    while lo <= hi {
        let mid = lo + (hi - lo) / 2
        if nums[mid] == target { return mid }
        if nums[lo] <= nums[mid] {                      // 左半有序
            if nums[lo] <= target && target < nums[mid] { hi = mid - 1 } else { lo = mid + 1 }
        } else {                                        // 右半有序
            if nums[mid] < target && target <= nums[hi] { lo = mid + 1 } else { hi = mid - 1 }
        }
    }
    return -1
}
eq(searchRotated([4,5,6,7,0,1,2], 0), 4, "searchRotated")
eq(searchRotated([4,5,6,7,0,1,2], 3), -1, "searchRotated2")

// 18 寻找旋转排序数组中的最小值
func findMin(_ nums: [Int]) -> Int {
    var lo = 0, hi = nums.count - 1
    while lo < hi {
        let mid = lo + (hi - lo) / 2
        if nums[mid] > nums[hi] { lo = mid + 1 } else { hi = mid }
    }
    return nums[lo]
}
eq(findMin([3,4,5,1,2]), 1, "findMin")

// 19 x 的平方根
func mySqrt(_ x: Int) -> Int {
    if x < 2 { return x }
    var lo = 1, hi = x / 2
    while lo <= hi {
        let mid = lo + (hi - lo) / 2
        let sq = mid * mid
        if sq == x { return mid }
        if sq < x { lo = mid + 1 } else { hi = mid - 1 }
    }
    return hi
}
eq(mySqrt(8), 2, "mySqrt"); eq(mySqrt(16), 4, "mySqrt2")

// ===== 排序 / TopK =====
// 20 快速排序
func quickSort(_ a: inout [Int], _ lo: Int = 0, _ hi: Int? = nil) {
    let hi = hi ?? a.count - 1
    guard lo < hi else { return }
    let pivot = a[(lo + hi) / 2]
    var i = lo, j = hi
    while i <= j {
        while a[i] < pivot { i += 1 }
        while a[j] > pivot { j -= 1 }
        if i <= j { a.swapAt(i, j); i += 1; j -= 1 }
    }
    quickSort(&a, lo, j); quickSort(&a, i, hi)
}
var qs = [5,2,9,1,5,6]; quickSort(&qs); eq(qs, [1,2,5,5,6,9], "quickSort")

// 21 归并排序
func mergeSort(_ a: [Int]) -> [Int] {
    guard a.count > 1 else { return a }
    let mid = a.count / 2
    let l = mergeSort(Array(a[..<mid])), r = mergeSort(Array(a[mid...]))
    var res = [Int](), i = 0, j = 0
    res.reserveCapacity(a.count)
    while i < l.count && j < r.count { if l[i] <= r[j] { res.append(l[i]); i += 1 } else { res.append(r[j]); j += 1 } }
    res.append(contentsOf: l[i...]); res.append(contentsOf: r[j...])
    return res
}
eq(mergeSort([5,2,9,1,5,6]), [1,2,5,5,6,9], "mergeSort")

// 22 数组中的第 K 个最大元素（快速选择，平均 O(n)）
func findKthLargest(_ nums: [Int], _ k: Int) -> Int {
    var a = nums
    let target = a.count - k          // 转成"升序第 target 小"
    var lo = 0, hi = a.count - 1
    while true {
        let pivot = a[hi]
        var store = lo
        for i in lo..<hi where a[i] < pivot { a.swapAt(i, store); store += 1 }
        a.swapAt(store, hi)
        if store == target { return a[store] }
        if store < target { lo = store + 1 } else { hi = store - 1 }
    }
}
eq(findKthLargest([3,2,1,5,6,4], 2), 5, "findKthLargest")
eq(findKthLargest([3,2,3,1,2,4,5,5,6], 4), 4, "findKthLargest2")

// 23 前 K 个高频元素（桶排序，O(n)）
func topKFrequent(_ nums: [Int], _ k: Int) -> [Int] {
    var freq = [Int: Int]()
    for v in nums { freq[v, default: 0] += 1 }
    var buckets = [[Int]](repeating: [], count: nums.count + 1)
    for (v, c) in freq { buckets[c].append(v) }
    var res = [Int]()
    for c in stride(from: buckets.count - 1, through: 1, by: -1) {
        for v in buckets[c] { res.append(v); if res.count == k { return res } }
    }
    return res
}
eq(Set(topKFrequent([1,1,1,2,2,3], 2)), Set([1,2]), "topKFrequent")

// ===== 回溯 / DFS / BFS =====
// 24 全排列
func permute(_ nums: [Int]) -> [[Int]] {
    var res = [[Int]](), path = [Int](), used = [Bool](repeating: false, count: nums.count)
    func dfs() {
        if path.count == nums.count { res.append(path); return }
        for i in nums.indices where !used[i] {
            used[i] = true; path.append(nums[i])
            dfs()
            path.removeLast(); used[i] = false
        }
    }
    dfs(); return res
}
eq(permute([1,2,3]).count, 6, "permute")

// 25 子集
func subsets(_ nums: [Int]) -> [[Int]] {
    var res = [[Int]](), path = [Int]()
    func dfs(_ start: Int) {
        res.append(path)
        for i in start..<nums.count { path.append(nums[i]); dfs(i + 1); path.removeLast() }
    }
    dfs(0); return res
}
eq(subsets([1,2,3]).count, 8, "subsets")

// 26 组合总和（元素可重复选）
func combinationSum(_ candidates: [Int], _ target: Int) -> [[Int]] {
    let a = candidates.sorted()
    var res = [[Int]](), path = [Int]()
    func dfs(_ start: Int, _ rest: Int) {
        if rest == 0 { res.append(path); return }
        for i in start..<a.count {
            if a[i] > rest { break }                    // 剪枝
            path.append(a[i]); dfs(i, rest - a[i]); path.removeLast()
        }
    }
    dfs(0, target); return res
}
eq(combinationSum([2,3,6,7], 7).count, 2, "combinationSum")

// 27 括号生成
func generateParenthesis(_ n: Int) -> [String] {
    var res = [String](), path = [Character]()
    func dfs(_ open: Int, _ close: Int) {
        if path.count == 2 * n { res.append(String(path)); return }
        if open < n { path.append("("); dfs(open + 1, close); path.removeLast() }
        if close < open { path.append(")"); dfs(open, close + 1); path.removeLast() }
    }
    dfs(0, 0); return res
}
eq(generateParenthesis(3).count, 5, "generateParenthesis")

// 28 岛屿数量（DFS 沉岛）
func numIslands(_ grid: [[Character]]) -> Int {
    var g = grid, count = 0
    let rows = g.count, cols = g[0].count
    func sink(_ r: Int, _ c: Int) {
        guard r >= 0, r < rows, c >= 0, c < cols, g[r][c] == "1" else { return }
        g[r][c] = "0"
        sink(r+1, c); sink(r-1, c); sink(r, c+1); sink(r, c-1)
    }
    for r in 0..<rows { for c in 0..<cols where g[r][c] == "1" { count += 1; sink(r, c) } }
    return count
}
let grid: [[Character]] = [["1","1","0","0","0"],["1","1","0","0","0"],["0","0","1","0","0"],["0","0","0","1","1"]]
eq(numIslands(grid), 3, "numIslands")

print("batch3: pass \(pass), fail \(fail)")
