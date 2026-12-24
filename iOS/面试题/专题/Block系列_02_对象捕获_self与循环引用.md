# Objective-C Block 对象捕获 self 与循环引用

> 本篇聚焦 Block 对对象和 `self` 的持有语义、Weak-Strong Dance，以及如何判断和解除循环引用。

## 对象变量的捕获

### ARC 下，堆 Block 默认强引用捕获的对象

```objc
NSObject *object = [[NSObject alloc] init];

void (^block)(void) = ^{
    NSLog(@"%@", object);
};
```

普通局部对象变量本质上也是一个局部指针变量。Block 会复制这个指针；当 Block 位于堆上时，ARC 会根据所有权规则强引用捕获的对象。

因此，只要堆 Block 还存在，被捕获对象通常就不会释放。

### 为什么可以修改对象内容，却不能修改对象变量？

```objc
NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    [array addObject:@"A"];              // 可以
    array = [NSMutableArray array];      // 编译错误
};
```

原因是：

- `array` 指针变量按值捕获，不能在 Block 中重新赋值。
- 捕获后的指针仍然指向原来的可变数组。
- 调用 `addObject:` 是修改对象内容，不是修改捕获的指针变量。

如果确实需要重新给 `array` 变量赋值，可以使用 `__block`：

```objc
__block NSMutableArray *array = [NSMutableArray array];

void (^block)(void) = ^{
    array = [NSMutableArray array];
};
```

### `__weak` 捕获

```objc
__weak typeof(object) weakObject = object;

void (^block)(void) = ^{
    NSLog(@"%@", weakObject);
};
```

Block 捕获的是弱引用，不会因为 Block 而延长对象生命周期。对象释放后，`weakObject` 会自动变成 `nil`。

### Weak Strong Dance

```objc
__weak typeof(self) weakSelf = self;

self.completionBlock = ^{
    __strong typeof(weakSelf) strongSelf = weakSelf;
    if (!strongSelf) {
        return;
    }

    [strongSelf updateUI];
};
```

作用分为两步：

1. `weakSelf` 避免 Block 与 `self` 形成循环引用。
2. `strongSelf` 保证对象在本次 Block 执行期间不会突然释放。

`strongSelf` 是 Block 执行期间的局部强引用，执行结束后会释放。只要没有其他持有关系，通常不会因为这一写法重新形成长期循环引用。

## 实例变量和 `self` 的捕获

在 Block 内访问实例变量，会隐式访问 `self`：

```objc
void (^block)(void) = ^{
    NSLog(@"%@", _name);
};
```

底层语义类似于：

```objc
NSLog(@"%@", self->_name);
```

因此，下面两种写法都会捕获 `self`：

```objc
NSLog(@"%@", self.name);
NSLog(@"%@", _name);
```

不能通过省略 `self.` 来避免对 `self` 的捕获。

## Block 循环引用

### 典型循环引用

```objc
@interface Person ()
@property (nonatomic, copy) void (^completionBlock)(void);
@end

self.completionBlock = ^{
    [self doSomething];
};
```

引用关系：

```text
self
  └── 强引用 completionBlock
          └── 强引用 self
```

双方互相强引用，导致都不能释放。

解决方式：

```objc
__weak typeof(self) weakSelf = self;

self.completionBlock = ^{
    [weakSelf doSomething];
};
```

### 捕获 `self` 不一定形成循环引用

```objc
dispatch_async(dispatch_get_global_queue(0, 0), ^{
    [self doSomething];
});
```

这个 Block 会暂时强引用 `self`，但队列执行完成后会释放 Block。只要 `self` 没有反向长期持有该 Block，一般不会形成永久循环引用，只会延长 `self` 的生命周期。

判断是否循环引用，关键不是“Block 有没有使用 self”，而是：

> `self` 是否直接或间接长期持有这个 Block，同时 Block 又强引用 `self`？

### 常见循环引用场景

- 对象的 Block 属性捕获 `self`。
- `NSTimer` 的 Block 捕获创建 Timer 的对象，而对象又持有 Timer。
- 对象持有网络请求或任务，任务的回调 Block 捕获对象。
- UIView 动画或异步 API 通常只是临时持有，但如果任务不会结束，也可能造成长期生命周期问题。
- Block 捕获另一个对象，另一个对象再间接持有原对象。

解决循环引用不能只机械添加 `weakSelf`，还要在合适的生命周期取消 Timer、Task、网络请求、通知和 SDK 回调。

