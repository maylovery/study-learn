# iOS 锁与并发同步详解

## 一、为什么需要锁

锁主要用来保护**共享的可变数据**。

例如多个线程同时修改同一个数组：

```swift
var values: [Int] = []
```

如果没有同步保护，多个线程可能同时扩容、读取或者写入数组，最终造成数据错乱甚至崩溃。

通常同时满足下面三个条件时，需要考虑并发保护：

1. 多个执行上下文访问同一份数据；
2. 这些访问可能同时发生；
3. 至少有一个访问会修改数据。

需要保护的不是某一行代码，而是数据必须保持的完整规则。例如余额和交易记录必须一起更新，那么这两个操作就应该放在同一个临界区中。

## 二、先记住这几种类型

不要一开始就记每个 API 的细节，先按“它解决什么问题”分成八类。

### 1. 互斥锁：同一时间只能进去一个

**定义：**互斥锁英文是 Mutex，也就是 Mutual Exclusion。它保护一块共享数据，同一时间只允许一个线程进入临界区。其他线程获取不到锁时，需要等待持有者释放锁。

**iOS 中常见的实现：**

- Swift 6 的 `Mutex`；
- Foundation 的 `NSLock`；
- `OSAllocatedUnfairLock`；
- C 层的 `os_unfair_lock`；
- POSIX 的 `pthread_mutex_t`；
- Objective-C 的 `@synchronized`。

**常用场景：**

- 多个线程修改同一个数组或字典；
- 保护内存缓存；
- 多个线程修改计数、状态或者对象属性；
- 多项数据必须作为一个整体一起更新。

**一句话记忆：**只有一把钥匙，一个人用完，下一个人才能进。

### 2. 递归锁：同一个线程可以重复进入

**定义：**递归锁是一种特殊的互斥锁。同一个线程拿到锁以后，可以再次获取同一把锁，不会立即把自己锁死。获取了多少次，就必须释放多少次。

**iOS 中常见的实现：**

- `NSRecursiveLock`；
- 配置为递归类型的 `pthread_mutex_t`。

**常用场景：**

- 递归函数访问共享状态；
- 一个加锁方法会调用另一个使用同一把锁的方法；
- 旧代码调用关系复杂，暂时不方便拆分。

**一句话记忆：**普通互斥锁不允许重复进，递归锁允许同一个人反复进，但进几次就要退几次。

### 3. 条件锁和条件变量：条件成立以后才能继续

**定义：**它除了提供互斥能力，还允许线程等待某个业务条件。例如消息队列为空时，消费者先等待；生产者放入消息后，再把消费者唤醒。

**iOS 中常见的实现：**

- `NSCondition`：使用一个布尔表达式或业务状态判断是否继续；
- `NSConditionLock`：把锁和一个整数条件绑定；
- POSIX 的 `pthread_cond_t`。

**常用场景：**

- 生产者和消费者；
- 等待数据准备完成；
- 多个线程需要按照特定阶段执行。

**一句话记忆：**不只是要拿到钥匙，还要等门上的状态灯变绿。

### 4. 读写锁：可以多人读，但只能一人写

**定义：**读写锁把访问分为读和写。多个读取可以同时执行；只要有写入，就必须独占数据，不能同时读取或写入。

**iOS 中常见的实现：**

- POSIX 的 `pthread_rwlock_t`；
- 自定义并发 `DispatchQueue` 配合 Barrier，可以实现类似效果。

**常用场景：**

- 配置中心；
- 内存缓存；
- 读操作非常多、写操作比较少的大型数据结构。

**一句话记忆：**资料可以多人同时看，但修改时必须清场。

读写锁不一定比普通互斥锁快。临界区很短时，它自身的管理成本可能更高，需要结合实际数据测量。

### 5. 信号量：控制同时进入的人数

**定义：**信号量内部维护一个计数。计数大于零时任务可以进入，并把计数减一；任务结束后通过 `signal()` 把名额还回去。

**iOS 中常见的实现：**

- `DispatchSemaphore`；
- POSIX 的 `sem_t`。

**常用场景：**

- 限制并发下载数量；
- 限制数据库连接数量；
- 等待另一个执行上下文发出信号；
- 初始值为 1 时，实现类似互斥的效果。

**一句话记忆：**停车场有几个车位，就最多同时进去几辆车。

信号量没有严格的锁所有权。一个线程可以等待，另一个线程可以发出信号，因此它和互斥锁不是完全相同的概念。

### 6. 串行队列和 Barrier：通过排队避免同时修改

**定义：**它们不属于传统锁，而是通过任务调度顺序保护数据。串行队列让任务一个接一个执行；并发队列中的 Barrier 会把一次写入变成独占操作。

**iOS 中常见的实现：**

- 串行 `DispatchQueue`；
- 并发 `DispatchQueue` 加 `.barrier`；
- 串行 `OperationQueue`。

**常用场景：**

- 把缓存的所有读写集中到一条队列；
- 按照固定顺序更新状态；
- 使用 Barrier 实现多读单写。

**一句话记忆：**不在门口抢钥匙，而是先排好队，轮到谁谁执行。

### 7. Actor：隔离异步状态

**定义：**Actor 不是传统锁。它把数据放进一个隔离域，外部不能随意读写，只能通过 Actor 提供的方法访问。Actor 会保证同一时刻只有一个任务操作它的隔离状态。

**iOS 中常见的实现：**

- 自定义 `actor`；
- 管理 UI 状态的 `@MainActor`；
- 自定义全局 Actor。

**常用场景：**

- 多个异步任务共享的数据；
- 网络请求状态；
- 异步缓存和数据仓库；
- 使用 `@MainActor` 管理 UI 和页面状态。

**一句话记忆：**数据由一个专门的管理员保管，其他任务通过管理员访问，不能自己进仓库修改。

### 8. 原子操作：一次完成一个非常小的操作

**定义：**原子操作保证一次简单的读取、写入、加减或交换不会被执行到一半时插入另一个冲突操作。它通常用于单个简单值，不适合直接维护多个字段之间的业务一致性。

**iOS 中常见的实现：**

- Swift `Synchronization` 模块中的 `Atomic`；
- Swift Atomics 包提供的原子类型；
- C/C++ 的原子类型。

**常用场景：**

- 线程安全计数器；
- 取消标记；
- 简单状态位；
- 单个引用或者指针的交换。

**一句话记忆：**一次只改一个很小的值，而且这个动作不能被拆开。

### 快速对照表

| 想解决的问题 | 优先想到的类型 | iOS 中的常见选择 |
| --- | --- | --- |
| 同一时间只允许一个线程修改数据 | 互斥锁 | `Mutex`、`NSLock`、`OSAllocatedUnfairLock` |
| 同一线程需要重复获取同一把锁 | 递归锁 | `NSRecursiveLock` |
| 条件成立后才能继续 | 条件变量或条件锁 | `NSCondition`、`NSConditionLock` |
| 读取很多，写入很少 | 读写锁 | `pthread_rwlock_t`、并发队列加 Barrier |
| 限制同时执行的任务数量 | 信号量 | `DispatchSemaphore` |
| 让所有访问依次执行 | 串行化 | 串行 `DispatchQueue` |
| 管理异步共享状态 | Actor 隔离 | `actor`、`@MainActor` |
| 安全修改单个简单值 | 原子操作 | `Atomic` |

最先记住下面四句话就够了：

1. **互斥锁：一次只能进去一个。**
2. **读写锁：可以一起读，写的时候必须独占。**
3. **信号量：不是只放一个人，而是控制能同时放几个人。**
4. **Actor：适合隔离异步状态，不需要自己手动加锁和解锁。**

## 三、Swift `Mutex`

Swift 6 的 `Synchronization` 模块提供了原生 `Mutex`。它把锁和被保护的数据放在一起：

```swift
import Synchronization

final class UserCache {
    private let users = Mutex<[String: User]>([:])

    /// 保存用户。
    /// - Parameter user: 需要保存的用户。
    func save(_ user: User) {
        users.withLock { storage in
            storage[user.id] = user
        }
    }

    /// 获取指定用户。
    /// - Parameter id: 用户 ID。
    /// - Returns: 对应用户，不存在时返回 nil。
    func user(for id: String) -> User? {
        users.withLock { storage in
            storage[id]
        }
    }
}
```

它的特点是：

- 同一时间只允许一个调用者访问内部数据；
- `withLock` 闭包结束后自动释放锁；
- 即使闭包抛出错误，也不会漏掉解锁；
- 不支持递归加锁；
- 获取不到锁时会阻塞当前线程；
- 临界区里不能出现 `await`。

如果项目使用 Swift 6 工具链，并且处理的是纯同步共享状态，可以优先考虑 `Mutex`。

## 四、`NSLock`

`NSLock` 是 Foundation 中最常见的普通互斥锁：

```swift
final class SafeCounter {
    private let lock = NSLock()
    private var value = 0

    /// 将计数加一。
    func increment() {
        lock.lock()
        defer { lock.unlock() }

        value += 1
    }

    /// 获取当前计数。
    /// - Returns: 当前计数值。
    func currentValue() -> Int {
        lock.lock()
        defer { lock.unlock() }

        return value
    }
}
```

推荐使用 `defer` 解锁。这样即使中途 `return` 或者抛出错误，也能正常释放锁。

它还支持立即尝试获取锁：

```swift
if lock.try() {
    defer { lock.unlock() }
    // 成功获得锁后执行操作
}
```

也可以限制等待时间：

```swift
if lock.lock(before: Date().addingTimeInterval(1)) {
    defer { lock.unlock() }
    // 在规定时间内获得了锁
}
```

`NSLock` 是非递归锁，同一个线程连续获取两次同一把锁，会把自己锁死：

```swift
lock.lock()
lock.lock() // 死锁
```

因此，加锁方法内部尽量不要再调用另一个会获取同一把锁的方法。

## 五、`NSRecursiveLock`

递归锁允许同一个线程重复获取同一把锁：

```swift
private let lock = NSRecursiveLock()

/// 递归处理节点。
/// - Parameter node: 当前节点。
func process(_ node: Node) {
    lock.lock()
    defer { lock.unlock() }

    for child in node.children {
        process(child)
    }
}
```

如果递归了五层，就相当于加锁五次，也必须对应解锁五次。

它适合以下场景：

- 递归函数需要保护共享状态；
- 一个加锁方法会调用另一个使用同一把锁的方法；
- 旧代码暂时无法拆分复杂的调用关系。

不要为了省事全部改成递归锁。频繁重复加锁，往往说明方法职责或者调用关系需要重新整理。

## 六、`OSAllocatedUnfairLock`

`OSAllocatedUnfairLock` 是较底层、开销较小的互斥锁，适合保护很短的操作：

```swift
import os

final class StateStore {
    private let state = OSAllocatedUnfairLock(initialState: 0)

    /// 将内部状态加一。
    func increment() {
        state.withLock { value in
            value += 1
        }
    }

    /// 获取当前状态。
    /// - Returns: 当前状态值。
    func currentValue() -> Int {
        state.withLock { value in
            value
        }
    }
}
```

“不公平”指释放锁之后，不保证等待时间最长的线程先获得锁。刚释放锁的线程甚至可能马上再次获得锁，所以理论上某些等待者可能长时间拿不到锁。

它的特点是：

- 非递归；
- 发生竞争时会阻塞，不会持续空转占用 CPU；
- 只能由加锁线程解锁；
- 不能跨越 `await`；
- 适合极短的内存读写；
- 不适合在临界区中执行网络、磁盘等耗时操作。

Swift 代码不建议直接把 `os_unfair_lock` 当作普通值类型保存，因为复制或内存地址变化可能让代码操作错误的锁。现代 Swift 代码优先使用地址稳定的 `OSAllocatedUnfairLock`。

## 七、`os_unfair_lock`

`os_unfair_lock` 是 C 层面的底层锁：

```objc
os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;

os_unfair_lock_lock(&lock);
// 修改共享数据
os_unfair_lock_unlock(&lock);
```

它是已废弃的 `OSSpinLock` 的替代方案。发生竞争时，它会进入内核等待，而不是持续循环占用 CPU。

新 Swift 代码通常直接使用 `OSAllocatedUnfairLock`，避免自己处理锁对象的稳定内存地址。

## 八、`NSCondition`

`NSCondition` 可以理解为一把互斥锁，加上“等待某个条件成立”的能力。

例如消费者发现消息队列为空，就先等待；生产者加入数据后，再唤醒消费者：

```swift
final class MessageQueue {
    private let condition = NSCondition()
    private var messages: [String] = []

    /// 添加消息并唤醒一个等待者。
    /// - Parameter message: 新消息。
    func put(_ message: String) {
        condition.lock()

        messages.append(message)
        condition.signal()

        condition.unlock()
    }

    /// 等待并取出一条消息。
    /// - Returns: 取出的消息。
    func take() -> String {
        condition.lock()
        defer { condition.unlock() }

        while messages.isEmpty {
            condition.wait()
        }

        return messages.removeFirst()
    }
}
```

`wait()` 会完成两个关键动作：

1. 暂时释放锁，让生产者能够进入；
2. 被唤醒后重新获得锁，再继续向下执行。

等待条件时必须使用 `while` 重新检查条件，不要只写一次 `if`。线程被唤醒时，条件可能已经被其他线程改变。

唤醒方式有两种：

- `signal()`：唤醒一个等待者；
- `broadcast()`：唤醒全部等待者。

## 九、`NSConditionLock`

`NSConditionLock` 把锁和一个整数状态绑定起来：

```swift
let lock = NSConditionLock(condition: 0)

// 线程 A：状态为 0 时准备数据
lock.lock(whenCondition: 0)
// 准备数据
lock.unlock(withCondition: 1)

// 线程 B：等待状态变成 1
lock.lock(whenCondition: 1)
// 消费数据
lock.unlock(withCondition: 0)
```

可以把不同整数定义成不同阶段：

```text
0：等待数据
1：数据准备完成
2：处理结束
```

它适合状态很少、执行顺序明确的场景。状态稍微复杂以后，使用 `actor`、异步序列或者明确的业务状态机通常更容易维护。

## 十、`pthread_mutex_t`

这是 POSIX 提供的底层互斥锁，在 C、C++、Objective-C 代码中比较常见：

```objc
pthread_mutex_t mutex;

pthread_mutex_init(&mutex, NULL);

pthread_mutex_lock(&mutex);
// 临界区
pthread_mutex_unlock(&mutex);

pthread_mutex_destroy(&mutex);
```

它可以通过属性配置为：

- 普通锁；
- 递归锁；
- 错误检查锁。

它的控制能力强，但需要自己负责初始化、销毁和错误处理。纯 Swift 业务代码通常不需要直接使用，底层库或者已有 C、C++ 代码中更加常见。

## 十一、`pthread_rwlock_t` 读写锁

读写锁的规则是：

- 可以有多个线程同时读取；
- 写入时只能有一个线程；
- 写入期间不能读取。

```objc
pthread_rwlock_rdlock(&rwlock);
// 读取
pthread_rwlock_unlock(&rwlock);

pthread_rwlock_wrlock(&rwlock);
// 写入
pthread_rwlock_unlock(&rwlock);
```

它适合“读特别多、写特别少”的数据，例如只偶尔更新的配置缓存。

读写锁不一定比普通互斥锁快。如果数据操作只有几行，管理读锁和写锁的成本可能更高，还可能出现写线程长时间拿不到锁。是否使用需要结合实际并发情况测量。

## 十二、`DispatchSemaphore`

信号量严格来说不是普通互斥锁，它内部维护一个计数值。

### 初始值为 1

可以达到类似互斥的效果：

```swift
private let semaphore = DispatchSemaphore(value: 1)

semaphore.wait()
defer { semaphore.signal() }

// 修改共享数据
```

### 初始值大于 1

可以限制同时进入的任务数量：

```swift
let semaphore = DispatchSemaphore(value: 3)
```

这表示最多允许三个任务同时访问资源，常用于：

- 限制并发下载数量；
- 限制数据库连接数量；
- 控制稀缺资源的使用数量。

它和互斥锁的区别是：信号量没有严格的线程所有权，一个线程执行 `wait()` 后，另一个线程也可以执行 `signal()`。

不要在主线程长时间调用 `wait()`，也不要在 Swift 并发任务中用信号量阻塞等待异步结果，否则可能造成界面卡顿或线程池耗尽。

## 十三、串行队列

串行队列虽然不是真正的锁，但可以把对共享数据的访问排成一条队：

```swift
final class SafeArray<Element> {
    private let queue = DispatchQueue(label: "com.demo.safe-array")
    private var storage: [Element] = []

    /// 添加元素。
    /// - Parameter element: 需要添加的元素。
    func append(_ element: Element) {
        queue.async {
            self.storage.append(element)
        }
    }

    /// 获取当前全部元素。
    /// - Returns: 当前数组快照。
    func values() -> [Element] {
        queue.sync {
            storage
        }
    }
}
```

它的优点是容易理解：所有访问统一放到同一条队列中。

主要风险是同步调用死锁：

```swift
queue.sync {
    queue.sync {
        // 同一个串行队列同步等待自己，发生死锁
    }
}
```

在主线程执行 `DispatchQueue.main.sync` 同样会死锁。

## 十四、并发队列加 Barrier

并发队列配合 Barrier 可以实现多读单写：

```swift
final class Cache<Key: Hashable, Value> {
    private let queue = DispatchQueue(
        label: "com.demo.cache",
        attributes: .concurrent
    )

    private var storage: [Key: Value] = [:]

    /// 读取指定值。
    /// - Parameter key: 数据键。
    /// - Returns: 对应的值，不存在时返回 nil。
    func value(for key: Key) -> Value? {
        queue.sync {
            storage[key]
        }
    }

    /// 写入指定值。
    /// - Parameters:
    ///   - value: 需要保存的值。
    ///   - key: 数据键。
    func setValue(_ value: Value, for key: Key) {
        queue.async(flags: .barrier) {
            self.storage[key] = value
        }
    }
}
```

执行规则是：

1. 多个读取可以并发执行；
2. Barrier 写入开始前，需要等待之前提交的任务完成；
3. Barrier 执行期间，其他读取和写入不能执行；
4. Barrier 完成后，队列继续执行后续任务。

Barrier 应该配合自己创建的并发队列使用，并保证所有数据访问都经过这条队列。

## 十五、Objective-C 的 `@synchronized`

Objective-C 可以直接写：

```objc
@synchronized (self) {
    // 临界区
}
```

它以传入对象作为加锁标识，并且离开代码块时自动释放。

它使用方便，也能处理异常退出，但存在以下问题：

- 锁对象比较隐蔽；
- 使用 `self` 时，外部代码也可能锁同一个对象；
- 如果传入对象为 `nil`，代码不会真正得到保护；
- 难以控制尝试加锁和超时行为；
- 通常比更直接的底层锁开销大。

维护 Objective-C 旧代码时比较常见，新代码更适合明确持有一把专用锁。

## 十六、`actor` 和 `MainActor`

`actor` 不是传统锁，但它可以通过状态隔离避免数据竞争：

```swift
actor UserStore {
    private var users: [String: User] = [:]

    /// 保存用户。
    /// - Parameter user: 需要保存的用户。
    func save(_ user: User) {
        users[user.id] = user
    }

    /// 获取用户。
    /// - Parameter id: 用户 ID。
    /// - Returns: 对应用户，不存在时返回 nil。
    func user(for id: String) -> User? {
        users[id]
    }
}
```

外部访问时需要进入 Actor 的隔离域：

```swift
await store.save(user)
```

Actor 适合：

- 异步业务状态；
- 网络请求状态；
- 缓存管理；
- 多个异步任务共同访问的数据。

传统锁获取不到时会阻塞线程；Actor 通过异步等待，让当前任务暂停并允许执行资源处理其他任务。

### Actor 可重入

Actor 方法执行到 `await` 时，其他任务可以进入同一个 Actor：

```swift
actor Store {
    private var status = "idle"

    /// 加载数据。
    func load() async {
        status = "loading"

        let data = await request()

        // await 期间，其他任务可能已经修改 status。
        status = "finished"
        consume(data)
    }
}
```

因此，不能认为一个 Actor 方法从开始到结束期间，状态始终不会被其他任务修改。每次经过 `await` 后，都应该重新确认依赖的状态。

UI 状态通常交给 `MainActor`：

```swift
@MainActor
final class ViewModel {
    private(set) var title = ""

    /// 更新标题。
    /// - Parameter title: 新标题。
    func updateTitle(_ title: String) {
        self.title = title
    }
}
```

## 十七、原子操作 `Atomic`

原子操作也不是普通锁，适合保护一个简单值：

```swift
import Synchronization

let count = Atomic<Int>(0)
count.wrappingAdd(1, ordering: .relaxed)
```

适合的场景包括：

- 计数器；
- 取消标记；
- 简单状态位；
- 单个引用的交换。

它不适合保护多个具有关联关系的数据：

```swift
var user: User?
var status: Status
```

如果 `user` 和 `status` 必须一起变化，就应该使用 `Mutex`、其他互斥锁或者 Actor。否则可能读到“新 user 加旧 status”的不一致组合。

原子操作还涉及内存顺序，例如 relaxed、acquire 和 release。除非已经明确理解状态之间的先后关系，否则优先使用更高层的同步方式。

## 十八、常见错误

### 1. 锁的范围太大

```swift
lock.lock()

requestNetwork()
writeLargeFile()

lock.unlock()
```

网络和磁盘操作耗时不可控，会导致其他线程一直等待。更合理的做法是先在锁外完成耗时工作，只在更新共享状态时短暂加锁。

### 2. 在持锁期间执行 `await`

```swift
lock.lock()
await requestData()
lock.unlock()
```

这种写法很危险。任务恢复时可能已经运行在其他线程，而且等待期间锁会一直被占用。应该先完成异步操作，再对结果进行短暂加锁更新。

### 3. 两把锁的获取顺序不一致

线程 A：

```text
先获取 Lock1，再获取 Lock2
```

线程 B：

```text
先获取 Lock2，再获取 Lock1
```

两个线程都在等待对方释放锁，就会发生死锁。项目中应该规定固定的加锁顺序。

### 4. 只保护属性，没有保护完整操作

即使数组的 getter 和删除方法各自有锁，下面的整体操作仍然不是原子的：

```swift
if !safeArray.isEmpty {
    safeArray.removeFirst()
}
```

判断完成后，另一个线程可能已经删除了元素。应该把“判断和删除”放到同一次加锁中：

```swift
/// 在数组非空时删除第一个元素。
/// - Returns: 被删除的元素，数组为空时返回 nil。
func removeFirstIfPresent() -> Element? {
    lock.lock()
    defer { lock.unlock() }

    guard !storage.isEmpty else {
        return nil
    }

    return storage.removeFirst()
}
```

### 5. 不是所有访问都经过同一套同步机制

如果十个访问点里有九个使用锁，另一个直接修改变量，锁的保护仍然会失效。共享状态的所有读写都必须遵守同一套同步规则。

### 6. 把 Objective-C 的 `atomic` 属性当作线程安全

`atomic` 只保证一次 getter 或 setter 调用不会读到一半的数据，并不保证多个步骤组成的业务操作具有原子性：

```objc
self.count = self.count + 1;
```

这里实际包含读取、计算和写入三个步骤，多个线程同时执行仍然可能丢失更新。

### 7. 认为 Swift 的 `lazy` 属性天然线程安全

普通实例的 `lazy` 属性不应该被当作并发初始化方案。多个线程第一次同时访问时，不能仅依赖 `lazy` 保证业务状态只初始化一次。需要使用明确的同步机制，或者把状态放进 Actor 隔离域。

## 十九、如何选择

可以按照下面的方向选择：

- Swift 6 中的同步共享状态：优先考虑 `Mutex`；
- 普通同步代码：使用 `NSLock`；
- 极短且调用频繁的临界区：测量后考虑 `OSAllocatedUnfairLock`；
- 异步业务状态：优先使用 `actor`；
- UI 数据：使用 `@MainActor`；
- 限制并发数量：使用 `DispatchSemaphore`；
- 需要等待业务条件：使用 `NSCondition`；
- 读很多、写很少：考虑并发队列加 Barrier 或 `pthread_rwlock_t`；
- 递归调用无法拆开：使用 `NSRecursiveLock`；
- 简单计数器和标志位：使用 `Atomic`。

选择时还要考虑：

1. 临界区是否为同步代码；
2. 是否需要跨越异步调用；
3. 数据是一项简单值，还是多个值组成的完整状态；
4. 读取和写入的比例；
5. 是否存在递归调用；
6. 项目的系统版本和 Swift 工具链是否支持对应 API。

## 二十、如何检查数据竞争

锁是否正确不能只靠阅读代码判断。可以在 Xcode 中打开 Thread Sanitizer：

```text
Product
→ Scheme
→ Edit Scheme
→ Run
→ Diagnostics
→ Thread Sanitizer
```

Thread Sanitizer 可以发现多个线程在缺少同步的情况下访问同一块内存的问题。它依赖运行时覆盖，所以没有运行到的代码路径仍然无法被发现，需要配合自动化检查和关键业务回归。

## 二十一、一段口语化总结

锁就是给共享数据加一道门。同一时间只让一个线程进去修改，其他线程先在门口等着。

普通同步代码可以用 `NSLock` 或 Swift 6 的 `Mutex`；特别短且高频的操作可以考虑 `OSAllocatedUnfairLock`；异步状态更适合放进 Actor；多读单写可以使用并发队列加 Barrier；限制同时执行的任务数量则使用信号量。

使用锁时最重要的不是选择名字最底层的锁，而是保证所有访问都走同一套规则、临界区足够短、持锁期间没有耗时操作和 `await`，多把锁还要保持固定的获取顺序。

## 参考资料

- [Apple：Mutex](https://developer.apple.com/documentation/synchronization/mutex)
- [Apple：OSAllocatedUnfairLock](https://developer.apple.com/documentation/os/osallocatedunfairlock)
- [Apple：os_unfair_lock_lock](https://developer.apple.com/documentation/os/os_unfair_lock_lock)
- [Apple：NSConditionLock](https://developer.apple.com/documentation/foundation/nsconditionlock)
- [Apple：Dispatch Queue](https://developer.apple.com/documentation/dispatch/dispatch-queue)
- [Apple：Dispatch Barrier](https://developer.apple.com/documentation/dispatch/dispatch-barrier)
- [Swift：Concurrency](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/concurrency/)
- [Apple：Diagnosing memory, thread, and crash issues early](https://developer.apple.com/documentation/xcode/diagnosing-memory-thread-and-crash-issues-early)
