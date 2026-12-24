# 11 Swift 与 OC 互操作

> 大型项目几乎都是混编：掌上大学主工程以 Swift 为主，IM（TUIKit）、部分三方 SDK、老组件是 OC。
> 本篇回答：Swift 代码在什么条件下对 OC 可见？`-Swift.h` 是怎么生成的？OC 头文件如何让 Swift 用得更舒服（可空性、命名、枚举、泛型、错误、async）？类型桥接有什么成本？运行时类名为什么带模块名？混编有哪些编译和工程问题？

---

## 1. Swift → OC：暴露给 OC 的条件

### 1.1 基本规则
```swift
import Foundation

@objcMembers                                   // 类中所有可以暴露的成员都自动加 @objc
public class HUUserService: NSObject {         // ① 继承 NSObject（或其他 OC 类）
    public var name: String = ""               // ② 成员可被 OC 表示
    public func fetch(completion: @escaping (String?, Error?) -> Void) {}
    @nonobjc public func swiftOnly() {}        // 不暴露给 OC
}

public class PureSwift {                       // 没有继承 NSObject：不会出现在 -Swift.h 中，OC 代码无法直接使用这个类
    @objc func foo() {}                        // 可以编译（方法会注册到 OC 运行时，#selector 可用），但 OC 端依然拿不到这个类型
}
```
条件总结：
1. 类必须继承自 `NSObject`（或其他 OC 类）；协议需要标记 `@objc`。
2. 成员要标记 `@objc`（或类标记 `@objcMembers`）。继承 NSObject 并重写 OC 方法（如 `viewDidLoad`）的成员自动是 @objc 的。
3. 访问级别：同一 App target 中 `internal` 即可；**跨模块（framework/Pod）必须是 `public` 或 `open`**。
4. 成员的类型必须能在 OC 中表示。

### 1.2 不能暴露给 OC 的 Swift 特性
| Swift 特性 | 原因 / 替代 |
|---|---|
| 结构体、带关联值的枚举 | OC 没有对应类型 → 用类包装 |
| 泛型类型、泛型方法 | → 提供具体类型的包装方法 |
| 元组 | → 用类或多个参数 |
| 值类型的可选（`Int?`、`Bool?`） | OC 的基本类型不能为 nil → 用 `NSNumber?` |
| 顶层函数、全局变量 | → 放到类的静态方法中 |
| Swift 原生枚举 | 只有 `@objc enum X: Int` 可以暴露 |
| 嵌套类型（部分） | 受限 |
| `throws` 的非 Void 返回值 | 会被转换为 `NSError **` + 返回可空对象 |

### 1.3 @objc 枚举
```swift
@objc public enum HUMessageType: Int {
    case text, image, voice
}
// OC 中可以使用：HUMessageTypeText、HUMessageTypeImage
```

### 1.4 命名控制
```swift
@objc(HUNetworkManager)                        // 指定 OC 中的类名（不带模块前缀）
public class NetworkManager: NSObject {
    @objc(requestWithURL:completion:)          // 指定 OC 中的方法名
    public func request(url: URL, completion: @escaping (Data?) -> Void) {}
}
```

---

## 2. -Swift.h：编译器生成的桥接头文件

- 编译器为每个包含 Swift 代码的模块生成一个 `模块名-Swift.h`，里面是所有暴露给 OC 的 Swift 声明（转换成 OC 语法）。
- OC 中使用 Swift 代码：
```objc
// App target 中
#import "HandUniversity-Swift.h"
// 在 framework / Pod 中
#import <HUFoundationKit/HUFoundationKit-Swift.h>
// 或者使用模块导入
@import HUFoundationKit;
```
- 生成的内容示例：
```objc
SWIFT_CLASS("_TtC15HUFoundationKit13HUUserService")        // 运行时名称（mangled）
@interface HUUserService : NSObject
@property (nonatomic, copy) NSString * _Nonnull name;
- (void)fetchWithCompletion:(void (^ _Nonnull)(NSString * _Nullable, NSError * _Nullable))completion;
- (nonnull instancetype)init OBJC_DESIGNATED_INITIALIZER;
@end
```
- 注意事项：
  1. **只在 .m 文件中 import `-Swift.h`**，不要在 .h 中 import（会造成循环依赖：Swift 通过桥接头看 OC 的 .h，OC 的 .h 又 import Swift 生成的头）；在 .h 中需要引用 Swift 类型时用 `@class HUUserService;` 前向声明。
  2. 任何暴露给 OC 的 Swift 接口变化，都会让 import 了 `-Swift.h` 的 OC 文件重新编译（影响增量编译）。
  3. 组件迁移时，Swift 类换了模块，OC 端的 import 要改为新模块的 `-Swift.h`（掌上大学组件治理中迁移 OC 桥接件时就遇到了这个问题）。

---

## 3. OC → Swift：让 OC API 在 Swift 中更好用

### 3.1 引入 OC 代码
- **App target**：通过 Bridging Header（`项目名-Bridging-Header.h`）import OC 头文件。
- **Framework / Pod**：通过 umbrella header 和 module map（`DEFINES_MODULE = YES`），Swift 中 `import 模块名`。

### 3.2 可空性（最重要）
```objc
// 没有标注可空性：Swift 看到的是隐式解包可选（String!），访问 nil 时崩溃
- (NSString *)userName;

// 标注后
NS_ASSUME_NONNULL_BEGIN               // 区域内默认 nonnull
@interface HUUser : NSObject
@property (nonatomic, copy) NSString *name;                 // Swift: String
@property (nonatomic, copy, nullable) NSString *nickname;   // Swift: String?
- (nullable HUUser *)friendWithId:(NSString *)uid;          // Swift: func friend(withId uid: String) -> HUUser?
@end
NS_ASSUME_NONNULL_END
```
### 示例 1：未标注可空性导致的崩溃
```objc
// OC
@interface HULegacyManager : NSObject
- (NSString *)currentUserId;           // 未标注，实际可能返回 nil
@end
```
```swift
let uid = HULegacyManager().currentUserId()   // 类型是 String!
print(uid.count)                              // 💥 返回 nil 时：Fatal error: Unexpectedly found nil while implicitly unwrapping an Optional value
```
混编项目中，给 OC 头文件补全 `nullable`/`nonnull` 是减少 Swift 侧崩溃最有效的手段之一。

### 3.3 命名与可见性宏
```objc
// 指定 Swift 中的名字
- (void)loadDataWithCompletion:(void (^)(NSArray *list))completion NS_SWIFT_NAME(loadData(completion:));
typedef NS_ENUM(NSInteger, HUPayChannel) { HUPayChannelWeChat, HUPayChannelAlipay } NS_SWIFT_NAME(PayChannel);

// 在 Swift 中隐藏（例如只给 OC 用的便利方法）
- (void)ocOnlyMethod NS_SWIFT_UNAVAILABLE("请使用 Swift 版本的 xxx");

// 在 Swift 中以双下划线开头导入，方便在 Swift 扩展中包装出更好的 API
- (NSInteger)indexOfObject:(id)obj NS_REFINED_FOR_SWIFT;
```

### 3.4 枚举与选项
```objc
typedef NS_ENUM(NSInteger, HUNetworkState) {        // → Swift 枚举：HUNetworkState.wifi
    HUNetworkStateNone,
    HUNetworkStateWifi,
    HUNetworkStateCellular,
};
typedef NS_OPTIONS(NSUInteger, HUPermission) {       // → Swift OptionSet：[.camera, .photo]
    HUPermissionCamera = 1 << 0,
    HUPermissionPhoto  = 1 << 1,
};
typedef NSString *HUEventName NS_TYPED_EXTENSIBLE_ENUM;   // → Swift 中的结构体常量：HUEventName.login
extern HUEventName const HUEventNameLogin;
```
注意：Swift 中 switch OC 的 NS_ENUM 需要 `@unknown default`，因为 OC 端可能新增 case（或传入非法值）。

### 3.5 轻量泛型
```objc
@property (nonatomic, copy) NSArray<NSString *> *tags;                     // Swift: [String]
@property (nonatomic, copy) NSDictionary<NSString *, NSNumber *> *counts;  // Swift: [String: NSNumber]
@property (nonatomic, copy) NSArray *items;                                 // Swift: [Any]  ← 需要自己转换
```

### 3.6 错误与异步
```objc
// NSError ** 模式 → Swift throws
- (BOOL)saveToFile:(NSString *)path error:(NSError **)error;
// Swift: func save(toFile path: String) throws

// 完成回调 → Swift 5.5+ 自动生成 async 版本
- (void)fetchUserWithId:(NSString *)uid completion:(void (^)(HUUser * _Nullable user, NSError * _Nullable error))completion;
// Swift: func fetchUser(withId uid: String) async throws -> HUUser
```

---

## 4. 类型桥接

| Swift | OC | 说明 |
|---|---|---|
| `String` | `NSString` | 延迟桥接，可能涉及 UTF-8/UTF-16 转换（见《10-字符串》） |
| `Array` | `NSArray` | 元素需要能桥接为对象；值类型元素会被装箱 |
| `Dictionary` | `NSDictionary` | 同上 |
| `Int`、`Double`、`Bool` | `NSNumber`（放入集合或 `id` 时） | 装箱 |
| `Data`、`Date`、`URL` | `NSData`、`NSDate`、`NSURL` | |
| 任意 Swift 值 | `id` | 无法桥接的值被包装成 `__SwiftValue` 对象（OC 中无法使用其内容） |

### 示例 2：桥接的隐藏成本
```swift
let swiftArray: [Int] = Array(0..<100_000)
let nsArray = swiftArray as NSArray             // 需要把 10 万个 Int 装箱为 NSNumber（可能延迟到访问时）
for i in 0..<nsArray.count {
    _ = nsArray[i] as! Int                      // 每次访问都要拆箱
}
```
在性能敏感的地方避免在 Swift 集合与 OC 集合之间来回转换；OC 的 API 如果只接受 `NSArray`，尽量在边界处转换一次。

### 4.1 AnyObject 与 Any
- 把 Swift 值赋给 OC 的 `id` 参数时，编译器会尝试桥接（String → NSString），不能桥接的就包装成 `__SwiftValue`。
- 从 `id` 取回时用 `as?` 转换：`if let s = obj as? String`。

---

## 5. 运行时：类名、Selector、KVO、Swizzling

### 5.1 Swift 类的运行时名称
### 示例 3：NSClassFromString 必须带模块名
```swift
// 模块 HUMineModule 中
public class MineController: UIViewController {}

print(NSStringFromClass(MineController.self))     // "HUMineModule.MineController"
NSClassFromString("MineController")                // nil ❌
NSClassFromString("HUMineModule.MineController")   // ✅

@objc(HUMineController)                            // 指定 OC 名称后
public class MineController2: UIViewController {}
NSClassFromString("HUMineController")              // ✅ 不需要模块前缀
```
- 私有类、嵌套类、泛型类的运行时名称是 mangled 形式（例如 `_TtC12HUMineModuleP33_...`），无法用简单字符串获取。
- 掌上大学的 `RouterConfiger.plist` 使用“模块名.类名”注册路由和模块生命周期（`HUStoreModule.StoreAppDelegate`），就是这个原因。风险：类改名或迁移模块后，字符串失效且编译期无法发现。

### 5.2 Selector 与 KeyPath
```swift
button.addTarget(self, action: #selector(handleTap(_:)), for: .touchUpInside)   // 编译期检查方法存在且是 @objc
@objc private func handleTap(_ sender: UIButton) {}

let keyPath = #keyPath(UIView.frame)            // "frame"，编译期检查
```

### 5.3 KVO 与 Swizzling 需要 @objc dynamic
- 纯 Swift 方法调用走 V-Table 或静态派发，runtime 的方法替换对它无效（见《03-方法派发》示例 6）。
- 需要被 KVO 观察或被 Swizzle 的属性/方法：类继承 NSObject + `@objc dynamic`。

---

## 6. 混编的工程问题

### 6.1 编译性能
- **Bridging Header 放大重编范围**：Bridging Header 中 import 的任何 OC 头文件（及其递归 import 的头文件）变化，都会导致该 target 所有 Swift 文件重新编译。→ Bridging Header 只保留必要的头文件；OC 代码尽量拆到独立模块中，以模块形式引入。
- **-Swift.h 放大重编范围**：暴露给 OC 的 Swift 接口变化会触发 OC 文件重编。→ 减少不必要的 `@objc`/`@objcMembers`。

### 6.2 同一个模块中的混编
- Framework/Pod 中同时有 OC 和 Swift：OC 通过 umbrella header 暴露给 Swift（不能使用 Bridging Header），需要 `DEFINES_MODULE = YES`；OC 文件中 import `<模块名/模块名-Swift.h>` 使用 Swift 代码。
- 私有的 OC 头文件不想暴露给外部，又要给模块内的 Swift 使用：可以用 private module map。
- SPM：同一个 target 不能混合 OC 和 Swift，需要拆成两个 target（见《10-工程效能与测试》）。

### 6.3 静态库与动态库
- 包含 Swift 的静态库需要链接 Swift 运行时库（iOS 12.2+ 系统自带）；混编静态库的 `-Swift.h` 和 modulemap 需要正确配置（CocoaPods 的 `use_frameworks! :linkage => :static` 在一些老 Pod 上会有问题）。

### 6.4 常见编译错误
| 错误 | 原因 |
|---|---|
| `'xxx-Swift.h' file not found` | 模块名写错、`DEFINES_MODULE` 未开启、Swift 文件还没编译成功 |
| `Cannot find 'HUUser' in scope`（Swift 中找不到 OC 类） | 没有加到 Bridging Header / umbrella header |
| `Method cannot be marked @objc because the type of the parameter cannot be represented in Objective-C` | 参数使用了结构体、Swift 枚举、元组、值类型可选等 |
| OC 中看不到某个 Swift 方法 | 缺少 `@objc`、访问级别不是 public、类型无法表示 |

---

## 7. 常见坑
1. OC 头文件未标注可空性 → Swift 侧隐式解包崩溃（示例 1）。
2. 在 OC 的 .h 中 import `-Swift.h` → 循环依赖、编译失败。
3. `NSClassFromString` 不带模块名 → 返回 nil（示例 3）。
4. 只加 `@objc` 就去 KVO/Swizzle → Swift 调用不生效。
5. switch OC 枚举没有 `@unknown default`。
6. 大 Bridging Header 导致编译慢。
7. 在热点路径中频繁桥接集合（示例 2）。

## 8. 高频问法
- Swift 类要在 OC 中使用需要满足什么条件？哪些 Swift 特性不能暴露给 OC？
- `-Swift.h` 是什么？为什么不能在 .h 中 import？
- 如何让 OC API 在 Swift 中更易用？（可空性、NS_SWIFT_NAME、NS_ENUM/OPTIONS、轻量泛型、NSError**、async）
- Swift 与 OC 类型桥接有什么成本？
- 为什么 `NSClassFromString` 需要模块名？
- 混编项目如何优化编译速度？

## 9. 结合项目
- 掌上大学：IM 模块 TUIKit（OC）+ 主工程 Swift，TUIKit 头文件可空性标注不完整时，在 Swift 中调用要格外小心（显式声明为可选再判断）。
- 组件治理中迁移 OC 桥接件（HUTools → HUUIKit/HUCommonModule），需要同步修改 OC 端 `-Swift.h` 的 import 路径并补 import，这正是提交记录中“跟进 OC 桥接件迁库（-Swift.h 改指 / 补 import）”的工作。
- 路由 plist 中的“模块名.类名”依赖 Swift 运行时名称，组件迁移时要同步修改，建议在 CI 中校验这些类都能被 `NSClassFromString` 加载。
