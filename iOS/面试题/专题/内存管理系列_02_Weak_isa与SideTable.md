# Objective-C Weak isa 与 SideTable

> 本篇聚焦 Weak Table、自动置空、weak 读写安全，以及 non-pointer isa、`extra_rc` 和 SideTable 如何协同管理对象状态。

## Weak 的底层原理

### 为什么 Weak 需要 Runtime 管理

如果 weak 只是普通裸指针，对象销毁后它仍然指向旧地址，就会成为野指针。

Runtime 必须记录：

```text
被引用对象
→ 哪些 weak 变量正在指向它
```

概念结构：

```text
objectA
├── weakPointer1 的存储地址
├── weakPointer2 的存储地址
└── weakPointer3 的存储地址
```

Weak Table 保存的是 weak 指针变量的地址集合，而不是简单保存 weak 对象值。

### weak 赋值

```objc
weakObject = object;
```

底层会进入类似 `objc_storeWeak` 的逻辑：

1. 如果 weak 变量原来指向其他对象，从旧对象的 Weak Table 注销。
2. 检查新对象是否允许建立 weak 引用。
3. 在新对象对应的 Weak Table 中登记 weak 变量的存储地址。
4. 把对象地址写入 weak 变量。

### 对象销毁时自动置空

对象进入销毁流程时，Runtime 会：

```text
查找对象对应的 Weak Table 条目
→ 找到所有指向它的 weak 变量地址
→ 将这些 weak 变量写为 nil
→ 删除弱引用登记
```

这就是 Zeroing Weak Reference。

### weak 读取为什么不是普通指针读取

多线程下可能出现：

```text
线程 A：读取 weak
线程 B：对象正在销毁
```

Runtime 需要通过锁和临时生命周期保护，让一次 weak 读取不会返回已经销毁的对象。概念过程：

```text
加锁
→ 检查对象是否仍存活
→ 临时保证本次读取期间对象有效
→ 返回对象
→ 在合适时机放弃临时所有权
```

因此 `weak` 的读写成本高于普通 `unsafe_unretained` 指针。

## SideTable

SideTable 主要协助管理：

- 引用计数溢出部分。
- Weak Table。
- 并发访问所需的锁。

可简化理解为：

```cpp
struct SideTable {
    spinlock_t lock;
    RefcountMap refcnts;
    weak_table_t weak_table;
};
```

真实 Runtime 实现可能随系统版本变化。多个对象会根据地址映射到不同 SideTable，以减少并发竞争。

## isa 的原理

### isa 的基本作用

```text
实例对象的 isa
→ 类对象

类对象的 isa
→ 元类对象
```

消息发送时，Runtime 根据 `isa` 找到类，再查找方法缓存和方法列表：

```objc
[object doSomething];
```

### non-pointer isa

现代 64 位 Runtime 中，`isa` 通常不是纯 Class 指针，而是一个位域编码结构。除了类信息，还可能保存：

- 是否使用 non-pointer isa。
- 部分类指针位。
- 是否有关联对象。
- 是否有 C++ 析构逻辑。
- 是否正在析构。
- 是否建立过 weak 引用。
- 部分引用计数 `extra_rc`。
- 是否有 SideTable 引用计数。

概念图：

```text
isa
├── class pointer bits
├── extra_rc
├── has_sidetable_rc
├── weakly_referenced
├── deallocating
└── 其他状态位
```

具体位数和布局取决于 CPU 架构及 Runtime 版本，不应死背某一版本位宽。

### 引用计数如何使用 isa 和 SideTable

执行 `retain`：

```text
优先增加 isa.extra_rc
→ 未溢出，快速完成
→ 溢出时将部分计数转移到 SideTable
→ 设置 has_sidetable_rc
```

执行 `release`：

```text
优先减少 isa.extra_rc
→ isa 中不足时尝试从 SideTable 借回
→ isa 和 SideTable 都没有剩余所有权
→ 进入 dealloc
```

所以引用计数不一定全部存放在 SideTable。现代 Runtime 优先使用 `isa.extra_rc`，溢出部分才使用 SideTable。

### isa 与 Weak 的关系

`isa` 中可能包含 `weakly_referenced` 标志。对象销毁时可以先检查这个标志：

```text
没有 weak 记录
→ 跳过 Weak Table 清理

存在 weak 记录
→ 到 SideTable 的 Weak Table 查找
→ 将 weak 指针全部置为 nil
```

