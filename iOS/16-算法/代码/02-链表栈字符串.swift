import Foundation
var pass = 0, fail = 0
func eq<T: Equatable>(_ a: T, _ b: T, _ n: String) { if a == b { pass += 1 } else { fail += 1; print("❌ \(n): got \(a), want \(b)") } }

final class ListNode {
    var val: Int; var next: ListNode?
    init(_ val: Int, _ next: ListNode? = nil) { self.val = val; self.next = next }
}
func build(_ a: [Int]) -> ListNode? {
    let dummy = ListNode(0); var cur = dummy
    for v in a { cur.next = ListNode(v); cur = cur.next! }
    return dummy.next
}
func toArray(_ h: ListNode?) -> [Int] { var r = [Int](), c = h; while let n = c { r.append(n.val); c = n.next }; return r }

// 1 反转链表（迭代）
func reverseList(_ head: ListNode?) -> ListNode? {
    var prev: ListNode? = nil, cur = head
    while let node = cur { let nxt = node.next; node.next = prev; prev = node; cur = nxt }
    return prev
}
eq(toArray(reverseList(build([1,2,3,4,5]))), [5,4,3,2,1], "reverseList")

// 1b 反转链表（递归）
func reverseListRec(_ head: ListNode?) -> ListNode? {
    guard let h = head, let next = h.next else { return head }
    let newHead = reverseListRec(next)
    next.next = h; h.next = nil
    return newHead
}
eq(toArray(reverseListRec(build([1,2,3]))), [3,2,1], "reverseListRec")

// 2 环形链表 I
func hasCycle(_ head: ListNode?) -> Bool {
    var slow = head, fast = head
    while fast != nil && fast?.next != nil {
        slow = slow?.next; fast = fast?.next?.next
        if slow === fast { return true }
    }
    return false
}
let c1 = build([3,2,0,-4])!; var tail = c1; while tail.next != nil { tail = tail.next! }; tail.next = c1.next
eq(hasCycle(c1), true, "hasCycle")
eq(hasCycle(build([1,2])), false, "hasCycle2")

// 2b 环形链表 II（返回入环节点）
func detectCycle(_ head: ListNode?) -> ListNode? {
    var slow = head, fast = head
    while fast != nil && fast?.next != nil {
        slow = slow?.next; fast = fast?.next?.next
        if slow === fast {
            var p = head
            while p !== slow { p = p?.next; slow = slow?.next }
            return p
        }
    }
    return nil
}
eq(detectCycle(c1)?.val, 2, "detectCycle")

// 3 合并两个有序链表
func mergeTwoLists(_ l1: ListNode?, _ l2: ListNode?) -> ListNode? {
    let dummy = ListNode(0); var cur = dummy, a = l1, b = l2
    while let x = a, let y = b {
        if x.val <= y.val { cur.next = x; a = x.next } else { cur.next = y; b = y.next }
        cur = cur.next!
    }
    cur.next = a ?? b
    return dummy.next
}
eq(toArray(mergeTwoLists(build([1,2,4]), build([1,3,4]))), [1,1,2,3,4,4], "mergeTwo")

// 4 删除倒数第 N 个节点
func removeNthFromEnd(_ head: ListNode?, _ n: Int) -> ListNode? {
    let dummy = ListNode(0, head)
    var fast: ListNode? = dummy, slow: ListNode? = dummy
    for _ in 0..<n { fast = fast?.next }
    while fast?.next != nil { fast = fast?.next; slow = slow?.next }
    slow?.next = slow?.next?.next
    return dummy.next
}
eq(toArray(removeNthFromEnd(build([1,2,3,4,5]), 2)), [1,2,3,5], "removeNth")
eq(toArray(removeNthFromEnd(build([1]), 1)), [], "removeNth2")

// 5 两数相加
func addTwoNumbers(_ l1: ListNode?, _ l2: ListNode?) -> ListNode? {
    let dummy = ListNode(0); var cur = dummy, a = l1, b = l2, carry = 0
    while a != nil || b != nil || carry > 0 {
        let s = (a?.val ?? 0) + (b?.val ?? 0) + carry
        carry = s / 10
        cur.next = ListNode(s % 10); cur = cur.next!
        a = a?.next; b = b?.next
    }
    return dummy.next
}
eq(toArray(addTwoNumbers(build([2,4,3]), build([5,6,4]))), [7,0,8], "addTwo")

// 6 相交链表
func getIntersectionNode(_ headA: ListNode?, _ headB: ListNode?) -> ListNode? {
    var a = headA, b = headB
    while a !== b { a = a == nil ? headB : a?.next; b = b == nil ? headA : b?.next }
    return a
}
let shared = build([8,4,5])
let la = build([4,1])!; var lat = la; while lat.next != nil { lat = lat.next! }; lat.next = shared
let lb = build([5,6,1])!; var lbt = lb; while lbt.next != nil { lbt = lbt.next! }; lbt.next = shared
eq(getIntersectionNode(la, lb)?.val, 8, "intersection")

// 7 回文链表
func isPalindrome(_ head: ListNode?) -> Bool {
    var slow = head, fast = head
    while fast?.next != nil { slow = slow?.next; fast = fast?.next?.next }
    var second = reverseList(slow)
    var a = head
    while let x = second, let y = a {
        if x.val != y.val { return false }
        second = x.next; a = y.next
    }
    return true
}
eq(isPalindrome(build([1,2,2,1])), true, "isPalindrome")
eq(isPalindrome(build([1,2,3])), false, "isPalindrome2")

// 8 K 个一组翻转链表
func reverseKGroup(_ head: ListNode?, _ k: Int) -> ListNode? {
    var count = 0, node = head
    while node != nil && count < k { node = node?.next; count += 1 }
    guard count == k else { return head }
    var prev = reverseKGroup(node, k)
    var cur = head
    for _ in 0..<k { let nxt = cur?.next; cur?.next = prev; prev = cur; cur = nxt }
    return prev
}
eq(toArray(reverseKGroup(build([1,2,3,4,5]), 2)), [2,1,4,3,5], "reverseKGroup")

// 9 排序链表（归并，O(n log n) / O(1) 额外空间除递归栈）
func sortList(_ head: ListNode?) -> ListNode? {
    guard head != nil, head?.next != nil else { return head }
    var slow = head, fast = head?.next
    while fast?.next != nil { slow = slow?.next; fast = fast?.next?.next }
    let mid = slow?.next; slow?.next = nil
    return mergeTwoLists(sortList(head), sortList(mid))
}
eq(toArray(sortList(build([4,2,1,3]))), [1,2,3,4], "sortList")

// 10 合并 K 个升序链表（两两归并）
func mergeKLists(_ lists: [ListNode?]) -> ListNode? {
    guard !lists.isEmpty else { return nil }
    var lists = lists
    while lists.count > 1 {
        var next = [ListNode?]()
        for i in stride(from: 0, to: lists.count, by: 2) {
            next.append(i + 1 < lists.count ? mergeTwoLists(lists[i], lists[i+1]) : lists[i])
        }
        lists = next
    }
    return lists[0]
}
eq(toArray(mergeKLists([build([1,4,5]), build([1,3,4]), build([2,6])])), [1,1,2,3,4,4,5,6], "mergeK")

// ===== 栈 / 队列 =====
// 11 有效的括号
func isValidParentheses(_ s: String) -> Bool {
    let pairs: [Character: Character] = [")": "(", "]": "[", "}": "{"]
    var stack = [Character]()
    for c in s {
        if let open = pairs[c] { if stack.popLast() != open { return false } }
        else { stack.append(c) }
    }
    return stack.isEmpty
}
eq(isValidParentheses("()[]{}"), true, "isValid")
eq(isValidParentheses("(]"), false, "isValid2")

// 12 最小栈
final class MinStack {
    private var stack = [Int]()
    private var mins = [Int]()
    init() {}
    func push(_ val: Int) { stack.append(val); mins.append(min(val, mins.last ?? val)) }
    func pop() { stack.removeLast(); mins.removeLast() }
    func top() -> Int { stack.last! }
    func getMin() -> Int { mins.last! }
}
let ms = MinStack(); ms.push(-2); ms.push(0); ms.push(-3)
eq(ms.getMin(), -3, "minStack"); ms.pop(); eq(ms.top(), 0, "minStack2"); eq(ms.getMin(), -2, "minStack3")

// 13 每日温度（单调递减栈）
func dailyTemperatures(_ temperatures: [Int]) -> [Int] {
    var res = [Int](repeating: 0, count: temperatures.count), stack = [Int]()
    for (i, t) in temperatures.enumerated() {
        while let top = stack.last, temperatures[top] < t { res[top] = i - top; stack.removeLast() }
        stack.append(i)
    }
    return res
}
eq(dailyTemperatures([73,74,75,71,69,72,76,73]), [1,1,4,2,1,1,0,0], "dailyTemp")

// 14 柱状图中最大的矩形
func largestRectangleArea(_ heights: [Int]) -> Int {
    var h = heights; h.append(0)
    var stack = [Int](), best = 0
    for (i, cur) in h.enumerated() {
        while let top = stack.last, h[top] >= cur {
            stack.removeLast()
            let left = stack.last ?? -1
            best = max(best, h[top] * (i - left - 1))
        }
        stack.append(i)
    }
    return best
}
eq(largestRectangleArea([2,1,5,6,2,3]), 10, "largestRect")

// 15 滑动窗口最大值（单调队列）
func maxSlidingWindow(_ nums: [Int], _ k: Int) -> [Int] {
    var deque = [Int](), res = [Int]()
    for i in nums.indices {
        while let f = deque.first, f <= i - k { deque.removeFirst() }
        while let l = deque.last, nums[l] <= nums[i] { deque.removeLast() }
        deque.append(i)
        if i >= k - 1 { res.append(nums[deque.first!]) }
    }
    return res
}
eq(maxSlidingWindow([1,3,-1,-3,5,3,6,7], 3), [3,3,5,5,6,7], "maxSlidingWindow")

// 16 用栈实现队列
final class MyQueue {
    private var inS = [Int](), outS = [Int]()
    init() {}
    func push(_ x: Int) { inS.append(x) }
    private func shift() { if outS.isEmpty { while let v = inS.popLast() { outS.append(v) } } }
    func pop() -> Int { shift(); return outS.removeLast() }
    func peek() -> Int { shift(); return outS.last! }
    func empty() -> Bool { inS.isEmpty && outS.isEmpty }
}
let q = MyQueue(); q.push(1); q.push(2); eq(q.peek(), 1, "myQueue"); eq(q.pop(), 1, "myQueue2"); eq(q.empty(), false, "myQueue3")

// ===== 字符串 =====
// 17 最长回文子串（中心扩散）
func longestPalindrome(_ s: String) -> String {
    let a = Array(s); guard a.count > 1 else { return s }
    var bestL = 0, bestR = 0
    func expand(_ l: Int, _ r: Int) {
        var l = l, r = r
        while l >= 0 && r < a.count && a[l] == a[r] { l -= 1; r += 1 }
        if r - l - 2 > bestR - bestL { bestL = l + 1; bestR = r - 1 }
    }
    for i in a.indices { expand(i, i); expand(i, i + 1) }
    return String(a[bestL...bestR])
}
eq(longestPalindrome("babad").count, 3, "longestPalindrome")
eq(longestPalindrome("cbbd"), "bb", "longestPalindrome2")

// 18 字符串相加（大数）
func addStrings(_ num1: String, _ num2: String) -> String {
    let a = Array(num1.utf8).map { Int($0) - 48 }
    let b = Array(num2.utf8).map { Int($0) - 48 }
    var i = a.count - 1, j = b.count - 1, carry = 0, out = [Character]()
    while i >= 0 || j >= 0 || carry > 0 {
        let s = (i >= 0 ? a[i] : 0) + (j >= 0 ? b[j] : 0) + carry
        out.append(Character(String(s % 10))); carry = s / 10
        i -= 1; j -= 1
    }
    return String(out.reversed())
}
eq(addStrings("456", "77"), "533", "addStrings")

// 19 字母异位词分组
func groupAnagrams(_ strs: [String]) -> [[String]] {
    var dict = [String: [String]]()
    for s in strs { dict[String(s.sorted()), default: []].append(s) }
    return Array(dict.values)
}
eq(groupAnagrams(["eat","tea","tan","ate","nat","bat"]).count, 3, "groupAnagrams")

// 20 最长公共前缀
func longestCommonPrefix(_ strs: [String]) -> String {
    guard var prefix = strs.first else { return "" }
    for s in strs.dropFirst() {
        while !s.hasPrefix(prefix) { prefix = String(prefix.dropLast()); if prefix.isEmpty { return "" } }
    }
    return prefix
}
eq(longestCommonPrefix(["flower","flow","flight"]), "fl", "commonPrefix")

// 21 反转字符串中的单词
func reverseWords(_ s: String) -> String {
    s.split(separator: " ").reversed().joined(separator: " ")
}
eq(reverseWords("  the sky  is blue  "), "blue is sky the", "reverseWords")

print("batch2: pass \(pass), fail \(fail)")
