# iOS 串行队列 多读单写与 Barrier

> 本篇说明如何使用串行队列、并发队列加 Barrier 和 pthread 读写锁保护共享状态，并分析多读单写的适用边界。

## 串行队列保护状态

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

## 多读单写模型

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

## 并发队列加 Barrier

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

### 返回可变对象的问题

即使字典本身受到队列保护，如果把可变对象直接返回给外部，外部仍可能绕开队列并发修改。

更安全的方式：

- 返回不可变对象。
- 返回副本或值类型快照。
- 将所有对象操作也放进受保护队列。

## pthread 读写锁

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

