# 12 编译流程与 ABI 稳定

> 理解 Swift 的编译流程，才能看懂 SIL、解释“为什么 final 更快”“为什么二进制 framework 升级 Xcode 后不能用”“为什么 Swift 5 之后 App 包变小了”。
> 本篇回答：Swift 源码如何一步步变成机器码？SIL 是什么？名称修饰（mangling）怎么读？优化级别与 WMO？ABI 稳定、模块稳定、Library Evolution 分别是什么？类型元数据存在哪里？

---

## 1. 编译流程总览

```
Swift 源码 (.swift)
   │  ① Parse：词法、语法分析 → AST（抽象语法树）
   │  ② Sema：语义分析、类型检查、类型推断 → 带类型的 AST（编译慢通常慢在这里）
   │  ③ SILGen：生成 Raw SIL（Swift Intermediate Language）
   │  ④ SIL 强制（诊断）阶段：确定性初始化检查（变量使用前必须赋值）、未返回值检查、
   │     内联透明函数、内存访问独占性检查…… → Canonical SIL
   │  ⑤ SIL 优化：ARC 优化（消除多余 retain/release）、泛型特化、去虚化、内联、
   │     闭包特化、死代码消除、栈提升…… → Optimized SIL
   │  ⑥ IRGen：生成 LLVM IR
   │  ⑦ LLVM 优化 + 代码生成 → 目标文件 (.o)
   ↓
链接（ld）→ 可执行文件 / 动态库
```
OC 的 Clang 流程没有 SIL 这一层。**SIL 是 Swift 特有的高级中间语言**，保留了 Swift 的语义信息（类型、引用计数、派发方式、所有权），所以编译器可以在这一层做 Swift 专属的优化（例如精确的 ARC 优化、泛型特化、去虚化），这是 LLVM IR 层面难以完成的。

### 示例 1：查看各个阶段的产物
```swift
// main.swift
final class Counter {
    var value = 0
    func increase() { value += 1 }
}
let c = Counter()
c.increase()
print(c.value)
```
```bash
swiftc -dump-parse main.swift      # 语法树（未做类型检查）
swiftc -dump-ast main.swift        # 类型检查后的 AST
swiftc -emit-silgen main.swift     # Raw SIL
swiftc -emit-sil main.swift        # Canonical SIL
swiftc -O -emit-sil main.swift     # 优化后的 SIL
swiftc -emit-ir main.swift         # LLVM IR
swiftc -emit-assembly main.swift   # 汇编
```

### 示例 2：读懂一段 SIL
`swiftc -emit-sil main.swift` 中 `increase()` 的片段（简化）：
```
// Counter.increase()
sil hidden @$s4main7CounterC8increaseyyF : $@convention(method) (@guaranteed Counter) -> () {
bb0(%0 : $Counter):                                  // self 以 guaranteed（借用）方式传入，不需要 retain
  %1 = ref_element_addr %0 : $Counter, #Counter.value // 取得 value 属性的地址
  %2 = begin_access [modify] [dynamic] %1 : $*Int     // 内存独占性检查的开始（dynamic：运行时检查）
  %3 = load %2 : $*Int
  %4 = integer_literal $Builtin.Int64, 1
  ...                                                 // 加法与溢出检查（溢出会 trap）
  store %8 to %2 : $*Int
  end_access %2 : $*Int
  %10 = tuple ()
  return %10 : $()
}
```
可以读出的信息：
- 方法的 self 是 `@guaranteed`：调用方保证 self 在调用期间存活，方法内部不需要 retain/release；
- `begin_access [modify] [dynamic]`：Swift 的**内存独占性**（Exclusivity）运行时检查，保证同一时间对同一变量的修改访问不重叠；
- 整数加法带溢出检查（`Int` 溢出会崩溃，除非使用 `&+`）。
在调用处可以看到：因为类是 `final`，调用是 `function_ref @$s4main7CounterC8increaseyyF` + `apply`（静态调用）；如果去掉 final，则是 `class_method %x : $Counter, #Counter.increase`（V-Table 调用）。

---

## 2. 名称修饰（Name Mangling）

Swift 支持重载、泛型、嵌套类型、模块命名空间，编译器把完整信息编码进符号名中：
```
$s4main7CounterC8increaseyyF
 $s          Swift 5 符号前缀
 4main       模块名（长度 4 + "main"）
 7Counter    类型名（长度 7）
 C           Counter 是 class
 8increase   方法名
 yyF         函数类型：参数 ()、返回 ()，F 表示函数
```
### 示例 3：还原符号
```bash
xcrun swift-demangle '$s4main7CounterC8increaseyyF'
# $s4main7CounterC8increaseyyF ---> main.Counter.increase() -> ()

xcrun swift-demangle '$s12HUMineModule14MineControllerC11viewDidLoadyyF'
# HUMineModule.MineController.viewDidLoad() -> ()
```
崩溃日志、LinkMap、Instruments 中看到的 `$s...` 符号都可以用这个工具还原（Xcode 和 Sentry 符号化时会自动完成）。

---

## 3. 优化级别与编译模式

### 3.1 优化级别
| 选项 | 含义 | 使用场景 |
|---|---|---|
| `-Onone` | 不优化，保留完整调试信息 | Debug |
| `-O` | 以速度为目标优化 | Release 默认 |
| `-Osize` | 以体积为目标（减少内联和特化） | 对包体积敏感的 Release |
| `-Ounchecked` | 在 -O 基础上移除运行时检查（溢出、precondition） | 极少使用，有安全风险 |

### 3.2 编译模式
| 模式 | 说明 |
|---|---|
| **Incremental**（按文件） | 每个文件单独编译，依赖分析只重编受影响的文件 → 增量编译快，Debug 使用 |
| **Whole Module**（WMO） | 整个模块作为一个编译单元，编译器看到所有代码 → 可以跨文件内联、推断 final、泛型特化、删除未使用代码，Release 使用 |
WMO 下编译器会对 `internal` 且没有被 override 的方法自动去虚化——所以即使没写 final，Release 下很多调用也是静态派发。

### 3.3 跨模块优化
- 默认情况下，模块 A 看不到模块 B 中函数的实现，无法内联或特化 B 中的泛型函数。
- `@inlinable`：把实现放进模块接口，允许调用方内联和特化（标准库大量使用）。
- **Cross-Module Optimization**（`-cross-module-optimization`，Swift 5.2+）：编译器自动把一些小函数作为可内联信息序列化到模块中，不需要手动加 `@inlinable`（有一定编译成本）。
- 组件化项目（几十个 Swift 模块）中，跨模块调用无法优化是一个隐性的性能成本，基础组件中的热点小函数可以考虑 `@inlinable`。

---

## 4. ABI 稳定（Swift 5.0）

### 4.1 什么是 ABI
ABI（Application Binary Interface，应用程序二进制接口）规定了编译后的二进制之间如何交互：函数调用约定（参数放哪个寄存器）、数据类型的内存布局、类型元数据的格式、名称修饰规则、运行时函数（`swift_retain` 等）的接口。

### 4.2 ABI 稳定之前（Swift 1~4）
- 每个 Swift 版本的 ABI 都可能变化，不同版本编译器编译的二进制无法互相调用。
- 因此**每个 App 都要把 Swift 标准库和运行时（libswiftCore.dylib 等）打包进 App**，增加约 5~10MB 包体积。

### 4.3 ABI 稳定之后（Swift 5.0+）
- Swift 运行时和标准库**内置于操作系统**（iOS 12.2+），App 不再打包，包体积变小、启动更快（共享缓存中已预链接）。
- 用 Swift 5 编译的二进制可以与未来版本编译器生成的二进制在运行时共存。
- 部署目标低于 iOS 12.2 时，App 仍需打包 Swift 库（用于低版本系统）。
- 新的语言/标准库特性如果依赖新的运行时支持，只能在新系统上使用（例如 Swift Concurrency 最初要求 iOS 15，后来通过“回溯部署”支持到 iOS 13；`@Observable` 要求 iOS 17）。

---

## 5. 模块稳定（Swift 5.1）

- **问题**：ABI 稳定只保证“运行时二进制兼容”，但编译时导入一个预编译的 framework 需要读取它的 `.swiftmodule`（二进制格式的模块描述），而 `.swiftmodule` 的格式与编译器版本强绑定。结果：用 Xcode 15 编译的二进制 framework，Xcode 16 可能无法导入：
```
Module compiled with Swift 5.9 cannot be imported by the Swift 6.0 compiler
```
- **模块稳定**：开启 `BUILD_LIBRARY_FOR_DISTRIBUTION = YES` 后，编译器额外生成 **`.swiftinterface`**（文本格式的模块接口），新版本编译器可以通过它导入旧版本编译的模块。

### 示例 4：.swiftinterface 的内容
```swift
// swift-interface-format-version: 1.0
// swift-compiler-version: Apple Swift version 6.0
// swift-module-flags: -target arm64-apple-ios15.0 -enable-library-evolution -module-name HUPay
import Foundation
public enum PayChannel {
  case wechat
  case alipay
}
public class PayManager {
  public static let shared: HUPay.PayManager
  public func pay(orderId: Swift.String, channel: HUPay.PayChannel, completion: @escaping (Swift.Bool) -> Swift.Void)
  @objc deinit
}
```
像一个“公开接口的头文件”，只包含 public 声明和 `@inlinable` 函数的实现。

---

## 6. Library Evolution（库演进）

开启 `BUILD_LIBRARY_FOR_DISTRIBUTION` 同时会开启 **Library Evolution**（`-enable-library-evolution`）：库在新版本中可以做某些修改而不破坏已编译的客户端。
- 允许的修改：给结构体/类添加存储属性、给枚举添加 case、添加新方法、改变私有实现等。
- 代价：客户端访问这些类型时不能再假设它们的内存布局（大小、字段偏移、case 数量），需要通过间接方式（查询元数据）访问 → 有一定性能开销。
- **`@frozen`**：库作者承诺某个结构体或枚举的布局以后不再改变，客户端可以直接按布局访问（更快），代价是以后不能再添加存储属性/case：
```swift
@frozen public struct Point { public var x: Double; public var y: Double }   // 标准库的很多基础类型是 frozen 的
@frozen public enum Result<Success, Failure: Error> { case success(Success), failure(Failure) }
```
- 对非 frozen 的公开枚举，客户端 switch 时需要 `@unknown default`，因为库以后可能增加 case。

### 什么时候需要开启
| 场景 | 是否需要 |
|---|---|
| 以二进制形式分发的 SDK（给其他团队/客户使用） | 需要 |
| 组件二进制化、希望 Xcode 升级后不必全部重新编译 | 视情况（开启后可以跨编译器版本使用，但有性能与限制成本） |
| 源码形式集成的组件（CocoaPods 源码、SPM 源码） | 不需要 |

---

## 7. 回溯部署与可用性
```swift
if #available(iOS 17, *) {
    // 使用 @Observable、新的 SwiftUI API
} else {
    // 兼容实现
}

@available(iOS 16, *)
func useNewAPI() {}

// SE-0376：库作者可以让新增的 API 在旧系统上也可用（把实现打包进客户端）
@backDeployed(before: iOS 18)
public func newHelper() {}
```

---

## 8. 类型元数据与反射信息存在哪里

Swift 在 Mach-O 中有自己的 section（位于 `__TEXT` 段）：
| section | 内容 |
|---|---|
| `__swift5_types` | 类型描述符（nominal type descriptors）的列表 |
| `__swift5_proto` / `__swift5_protos` | 协议遵守记录 / 协议描述符 |
| `__swift5_fieldmd` | 字段元数据（属性名、类型），供 Mirror 反射使用 |
| `__swift5_reflstr` | 反射使用的字符串（属性名） |
| `__swift5_typeref` | 类型引用（mangled name） |
| `__swift5_assocty` | 关联类型信息 |
- 运行时的类型元数据（metadata）大部分在首次使用时由运行时根据描述符生成并缓存。
- `SWIFT_REFLECTION_METADATA_LEVEL = none` 可以去掉 `__swift5_fieldmd`、`__swift5_reflstr` 等反射信息以减小包体积，但会导致 `Mirror` 无法获取属性名、调试器无法显示部分变量、依赖反射的库（部分 JSON 库、SwiftUI 预览）异常，需要谨慎。

---

## 9. 常见坑
1. 用新版 Xcode 导入旧版编译的二进制 Swift framework 报错（没有开启模块稳定）。
2. 开启 Library Evolution 后，公开枚举 switch 没有 `@unknown default`，或者发现性能下降。
3. 以为 Debug 下的性能测试结果能代表 Release（-Onone 不做任何优化）。
4. 为了减包删除反射元数据，导致 Mirror/调试/部分库异常。
5. 组件化后跨模块调用无法内联，热点代码性能下降而不自知。

## 10. 高频问法
- 描述 Swift 的编译流程。SIL 是什么？为什么需要 SIL？
- 如何读懂 Swift 的符号名？如何还原崩溃日志中的 Swift 符号？
- `-O`、`-Osize`、`-Ounchecked` 的区别？WMO 做了什么？
- 什么是 ABI 稳定？对 App 有什么影响？
- 什么是模块稳定？`.swiftinterface` 是什么？
- 什么是 Library Evolution？`@frozen` 的作用？
- 为什么二进制 framework 升级 Xcode 后可能不能用？

## 11. 结合项目
- 掌上大学的组件都以源码形式通过 CocoaPods 集成，不涉及模块稳定问题；如果推进**组件二进制化**（编译提速），就需要考虑：统一 Xcode 版本并在升级时全量重建，或开启 `BUILD_LIBRARY_FOR_DISTRIBUTION`（评估性能成本）。
- 三方二进制 SDK（腾讯 IM、TXLiteAVSDK、友盟、高德等）大多是 OC 实现或提供了 xcframework，不受 Swift 模块稳定影响；如果引入纯 Swift 的二进制 SDK，要确认它开启了模块稳定。
- 最低版本 iOS 15 → App 不需要打包 Swift 运行时；Swift Concurrency 可以直接使用。
