# iOS 多线程与线程安全

> iOS 并发问题可以按五条主线理解：**并发工具选型、共享数据保护、数据竞争与故障类型、多读单写、Swift Concurrency 与 UI 隔离**。`atomic`、锁、队列和 Actor 解决的问题不同，不能互相简单等同。

## 一、进程、线程、并发与并行

### 1.1 进程

App 启动后，系统为它创建进程。进程拥有独立的：

- 虚拟地址空间。
- 堆内存。
- 全局变量。
- 文件描述符。
- 系统资源。

### 1.2 线程

线程是 CPU 调度和执行任务的基本单位。

同一进程中的线程：

- 各自拥有栈、寄存器和执行路径。
- 共享堆对象、全局变量、文件和其他进程资源。

正因为多个线程共享堆数据，才会出现数据竞争和状态一致性问题。

### 1.3 并发与并行

- 并发：多个任务在一段时间内交替推进。
- 并行：多个任务在同一时刻由多个 CPU 核心同时执行。

单核设备也能并发，但不能真正同时执行多个 CPU 任务。

## 二、为什么需要多线程

主线程主要负责：

- 处理用户触摸。
- UIKit/SwiftUI 界面更新。
- 布局、绘制和动画提交。
- 主 RunLoop 事件。
- 部分系统回调。

不适合长期放在主线程的任务：

- 大量 JSON 解析。
- 图片解码和处理。
- 大文件读写。
- 数据库批量操作。
- 视频处理。
- 复杂算法或指标计算。
- 同步网络请求。

基本原则：

```text
耗时计算和 I/O
→ 后台执行

UI 状态和界面更新
→ 主线程或 MainActor
```

但把任务放到后台不代表问题已经解决。只要多个执行单元访问同一份可变数据，就必须考虑线程安全。

## 三、iOS 常用并发方案

从底层到上层：

1. pthread。
2. NSThread。
3. GCD。
4. NSOperation/OperationQueue。
5. Swift Concurrency。

普通业务主要使用：

```text
Swift Concurrency
GCD
OperationQueue
```

pthread 和 NSThread 常用于底层、专用线程或特殊 RunLoop 需求。

## 四、pthread

```c
pthread_t thread;
pthread_create(&thread, NULL, task, NULL);
```

特点：

- 直接创建和控制线程。
- 可以使用 pthread mutex、condition、rwlock。
- 控制粒度低，代码复杂。
- 需要自行处理生命周期、同步和资源释放。

适用场景：

- C/C++ 底层库。
- 跨平台底层代码。
- 特殊线程调度需求。
- 使用 `pthread_rwlock` 实现读写锁。

普通 iOS 业务一般不直接用 pthread 创建线程。

## 五、NSThread

```objc
NSThread *thread = [[NSThread alloc] initWithBlock:^{
    @autoreleasepool {
        [self doSomething];
    }
}];

[thread start];
```

特点：

- 面向对象的线程封装。
- 可以创建长期存活的线程。
- 可以设置线程名称和优先级。
- 可以运行独立 RunLoop。
- 需要自己管理任务、RunLoop 和 Autorelease Pool。

适用场景：

- 长期驻留的专用线程。
- 有线程亲和性的资源。
- 需要独立 RunLoop 接收 Port、Timer 或事件。
- 某些音视频、通信或底层 SDK。

不适合大量短任务，频繁创建线程会带来栈内存、调度和上下文切换成本。

## 六、GCD

GCD 使用队列组织任务，由系统线程池调度执行。

### 6.1 串行队列

```objc
dispatch_queue_t queue =
    dispatch_queue_create("com.demo.serial",
                          DISPATCH_QUEUE_SERIAL);
```

同一串行队列中的任务依次执行：

```text
任务 A
→ 任务 B
→ 任务 C
```

串行队列不等于固定线程。不同任务可能运行在不同物理线程，但队列保证任务不会同时执行。

适用场景：

- 保护共享可变状态。
- 数据库顺序操作。
- 网络连接状态机。
- 文件顺序写入。
- 蓝牙或 WebSocket 命令队列。

### 6.2 并发队列

```objc
dispatch_queue_t queue =
    dispatch_queue_create("com.demo.concurrent",
                          DISPATCH_QUEUE_CONCURRENT);
```

多个任务可以同时推进：

```text
任务 A ─────────
任务 B ─────
任务 C ───────────
```

适用场景：

- 相互独立的计算。
- 多张图片并行处理。
- 多个互不依赖的请求。
- 多读单写数据结构。

### 6.3 `dispatch_async`

```objc
dispatch_async(queue, ^{
    [self doSomething];
});
```

- 提交后调用方立即返回。
- 不等待任务执行完成。
- 适合异步处理。

### 6.4 `dispatch_sync`

```objc
dispatch_sync(queue, ^{
    [self doSomething];
});
```

- 调用方等待任务完成。
- 可以同步取得结果。
- 使用不当容易死锁。

主线程同步提交到主队列：

```objc
dispatch_sync(dispatch_get_main_queue(), ^{
    // 当前已经在主线程时会死锁
});
```

```text
主线程等待主队列任务完成
主队列任务等待主线程空闲
→ 相互等待
→ 死锁
```

串行队列同步提交到自己也会死锁：

```objc
dispatch_async(serialQueue, ^{
    dispatch_sync(serialQueue, ^{
        // 无法执行
    });
});
```

### 6.5 DispatchGroup

适合等待一组任务完成：

```objc
dispatch_group_t group = dispatch_group_create();

dispatch_group_async(group, queue, ^{
    [self taskA];
});

dispatch_group_async(group, queue, ^{
    [self taskB];
});

dispatch_group_notify(group, dispatch_get_main_queue(), ^{
    [self updateUI];
});
```

Group 负责组织完成关系，不自动解决任务内部的数据竞争。

### 6.6 DispatchSemaphore

```objc
dispatch_semaphore_t semaphore =
    dispatch_semaphore_create(3);
```

适合限制并发资源数量，例如最多并行上传三个文件。

不要在主线程用 Semaphore 等待异步结果，否则可能阻塞 UI 或死锁。

## 七、NSOperation 与 OperationQueue

```objc
NSBlockOperation *operation =
    [NSBlockOperation blockOperationWithBlock:^{
        [self doSomething];
    }];

NSOperationQueue *queue = [[NSOperationQueue alloc] init];
[queue addOperation:operation];
```

Operation 提供：

- 任务取消。
- 任务依赖。
- 最大并发数。
- Ready、Executing、Finished 等状态。
- 优先级和 QoS。
- KVO 状态观察。

依赖关系：

```objc
[operationB addDependency:operationA];
```

表示 B 在 A 完成后才能执行。

适用场景：

- 图片下载、解码、缓存流水线。
- 多步骤任务编排。
- 可取消的批量任务。
- 有依赖关系的任务图。
- 需要限制并发数量的任务。

注意：`cancel` 通常只是设置取消状态，任务内部需要主动检查：

```objc
if (operation.isCancelled) {
    return;
}
```

## 八、Swift Concurrency

主要能力：

- `async/await`。
- `Task`。
- `async let`。
- `TaskGroup`。
- Actor。
- MainActor。
- Sendable。

### 8.1 async/await

```swift
func loadData() async throws -> Data {
    try await networkService.request()
}
```

`await` 表示当前 Task 可能挂起，把执行资源让给其他任务。

必须区分：

- `async` 不等于一定在后台线程。
- `await` 不等于创建线程。
- Swift Concurrency 调度的是 Task，而不是让开发者直接操作线程。
- 同一个 Task 在不同阶段可能运行于不同线程。

### 8.2 Task

```swift
let task = Task {
    let data = try await loadData()
    return data
}
```

取消是协作式的：

```swift
try Task.checkCancellation()
```

调用 `cancel()` 不会强制杀死正在运行的代码，任务自身需要响应取消。

### 8.3 async let

适合固定数量的并行任务：

```swift
async let profile = loadProfile()
async let orders = loadOrders()

let result = try await (profile, orders)
```

### 8.4 TaskGroup

适合动态数量的并行任务：

```swift
let images = await withTaskGroup(of: UIImage?.self) { group in
    for url in urls {
        group.addTask {
            await loadImage(url)
        }
    }

    var result: [UIImage] = []

    for await image in group {
        if let image {
            result.append(image)
        }
    }

    return result
}
```

适合批量下载、多文件处理和动态并行计算。

## 九、并发工具选型

| 场景 | 推荐方案 |
| --- | --- |
| 普通异步网络请求 | async/await |
| 固定数量并行异步任务 | async let |
| 动态数量并行任务 | TaskGroup |
| 保护 Swift 可变状态 | Actor |
| UIKit/SwiftUI 更新 | MainActor、主队列 |
| Objective-C 异步任务 | GCD、OperationQueue |
| 任务有依赖和取消 | OperationQueue |
| 简单串行状态保护 | 串行队列 |
| 多读少写 | 并发队列 + Barrier、读写锁 |
| 长驻且需要 RunLoop | NSThread |
| C/C++ 底层同步 | pthread |
| 很小的同步临界区 | NSLock、os_unfair_lock 等 |
| 等待条件成立 | NSCondition、pthread condition |
| 限制并发资源数量 | Semaphore、OperationQueue |

## 十、什么是线程安全

如果一段代码被多个执行单元并发调用时，仍然得到正确、稳定、可预测的结果，就可以称为线程安全。

线程安全不只是“不崩溃”，还包括：

- 数据没有丢失。
- 状态没有被覆盖。
- 多个字段保持一致。
- 操作顺序符合业务要求。
- 不读取中间状态。
- 不出现旧数据覆盖新数据。
- 不发生死锁、饥饿等活性问题。

## 十一、什么是数据竞争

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

## 十二、数据竞争会不会闪退

不一定。可能出现三类结果。

### 12.1 静默数据异常

- 计数丢失。
- 余额和流水不一致。
- 数组状态与索引不一致。
- 新请求结果被旧请求覆盖。
- 用户 A 的数据出现在用户 B 页面。
- K 线最后一根被旧行情覆盖。

App 不一定崩溃，但业务数据已经错误。这类问题通常比直接 Crash 更难排查。

### 12.2 偶发闪退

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

### 12.3 暂时正常

某一次调度顺序刚好得到正确结果，不代表代码线程安全，只是问题暂时没有暴露。

结论：

> 数据竞争可能导致闪退，也可能只产生异常数据，还可能暂时没有可观察现象。

## 十三、Data Race 与 Race Condition

### 13.1 Data Race

多个执行单元没有同步地读写同一块可变内存，至少一个是写操作。

这是内存访问层面的竞争，可能产生未定义行为、数据损坏或 Crash。

### 13.2 Race Condition

程序结果依赖任务完成顺序，即使单次内存访问都有锁，也可能产生业务竞态。

例如：

```text
检查库存充足
→ await 网络确认
→ 扣减库存
```

在 `await` 期间其他任务可能改变库存。这里不一定存在同时写内存，但业务判断已经过期。

## 十四、原子性不等于线程安全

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

## 十五、Objective-C 的 atomic 与 nonatomic

### 15.1 atomic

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

### 15.2 nonatomic

```objc
@property (nonatomic, strong) NSObject *object;
```

特点：

- 不提供单次 getter/setter 的原子访问保证。
- 开销更低。
- iOS UI 和业务属性通常使用 `nonatomic`。
- 线程安全由更高层的队列、锁或 Actor 保证。

### 15.3 为什么 iOS 常用 nonatomic

- UI 状态通常只在主线程访问。
- `atomic` 无法保证完整业务操作安全。
- 统一队列或锁更容易保护整体不变量。
- `nonatomic` 行为和性能更明确。

## 十六、锁的分类

### 16.1 NSLock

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

### 16.2 NSRecursiveLock

允许同一线程重复获取同一把锁，适用于递归调用必须进入同一临界区的情况。

不应为了掩盖设计错误而随意使用递归锁。

### 16.3 os_unfair_lock

适合非常短的底层临界区：

- 不支持递归。
- 不保证公平调度。
- 必须严格配对解锁。
- 不应持锁执行耗时工作。

Swift 中应通过安全封装使用，避免错误复制底层锁值。

### 16.4 NSCondition

用于等待某个条件成立：

```text
消费者检查没有数据
→ wait

生产者生产数据
→ signal
```

通常需要使用循环反复检查条件，防止条件变化或虚假唤醒。

### 16.5 Semaphore

```swift
let semaphore = DispatchSemaphore(value: 3)
```

适合限制同时使用资源的任务数量。

二值 Semaphore 可以实现互斥，但不应作为所有锁问题的默认方案。尤其不要在主线程等待异步任务。

## 十七、串行队列保护状态

```objc
dispatch_queue_t stateQueue =
    dispatch_queue_create("com.demo.state",
                          DISPATCH_QUEUE_SERIAL);
```

写入：

```objc
dispatch_async(stateQueue, ^{
    self->_items = newItems;
});
```

读取：

```objc
__block NSArray *result;

dispatch_sync(stateQueue, ^{
    result = [self->_items copy];
});
```

同一串行队列的任务不会同时执行，因此可以避免数据竞争。

注意：

- 不要在队列内部同步提交到同一串行队列。
- 不要把受保护的可变对象直接返回给外部继续修改。
- 外部回调最好在离开受保护队列后执行。

## 十八、多读单写模型

多读单写的规则：

- 多个读取可以并发。
- 写入必须独占。
- 写入期间不能读取。
- 读取期间不能写入。

适合：

- 配置中心。
- 内存缓存。
- 行情快照。
- 路由表。
- 读多写少的数据仓库。

## 十九、并发队列加 Barrier

```objc
@interface DataStore ()
@property (nonatomic, strong) NSMutableDictionary *storage;
@property (nonatomic) dispatch_queue_t queue;
@end

- (instancetype)init {
    self = [super init];
    if (self) {
        _storage = [NSMutableDictionary dictionary];
        _queue = dispatch_queue_create(
            "com.demo.datastore",
            DISPATCH_QUEUE_CONCURRENT
        );
    }
    return self;
}
```

同步读取：

```objc
- (id)valueForKey:(NSString *)key {
    __block id value;

    dispatch_sync(self.queue, ^{
        value = self.storage[key];
    });

    return value;
}
```

Barrier 写入：

```objc
- (void)setValue:(id)value forKey:(NSString *)key {
    dispatch_barrier_async(self.queue, ^{
        self.storage[key] = value;
    });
}
```

执行关系：

```text
读 A ─────────
读 B ───────
读 C ──────────

      等待读任务完成
             ↓
        Barrier 写入
             ↓
       后续读取继续
```

Barrier：

1. 等待之前提交的任务完成。
2. 独占执行写任务。
3. 写任务完成后允许后续任务执行。

重要限制：Barrier 应用于自建并发队列，不要依赖它在全局并发队列上实现独占写语义。

### 19.1 返回可变对象的问题

即使字典本身受到队列保护，如果把可变对象直接返回给外部，外部仍可能绕开队列并发修改。

更安全的方式：

- 返回不可变对象。
- 返回副本或值类型快照。
- 将所有对象操作也放进受保护队列。

## 二十、pthread 读写锁

```c
pthread_rwlock_t rwlock;
pthread_rwlock_init(&rwlock, NULL);
```

读取：

```c
pthread_rwlock_rdlock(&rwlock);
// 读取
pthread_rwlock_unlock(&rwlock);
```

写入：

```c
pthread_rwlock_wrlock(&rwlock);
// 写入
pthread_rwlock_unlock(&rwlock);
```

特点：

- 多个读锁可以同时存在。
- 写锁具有独占性。
- 适合读多写少的底层场景。
- 写入频繁时不一定比普通互斥锁更快。
- 需要关注读者或写者饥饿问题。

## 二十一、Actor

Actor 是 Swift Concurrency 隔离共享可变状态的机制。

```swift
actor Account {
    private var balance: Decimal = 0

    func deposit(_ amount: Decimal) {
        balance += amount
    }

    func currentBalance() -> Decimal {
        balance
    }
}
```

Actor 外部访问：

```swift
await account.deposit(100)
let balance = await account.currentBalance()
```

Actor 保证：

- Actor 隔离状态一次只由一个任务访问。
- 防止传统意义上的同时内存读写。
- 编译器可以检查许多跨隔离访问。
- 不必为每个属性手动加锁。

适合：

- 内存缓存。
- 登录态。
- Token 刷新状态。
- 行情数据仓库。
- 下载状态。
- 共享计数器。

## 二十二、Actor 可重入与逻辑竞态

Actor 可以防止数据竞争，但不能自动防止所有业务竞态。

```swift
actor BankAccount {
    private var balance = 100

    func withdraw(_ amount: Int) async -> Bool {
        guard balance >= amount else {
            return false
        }

        await verifyTransaction()

        balance -= amount
        return true
    }
}
```

可能发生：

```text
任务 A 检查 balance = 100
→ 遇到 await，Actor 允许其他任务进入

任务 B 检查 balance = 100
→ 遇到 await

任务 A 恢复，扣除 80
任务 B 恢复，再扣除 80
```

这是 Actor Reentrancy。

Actor 保证同一时刻不会有两个任务执行隔离代码，但方法在 `await` 处挂起后，其他任务可以进入 Actor。

解决思路：

- 不让关键“检查—修改”跨越 `await`。
- `await` 返回后重新校验状态。
- 先预留状态，再执行异步工作。
- 使用事务 ID、版本号或状态机。
- 失败时设计补偿或回滚。

## 二十三、Actor 是否支持多读单写

普通 Actor 更接近串行隔离：

```text
读操作
→ 写操作
→ 读操作
```

Actor 不会因为一个方法只读就自动让多个读取并行。

如果读取非常频繁，可以：

- Actor 内维护权威可变状态。
- 生成不可变、Sendable 快照。
- 外部并行读取快照。
- 重计算在 Actor 外执行，最终结果回 Actor 提交。

```swift
struct MarketSnapshot: Sendable {
    let symbol: String
    let price: Decimal
    let timestamp: Date
}

actor MarketStore {
    private var snapshot: MarketSnapshot?

    func update(_ value: MarketSnapshot) {
        snapshot = value
    }

    func currentSnapshot() -> MarketSnapshot? {
        snapshot
    }
}
```

## 二十四、Sendable

`Sendable` 表示一个值可以安全跨并发隔离域传递。

```swift
struct UserSnapshot: Sendable {
    let id: String
    let name: String
}
```

通常适合 Sendable 的类型：

- 不可变值类型。
- 成员都是 Sendable 的 Struct。
- Actor 引用。
- 经过正确同步保护的类型。

包含可变引用状态的 Class 通常不能自动认为是线程安全的：

```swift
final class UserCache {
    var users: [User] = []
}
```

`@unchecked Sendable` 表示开发者自己承诺线程安全，编译器不再检查：

```swift
final class UserCache: @unchecked Sendable {
    // 必须自行提供完整同步机制
}
```

它不能用来单纯消除并发警告。

## 二十五、MainActor

MainActor 是用于隔离主线程相关状态和 UI 操作的全局 Actor。

```swift
@MainActor
final class ProfileViewModel: ObservableObject {
    @Published var name = ""
    @Published var isLoading = false

    func updateName(_ value: String) {
        name = value
    }
}
```

调用：

```swift
await MainActor.run {
    viewModel.updateName("Tom")
}
```

或者：

```swift
Task { @MainActor in
    viewModel.name = "Tom"
}
```

不要在 MainActor 中执行大量同步计算：

```swift
@MainActor
func calculateIndicators() {
    // 大量 CPU 计算仍会阻塞 UI
}
```

正确方向：

```text
后台计算不可变结果
→ 完成后回 MainActor
→ 更新 UI 状态
```

## 二十六、UIKit 的线程规则

UIKit 绝大多数 UI 操作只能在主线程执行：

```objc
dispatch_async(dispatch_get_main_queue(), ^{
    self.label.text = @"Finished";
});
```

后台线程适合：

- 网络。
- JSON 解析。
- 图片处理。
- 数据库。
- 算法计算。

主线程适合：

- 修改 View。
- 修改约束。
- 刷新列表。
- 页面跳转。
- 更新动画和交互状态。

后台更新 UIKit 可能：

- 立即 Crash。
- 触发 Main Thread Checker。
- 偶发界面错乱。
- 暂时看起来正常。
- 在特定设备或系统版本才暴露。

## 二十七、SwiftUI 的线程与原子性

### 27.1 状态包装器不等于线程同步

```swift
@State private var count = 0
```

`@State` 负责 SwiftUI View 状态和刷新关系，不是通用原子变量。

同样：

- `@StateObject` 不等于线程安全。
- `@ObservedObject` 不等于线程安全。
- `@Published` 不等于线程安全。
- Observation 不等于自动加锁。
- Combine Publisher 不等于自动切换主线程。

这些能力主要负责状态观察和 UI 更新，不负责任意后台线程同步。

### 27.2 UI 状态使用 MainActor

```swift
@MainActor
@Observable
final class UserViewModel {
    var users: [User] = []
    var isLoading = false

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let result = await service.loadUsers()
        users = result
    }
}
```

建议：

```text
ViewModel 的 UI 可观察状态
→ MainActor

网络、数据库、解析、重计算
→ 非 MainActor 的服务或 Actor

最终结果
→ 回 MainActor 提交
```

### 27.3 async 不会自动后台化

```swift
@MainActor
func load() async {
    let result = heavySynchronousCalculation()
    users = result
}
```

即使函数是 `async`，同步计算仍然在 MainActor 上执行并阻塞 UI。

### 27.4 并发修改 SwiftUI 状态的结果

可能出现：

- 后台发布状态的运行时警告。
- 页面闪烁。
- 旧数据覆盖新数据。
- 列表 diff 与数据源不一致。
- 偶发 Crash。
- 严格并发模式下的编译警告或错误。

## 二十八、Swift 是否有 atomic 属性

Swift 没有 Objective-C 那样的：

```objc
@property (atomic)
```

Swift 中需要明确使用：

- Actor。
- MainActor。
- 串行队列。
- 锁。
- 读写锁。
- 原子操作。
- 不可变值和快照。

下面不是整体原子操作：

```swift
var count = 0
count += 1
```

即使某些硬件上 Int 的单次读取或写入不会撕裂，也不能说明“读取—计算—写回”是线程安全的。

## 二十九、Atomic、锁、队列和 Actor

| 机制 | 保护粒度 | 适用场景 |
| --- | --- | --- |
| 原子操作 | 单个数值或指针的特定操作 | 计数器、状态位、底层无锁结构 |
| Lock | 一段同步临界区 | 小范围同步共享状态 |
| 串行队列 | 一组顺序任务 | 状态机、Objective-C 业务状态 |
| 读写锁 | 多读单写 | 读多写少的数据结构 |
| Actor | Swift 隔离域 | 异步业务状态、现代 Swift 并发 |
| MainActor | UI 隔离域 | UIKit、SwiftUI 状态 |

原子操作还可能涉及内存顺序：

- relaxed。
- acquire。
- release。
- acquire-release。
- sequentially consistent。

普通业务不应在没有明确性能数据和并发经验时自行实现复杂无锁数据结构。

## 三十、其他并发故障类型

### 30.1 Deadlock

多个线程或任务互相等待：

```text
线程 A 持有 Lock 1，等待 Lock 2
线程 B 持有 Lock 2，等待 Lock 1
```

### 30.2 Livelock

任务仍在不断运行和重试，但彼此退让或冲突，始终没有实际进展。

### 30.3 Starvation

某个任务长期得不到执行机会，例如持续有读者进入导致写者长期等待。

### 30.4 Priority Inversion

高优先级任务等待低优先级任务持有的资源，中优先级任务又不断抢占低优先级任务，使高优先级任务被间接阻塞。

### 30.5 Thread Explosion

大量阻塞任务可能导致线程数增长，造成：

- 栈内存开销。
- 上下文切换。
- CPU 争抢。
- 性能下降。

Swift Concurrency 中也不应长时间阻塞协作线程池。

## 三十一、线程安全设计原则

### 31.1 优先不可变数据

```swift
struct Snapshot: Sendable {
    let items: [Item]
    let version: Int
}
```

不可变值比共享可变对象更容易安全传递。

### 31.2 明确唯一状态拥有者

让可变状态统一由以下之一管理：

- 一个 Actor。
- 一条串行队列。
- MainActor。
- 一把明确的锁。

不要让同一个数组有时在主线程修改，有时又在后台队列修改。

### 31.3 把整体操作放入临界区

错误：

```swift
lock.lock()
let value = count
lock.unlock()

let newValue = value + 1

lock.lock()
count = newValue
lock.unlock()
```

读取和写入分别加锁，整体仍然竞争。

正确：

```swift
lock.lock()
count += 1
lock.unlock()
```

### 31.4 缩小临界区

```swift
lock.lock()
let snapshot = sharedData
lock.unlock()

process(snapshot)
```

不要持锁执行耗时计算。

### 31.5 不在锁内调用未知外部代码

外部回调可能：

- 再次获取同一把锁。
- 阻塞。
- 同步提交队列。
- 修改其他共享状态。

应先复制必要数据并释放锁，再调用外部代码。

### 31.6 固定加锁顺序

如果必须获得多把锁，应统一顺序：

```text
始终先 Lock A
再 Lock B
```

防止不同代码路径反向加锁造成死锁。

### 31.7 UI 状态统一 MainActor

不要由多个后台队列直接修改 UIKit 或 SwiftUI 可观察状态。

### 31.8 处理取消和过期结果

```text
请求 A 发出
→ 请求 B 发出
→ B 先返回并显示
→ A 后返回覆盖 B
```

解决：

- 取消旧 Task。
- 使用 requestID 或版本号。
- 提交结果前检查当前页面参数。
- Actor 内维护状态版本。
- Combine 使用 `switchToLatest`。

## 三十二、线程安全缓存示例

### 32.1 Actor 方案

```swift
actor ImageCache {
    private var storage: [URL: UIImage] = [:]

    func image(for url: URL) -> UIImage? {
        storage[url]
    }

    func insert(_ image: UIImage, for url: URL) {
        storage[url] = image
    }

    func removeAll() {
        storage.removeAll()
    }
}
```

### 32.2 GCD 多读单写方案

```swift
final class ImageCache {
    private var storage: [URL: UIImage] = [:]

    private let queue = DispatchQueue(
        label: "com.demo.image-cache",
        attributes: .concurrent
    )

    func image(for url: URL) -> UIImage? {
        queue.sync {
            storage[url]
        }
    }

    func insert(_ image: UIImage, for url: URL) {
        queue.async(flags: .barrier) {
            self.storage[url] = image
        }
    }
}
```

注意：

- Barrier 使用自建并发队列。
- 异步写入后立即读取时，要明确是否要求读到最新值。
- 需要等待写入完成时，应提供清晰的 async 或同步接口，不能靠延时猜测。

## 三十三、检测线程问题

### 33.1 Thread Sanitizer

Xcode：

```text
Scheme
→ Diagnostics
→ Thread Sanitizer
```

可发现很多数据竞争和锁使用问题。

限制：

- 只能发现测试过程中实际运行到的路径。
- 有明显性能开销。
- 没有报告不代表一定线程安全。
- 不能自动识别所有业务逻辑竞态。

### 33.2 Main Thread Checker

用于检测 UIKit/AppKit 是否在后台线程调用。

### 33.3 Instruments

可以使用：

- Time Profiler。
- System Trace。
- Thread State。
- Points of Interest。
- Hangs。

观察锁等待、线程阻塞、队列拥堵、主线程耗时和优先级问题。

### 33.4 日志

建议记录：

- Task、请求或业务 ID。
- 队列/线程信息。
- 状态版本。
- 开始、挂起、恢复、取消和完成时间。
- 当前页面或业务上下文。

## 三十四、常见判断题

### 34.1 `nonatomic` 一定不安全吗？

不一定。如果属性只在主线程或同一串行队列访问，可以是安全的。线程安全取决于整体访问约束。

### 34.2 `atomic` 一定线程安全吗？

不是。它主要保证单次 getter/setter，不保证复合操作和可变对象内部安全。

### 34.3 串行队列等于固定线程吗？

不等于。串行队列保证任务不同时执行，不保证总是同一个物理线程。

### 34.4 Actor 等于线程吗？

不等于。Actor 是状态隔离域，Task 由 Swift Concurrency 调度到线程池。

### 34.5 async 函数一定在后台线程吗？

不一定。`async` 表示函数可以挂起，不代表执行位置。

### 34.6 await 会阻塞线程吗？

通常不会像同步等待那样占住线程。Task 会挂起，让执行资源处理其他任务。

### 34.7 Actor 能解决所有竞态吗？

不能。Actor 能避免隔离状态的数据竞争，但跨 `await` 仍会出现逻辑竞态。

### 34.8 多线程访问数组一定闪退吗？

不一定。可能闪退，也可能出现错误数据，甚至暂时正常。未同步并发访问本身就是风险。

## 三十五、面试回答顺序

面试官问“谈谈 iOS 多线程”时，可以按下面顺序回答：

1. iOS 常用 pthread、NSThread、GCD、OperationQueue 和 Swift Concurrency。
2. 说明每种工具的抽象层级和适用场景。
3. 引出共享堆数据会产生 Data Race 和 Race Condition。
4. 说明数据竞争可能 Crash，也可能静默数据异常。
5. 介绍串行队列、锁、Barrier、读写锁和 Actor。
6. 说明 `atomic` 只保护单次访问，不等于完整线程安全。
7. 说明 SwiftUI 状态应由 MainActor 隔离，`@State/@Published` 不自动保证线程安全。
8. 说明 Actor 可重入，跨 `await` 仍要防逻辑竞态。
9. 最后补充死锁、饥饿、优先级反转、Thread Sanitizer 和工程实践。

## 三十六、面试精简回答

> iOS 常用并发方案可以分为 pthread/NSThread、GCD、OperationQueue 和 Swift Concurrency。普通业务优先使用 async/await 和 Actor；Objective-C 或队列型任务常使用 GCD；有依赖、取消和并发数量控制的任务适合 OperationQueue；需要专用线程和 RunLoop 时才使用 NSThread。  
>  
> 线程安全的核心是避免多个执行单元未同步访问同一份可变数据。数据竞争不一定崩溃，也可能产生丢失更新、旧数据覆盖新数据和状态不一致等静默错误。可以使用串行队列、锁、读写锁、并发队列加 Barrier 或 Actor 保护状态。多读单写通常使用自建并发队列同步读取、Barrier 独占写入，或者 pthread 读写锁。  
>  
> Objective-C 的 `atomic` 主要保证单次 getter/setter 不暴露中间状态，不保证 `count = count + 1` 这样的复合操作，也不保护可变对象内部。Swift 没有同类属性关键字，需要显式使用 Actor、锁、队列或原子操作。  
>  
> SwiftUI 的 `@State`、`@Published` 和 Observation 负责状态观察，不是通用线程同步工具。UI 状态应该由 MainActor 隔离，耗时计算放在 MainActor 之外。Actor 能防止隔离状态的数据竞争，但方法遇到 `await` 后允许其他任务进入，因此仍需防止可重入造成的业务竞态。
