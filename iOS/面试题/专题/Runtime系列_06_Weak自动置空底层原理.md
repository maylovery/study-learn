# Objective-C Runtime Weak 自动置空底层原理

> `weak` 不是普通不持有指针。Runtime 会登记“哪一个 weak 变量正在指向哪一个对象”，并在对象销毁时把所有相关 weak 存储位置写成 `nil`。核心涉及 SideTable、weak_table、`objc_storeWeak` 和析构清理。

## 一、为什么不能只保存裸指针

```objc
__weak NSObject *weakObject = object;
```

如果 weak 只是普通地址：

```text
object 释放
→ 原内存被回收
→ weakObject 仍保存旧地址
→ 继续访问形成野指针
```

所以 Runtime 必须同时知道：

```text
被引用对象地址
→ 哪些 weak 变量的存储位置指向它
```

对象销毁时，Runtime 才能逐个写入 `nil`。

## 二、SideTable

概念化结构：

```cpp
struct SideTable {
    spinlock_t lock;
    RefcountMap refcnts;
    weak_table_t weak_table;
};
```

职责：

- 保护引用计数溢出数据。
- 管理 Weak Table。
- 提供并发访问锁。

对象地址会映射到某个 SideTable，以减少所有对象争用同一把锁。

## 三、Weak Table 的映射关系

概念结构：

```text
Object A
→ weak_entry
   ├── weak 变量地址 1
   ├── weak 变量地址 2
   └── weak 变量地址 3
```

Weak Table 保存的是 weak 变量自身的存储地址，而不是只记录“有几个 weak”。

例如：

```objc
__weak id weak1 = object;
__weak id weak2 = object;
```

Runtime 需要登记 `&weak1` 和 `&weak2`，这样对象销毁时才能把两个位置都设为 `nil`。

## 四、objc_initWeak

初始化一个新的 weak 变量时，编译器可能使用类似：

```objc
objc_initWeak(&weakObject, object);
```

语义：

- weak 存储位置此前未初始化。
- 将新对象登记到 weak 系统。
- 写入目标或 `nil`。

它与给已有 weak 变量重新赋值的 `objc_storeWeak` 语义不同。

## 五、objc_storeWeak

```objc
weakObject = newObject;
```

底层进入类似：

```objc
objc_storeWeak(&weakObject, newObject);
```

完整逻辑：

1. 根据 weak 存储位置取得旧对象。
2. 取得旧对象和新对象对应的 SideTable。
3. 按稳定顺序加锁，避免两表迁移死锁。
4. 从旧对象 Weak Table 注销 `&weakObject`。
5. 检查新对象是否正在析构、是否支持 weak。
6. 在新对象 Weak Table 登记 `&weakObject`。
7. 标记对象曾被 weak 引用。
8. 把新对象地址写入 weak 变量。
9. 解锁。

objc4 源码中特别强调，weak 存储位置的写入必须在正确锁保护下完成，否则会引入竞争。

## 六、对象正在 dealloc 时能否建立 weak

如果新对象已经进入析构，Runtime 不能让新 weak 指向即将销毁的对象。

根据调用形式和 Runtime 路径，可能：

- 存储 `nil`。
- 拒绝登记。
- 在不允许该情况的 API 中触发错误。

核心目标是防止建立一个立即悬空的弱引用。

## 七、objc_destroyWeak

weak 变量离开生命周期时，编译器需要注销登记：

```objc
objc_destroyWeak(&weakObject);
```

概念过程：

```text
从 weakObject 取得当前对象
→ 在对象 Weak Table 中移除 &weakObject
→ 清空 weak 存储
```

如果不注销，Weak Table 里会残留已经无效的栈地址或成员地址，对象销毁时写入这些地址会造成内存错误。

## 八、对象 dealloc 时如何置 nil

对象最后一份强引用消失后：

```text
标记 deallocating
→ 执行析构流程
→ 检查是否曾有 weak 引用
→ 在 SideTable Weak Table 中查找 weak_entry
→ 遍历所有 weak 变量地址
→ 将每个地址写为 nil
→ 删除 weak_entry
→ 回收对象内存
```

这就是 Zeroing Weak Reference。

## 九、weak 读取为什么也要受保护

两个线程可能同时发生：

```text
线程 A：读取 weakObject
线程 B：释放 object
```

如果线程 A 只是普通读指针：

```text
A 读到地址
→ B 立即清理并回收对象
→ A 使用旧地址
```

因此 weak 读取需要 Runtime 协调。概念上：

```text
锁定对应 SideTable
→ 检查对象是否仍存活
→ 临时取得安全持有
→ 解锁
→ 返回可安全使用的对象
```

Runtime 中常见相关路径包括 `objc_loadWeakRetained`，普通 weak 读取还会配合 ARC 的临时所有权/autorelease 语义。

## 十、weak 为什么比 unsafe_unretained 慢

`__weak` 需要：

- 哈希查找 SideTable。
- 加锁。
- Weak Table 登记或注销。
- 析构时遍历和清零。
- 读取时保证生命周期安全。

`__unsafe_unretained` 只是普通不持有指针：

- 不登记 Weak Table。
- 不自动置 nil。
- 对象销毁后可能成为野指针。

所以 weak 更安全，但成本更高。

## 十一、Tagged Pointer

Tagged Pointer 的值编码在指针本身，通常没有普通堆对象析构流程。

因此它的 weak、retain、release 行为与普通堆对象不同，Runtime 会识别并走特殊路径。

## 十二、不支持 weak 的对象

某些特殊类或自定义内存管理对象可能不支持 weak。历史上可以通过 Runtime 相关行为决定是否允许弱引用。

普通 NSObject/ARC 对象通常支持 weak，但不要对 Core Foundation 裸对象、非 Objective-C 指针或手工内存对象直接使用 Objective-C weak 语义。

## 十三、weak 与循环引用

```text
Parent strong → Child
Child weak    → Parent
```

Child 不增加 Parent 的强引用计数，因此外部放弃 Parent 后：

```text
Parent dealloc
→ Child.parent 自动设为 nil
```

这解决的是持有环。

但 weak 不能替代生命周期清理：

- Timer 仍可能需要 invalidate。
- Task 和网络请求仍应取消。
- 通知和 KVO 仍要遵循各自生命周期。
- SDK 回调仍可能由其他对象强持有。

## 十四、weak IBOutlet 和 Delegate

Delegate 常用 weak：

```objc
@property (nonatomic, weak) id<MyDelegate> delegate;
```

原因：拥有者通常不应反向持有 Delegate。

IBOutlet 是否 weak 要看 View 层级是否已经强持有。现代代码也可以根据实际生命周期使用 strong，不能机械地认为所有 IBOutlet 必须 weak。

## 十五、常见误区

### weak 不增加强引用计数，所以读取绝对没有成本

错误。weak 登记、注销、读取和清零都需要 Runtime 同步。

### 对象 dealloc 完成后才清 weak

不准确。Runtime 必须在对象内存真正回收前清理 weak，避免其他线程取得悬空指针。

### weak 一定立即变 nil，可以无同步判断业务状态

weak 自动置空解决内存安全，不解决更高层业务竞态。多线程下对象可能在两次 weak 读取之间释放，应先取得局部强引用。

```objc
__strong id strongObject = weakObject;
if (strongObject) {
    [strongObject doWork];
}
```

### `__block` 等于 weak

错误。ARC 下 `__block` 主要允许修改捕获变量，不自动变成弱引用。

## 十六、Weak Strong Dance

```objc
__weak typeof(self) weakSelf = self;

self.completion = ^{
    __strong typeof(weakSelf) strongSelf = weakSelf;
    if (!strongSelf) {
        return;
    }

    [strongSelf updateUI];
};
```

- weak 避免 Block 长期强持有 self。
- strongSelf 保证本次执行期间对象稳定存在。
- Block 执行完，局部强引用释放。

是否形成循环仍要看对象是否长期持有该 Block。

## 十七、面试回答

> Runtime 实现 weak 的关键不是不 retain，而是维护反向登记。weak 赋值时，`objc_storeWeak` 会把 weak 变量自身的地址登记到目标对象对应 SideTable 的 Weak Table；重新赋值时先从旧对象注销，再向新对象登记。对象最后一份强引用消失并进入析构后，Runtime 查找 weak_entry，遍历所有 weak 存储地址并写成 nil，然后删除登记，这就是 Zeroing Weak Reference。  
>  
> weak 读取也不能是普通指针读取，因为另一个线程可能同时 dealloc。Runtime 需要在锁保护下检查对象并取得临时安全持有。weak 因此比 `unsafe_unretained` 成本高，但能避免野指针。多线程中使用 weak 对象时通常先提升为局部 strong，保证一次操作期间生命周期稳定。

## 参考资料

- [Apple objc4 weak 实现](https://github.com/apple-oss-distributions/objc4)
- [Apple objc4 runtime.h](https://github.com/apple-oss-distributions/objc4/blob/main/runtime/runtime.h)
- [Apple Objective-C Runtime](https://developer.apple.com/documentation/objectivec/objective-c-runtime)
