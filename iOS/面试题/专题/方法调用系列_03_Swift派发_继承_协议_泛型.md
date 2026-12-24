# Swift 方法派发与继承协议泛型

> Swift 不是所有方法都通过 Objective-C Runtime 调用。常见派发方式包括静态派发、Class V-Table、协议 Witness Table 和 Objective-C 消息派发。继承、协议与泛型表达的关系不同，对应的调用和优化方式也不同。

## 一、Swift 的四种主要派发方式

1. 静态派发。
2. V-Table 派发。
3. Witness Table 派发。
4. Objective-C Runtime 派发。

## 二、静态派发

编译器在编译期确定函数地址。

常见情况：

- Struct 和 Enum 方法。
- `static` 方法。
- `final` Class 或方法。
- 某些 `private` 方法。
- 协议 Extension 中不属于 Requirement 的方法。
- 编译器优化和泛型特化后的调用。

```swift
struct User {
    func sayHello() {
        print("Hello")
    }
}

let user = User()
user.sayHello()
```

优点：

- 调用开销低。
- 易于内联。
- 编译器可以做更多优化。

缺点：

- 缺少运行时动态替换能力。

## 三、V-Table 派发

普通 Swift Class 的可重写方法通常通过虚函数表：

```swift
class Animal {
    func speak() {
        print("Animal")
    }
}

class Dog: Animal {
    override func speak() {
        print("Dog")
    }
}

let animal: Animal = Dog()
animal.speak() // Dog
```

概念结构：

```text
Dog V-Table
└── speak 槽位 → Dog.speak
```

调用时根据对象真实类型和虚表槽位找到实现。

## 四、Witness Table 派发

协议 Requirement：

```swift
protocol Speaker {
    func speak()
}

struct Dog: Speaker {
    func speak() {
        print("Dog")
    }
}
```

编译器为 `Dog: Speaker` 生成协议见证表：

```text
Dog 的 Speaker Witness Table
└── speak Requirement → Dog.speak
```

通过协议存在类型调用：

```swift
let speaker: any Speaker = Dog()
speaker.speak()
```

可以概念化为：

```text
Existential Container
├── 实际值或值存储
├── 类型元数据
└── Witness Table
```

## 五、Objective-C 消息派发

Swift 中以下场景可能使用 Objective-C Runtime：

- 类型继承 `NSObject`。
- 方法暴露为 `@objc`。
- 使用 `dynamic`。
- KVO。
- Selector、Target-Action。
- Objective-C 协议。
- Method Swizzling。

```swift
class Person: NSObject {
    @objc dynamic func sayHello() {
        print("Hello")
    }
}
```

需要区分：

- `@objc`：让声明能够暴露给 Objective-C Runtime。
- `dynamic`：要求保留动态派发语义。

Swift 内部调用一个仅标记 `@objc` 的方法时，编译器仍可能根据上下文优化；`dynamic` 才明确要求动态派发。

## 六、派发方式对比

| 调用类型 | 常见机制 | 特点 |
| --- | --- | --- |
| Struct/Enum 方法 | 静态派发 | 编译期确定、易内联 |
| final 方法 | 静态派发 | 不可重写 |
| 普通 Class override | V-Table | 支持类继承多态 |
| 协议 Requirement | Witness Table | 支持协议多态 |
| 协议 Extension 独有方法 | 通常静态派发 | 根据变量静态类型选择 |
| `@objc dynamic` | objc_msgSend | 支持 Runtime/KVO/Swizzling |
| 泛型约束调用 | Witness Table/特化 | 可能生成专用版本 |

实际编译器可以去虚拟化、内联和特化，因此表格描述的是语义模型，不代表最终机器码永远固定。

## 七、继承

继承表达：

```text
Dog is an Animal
```

特点：

- Class 单继承。
- 子类继承父类状态和行为。
- 可以 override。
- 可以使用 `super`。
- 运行时根据真实类型实现多态。

适合：

- 稳定的 is-a 关系。
- 复用父类状态和生命周期。
- 模板方法。

风险：

- 父类职责膨胀。
- 子类依赖父类内部实现。
- 继承层级过深。
- 脆弱基类问题。

## 八、协议

协议表达能力约束：

```text
这个类型能够做什么
```

```swift
protocol Flyable {
    func fly()
}

struct Bird: Flyable {
    func fly() {
        print("Bird fly")
    }
}
```

特点：

- Class、Struct、Enum 都能遵守。
- 一个类型可以遵守多个协议。
- 适合依赖倒置和 Mock。
- 可以通过 Extension 提供默认实现。
- 协议自身不能像 Class 一样直接存储实例状态。

## 九、协议 Extension 派发陷阱

### 9.1 方法是协议 Requirement

```swift
protocol Speaker {
    func speak()
}

extension Speaker {
    func speak() {
        print("Default")
    }
}

struct Dog: Speaker {
    func speak() {
        print("Dog")
    }
}

let value: any Speaker = Dog()
value.speak() // Dog
```

因为 `speak` 是 Requirement，Witness Table 指向 `Dog.speak`。

### 9.2 方法只存在于 Extension

```swift
protocol Speaker {}

extension Speaker {
    func speak() {
        print("Default")
    }
}

struct Dog: Speaker {
    func speak() {
        print("Dog")
    }
}

let dog = Dog()
dog.speak() // Dog

let value: any Speaker = dog
value.speak() // Default
```

这里 `speak` 不是协议 Requirement。通过 `Speaker` 静态类型调用时，编译器选择协议 Extension 实现。

结论：

> 需要具体类型参与协议多态的方法，必须声明为协议 Requirement，不能只写在 Extension 中。

## 十、泛型调用

```swift
func makeSpeak<T: Speaker>(_ value: T) {
    value.speak()
}
```

通用模型：

```text
T 的类型元数据
→ T: Speaker 的 Witness Table
→ 找到 speak
```

编译器知道具体 T 时可能进行泛型特化：

```text
makeSpeak<Dog>
→ 生成针对 Dog 的专用版本
→ 直接调用或内联 Dog.speak
```

泛型通常保留具体类型信息，比先擦除为 `any Protocol` 更有优化空间。

## 十一、some、any 和泛型

### 11.1 `some Protocol`

```swift
func makeSpeaker() -> some Speaker {
    Dog()
}
```

- 返回一个确定但对调用者隐藏的具体类型。
- 保留底层类型信息。
- 有利于静态优化。
- 返回路径需要满足相同底层类型约束。

### 11.2 `any Protocol`

```swift
func makeSpeaker() -> any Speaker {
    Dog()
}
```

- 使用协议存在类型容器。
- 可以装入不同具体类型。
- 调用 Requirement 通常通过 Witness Table。
- 更灵活，但多一层间接访问。

### 11.3 泛型

```swift
func process<T: Speaker>(_ speaker: T) {
    speaker.speak()
}
```

- 具体类型由调用方决定。
- 保留 T 的类型关系。
- 可以特化和内联。

| 形式 | 具体类型信息 | 灵活性 | 常见调用 |
| --- | --- | --- | --- |
| `T: Protocol` | 保留 | 调用方决定 | Witness Table/特化 |
| `some Protocol` | 保留但隐藏 | 单一底层类型 | 静态优化 |
| `any Protocol` | 类型擦除 | 可容纳不同类型 | Existential + Witness Table |

## 十二、继承协议泛型对比

| 维度 | 继承 | 协议 | 泛型 |
| --- | --- | --- | --- |
| 核心关系 | is-a | can-do | 对类型施加约束 |
| 支持类型 | Class | Class/Struct/Enum | 任意满足约束的类型 |
| 多重能力 | 单继承 | 多协议 | 多约束组合 |
| 常见派发 | V-Table/objc_msgSend | Witness Table | Witness Table/特化 |
| 状态复用 | 可以 | 不能直接存储状态 | 不负责状态继承 |
| 实现复用 | 父类 | Extension 默认实现 | 泛型算法 |
| 测试替换 | 相对较弱 | 强 | 强 |
| 主要风险 | 继承耦合 | Extension 派发陷阱 | 类型复杂、代码膨胀 |

选择原则：

- 稳定 is-a 关系和生命周期复用：继承。
- 能力抽象和依赖倒置：协议。
- 类型安全的通用算法：泛型。
- 通常优先组合和协议，避免过深继承。

## 十三、面试精简回答

> Swift 的方法派发主要包括静态派发、Class V-Table、协议 Witness Table 和 Objective-C Runtime 派发。Struct、Enum、final 和部分私有方法通常静态派发；普通 Class override 通过 V-Table；协议 Requirement 通过 Witness Table；`@objc dynamic` 方法通过 Objective-C Runtime。  
>  
> 继承表达 is-a 关系，可以复用父类状态并通过虚表实现多态；协议表达能力约束，Class、Struct、Enum 都可以遵守；泛型在协议约束下保留具体类型信息，并可能被编译器特化。协议 Extension 中没有声明为 Requirement 的方法通常根据静态类型选择，不能实现预期的协议多态。`some Protocol` 保留但隐藏具体类型，`any Protocol` 使用存在类型容器，泛型则由调用方决定具体类型。

