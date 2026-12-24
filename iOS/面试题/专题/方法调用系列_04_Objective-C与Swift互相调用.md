# Objective-C 与 Swift 互相调用

> Objective-C 与 Swift 混编的核心是：Swift 声明需要转换为 Objective-C Runtime 能表达的形式，Objective-C 声明则需要通过 Bridging Header 或 Module 暴露给 Swift。两种语言的类型系统并不完全对等。

## 一、Objective-C 调用 Swift

### 1.1 基本条件

Swift 类型通常需要：

- 继承 `NSObject`。
- 使用 `@objc` 或 `@objcMembers` 暴露成员。
- 方法参数和返回值能够桥接到 Objective-C。

```swift
@objcMembers
final class UserService: NSObject {
    func loadUser(withID userID: String) {
    }
}
```

Objective-C 导入自动生成的头文件：

```objc
#import "ModuleName-Swift.h"
```

调用：

```objc
UserService *service = [[UserService alloc] init];
[service loadUserWithID:@"100"];
```

### 1.2 `@objc`

```swift
class UserService: NSObject {
    @objc func loadUser() {
    }
}
```

`@objc` 让一个兼容的声明暴露给 Objective-C Runtime。

### 1.3 `@objcMembers`

```swift
@objcMembers
class UserService: NSObject {
}
```

让类中兼容的成员默认暴露给 Objective-C。

不应对所有 Swift 类无差别使用，因为它会扩大 Runtime 暴露面，也可能限制编译器优化。

### 1.4 `dynamic`

```swift
@objc dynamic func updateName() {
}
```

- `@objc`：可以进入 Objective-C Runtime。
- `dynamic`：要求保留动态派发语义。

KVO、Method Swizzling 和某些 Selector 场景需要动态派发。

## 二、Swift 不能直接暴露的能力

以下类型或能力通常无法完整直接暴露给 Objective-C：

- 一般 Swift Struct。
- 带关联值的 Swift Enum。
- Swift 泛型类型和泛型方法。
- Tuple。
- Associated Type 协议。
- Swift-only 函数类型。
- 部分 `async/await` 接口形态。
- 不能桥接的值类型和 Optional 组合。

需要增加 Objective-C 兼容包装层：

```swift
struct UserResult {
    let id: String
    let score: Int
}

@objcMembers
final class OCUserResult: NSObject {
    let userID: String
    let score: Int

    init(value: UserResult) {
        self.userID = value.id
        self.score = value.score
    }
}
```

## 三、名称映射

Swift：

```swift
@objc func loadUser(withID userID: String) {
}
```

Objective-C 中可能表现为：

```objc
- (void)loadUserWithID:(NSString *)userID;
```

可以使用显式 Objective-C Selector：

```swift
@objc(loadUserWithIdentifier:)
func loadUser(id: String) {
}
```

调用：

```objc
[service loadUserWithIdentifier:@"100"];
```

## 四、Swift 调用 Objective-C

### 4.1 Bridging Header

在同一工程中：

```objc
// Project-Bridging-Header.h
#import "LegacyService.h"
```

Swift：

```swift
let service = LegacyService()
service.loadData()
```

### 4.2 Framework 或 Module

模块化 Framework 使用：

```swift
import LegacyKit
```

公开头文件通过 Module 暴露，不需要把所有头文件放入 Bridging Header。

### 4.3 Nullability

Objective-C：

```objc
- (nullable User *)userForID:(nonnull NSString *)userID;
```

有 Nullability 后，Swift 能得到明确 Optional 类型。

缺少标注时，Swift 可能导入为隐式解包 Optional：

```swift
User!
```

推荐在 Objective-C 头文件使用：

```objc
NS_ASSUME_NONNULL_BEGIN

// 默认 nonnull，例外位置显式 nullable

NS_ASSUME_NONNULL_END
```

### 4.4 Lightweight Generics

```objc
@property (nonatomic, copy) NSArray<User *> *users;
```

可以改善 Swift 导入类型：

```swift
[User]
```

但 Objective-C Lightweight Generics 主要是编译期类型提示，不等于 Swift 泛型的完整实现模型。

## 五、常见类型桥接

| Objective-C | Swift |
| --- | --- |
| `NSString *` | `String` |
| `NSNumber *` | `NSNumber` 或对应数值语义 |
| `NSArray *` | `[Any]` |
| `NSArray<User *> *` | `[User]` |
| `NSDictionary *` | `[AnyHashable: Any]` |
| `NSError **` | `throws` 或 Error 参数 |
| Block | Closure |
| `id` | `Any` |
| `Class` | `AnyClass` |
| `SEL` | `Selector` |

桥接可能产生复制、转换和动态类型检查成本，性能敏感路径需要实际测量。

## 六、NSError 与 throws

Objective-C：

```objc
- (BOOL)loadData:(NSData **)data
            error:(NSError **)error;
```

如果符合 Cocoa 错误约定，Swift 可能导入为抛出方法：

```swift
let data = try service.loadData()
```

反方向暴露 Swift `throws` 时，Objective-C 通常看到返回值和 `NSError **` 组合，具体签名由生成头文件决定。

## 七、Block 与 Closure

Objective-C：

```objc
typedef void (^Completion)(User * _Nullable user,
                           NSError * _Nullable error);
```

Swift 中通常表现为 Closure：

```swift
(User?, Error?) -> Void
```

需要注意：

- 逃逸 Closure 的 `@escaping`。
- Objective-C Block 与 Swift Closure 的持有关系。
- `self` 的循环引用。
- 回调线程没有自动保证。
- Objective-C 缺少 Swift Result 的完整语义。

## 八、Objective-C Protocol 与 Swift Protocol

### 8.1 Objective-C Protocol

```objc
@protocol UserServiceDelegate <NSObject>

@required
- (void)didLoadUser:(User *)user;

@optional
- (void)didFailWithError:(NSError *)error;

@end
```

特点：

- 支持 `optional`。
- 依赖 Objective-C Runtime。
- 常配合 `respondsToSelector:`。
- 适合 Delegate 和 SDK。

### 8.2 纯 Swift Protocol

```swift
protocol UserServiceDelegate: AnyObject {
    func didLoadUser(_ user: User)
}
```

特点：

- Class、Struct、Enum 都可以遵守。
- 支持 Associated Type 和泛型约束。
- 支持 Extension 默认实现。
- 通过 Witness Table 实现协议多态。

### 8.3 Swift 协议暴露给 Objective-C

```swift
@objc protocol UserServiceDelegate: AnyObject {
    func didLoadUser(_ user: User)

    @objc optional
    func didFail(_ error: Error)
}
```

加上 `@objc` 后，协议成员必须能够被 Objective-C 表达，也会失去部分纯 Swift 协议能力。

## 九、方法调用机制

Swift 调用 Objective-C 方法时，通常通过 Objective-C Runtime：

```text
Swift 代码
→ Objective-C 对象
→ objc_msgSend
→ Cache/方法列表
→ IMP
```

Objective-C 调用暴露的 Swift 方法时，如果使用 Objective-C 动态入口，同样通过 Runtime 找到对应 thunk 或实现。

Swift 编译器可能为两种调用约定生成桥接 thunk，用来转换：

- 参数。
- 返回值。
- Optional。
- 错误。
- ARC 所有权。

## 十、混编架构建议

- 新 Swift 能力通过窄接口暴露给 Objective-C。
- 避免把复杂 Swift 泛型直接泄漏到兼容层。
- 使用 Adapter 将 Swift-only Model 转为 NSObject 包装。
- Objective-C 头文件补齐 Nullability 和 Lightweight Generics。
- 业务核心逐步迁移，不一次性重写整个工程。
- 统一错误、线程、回调和取消语义。
- 明确哪些接口必须动态派发，避免无差别 `@objcMembers`。

## 十一、常见问题

### 11.1 为什么 OC 看不到 Swift 类？

检查：

- 是否继承 NSObject。
- 类和方法访问级别是否可见。
- 是否 `@objc`/`@objcMembers`。
- 参数和返回值能否桥接。
- 是否导入正确的 `ModuleName-Swift.h`。

### 11.2 为什么 Swift 看不到 OC 类？

检查：

- 头文件是否加入 Bridging Header。
- Framework 头文件是否 Public。
- Module Map 是否正确。
- Target Membership。
- 头文件是否能独立编译。

### 11.3 `@objc` 是否一定走 objc_msgSend？

不能简单绝对化。`@objc` 代表声明可被 Objective-C Runtime 表达。Swift 内部调用仍可能优化；需要强制动态语义时使用 `dynamic`，并结合实际调用上下文判断。

## 十二、面试精简回答

> Objective-C 调用 Swift 时，Swift 类型通常需要继承 NSObject，并通过 `@objc` 或 `@objcMembers` 暴露兼容成员，Objective-C 再导入自动生成的 `ModuleName-Swift.h`。Swift 泛型、Struct、关联值 Enum、Tuple 和 Associated Type 协议等无法直接完整暴露，需要 NSObject 包装或 Adapter。  
>  
> Swift 调用 Objective-C 可以通过 Bridging Header 或 Framework Module。Objective-C 头文件应补齐 Nullability 和 Lightweight Generics，减少 Swift 中的 `Type!` 和 `Any`。Swift 调用 Objective-C 方法通常仍通过 `objc_msgSend`，编译器可能生成桥接 thunk 转换参数、返回值、错误和所有权。`@objc` 表示可暴露给 Runtime，`dynamic` 才明确要求动态派发。

