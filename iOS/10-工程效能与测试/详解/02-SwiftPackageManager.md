# 02 Swift Package Manager 原理

> 《10-工程效能与测试/要点.md》第 2 节的展开。
> SPM 每个 Swift 版本都在变（语言模式、traits、混编支持等），标注"以官方文档为准"的地方面试前请再查一次。

---

## 1. 一句话定位

SPM 是**苹果官方的、去中心化的、非侵入式**的依赖管理与构建工具。

和 CocoaPods 逐项对照：

| 维度 | CocoaPods | SPM |
|---|---|---|
| 归属 | 社区，Ruby 写的 | **官方，集成在 Swift 工具链和 Xcode 里** |
| 索引方式 | **中心化** Spec 仓库 | **去中心化**，直接用 Git URL |
| 对工程的影响 | **侵入式**，生成 Pods 工程并修改你的 `.xcodeproj` | **非侵入**，不改工程文件结构 |
| 清单文件 | `Podfile`（Ruby DSL） | `Package.swift`（**可执行的 Swift 代码**） |
| 锁文件 | `Podfile.lock` | `Package.resolved` |
| 构建设置 | 极其灵活（xcconfig + post_install 全局扫一遍） | **受限**，只有 `swiftSettings` 等少数几项，**没有全局 hook** |
| 混编 | 一个 target 里 OC + Swift 都行 | **一个 target 只能一种语言** |
| 二进制 | `vendored_frameworks`，形式宽松 | **只能是 xcframework / artifactbundle** |
| 特有能力 | subspec、脚本阶段 | **插件（Build Tool / Command）、宏（macro）** |

> **最核心的差别只有两条：**
> ① `Package.swift` 是**真的 Swift 代码**，不是配置文件——它会被编译并在沙箱里执行；
> ② SPM **没有 `post_install` 这种全局 hook**，这是从 CocoaPods 迁过去时最容易被低估的落差。

---

## 2. `Package.swift` 逐项拆解

```swift
// swift-tools-version:6.0          ← 必须是第一行，决定用哪个版本的清单 API
import PackageDescription

let package = Package(
    name: "HUFoundationKit",

    // ① 支持的平台与最低版本
    platforms: [
        .iOS(.v15),
        .macOS(.v13)
    ],

    // ② 对外产物
    products: [
        .library(name: "HUFoundationKit", targets: ["HUFoundationKit"]),
        .library(name: "HUFoundationKitDynamic", type: .dynamic, targets: ["HUFoundationKit"])
    ],

    // ③ 外部依赖
    dependencies: [
        .package(url: "https://github.com/SnapKit/SnapKit.git", from: "5.6.0"),
        .package(url: "https://github.com/onevcat/Kingfisher.git", .upToNextMinor(from: "8.9.0")),
        .package(path: "../HURouterProtocol")                  // 本地路径依赖
    ],

    // ④ 编译单元
    targets: [
        .target(
            name: "HUFoundationKit",
            dependencies: [
                "SnapKit",
                .product(name: "Kingfisher", package: "Kingfisher"),
                .product(name: "HURouterProtocol", package: "HURouterProtocol")
            ],
            path: "Sources/HUFoundationKit",
            exclude: ["Legacy"],
            resources: [
                .process("Resources"),      // 平台感知处理
                .copy("config.json")        // 原样拷贝
            ],
            swiftSettings: [
                .define("HU_INTERNAL"),
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("Accelerate")
            ]
        ),
        .testTarget(name: "HUFoundationKitTests", dependencies: ["HUFoundationKit"])
    ]
)
```

### 2.1 `swift-tools-version` —— 最容易被忽略的一行

- **必须是文件第一行**，格式是注释
- 它决定：**能用哪些清单 API、默认的 Swift 语言模式、以及一些行为默认值**
- 声明得越高，需要的 Xcode / Swift 版本越高——**这是"别人的包我打不开"最常见的原因**

### 2.2 `products` —— 对外暴露什么

| 类型 | 说明 |
|---|---|
| `.library(type: nil)` | **默认（automatic）**，由 SwiftPM 决定静态还是动态，Xcode 集成时通常是静态 |
| `.library(type: .static)` | 强制静态 |
| `.library(type: .dynamic)` | 强制动态。**多个包各自动态化会增加启动耗时**，慎用 |
| `.executable` | 命令行工具 |
| `.plugin` | 对外暴露一个插件 |

> **product 和 target 是两个概念**：target 是编译单元，product 是对外产物。一个 product 可以包含多个 target，target 也可以只内部使用不对外暴露——**这正是 SPM 做访问控制的方式**。

### 2.3 `dependencies` —— 版本规则

```swift
.package(url: "...", from: "1.2.0")                  // >= 1.2.0, < 2.0.0（到下一个大版本）
.package(url: "...", .upToNextMinor(from: "1.2.0"))  // >= 1.2.0, < 1.3.0
.package(url: "...", exact: "1.2.3")                 // 锁死
.package(url: "...", "1.0.0"..<"2.0.0")              // 区间
.package(url: "...", branch: "main")                 // 分支（不可用于发布版本的依赖）
.package(url: "...", revision: "a1b2c3d")            // 具体 commit
.package(path: "../LocalModule")                     // 本地路径
```

**SPM 的版本解析遵循 SemVer，而且比 CocoaPods 严格**：

- `from:` 是"到下一个大版本"，等价于 CocoaPods 的 `~> 1.2`，但**语义更明确**
- **`branch:` / `revision:` 依赖不能出现在一个要被别人依赖的发布版本里**——你的包被当作版本化依赖引用时，它的分支依赖会直接报错
- 解析用的是**基于 SemVer 的 PubGrub 类算法**，冲突信息通常比 CocoaPods 的回溯报告更可读

### 2.4 `targets` —— 五种类型

| 类型 | 用途 |
|---|---|
| `.target` | 普通编译单元 |
| `.executableTarget` | 有 `main` 入口的可执行 target |
| `.testTarget` | 测试 |
| **`.binaryTarget`** | 预编译二进制（见 4 节） |
| `.plugin` / `.macro` | 插件与宏（见 5 节） |
| `.systemLibrary` | 包装系统库的 pkg-config |

几个默认约定（不写就按约定走，写错路径是新手最常见的报错）：

- 源码默认在 `Sources/<TargetName>/`
- 测试默认在 `Tests/<TargetName>/`
- **C/OC target 的 public header 默认在 `include/`**（`publicHeadersPath` 可改）

---

## 3. 资源处理与 `Bundle.module`

```swift
resources: [
    .process("Resources"),     // 平台感知：xcassets 会被编译，plist 转二进制格式
    .copy("config.json")       // 原样拷贝，目录结构保留
]
```

**两者的区别要讲清**：

| | `.process` | `.copy` |
|---|---|---|
| 行为 | 按平台规则**处理**：编译 xcassets、转换 plist、优化图片 | **原样**拷贝 |
| 目录结构 | 可能被扁平化 | 完整保留 |
| 用在 | 图片、xib、storyboard、xcassets | 需要保持原始路径的数据文件、web 资源 |

访问资源用 `Bundle.module`：

```swift
let image = UIImage(named: "icon", in: .module, compatibleWith: nil)
let url = Bundle.module.url(forResource: "config", withExtension: "json")
```

**`Bundle.module` 的原理**：它不是系统 API，是 **SwiftPM 在构建时自动生成一段 `resource_bundle_accessor.swift` 编译进你的 target**，内容大致是定位那个随 target 产出的 `.bundle`。

两个直接后果：

1. **只有声明了 `resources` 的 target 才有 `Bundle.module`**，没声明就编译报错
2. **`Bundle.module` 只能在包自己的代码里用**，外部访问不到——想对外暴露资源要自己提供 API

> 这正是 CocoaPods 迁 SPM 最琐碎的一块工作：原来用 `Bundle(for: Self.self)` 或 `Bundle(identifier:)` 的代码要全部改成 `Bundle.module`。

---

## 4. 二进制依赖：`binaryTarget`

SPM 的二进制**只支持 xcframework（以及工具用的 artifactbundle）**，两种引入方式：

```swift
// 本地
.binaryTarget(name: "TXIMSDK", path: "Frameworks/TXIMSDK.xcframework")

// 远程（必须是 zip，必须带 checksum）
.binaryTarget(
    name: "TXIMSDK",
    url: "https://cdn.example.com/TXIMSDK-8.6.7020.xcframework.zip",
    checksum: "a1b2c3..."
)
```

`checksum` 用命令算：

```bash
swift package compute-checksum TXIMSDK.xcframework.zip
```

**要点：**

- **checksum 是强制的**，这是 SPM 的安全设计：远程二进制被替换会直接校验失败
- 闭源 SDK 不支持 SPM 时，**标准做法就是自己写一个只有 `binaryTarget` 的包做包装**
- binaryTarget **不能声明依赖**，需要依赖时要再套一层普通 target 转发

---

## 5. 插件与宏（SPM 独有的能力）

### 5.1 Build Tool Plugin

构建时自动执行，用来**生成代码**：

| 时机 | 说明 |
|---|---|
| `prebuildCommand` | 构建前执行，输出文件数量可以是动态的 |
| `buildCommand` | 参与构建图，输入输出必须预先声明，**可被增量构建正确跳过** |

典型用途：SwiftGen（资源常量）、SwiftLint、protobuf/GraphQL 代码生成、OpenAPI 客户端生成。

> **这是 SPM 对 CocoaPods 脚本阶段的替代品**，但注意差别：**插件是按 target 声明的，不是全局的**——它替代不了 `post_install` 那种"把所有依赖扫一遍改设置"的能力。

### 5.2 Command Plugin

手动触发的命令（`swift package <command>` 或 Xcode 右键菜单），用来做格式化、生成文档、清理。需要写文件时必须申请权限（`--allow-writing-to-package-directory`）。

### 5.3 Macro

```swift
.macro(name: "HUMacros", dependencies: [
    .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
    .product(name: "SwiftCompilerPlugin", package: "swift-syntax")
])
```

宏是**编译器插件**，依赖 swift-syntax。**代价要知道**：swift-syntax 本身很大，源码编译会明显拖慢首次构建——这也是很多项目用宏时选择预编译的原因。

---

## 6. `Package.resolved` 与依赖解析

`Package.resolved` 相当于 `Podfile.lock`，记录每个依赖实际解析到的版本和 commit。

**位置容易搞错**（面试会问）：

| 集成方式 | 位置 |
|---|---|
| 纯 SPM 包 | 根目录 `Package.resolved` |
| Xcode 工程集成 | `<Project>.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` |
| Xcode workspace | `<Workspace>.xcworkspace/xcshareddata/swiftpm/Package.resolved` |

**必须提交**，理由和 Podfile.lock 完全一样：可复现构建。

常用命令：

```bash
swift package resolve              # 按 resolved 解析（等价 pod install）
swift package update               # 升级（等价 pod update）
swift package update <PackageName> # 只升一个
swift package show-dependencies    # 打印依赖树
swift package purge-cache          # 清缓存
swift package edit <PackageName>   # 把某个依赖切成本地可编辑状态
```

> `swift package edit` 和 CocoaPods 的 `:path` 本地替换是同一类需求；Xcode 里的做法是**把本地包文件夹拖进工程**，它会自动覆盖同名的远程依赖。

镜像（国内加速 / 企业内网）：

```bash
swift package config set-mirror \
  --package-url https://github.com/x/y.git \
  --mirror-url https://git.internal/x/y.git
```

---

## 7. SPM 的限制（迁移前必须清楚）

这一节是面试的重点，**能把限制说全比会写 Package.swift 更能体现你真评估过**。

| 限制 | 具体影响 |
|---|---|
| **一个 target 只能一种语言** | 混编组件必须拆成 OC target + Swift target。**这是老项目迁移最大的工作量**（社区有混编提案，落地情况以官方文档为准） |
| **没有全局 hook** | 没有 `post_install`。CocoaPods 里那种"把所有依赖的最低版本、优化等级统一扫一遍"的能力**没有对应物** |
| **构建设置能力弱** | 只有 `swiftSettings` / `cSettings` / `linkerSettings` 少数几项；想改任意 Build Setting 基本做不到 |
| **`unsafeFlags` 有传染性限制** | 用了 `unsafeFlags` 的包**不能被当作版本化依赖引用**，只能用 branch/path。很多需要特殊编译参数的库因此卡住 |
| **二进制只能 xcframework** | 老的 `.a` + headers 形式要先转成 xcframework |
| **私有仓库需要 Git 凭据** | CI 上要配 SSH key 或 token；比 CocoaPods 的私有 Spec 源多一层麻烦 |
| **大工程解析和索引慢** | 依赖多时 Xcode 的 "Resolving Packages" 很慢，且容易卡在索引 |
| **资源访问方式变了** | 全部改成 `Bundle.module` |
| **没有 subspec** | 要拆成多个 target / product 来实现"只引一部分" |

---

## 8. 常见坑

| 坑 | 原因 | 处理 |
|---|---|---|
| **`Bundle.module` 编译不过** | target 没声明 `resources` | 补 `resources:`；或确认资源路径写对了 |
| **资源运行时找不到** | `.process` 把目录结构扁平了 | 需要保留路径的用 `.copy` |
| **依赖方报 `unsafeFlags` 错误** | 依赖链上有包用了 unsafeFlags | 换版本、fork 去掉，或改用 branch 依赖 |
| **"Resolving Packages" 卡住** | 网络 / 凭据 / 缓存损坏 | 配镜像；`swift package purge-cache`；删 `~/Library/Caches/org.swift.swiftpm` |
| **CI 拉不到私有包** | 缺 Git 凭据 | 配 SSH key，或用 token 形式的 URL |
| **同一个库在 Pods 和 SPM 各引一份** | 过渡期重复引入 | **符号重复，必然出问题**。同一个库只能在一边 |
| **`swift-tools-version` 太高** | 本地 Xcode 版本不够 | 统一团队 Xcode 版本；自己的包按最低支持版本声明 |
| **`.dynamic` 用多了启动变慢** | 每个动态库都有加载成本 | 默认让 SwiftPM 自己决定（automatic） |
| **忘了提交 `Package.resolved`** | 版本漂移 | 提交；注意 Xcode 集成时它在 xcworkspace 里面 |

---

## 9. 高频面试题（附答案）

### Q1：SPM 和 CocoaPods 的核心区别？

CocoaPods 是社区的 Ruby 工具、中心化 Spec 源、**侵入式**（生成 Pods 工程并修改你的工程），构建设置极其灵活、支持混编和 subspec；SPM 是官方工具链、**去中心化**（直接 Git URL）、非侵入，支持插件和宏，但一个 target 只能一种语言、构建设置能力弱、**没有全局 hook**、二进制只能 xcframework。

### Q2：`Package.swift` 是配置文件吗？

不是，它是**真正的 Swift 代码**，会被编译并在沙箱里执行，产出一份包描述。所以里面可以写循环、条件判断来动态生成 target——但也意味着它有编译成本，而且不能做 IO 之类的副作用操作。

### Q3：`swift-tools-version` 有什么用？

必须是文件第一行。决定能用哪些清单 API、默认的 Swift 语言模式和一些行为默认值。声明得越高要求的 Xcode/Swift 版本越高，这是"别人的包我打不开"的最常见原因。

### Q4：product 和 target 有什么区别？

target 是编译单元，product 是对外暴露的产物。一个 product 可以由多个 target 组成，不在任何 product 里的 target 就是包内部使用的——**这是 SPM 做模块访问控制的方式**。

### Q5：SPM 里怎么管理资源？`Bundle.module` 的原理是什么？

在 target 里声明 `resources:`，用 `.process`（平台感知处理，编译 xcassets、转 plist）或 `.copy`（原样拷贝）。访问用 `Bundle.module`——它不是系统 API，是 **SwiftPM 在构建时生成一段访问器代码编译进 target**，指向随 target 产出的资源 bundle。所以只有声明了 resources 的 target 才有 `Bundle.module`，而且它只能在包自己的代码里用。

### Q6：怎么引入闭源 SDK？

用 `.binaryTarget`，只支持 xcframework。本地用 `path:`，远程用 `url:` + `checksum:`（zip 包，checksum 是强制的，用 `swift package compute-checksum` 算）。SDK 官方不支持 SPM 时，标准做法是自己写一个只含 binaryTarget 的包做包装。注意 binaryTarget 不能声明依赖，需要时再套一层普通 target 转发。

### Q7：`from: "1.2.0"` 是什么范围？

`>= 1.2.0 && < 2.0.0`，即到下一个大版本。`.upToNextMinor(from: "1.2.0")` 是 `>= 1.2.0 && < 1.3.0`。SPM 严格遵循 SemVer。

### Q8：`Package.resolved` 在哪？要提交吗？

纯包在根目录；**Xcode 工程集成时在 `.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/` 下**；workspace 集成时在 `.xcworkspace/xcshareddata/swiftpm/` 下。必须提交，作用等同 Podfile.lock——保证团队和 CI 拿到一致版本。

### Q9：SPM 的插件有几种？和 CocoaPods 的脚本阶段有什么区别？

两种：Build Tool Plugin（构建时执行，分 prebuild 和 build 两类，后者参与构建图能被增量正确跳过）和 Command Plugin（手动触发）。区别在于**SPM 插件是按 target 声明的，不是全局的**，所以它替代不了 `post_install` 那种"把所有依赖扫一遍改构建设置"的能力。

### Q10：为什么有些库只能用 branch 依赖，不能用版本号？

因为它用了 `unsafeFlags`。SPM 规定：**用了 unsafeFlags 的包不能作为版本化依赖被引用**，只能通过 branch / revision / path 引入。这是为了防止不安全的编译参数随版本依赖悄悄传播。

### Q11：SPM 能混编 OC 和 Swift 吗？

同一个 target 不行，必须拆成一个 OC target 和一个 Swift target，Swift target 依赖 OC target。OC target 的 public header 默认放在 `include/`。（混编 target 社区有提案，落地情况以官方文档为准。）

### Q12：从 CocoaPods 迁到 SPM，最大的工作量在哪？

不是写 `Package.swift`，而是四件事：**① 混编组件拆 target；② 资源访问全部改 `Bundle.module`；③ `post_install` 里那些全局构建设置没有对应物，要逐个想替代方案；④ 闭源 SDK 逐个确认 SPM 支持，不支持的自己用 binaryTarget 包装。**

### Q13：本地开发怎么做？（相当于 CocoaPods 的 `:path`）

三种：`.package(path: "../Module")` 直接写本地路径依赖；`swift package edit <Name>` 把远程依赖切成可编辑状态；Xcode 里**把本地包文件夹拖进工程**，会自动覆盖同名远程依赖。

### Q14：SPM 的 `.dynamic` product 要慎用，为什么？

每个动态库在启动时都要由 dyld 加载，多个包各自声明 `.dynamic` 会累积成明显的启动耗时。默认应该让 SwiftPM 自己决定（`type: nil`，automatic）。

---

## 10. 迁移路线（结合项目）

### 10.1 掌上大学的依赖盘点（实测于 2026-09）

| 分类 | 数量 | 迁移难度 |
|---|---|---|
| **`:git` 私有自研组件** | **44** | 中。可控，但混编组件要拆 target、资源要改 `Bundle.module` |
| 版本号固定的公共三方库 | 44 | 低。SnapKit、Kingfisher、Alamofire、Moya、RxSwift 等主流库都已支持 SPM |
| **预编译二进制 SDK** | **11** | 高。高德三件套、腾讯 IM/音视频、友盟、微信 SDK，**要逐个和厂商确认，不支持的自己用 binaryTarget 包装** |
| 本地 `:path` 库 | 2（UGCKit、BeautySettingKit） | 低 |

### 10.2 五步走

```
① 盘点          → 每个依赖标注：官方支持 SPM / 需自己包装 / 暂无方案
② 自底向上迁移   → HURouterProtocol → HUFoundationKit → HUUIKit → …… → 业务模块
③ 过渡期共存     → CocoaPods 与 SPM 同时存在；同一个库绝不能两边都引
④ CI 双轨验证    → 两种集成方式都跑一遍编译和测试
⑤ 收尾          → 移除 Pods，清理 xcconfig 与脚本阶段
```

**为什么必须自底向上**：SPM 的依赖是单向的，基础库还在 Pods 里、业务库先迁到 SPM，就会出现"SPM 包依赖一个 Pod"这种做不到的形态。

**每个私有组件迁移时的固定清单**：

1. podspec → `Package.swift`（`source_files` → `path`/`sources`，`dependency` → `dependencies`）
2. 混编的拆成 OC target + Swift target，public header 移到 `include/`
3. `resource_bundles` → `resources: [.process(...)]`，代码改 `Bundle.module`
4. podspec 里的 `pod_target_xcconfig` 逐条找替代（**多数找不到，这是最容易卡住的一步**）
5. `subspec` → 拆成多个 target / product

### 10.3 过渡期的配套工具

- **批量生成 `Package.swift`**：44 个私有组件手写不现实，写脚本从 podspec 转换
- **依赖检查脚本**：确保同一个库没有在 Pods 和 SPM 里各引一份（**符号重复必然出问题**）
- **CI 双轨**：迁移期间两套集成方式都要能编译通过

### 10.4 相关工具：Tuist / XcodeGen

顺带一提，这两个工具解决的是另一个问题——**用配置文件生成 `.xcodeproj`**，从根上消除 pbxproj 冲突：

| 工具 | 特点 |
|---|---|
| **XcodeGen** | 轻量，YAML 描述工程，生成 `.xcodeproj` |
| **Tuist** | 更重，Swift 描述工程，**额外提供二进制缓存和模块化支持** |

> 对掌上大学这种 44 个私有组件、`.xcodeproj` 冲突频繁的工程，**Tuist 的缓存能力和 SPM 迁移是可以合并考虑的一件事**——都是在解决"依赖多、编译慢、工程文件难维护"。面试时能把这三件事串起来讲，比单独背 SPM 语法有价值得多。

### 10.5 相关文档

- CocoaPods 原理与项目现状：《01-CocoaPods原理.md》
- 编译优化（二进制化、混合开发）：《常问/高频难答题.md》04
- 组件化颗粒度：《常问/高频难答题.md》02
