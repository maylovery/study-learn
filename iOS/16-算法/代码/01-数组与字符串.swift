import Foundation

var pass = 0, fail = 0
func eq<T: Equatable>(_ a: T, _ b: T, _ name: String) {
    if a == b { pass += 1 } else { fail += 1; print("❌ \(name): got \(a), want \(b)") }
}

// 1 两数之和
func twoSum(_ nums: [Int], _ target: Int) -> [Int] {
    var seen = [Int: Int]()
    for (i, v) in nums.enumerated() {
        if let j = seen[target - v] { return [j, i] }
        seen[v] = i
    }
    return []
}
eq(twoSum([2,7,11,15], 9), [0,1], "twoSum")
eq(twoSum([3,2,4], 6), [1,2], "twoSum2")

// 2 三数之和
func threeSum(_ nums: [Int]) -> [[Int]] {
    let a = nums.sorted(); var res = [[Int]]()
    for i in 0..<max(a.count - 2, 0) {
        if a[i] > 0 { break }
        if i > 0 && a[i] == a[i-1] { continue }
        var l = i + 1, r = a.count - 1
        while l < r {
            let s = a[i] + a[l] + a[r]
            if s == 0 {
                res.append([a[i], a[l], a[r]])
                while l < r && a[l] == a[l+1] { l += 1 }
                while l < r && a[r] == a[r-1] { r -= 1 }
                l += 1; r -= 1
            } else if s < 0 { l += 1 } else { r -= 1 }
        }
    }
    return res
}
eq(threeSum([-1,0,1,2,-1,-4]), [[-1,-1,2],[-1,0,1]], "threeSum")

// 3 移动零
func moveZeroes(_ nums: inout [Int]) {
    var slow = 0
    for fast in nums.indices where nums[fast] != 0 {
        nums.swapAt(slow, fast); slow += 1
    }
}
var mz = [0,1,0,3,12]; moveZeroes(&mz); eq(mz, [1,3,12,0,0], "moveZeroes")

// 4 删除有序数组重复项
func removeDuplicates(_ nums: inout [Int]) -> Int {
    guard !nums.isEmpty else { return 0 }
    var slow = 0
    for fast in 1..<nums.count where nums[fast] != nums[slow] {
        slow += 1; nums[slow] = nums[fast]
    }
    return slow + 1
}
var rd = [1,1,2,2,3]; eq(removeDuplicates(&rd), 3, "removeDup"); eq(Array(rd[0..<3]), [1,2,3], "removeDup2")

// 5 盛最多水的容器
func maxArea(_ height: [Int]) -> Int {
    var l = 0, r = height.count - 1, best = 0
    while l < r {
        best = max(best, min(height[l], height[r]) * (r - l))
        if height[l] < height[r] { l += 1 } else { r -= 1 }
    }
    return best
}
eq(maxArea([1,8,6,2,5,4,8,3,7]), 49, "maxArea")

// 6 接雨水
func trap(_ height: [Int]) -> Int {
    var l = 0, r = height.count - 1, lm = 0, rm = 0, res = 0
    while l < r {
        lm = max(lm, height[l]); rm = max(rm, height[r])
        if lm < rm { res += lm - height[l]; l += 1 }
        else { res += rm - height[r]; r -= 1 }
    }
    return res
}
eq(trap([0,1,0,2,1,0,1,3,2,1,2,1]), 6, "trap")

// 7 合并两个有序数组（原地，从后往前）
func merge(_ nums1: inout [Int], _ m: Int, _ nums2: [Int], _ n: Int) {
    var i = m - 1, j = n - 1, k = m + n - 1
    while j >= 0 {
        if i >= 0 && nums1[i] > nums2[j] { nums1[k] = nums1[i]; i -= 1 }
        else { nums1[k] = nums2[j]; j -= 1 }
        k -= 1
    }
}
var m1 = [1,2,3,0,0,0]; merge(&m1, 3, [2,5,6], 3); eq(m1, [1,2,2,3,5,6], "merge")

// 8 轮转数组（三次反转）
func rotate(_ nums: inout [Int], _ k: Int) {
    let n = nums.count, k = k % n
    guard k > 0 else { return }
    func rev(_ i: Int, _ j: Int) { var i = i, j = j; while i < j { nums.swapAt(i, j); i += 1; j -= 1 } }
    rev(0, n-1); rev(0, k-1); rev(k, n-1)
}
var rt = [1,2,3,4,5,6,7]; rotate(&rt, 3); eq(rt, [5,6,7,1,2,3,4], "rotate")

// 9 最大子数组和
func maxSubArray(_ nums: [Int]) -> Int {
    var cur = nums[0], best = nums[0]
    for v in nums.dropFirst() { cur = max(v, cur + v); best = max(best, cur) }
    return best
}
eq(maxSubArray([-2,1,-3,4,-1,2,1,-5,4]), 6, "maxSubArray")

// 10 除自身以外数组的乘积
func productExceptSelf(_ nums: [Int]) -> [Int] {
    let n = nums.count; var res = [Int](repeating: 1, count: n)
    var left = 1
    for i in 0..<n { res[i] = left; left *= nums[i] }
    var right = 1
    for i in stride(from: n-1, through: 0, by: -1) { res[i] *= right; right *= nums[i] }
    return res
}
eq(productExceptSelf([1,2,3,4]), [24,12,8,6], "product")

// 11 缺失的第一个正数
func firstMissingPositive(_ nums: [Int]) -> Int {
    var a = nums; let n = a.count
    for i in 0..<n {
        while a[i] > 0 && a[i] <= n && a[a[i] - 1] != a[i] {
            let t = a[i] - 1
            a.swapAt(i, t)
        }
    }
    for i in 0..<n where a[i] != i + 1 { return i + 1 }
    return n + 1
}
eq(firstMissingPositive([3,4,-1,1]), 2, "firstMissing")
eq(firstMissingPositive([1,2,0]), 3, "firstMissing2")

// 12 颜色分类（荷兰国旗）
func sortColors(_ nums: inout [Int]) {
    var zero = 0, i = 0, two = nums.count - 1
    while i <= two {
        if nums[i] == 0 { nums.swapAt(i, zero); zero += 1; i += 1 }
        else if nums[i] == 2 { nums.swapAt(i, two); two -= 1 }
        else { i += 1 }
    }
}
var sc = [2,0,2,1,1,0]; sortColors(&sc); eq(sc, [0,0,1,1,2,2], "sortColors")

// 13 螺旋矩阵
func spiralOrder(_ matrix: [[Int]]) -> [Int] {
    guard !matrix.isEmpty else { return [] }
    var top = 0, bottom = matrix.count - 1, left = 0, right = matrix[0].count - 1
    var res = [Int]()
    while top <= bottom && left <= right {
        for c in left...right { res.append(matrix[top][c]) }
        top += 1
        if top > bottom { break }
        for r in top...bottom { res.append(matrix[r][right]) }
        right -= 1
        if left > right { break }
        for c in stride(from: right, through: left, by: -1) { res.append(matrix[bottom][c]) }
        bottom -= 1
        if top > bottom { break }
        for r in stride(from: bottom, through: top, by: -1) { res.append(matrix[r][left]) }
        left += 1
    }
    return res
}
eq(spiralOrder([[1,2,3],[4,5,6],[7,8,9]]), [1,2,3,6,9,8,7,4,5], "spiral")

// 14 旋转图像
func rotateImage(_ matrix: inout [[Int]]) {
    let n = matrix.count
    for i in 0..<n { for j in (i+1)..<n { let t = matrix[i][j]; matrix[i][j] = matrix[j][i]; matrix[j][i] = t } }
    for i in 0..<n { matrix[i].reverse() }
}
var im = [[1,2,3],[4,5,6],[7,8,9]]; rotateImage(&im)
eq(im, [[7,4,1],[8,5,2],[9,6,3]], "rotateImage")

// 15 无重复字符的最长子串
func lengthOfLongestSubstring(_ s: String) -> Int {
    let a = Array(s); var last = [Character: Int](), left = 0, best = 0
    for (i, c) in a.enumerated() {
        if let j = last[c], j >= left { left = j + 1 }
        last[c] = i
        best = max(best, i - left + 1)
    }
    return best
}
eq(lengthOfLongestSubstring("abcabcbb"), 3, "lengthOfLongest")
eq(lengthOfLongestSubstring("pwwkew"), 3, "lengthOfLongest2")

// 16 最小覆盖子串
func minWindow(_ s: String, _ t: String) -> String {
    guard s.count >= t.count, !t.isEmpty else { return "" }
    let a = Array(s)
    var need = [Character: Int]()
    for c in t { need[c, default: 0] += 1 }
    var missing = t.count, left = 0, bestL = 0, bestLen = Int.max
    for (right, c) in a.enumerated() {
        if let n = need[c], n > 0 { missing -= 1 }
        need[c, default: 0] -= 1
        while missing == 0 {
            if right - left + 1 < bestLen { bestLen = right - left + 1; bestL = left }
            let lc = a[left]
            need[lc, default: 0] += 1
            if need[lc]! > 0 { missing += 1 }
            left += 1
        }
    }
    return bestLen == Int.max ? "" : String(a[bestL..<(bestL + bestLen)])
}
eq(minWindow("ADOBECODEBANC", "ABC"), "BANC", "minWindow")

// 17 长度最小的子数组
func minSubArrayLen(_ target: Int, _ nums: [Int]) -> Int {
    var left = 0, sum = 0, best = Int.max
    for (right, v) in nums.enumerated() {
        sum += v
        while sum >= target { best = min(best, right - left + 1); sum -= nums[left]; left += 1 }
    }
    return best == Int.max ? 0 : best
}
eq(minSubArrayLen(7, [2,3,1,2,4,3]), 2, "minSubArrayLen")

// 18 找到字符串中所有字母异位词
func findAnagrams(_ s: String, _ p: String) -> [Int] {
    let a = Array(s), n = a.count, k = p.count
    guard n >= k else { return [] }
    var need = [Character: Int](), win = [Character: Int](), res = [Int]()
    for c in p { need[c, default: 0] += 1 }
    for i in 0..<n {
        win[a[i], default: 0] += 1
        if i >= k { 
            let out = a[i-k]
            win[out]! -= 1
            if win[out] == 0 { win[out] = nil }
        }
        if win == need { res.append(i - k + 1) }
    }
    return res
}
eq(findAnagrams("cbaebabacd", "abc"), [0,6], "findAnagrams")

print("batch1: pass \(pass), fail \(fail)")
