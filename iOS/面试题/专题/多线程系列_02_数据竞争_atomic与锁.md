# iOS 数据竞争 atomic 与锁

> 本篇聚焦线程安全、Data Race、Race Condition、数据异常与 Crash，以及 `atomic/nonatomic` 和常见锁的真实作用。

## 什么是线程安全

如果一段代码被多个执行单元并发调用时，仍然得到正确、稳定、可预测的结果，就可以称为线程安全。

线程安全不只是“不崩溃”，还包括：

- 数据没有丢失。
- 状态没有被覆盖。
- 多个字段保持一致。
- 操作顺序符合业务要求。
- 不读取中间状态。
- 不出现旧数据覆盖新数据。
- 不发生死锁、饥饿等活性问题。

## 什么是数据竞争

多个执行单元同时访问同一块可变内存，至少一个执行单元进行写入，而且没有正确同步，就会产生数据竞争风险。

```swift
var count = 0

DispatchQueue.concurrentPerform(iterations: 10_000) { _ in
    count += 1
}
```

`count += 1` 至少包含：

```text
读取 count
→ 计算 count + 1
→ 写回 count
```

两个线程可能发生：

```text
线程 A 读取 10
线程 B 读取 10
线程 A 写回 11
线程 B 写回 11
```

执行了两次加一，结果只增加一次。这叫 Lost Update。

## 数据竞争会不会闪退

不一定。可能出现三类结果。

### 静默数据异常

- 计数丢失。
- 余额和流水不一致。
- 数组状态与索引不一致。
- 新请求结果被旧请求覆盖。
- 用户 A 的数据出现在用户 B 页面。
- K 线最后一根被旧行情覆盖。

App 不一定崩溃，但业务数据已经错误。这类问题通常比直接 Crash 更难排查。

### 偶发闪退

常见场景：

- 一个线程遍历数组，另一个线程修改数组。
- 多个线程同时修改 `NSMutableDictionary`。
- 判断数组长度后，另一个线程删除元素，随后访问越界。
- 对象在一个线程释放，另一个线程继续访问。
- C/C++ 容器并发修改破坏内存。
- Swift 或底层容器状态被并发写坏。

常见表现：

```text
EXC_BAD_ACCESS
数组越界
Collection was mutated while being enumerated
malloc 错误
难以稳定复现的随机 Crash
```

### 暂时正常

某一次调度顺序刚好得到正确结果，不代表代码线程安全，只是问题暂时没有暴露。

结论：

> 数据竞争可能导致闪退，也可能只产生异常数据，还可能暂时没有可观察现象。

## Data Race 与 Race Condition

### Data Race

多个执行单元没有同步地读写同一块可变内存，至少一个是写操作。

这是内存访问层面的竞争，可能产生未定义行为、数据损坏或 Crash。

### Race Condition

程序结果依赖任务完成顺序，即使单次内存访问都有锁，也可能产生业务竞态。

例如：

```text
检查库存充足
→ await 网络确认
→ 扣减库存
```

在 `await` 期间其他任务可能改变库存。这里不一定存在同时写内存，但业务判断已经过期。

## 原子性不等于线程安全

原子操作指其他执行单元无法观察到执行一半的中间状态：

```text
要么没有执行
要么已经完整执行
```

但业务线程安全通常涉及多个操作：

```objc
if (self.balance >= amount) {
    self.balance -= amount;
}
```

它包含：

```text
读取余额
→ 判断余额
→ 计算新余额
→ 写回余额
```

即使每次 getter 和 setter 都是原子的，整体仍可能重复扣款。

```text
单次读写原子
≠ 读取—判断—修改整体原子
≠ 业务线程安全
```

## Objective-C 的 atomic 与 nonatomic

### atomic

Objective-C 属性默认是 `atomic`：

```objc
@property (atomic, strong) NSObject *object;
```

它主要保证单次 getter 或 setter 不暴露写了一半的状态。

但 `atomic` 不保证：

- 多个属性之间一致。
- 先读后写整体原子。
- 可变对象内部线程安全。
- 业务操作顺序正确。
- 不发生逻辑竞态。

例如：

```objc
@property (atomic, strong) NSMutableArray *items;
```

下面仍不安全：

```objc
[self.items addObject:object];
```

`atomic` 只保护获得或设置 `items` 指针的单次访问，不保护 `NSMutableArray` 内部修改。

下面也不是整体原子的：

```objc
self.count = self.count + 1;
```

它包含一次 getter 和一次 setter。

### nonatomic

```objc
@property (nonatomic, strong) NSObject *object;
```

特点：

- 不提供单次 getter/setter 的原子访问保证。
- 开销更低。
- iOS UI 和业务属性通常使用 `nonatomic`。
- 线程安全由更高层的队列、锁或 Actor 保证。

### 为什么 iOS 常用 nonatomic

- UI 状态通常只在主线程访问。
- `atomic` 无法保证完整业务操作安全。
- 统一队列或锁更容易保护整体不变量。
- `nonatomic` 行为和性能更明确。

## 锁的分类

### NSLock

```swift
let lock = NSLock()

lock.lock()
defer { lock.unlock() }

sharedValue += 1
```

适合小范围临界区和简单共享状态保护。

不要持锁执行：

- 网络请求。
- 磁盘 I/O。
- 用户回调。
- `await`。
- 不可控的外部代码。

### NSRecursiveLock

允许同一线程重复获取同一把锁，适用于递归调用必须进入同一临界区的情况。

不应为了掩盖设计错误而随意使用递归锁。

### os_unfair_lock

适合非常短的底层临界区：

- 不支持递归。
- 不保证公平调度。
- 必须严格配对解锁。
- 不应持锁执行耗时工作。

Swift 中应通过安全封装使用，避免错误复制底层锁值。

### NSCondition

用于等待某个条件成立：

```text
消费者检查没有数据
→ wait

生产者生产数据
→ signal
```

通常需要使用循环反复检查条件，防止条件变化或虚假唤醒。

### Semaphore

```swift
let semaphore = DispatchSemaphore(value: 3)
```

适合限制同时使用资源的任务数量。

二值 Semaphore 可以实现互斥，但不应作为所有锁问题的默认方案。尤其不要在主线程等待异步任务。

