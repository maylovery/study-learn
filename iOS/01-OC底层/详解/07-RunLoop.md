# 07 RunLoop

> RunLoop 是让线程“**有事做事、没事休眠**”的事件循环。iOS 中触摸事件、定时器、界面刷新、自动释放池、GCD 主队列都依赖它。
> 本篇回答：RunLoop 与线程的关系？Mode/Source/Timer/Observer 是什么？一次循环做了哪些事？以及 5 个可以直接用在项目里的应用（附完整代码）。

---

## 1. 为什么需要 RunLoop

一个普通线程执行完任务就退出了。App 的主线程却需要一直存活并随时响应用户操作——最朴素的写法是死循环：
```c
while (!quit) {
    Event *e = getNextEvent();   // 没有事件时如果空转，会占满 CPU
    handle(e);
}
```
RunLoop 就是这个循环的成熟实现，关键在于：**没有事件时让线程进入内核态休眠（不占 CPU），有事件时由内核唤醒**。这依赖 mach 内核的 `mach_msg` 系统调用。

```objc
// UIApplicationMain 内部启动了主线程的 RunLoop，所以 main 函数不会返回
int main(int argc, char * argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
```

---

## 2. RunLoop 与线程的关系

- **一一对应**：每个线程最多有一个 RunLoop，保存在一个全局字典中（key 是 pthread，value 是 RunLoop）。
- **懒创建**：主线程的 RunLoop 在 UIApplicationMain 中创建并运行；子线程的 RunLoop 在**第一次获取时创建**（`[NSRunLoop currentRunLoop]` / `CFRunLoopGetCurrent()`），不获取就不存在。
- **不会自动运行**：子线程获取到 RunLoop 后，需要手动 `run` 才会进入循环。
- **随线程销毁**：线程结束时，RunLoop 被释放。
- 只能获取当前线程和主线程的 RunLoop：`CFRunLoopGetCurrent()`、`CFRunLoopGetMain()`。

简化后的获取逻辑（CFRunLoop.c）：
```c
CFRunLoopRef _CFRunLoopGet0(pthread_t t) {
    if (!__CFRunLoops) {                                  // 第一次：创建全局字典，并先创建主线程的 RunLoop
        CFMutableDictionaryRef dict = CFDictionaryCreateMutable(...);
        CFRunLoopRef mainLoop = __CFRunLoopCreate(pthread_main_thread_np());
        CFDictionarySetValue(dict, pthreadPointer(pthread_main_thread_np()), mainLoop);
        __CFRunLoops = dict;
    }
    CFRunLoopRef loop = CFDictionaryGetValue(__CFRunLoops, pthreadPointer(t));
    if (!loop) {                                          // 没有就创建（懒加载）
        loop = __CFRunLoopCreate(t);
        CFDictionarySetValue(__CFRunLoops, pthreadPointer(t), loop);
    }
    // 注册线程局部存储的析构回调：线程退出时释放 RunLoop
    return loop;
}
```

---

## 3. 核心结构：Mode、Source、Timer、Observer

```c
struct __CFRunLoop {
    pthread_t _pthread;
    CFMutableSetRef _commonModes;       // 被标记为 “common” 的 mode 名称集合
    CFMutableSetRef _commonModeItems;   // 加入 common modes 的 source/timer/observer
    CFRunLoopModeRef _currentMode;      // 当前运行的 mode
    CFMutableSetRef _modes;             // 所有 mode
};

struct __CFRunLoopMode {
    CFStringRef _name;                  // 如 kCFRunLoopDefaultMode
    CFMutableSetRef _sources0;
    CFMutableSetRef _sources1;
    CFMutableArrayRef _observers;
    CFMutableArrayRef _timers;
};
```
关系：`RunLoop` 包含多个 `Mode`，每个 `Mode` 包含若干 `Source0 / Source1 / Timer / Observer`。**RunLoop 每次只能运行在一个 Mode 下**，只处理该 Mode 中的事件；切换 Mode 需要退出当前循环再以新 Mode 进入。

### 3.1 Mode
| Mode | 说明 |
|---|---|
| `kCFRunLoopDefaultMode`（`NSDefaultRunLoopMode`） | 默认，大部分时间在这个 Mode |
| `UITrackingRunLoopMode` | 滑动 ScrollView 时切换到这个 Mode，保证滑动流畅 |
| `UIInitializationRunLoopMode` | App 启动时的第一个 Mode，启动完成后不再使用 |
| `GSEventReceiveRunLoopMode` | 系统内部接收事件使用 |
| `kCFRunLoopCommonModes`（`NSRunLoopCommonModes`） | **不是真正的 Mode**，是一个标记集合，默认包含 Default 和 Tracking |

**CommonModes 的机制**：把一个 Timer/Source 加入 `kCFRunLoopCommonModes` 时，RunLoop 把它放入 `_commonModeItems`，并同步添加到所有被标记为 common 的 Mode 中；之后新标记为 common 的 Mode 也会自动获得这些 item。

### 3.2 Source0 与 Source1
| | Source0 | Source1 |
|---|---|---|
| 基于 | 非 port，只包含一个回调函数 | mach port |
| 唤醒 | 不能主动唤醒 RunLoop：需要先 `CFRunLoopSourceSignal` 标记为待处理，再 `CFRunLoopWakeUp` 唤醒 | 内核通过 port 发消息，能主动唤醒 RunLoop |
| 例子 | 触摸事件在 App 内的分发、`performSelector:onThread:` | 系统事件的接收（硬件事件经 backboardd 通过 port 转发到 App）、线程间 port 通信 |

### 3.3 Timer
- `CFRunLoopTimerRef` 与 `NSTimer` 是 toll-free bridged 的，本质是一个基于时间的触发器，注册到 RunLoop 的某个 Mode 中。
- RunLoop 会根据最近的触发时间设置休眠超时；如果某一次 RunLoop 循环执行时间过长，错过的触发点会被跳过（不会补发）——所以 NSTimer 不精确。
- `tolerance`（容差）允许系统合并定时器以省电。

### 3.4 Observer：监听 RunLoop 的状态变化
```c
typedef CF_OPTIONS(CFOptionFlags, CFRunLoopActivity) {
    kCFRunLoopEntry         = (1UL << 0),   // 1   即将进入 Loop
    kCFRunLoopBeforeTimers  = (1UL << 1),   // 2   即将处理 Timer
    kCFRunLoopBeforeSources = (1UL << 2),   // 4   即将处理 Source
    kCFRunLoopBeforeWaiting = (1UL << 5),   // 32  即将进入休眠
    kCFRunLoopAfterWaiting  = (1UL << 6),   // 64  刚从休眠中唤醒
    kCFRunLoopExit          = (1UL << 7),   // 128 即将退出 Loop
    kCFRunLoopAllActivities = 0x0FFFFFFFU
};
```

### 示例 1：打印 RunLoop 的状态变化
```objc
- (void)observeRunLoop {
    CFRunLoopObserverRef observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault,
        kCFRunLoopAllActivities, YES, 0, ^(CFRunLoopObserverRef observer, CFRunLoopActivity activity) {
        switch (activity) {
            case kCFRunLoopEntry:         NSLog(@"Entry"); break;
            case kCFRunLoopBeforeTimers:  NSLog(@"BeforeTimers"); break;
            case kCFRunLoopBeforeSources: NSLog(@"BeforeSources"); break;
            case kCFRunLoopBeforeWaiting: NSLog(@"BeforeWaiting（即将休眠）"); break;
            case kCFRunLoopAfterWaiting:  NSLog(@"AfterWaiting（被唤醒）"); break;
            case kCFRunLoopExit:          NSLog(@"Exit"); break;
            default: break;
        }
    });
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);
    CFRelease(observer);
}
```
运行后不操作时，控制台很安静（主线程在休眠）；点击屏幕或滑动时，会看到 `AfterWaiting → BeforeTimers → BeforeSources → BeforeWaiting` 的循环；开始滑动时会看到一次 `Exit` 与 `Entry`（Mode 从 Default 切换到 Tracking）。

---

## 4. 一次循环做了什么（__CFRunLoopRun 简化）

```c
int32_t __CFRunLoopRun(CFRunLoopRef rl, CFRunLoopModeRef rlm, CFTimeInterval seconds, ...) {
    int32_t retVal = 0;
    do {
        __CFRunLoopDoObservers(rl, rlm, kCFRunLoopBeforeTimers);    // ① 通知：即将处理 Timer
        __CFRunLoopDoObservers(rl, rlm, kCFRunLoopBeforeSources);   // ② 通知：即将处理 Source
        __CFRunLoopDoBlocks(rl, rlm);                               // ③ 处理通过 CFRunLoopPerformBlock 加入的 block

        Boolean sourceHandled = __CFRunLoopDoSources0(rl, rlm);     // ④ 处理 Source0
        if (sourceHandled) __CFRunLoopDoBlocks(rl, rlm);

        // ⑤ 如果有 Source1（例如主队列的 port）已经就绪，不休眠，直接跳到 handle_msg
        if (__CFRunLoopServiceMachPort(dispatchPort, &msg, 0 /*不等待*/)) goto handle_msg;

        __CFRunLoopDoObservers(rl, rlm, kCFRunLoopBeforeWaiting);   // ⑥ 通知：即将休眠（UI 刷新、释放自动释放池）
        __CFRunLoopSetSleeping(rl);

        // ⑦ 休眠：调用 mach_msg 等待消息，线程进入内核态，直到被以下之一唤醒：
        //    Source1 的 port 消息 / Timer 到时 / GCD 派发到主队列 / 超时 / 手动唤醒
        __CFRunLoopServiceMachPort(waitSet, &msg, poll ? 0 : TIMEOUT_INFINITY);

        __CFRunLoopUnsetSleeping(rl);
        __CFRunLoopDoObservers(rl, rlm, kCFRunLoopAfterWaiting);    // ⑧ 通知：被唤醒了

    handle_msg:                                                     // ⑨ 处理唤醒原因
        if (被 Timer 唤醒)        __CFRunLoopDoTimers(rl, rlm, mach_absolute_time());
        else if (被 GCD 主队列唤醒) __CFRUNLOOP_IS_SERVICING_THE_MAIN_DISPATCH_QUEUE__(msg);
        else                     __CFRunLoopDoSource1(rl, rlm, rls, msg);   // 被 Source1 唤醒
        __CFRunLoopDoBlocks(rl, rlm);

        // ⑩ 判断是否退出：处理完一个事件且要求“处理完就返回”/ 超时 / 被停止 / mode 中没有任何 source 和 timer
        if (sourceHandledThisLoop && stopAfterHandle) retVal = kCFRunLoopRunHandledSource;
        else if (timeout) retVal = kCFRunLoopRunTimedOut;
        else if (__CFRunLoopIsStopped(rl)) retVal = kCFRunLoopRunStopped;
        else if (__CFRunLoopModeIsEmpty(rl, rlm)) retVal = kCFRunLoopRunFinished;
    } while (retVal == 0);
    return retVal;
}
// 外层 CFRunLoopRunSpecific 在进入前通知 kCFRunLoopEntry，退出后通知 kCFRunLoopExit
```

### 示例 2：从调用栈认识 RunLoop
在按钮点击方法中打断点，LLDB 输入 `bt`，可以看到类似：
```
frame #0: -[ViewController buttonTapped:]
frame #1: -[UIApplication sendAction:to:from:forEvent:]
...
frame #10: -[UIApplication sendEvent:]
frame #11: __dispatchPreprocessedEventFromEventQueue
frame #12: __processEventQueue
frame #13: __eventFetcherSourceCallback
frame #14: __CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__     ← 触摸事件通过 Source0 分发
frame #15: __CFRunLoopDoSource0
frame #16: __CFRunLoopDoSources0
frame #17: __CFRunLoopRun
frame #18: CFRunLoopRunSpecific
frame #19: GSEventRunModal
frame #20: -[UIApplication _run]
frame #21: UIApplicationMain
frame #22: main
```
RunLoop 中不同类型的回调都有固定的函数名，看到它们就知道当前代码是由哪类事件触发的：
| 函数名 | 触发来源 |
|---|---|
| `__CFRUNLOOP_IS_CALLING_OUT_TO_AN_OBSERVER_CALLBACK_FUNCTION__` | Observer（例如 UI 刷新、自动释放池） |
| `__CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE0_PERFORM_FUNCTION__` | Source0（触摸事件、performSelector:onThread:） |
| `__CFRUNLOOP_IS_CALLING_OUT_TO_A_SOURCE1_PERFORM_FUNCTION__` | Source1 |
| `__CFRUNLOOP_IS_CALLING_OUT_TO_A_TIMER_CALLBACK_FUNCTION__` | NSTimer、performSelector:afterDelay: |
| `__CFRUNLOOP_IS_SERVICING_THE_MAIN_DISPATCH_QUEUE__` | `dispatch_async(dispatch_get_main_queue(), ...)` |
| `__CFRUNLOOP_IS_CALLING_OUT_TO_A_BLOCK__` | `CFRunLoopPerformBlock` |
在崩溃堆栈、卡顿堆栈中识别这些函数，是定位问题来源的重要技能。

---

## 5. 运行 RunLoop 的几种方式
| API | 行为 |
|---|---|
| `[[NSRunLoop currentRunLoop] run]` | 在 DefaultMode 下**反复**调用 `runMode:beforeDate:`，永远不会退出（`CFRunLoopStop` 只能停止其中的一次循环，外层又会重新进入） |
| `runUntilDate:` | 同上，直到指定时间 |
| `runMode:beforeDate:` | 运行一次，处理完一个 Source 事件或超时后返回，可以配合 while + 标记位控制退出 |
| `CFRunLoopRun()` | 可以被 `CFRunLoopStop` 停止 |
| `CFRunLoopRunInMode(mode, seconds, returnAfterSourceHandled)` | 返回退出原因：Finished（mode 为空）/ Stopped / TimedOut / HandledSource |

**Mode 为空时 RunLoop 会立即退出**：子线程直接 `run` 而没有添加任何 Source/Timer，RunLoop 马上返回，线程随即结束——这是“线程保活要先加一个 port”的原因。

---

## 6. RunLoop 与 UI 刷新、自动释放池、GCD

- **UI 刷新**：修改 frame、调用 `setNeedsLayout`/`setNeedsDisplay` 只是做标记。Core Animation 在主 RunLoop 中注册了一个 Observer（监听 BeforeWaiting 和 Exit），在 RunLoop 即将休眠时统一执行布局、绘制，并把 CATransaction 提交给渲染服务。所以**同一轮 RunLoop 中多次修改 UI 只会渲染一次**，也说明主线程如果一直忙，就一直无法进入 BeforeWaiting，界面就会卡住。
- **自动释放池**：见《06-AutoreleasePool》，Entry 时 push，BeforeWaiting 时 pop + push，Exit 时 pop。
- **手势识别**：UIKit 也注册了 Observer，在 BeforeWaiting 时处理手势状态更新。
- **GCD**：`dispatch_async` 到主队列时，libdispatch 通过一个 mach port 唤醒主 RunLoop，RunLoop 在 `__CFRUNLOOP_IS_SERVICING_THE_MAIN_DISPATCH_QUEUE__` 中执行这些 block。其他队列与 RunLoop 无关。`dispatch_after` 由 libdispatch 自己的定时机制实现，只有目标是主队列时才会通过 RunLoop 执行。

---

## 7. 应用一：NSTimer 在滑动时停止

### 示例 3：问题与解决
```objc
// ❌ scheduledTimer 默认加在 DefaultMode，滑动 ScrollView 时 RunLoop 切到 TrackingMode，timer 不会触发
self.timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick) userInfo:nil repeats:YES];

// ✅ 加到 CommonModes，Default 和 Tracking 下都能触发
self.timer = [NSTimer timerWithTimeInterval:1 target:self selector:@selector(tick) userInfo:nil repeats:YES];
[[NSRunLoop mainRunLoop] addTimer:self.timer forMode:NSRunLoopCommonModes];
```
倒计时、轮播图、秒杀计时等场景都需要这样处理。也可以改用 GCD Timer（不依赖 RunLoop Mode，见《12-其他高频点》）。

---

## 8. 应用二：常驻线程（线程保活）

某些场景需要一条后台线程长期存活、持续接收任务（例如早期 AFNetworking 2.x 的网络回调线程、串行的日志写入线程、音频处理线程）。

### 示例 4：可以正确停止的常驻线程
```objc
@interface HUPermanentThread : NSObject
- (void)executeTask:(void (^)(void))task;
- (void)stop;
@end

@interface HUPermanentThread ()
@property (nonatomic, strong) NSThread *thread;
@property (nonatomic, assign, getter=isStopped) BOOL stopped;
@end

@implementation HUPermanentThread
- (instancetype)init {
    if (self = [super init]) {
        __weak typeof(self) weakSelf = self;          // 避免线程 block 强引用 self
        self.thread = [[NSThread alloc] initWithBlock:^{
            // 添加一个 port，保证 mode 不为空，RunLoop 不会立即退出
            [[NSRunLoop currentRunLoop] addPort:[NSPort port] forMode:NSDefaultRunLoopMode];
            // 用 while + runMode:beforeDate: 而不是 run，才能控制退出
            while (weakSelf && !weakSelf.isStopped) {
                @autoreleasepool {
                    [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]];
                }
            }
            NSLog(@"常驻线程退出");
        }];
        self.thread.name = @"com.hu.permanent";
        [self.thread start];
    }
    return self;
}

- (void)executeTask:(void (^)(void))task {
    if (!self.thread || !task) return;
    [self performSelector:@selector(__executeTask:) onThread:self.thread withObject:task waitUntilDone:NO];
}
- (void)__executeTask:(void (^)(void))task { task(); }

- (void)stop {
    if (!self.thread) return;
    // 必须在常驻线程自己的 RunLoop 上执行停止，否则停的是调用者线程的 RunLoop
    [self performSelector:@selector(__stop) onThread:self.thread withObject:nil waitUntilDone:YES];
}
- (void)__stop {
    self.stopped = YES;
    CFRunLoopStop(CFRunLoopGetCurrent());   // 结束本次 runMode，while 条件不满足后退出
    self.thread = nil;
}

- (void)dealloc { [self stop]; }
@end

// 使用
HUPermanentThread *logThread = [HUPermanentThread new];
[logThread executeTask:^{ /* 串行写日志 */ }];
```
要点：
1. 必须添加 Source（port）或 Timer，否则 RunLoop 立即退出；
2. 用 `runMode:beforeDate:` + 标记位，`run` 方法无法停止；
3. 停止操作要在目标线程上执行；
4. `performSelector:onThread:` 是通过 Source0 实现的，所以目标线程必须有正在运行的 RunLoop。

> 现代写法：大多数场景直接用**串行 GCD 队列**或 Actor 即可，不需要自己维护常驻线程；只有需要固定线程（例如某些要求在同一线程调用的 C 库）时才使用。

---

## 9. 应用三：主线程卡顿监控

### 原理
主线程处理事件的主要区间是：`BeforeSources`（开始处理 Source0）到 `BeforeWaiting`（处理完准备休眠），以及 `AfterWaiting`（被唤醒后处理 Timer、Source1、主队列 block）之后。如果主线程长时间停留在 `BeforeSources` 或 `AfterWaiting` 状态而没有进入下一个状态，说明正在执行耗时任务 → 卡顿。

### 示例 5：卡顿监控器
```objc
@interface HULagMonitor : NSObject
+ (instancetype)shared;
- (void)start;
@end

@implementation HULagMonitor {
    CFRunLoopObserverRef _observer;
    dispatch_semaphore_t _semaphore;
    CFRunLoopActivity _activity;
    NSInteger _timeoutCount;
}

+ (instancetype)shared { static HULagMonitor *m; static dispatch_once_t t; dispatch_once(&t, ^{ m = [self new]; }); return m; }

static void runLoopObserverCallBack(CFRunLoopObserverRef observer, CFRunLoopActivity activity, void *info) {
    HULagMonitor *monitor = (__bridge HULagMonitor *)info;
    monitor->_activity = activity;
    dispatch_semaphore_signal(monitor->_semaphore);          // 每次状态变化都通知子线程
}

- (void)start {
    if (_observer) return;
    _semaphore = dispatch_semaphore_create(0);
    CFRunLoopObserverContext context = {0, (__bridge void *)self, NULL, NULL, NULL};
    _observer = CFRunLoopObserverCreate(kCFAllocatorDefault, kCFRunLoopAllActivities, YES, 0,
                                        &runLoopObserverCallBack, &context);
    CFRunLoopAddObserver(CFRunLoopGetMain(), _observer, kCFRunLoopCommonModes);

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        while (YES) {
            // 等待 50ms：如果主线程在 50ms 内没有发生状态变化，就超时
            long result = dispatch_semaphore_wait(self->_semaphore, dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC));
            if (result != 0) {                                 // 超时
                if (self->_activity == kCFRunLoopBeforeSources || self->_activity == kCFRunLoopAfterWaiting) {
                    if (++self->_timeoutCount < 5) continue;   // 连续 5 次（约 250ms）才判定为卡顿
                    [self reportLag];                          // 抓取主线程堆栈并上报
                }
            }
            self->_timeoutCount = 0;
        }
    });
}

- (void)reportLag {
    // 实际项目中：使用 PLCrashReporter/KSCrash 等方式挂起主线程并回溯堆栈（见《08-稳定性与APM》）
    // 同时记录当前页面、最近的用户操作，写入本地并上报
    NSLog(@"检测到主线程卡顿超过 250ms");
}
@end
```
配合测试：在按钮点击中 `[NSThread sleepForTimeInterval:0.5];`，控制台会输出卡顿日志。
> 生产环境的完整方案（多次采样取高频堆栈、卡死检测、与 MetricKit/Sentry 结合）见《07-性能优化/04-卡顿与渲染优化》。

---

## 10. 应用四：利用 RunLoop 空闲时间执行任务

启动优化和列表优化中常用：把非紧急任务拆成小块，在主线程**即将休眠**（空闲）时逐个执行，既不阻塞当前交互，又能尽快完成。

### 示例 6：空闲任务调度器
```objc
@interface HUIdleTaskScheduler : NSObject
+ (void)addTask:(dispatch_block_t)task;
@end

@implementation HUIdleTaskScheduler
static NSMutableArray<dispatch_block_t> *gTasks;

+ (void)addTask:(dispatch_block_t)task {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        gTasks = [NSMutableArray array];
        CFRunLoopObserverRef observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault,
            kCFRunLoopBeforeWaiting, YES, INT_MAX /*排在其他 BeforeWaiting 回调之后*/,
            ^(CFRunLoopObserverRef observer, CFRunLoopActivity activity) {
                if (gTasks.count == 0) return;
                dispatch_block_t t = gTasks.firstObject;       // 每次空闲只执行一个，避免一次占用太久
                [gTasks removeObjectAtIndex:0];
                t();
                if (gTasks.count > 0) CFRunLoopWakeUp(CFRunLoopGetMain());   // 还有任务：唤醒 RunLoop 再来一轮
            });
        // 只加到 DefaultMode：用户滑动（TrackingMode）时不执行，保证滑动流畅
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopDefaultMode);
        CFRelease(observer);
    });
    [gTasks addObject:task];
    CFRunLoopWakeUp(CFRunLoopGetMain());
}
@end

// 使用：首页首帧渲染后，把非关键的初始化放到空闲时执行
[HUIdleTaskScheduler addTask:^{ [ShareSDK registerApps]; }];
[HUIdleTaskScheduler addTask:^{ [MapSDK setup]; }];
[HUIdleTaskScheduler addTask:^{ [TabBar preloadLottieFromCDN]; }];
```

---

## 11. 应用五：滑动时不加载图片 / 延迟执行
```objc
// 只在 DefaultMode 下设置图片：用户滑动时（TrackingMode）不会执行，停止滑动后才执行
[cell.imageView performSelector:@selector(setImage:)
                     withObject:image
                     afterDelay:0
                        inModes:@[NSDefaultRunLoopMode]];
```
现代图片库一般自带更完善的策略（取消不可见 cell 的请求、降低优先级），但这个技巧对“滑动中执行重任务”的场景仍有参考价值。

---

## 12. 常见问题

### 12.1 子线程中 performSelector:afterDelay: 不执行
```objc
dispatch_async(dispatch_get_global_queue(0, 0), ^{
    [self performSelector:@selector(doWork) withObject:nil afterDelay:1];   // ❌ 不会执行
});
```
原因：`afterDelay` 内部创建一个 Timer 加到**当前线程**的 RunLoop；GCD 的工作线程没有运行 RunLoop，Timer 永远不会触发。解决：改用 `dispatch_after`，或切回主线程调用，或在该线程运行 RunLoop（不推荐）。

### 12.2 performSelector:afterDelay: 与取消
```objc
[self performSelector:@selector(search:) withObject:keyword afterDelay:0.3];              // 搜索防抖
[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(search:) object:lastKeyword];
```
注意：它会**强引用 target**，直到执行或取消；页面释放前要取消，否则会延迟释放。

### 12.3 触摸事件是如何传递到 App 的
硬件触摸 → IOKit 生成事件 → 系统进程（backboardd）确定目标 App → 通过 mach port 发送到 App 进程 → App 的 Source1 被唤醒 → 转为 App 内部事件队列并由 Source0 分发 → `UIApplication sendEvent:` → `UIWindow sendEvent:` → hitTest 找到目标视图 → touches 方法 / 手势 / target-action。

---

## 13. Swift 中的写法
```swift
let timer = Timer(timeInterval: 1, repeats: true) { _ in print("tick") }
RunLoop.main.add(timer, forMode: .common)

// SwiftUI/Combine 中的定时器同样要选择 mode
Timer.publish(every: 1, on: .main, in: .common).autoconnect()
```

---

## 14. 常见坑
1. NSTimer 默认 Mode 导致滑动时停止。
2. 子线程中使用依赖 RunLoop 的 API（`performSelector:afterDelay:`、NSTimer、`NSURLConnection` 旧 API）没有效果。
3. 常驻线程用 `run` 导致无法退出，或忘记添加 port 导致线程立即退出。
4. 在主线程执行耗时任务 → RunLoop 无法进入 BeforeWaiting → UI 不刷新、自动释放池不释放。
5. 卡顿监控本身开销过大（每次采样都抓全部线程堆栈）→ 线上要采样开启。

## 15. 高频问法
- RunLoop 是什么？和线程是什么关系？子线程默认有 RunLoop 吗？
- RunLoop 有哪些 Mode？CommonModes 是什么原理？
- Source0 和 Source1 的区别？
- 描述 RunLoop 一次循环的流程。RunLoop 休眠的原理？
- NSTimer 为什么在滑动时停止？怎么解决？
- 如何实现一个常驻线程？如何正确停止？
- 如何利用 RunLoop 监控卡顿？
- RunLoop 与自动释放池、UI 刷新的关系？
- 子线程中 performSelector:afterDelay: 为什么不执行？

## 16. 结合项目
- 掌上大学 TabBar 的 Lottie 邀请球从 CDN 动态加载、以及启动时友盟/分享/地图等 SDK 初始化，都可以用第 10 节的空闲任务调度延后执行，优化启动和首页流畅度。
- 商城瀑布流、社区 feed 中的倒计时（活动、秒杀）需要把 Timer 加入 CommonModes。
- 项目接入的 Sentry App Hang 检测与第 9 节的原理相近（后台线程检测主线程是否在阈值时间内响应）；理解 RunLoop 有助于解读 Sentry 上报的卡顿堆栈（例如堆栈顶部是 `__CFRUNLOOP_IS_SERVICING_THE_MAIN_DISPATCH_QUEUE__` 说明卡顿发生在某个派发到主队列的 block 中）。
