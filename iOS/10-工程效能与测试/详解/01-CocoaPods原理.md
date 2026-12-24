# 01 CocoaPods 原理

> 《10-工程效能与测试/要点.md》第 1 节的展开。
> 本文里的产物示例全部取自掌上大学工程（`HandUniversity/Pods/`），不是构造的例子。

---

## 1. 一句话定位

CocoaPods 是一个**用 Ruby 写的、中心化的、侵入式**的 iOS 依赖管理工具。

这三个词各自对应一个关键事实：

| 特征 | 含义 | 带来的后果 |
|---|---|---|
| **Ruby 写的** | 不属于 Xcode 工具链 | 需要单独安装、版本管理，Ruby 环境本身会出问题 |
| **中心化** | 默认从 Spec 仓库拉 podspec 索引 | Trunk 只读后公共库新版本发不上去；国内需要镜像源 |
| **侵入式** | 它会**生成一个 Pods 工程并修改你的工程** | 能做很多事（统一构建设置、脚本阶段），代价是 `.xcodeproj` 频繁变动、冲突多 |

> **最核心的一点：CocoaPods 的产物不是"一个库"，而是一整套 Xcode 工程配置。** 理解它就是理解它生成了哪些文件、每个文件在编译期起什么作用。

---

## 2. `pod install` 到底做了什么

完整流程七步，每步都有明确产物：

```
1. 解析 Podfile          →  依赖声明（名称、版本规则、来源、target 归属）
2. 读取 Podfile.lock     →  已锁定的版本，作为解析的约束
3. Molinillo 依赖解析     →  确定每个 Pod 的最终版本
4. 下载源码              →  ~/Library/Caches/CocoaPods/ 缓存 → Pods/<PodName>/
5. 生成 Pods.xcodeproj    →  每个 Pod 一个 target + Target Support Files
6. 集成到用户工程         →  xcworkspace、xcconfig、三个脚本阶段
7. 执行 hooks、写 lock    →  Podfile.lock + Pods/Manifest.lock
```

### 2.1 第 3 步：Molinillo 依赖解析

CocoaPods 用 **Molinillo** 做依赖解析，算法是**带回溯的深度优先搜索**（和 Bundler 同一套）：

1. 把所有依赖及其版本约束建成图
2. 深度优先地为每个依赖挑一个满足约束的版本
3. 挑完发现和别的约束冲突 → **回溯**，换一个版本重试
4. 全部路径都走不通 → 报冲突错误

所以当两个库对同一个依赖要求了互斥的版本区间，你会看到那种很长的
`CocoaPods could not find compatible versions for pod "X"` 报告——**它是在告诉你回溯失败的路径**。

> 面试延伸：这也解释了为什么依赖多的工程 `pod install` 会慢——解析本身是指数级最坏复杂度，靠 lock 文件把搜索空间压到几乎为零。

### 2.2 第 5~6 步：生成了哪些文件（最值得讲的部分）

以掌上大学里的 Kingfisher 为例，`Pods/Target Support Files/Kingfisher/` 下是：

```
Kingfisher.debug.xcconfig      ← 构建设置
Kingfisher.release.xcconfig
Kingfisher.modulemap           ← 模块定义
Kingfisher-umbrella.h          ← 伞头文件
Kingfisher-dummy.m             ← 占位源文件
Kingfisher-prefix.pch
Kingfisher-Info.plist
ResourceBundle-Kingfisher-Kingfisher-Info.plist   ← 资源 bundle 的 plist
```

逐个说清楚它们干什么：

#### ① xcconfig —— 构建设置的注入点

真实内容（节选）：

```
BUILD_LIBRARY_FOR_DISTRIBUTION = YES
CONFIGURATION_BUILD_DIR = ${PODS_CONFIGURATION_BUILD_DIR}/Kingfisher
GCC_PREPROCESSOR_DEFINITIONS = $(inherited) COCOAPODS=1
OTHER_LDFLAGS = $(inherited) -framework "Accelerate" -framework "CFNetwork" -weak_framework "Combine" -weak_framework "SwiftUI"
OTHER_SWIFT_FLAGS = $(inherited) -D COCOAPODS -suppress-warnings
PODS_ROOT = ${SRCROOT}
SKIP_INSTALL = YES
```

几个要点：

- **`$(inherited)` 是关键**。CocoaPods 靠它把自己的设置"追加"到你原有设置上；如果你在 Xcode 里手写了一个不带 `$(inherited)` 的 `OTHER_LDFLAGS`，就会把 Pods 注入的全部覆盖掉——这是"明明 pod 装了却链接不到符号"的经典原因。
- **`podspec` 里的 `dependency` 会翻译成 `-framework` / `-weak_framework`**，可选依赖用 weak link。
- **`SKIP_INSTALL = YES`**：Pod 的产物不参与 archive 的安装步骤，避免被打进最终 App 的 Frameworks 里两次。
- `inhibit_all_warnings!` 的实现就是这里的 `-suppress-warnings`。

#### ② modulemap + umbrella header —— 让库变成"可 import 的模块"

```
framework module Kingfisher {
  umbrella header "Kingfisher-umbrella.h"
  export *
  module * { export * }
}
```

- **modulemap 告诉 Clang "这些头文件构成一个叫 Kingfisher 的模块"**，这才是 `import Kingfisher` 能成立的根本原因
- **umbrella header 是这个模块的唯一入口**，里面 `#import` 了所有 public header
- Swift 侧能 `import` 一个 OC 库，走的就是这条路：modulemap → umbrella header → Clang 导入器生成 Swift 接口

> 这一条是面试里区分度很高的点：**很多人知道 `import` 能用，但说不出 modulemap 的存在。**

#### ③ dummy.m —— 为什么一个纯 Swift 库里会有个空的 .m

```objc
@interface PodsDummy_Kingfisher : NSObject
@end
@implementation PodsDummy_Kingfisher
@end
```

**静态库不允许没有任何目标文件**（空的 `.a` 在链接时会出问题），所以 CocoaPods 给每个 target 塞一个空类保证至少有一个 `.o`。

#### ④ ResourceBundle-xxx —— 资源的归属问题

静态库不能带资源，所以资源要单独打成一个 `.bundle`。这就是为什么：

- **动态库（`use_frameworks!`）**：资源在 framework 内部，代码里用 `Bundle(for: Self.self)` 能找到
- **静态库**：资源在一个独立的 `.bundle` 里，必须先定位 bundle 再取资源

> **这是"改静态库之后图片全丢了"的根本原因**，也是包体积优化里"动静态库切换"需要逐个验证的主要工作量。

#### ⑤ 用户工程里被加了什么

`pod install` 会往主工程塞三个脚本阶段：

| 脚本阶段 | 作用 | 性能影响 |
|---|---|---|
| `[CP] Check Pods Manifest.lock` | 比对 `Podfile.lock` 与 `Pods/Manifest.lock`，不一致就报错 | 很快 |
| `[CP] Embed Pods Frameworks` | 把动态 framework 拷进 App 的 `Frameworks/` 并签名 | **动态库多时很慢**，静态化后这一步直接消失 |
| `[CP] Copy Pods Resources` | 拷贝资源 bundle | 资源多时慢 |

---

## 3. Podfile.lock 与 Manifest.lock

两个文件**内容完全一样**，掌上大学工程里实测两者都是 27,091 字节：

```
Podfile.lock        ← 在工程根目录，提交进 Git
Pods/Manifest.lock  ← 在 Pods 目录里，通常不提交（Pods 目录本身可选是否提交）
```

| 文件 | 位置 | 作用 |
|---|---|---|
| **Podfile.lock** | 工程根目录，**必须提交** | 记录每个 Pod 实际装的版本、来源（git 是哪个 commit）、checksum、以及 Podfile 自身的 checksum |
| **Manifest.lock** | `Pods/` 内 | 是上面那份的副本，代表"Pods 目录当前实际是什么状态" |

**为什么要两份？** 因为要回答一个问题：*"磁盘上的 Pods 目录，和仓库里声明的版本，是不是一致的？"*

`[CP] Check Pods Manifest.lock` 脚本就是 diff 这两个文件，不一致时报出那句所有人都见过的：

```
error: The sandbox is not in sync with the Podfile.lock. Run 'pod install' ...
```

**典型场景**：同事改了 Podfile 并提交，你 `git pull` 后直接编译——Podfile.lock 更新了，但你本地的 Pods 目录还是旧的，这个脚本就会把你拦下来。

> **必须提交 Podfile.lock 的理由**：保证所有人和 CI 装到完全一致的版本，做到可复现构建。特别是用 `:git => ..., :branch => 'master'` 这种引用时，**只有 lock 文件记录了具体 commit**，否则每个人 `pod install` 的时间不同就会拿到不同代码。

---

## 4. `pod install` / `pod update` / `pod repo update`

这是高频考点，三者的区别一句话说清：

| 命令 | 行为 | 什么时候用 |
|---|---|---|
| **`pod install`** | **尊重 Podfile.lock**。lock 里有的按 lock 装；新增的才去解析 | **日常都用这个** |
| **`pod update`** | **忽略 Podfile.lock**，在 Podfile 的版本规则内拉最新 | 明确要升级依赖时 |
| **`pod update <Pod>`** | 只更新指定的那个 | 精准升级，最安全的升级方式 |
| **`pod repo update`** | 只更新本地的 Spec 索引仓库，不动工程 | 新版本刚发布、本地索引还没有时 |
| **`pod install --repo-update`** | 先更新索引再 install | 装不到刚发布的版本时 |

> **最常见的误用**：想加一个新库却敲了 `pod update`，结果把整个工程几十个库全升了一遍。**`pod install` 才是默认动作。**

---

## 5. 静态库与动态库

```ruby
use_frameworks!                              # 动态 framework
use_frameworks! :linkage => :static          # 静态 framework
# 都不写                                      # 静态库 .a（OC 项目的老做法；Swift 必须用 framework 形式）
```

| | 动态 framework | 静态 framework |
|---|---|---|
| 链接时机 | 运行时由 dyld 加载 | 编译期链进主二进制 |
| 启动耗时 | **每个动态库都有加载成本** | 无额外成本 |
| 包体积 | 每个库有独立的 `__LINKEDIT`、符号表 | 更小 |
| 资源 | 在 framework 内部 | **需要独立 resource bundle** |
| 编译产物 | 要走 Embed & Sign | 不需要 |

切静态库的主要工作量在三处：**资源定位方式变了、含 category 的 OC 库可能需要 `-ObjC`、部分闭源 SDK 只提供动态库**。

> 掌上大学目前是 `use_frameworks!`（全动态），90 个 pod。**转静态链接能同时拿到包体积和启动时间两份收益**，详见《常问/高频难答题.md》的 03、04 两题。

---

## 6. Hook 与 `install!` 选项

### 6.1 `pre_install` / `post_install`

`post_install` 是**统一修改所有 Pod 构建设置的唯一可靠入口**——只改主工程是没用的。

掌上大学的 `post_install` 实际做了这些事：

```ruby
post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      # 修复部分三方 framework 缺 CFBundleShortVersionString 导致上传 App Store 失败
      if ['TUIChatBotPlugin', 'ZXRequestBlock'].include?(target.name)
        config.build_settings['MARKETING_VERSION'] ||= '1.0.0'
      end
      config.build_settings['ENABLE_USER_SCRIPT_SANDBOXING'] = 'NO'
      config.build_settings['ENABLE_BITCODE'] = 'NO'
      config.build_settings['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'arm64'
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      config.build_settings.delete('VALID_ARCHS')       # 已废弃的设置，留着会告警
      if config.name == 'Debug'
        config.build_settings['SWIFT_OPTIMIZATION_LEVEL'] = '-Onone'   # 编译优化
      end
    end
  end
end
```

**每一条都能讲出理由**，面试时是很好的素材：

| 设置 | 为什么 |
|---|---|
| 统一 `IPHONEOS_DEPLOYMENT_TARGET = 15.0` | 三方库的最低版本比主工程低会产生大量告警，而且影响优化 |
| `EXCLUDED_ARCHS[sdk=iphonesimulator*] = arm64` | 部分闭源 SDK 没有 arm64 模拟器切片，Apple Silicon 上编不过 |
| 删除 `VALID_ARCHS` | 这个设置已废弃，留着会一直告警 |
| Debug `-Onone` | **编译优化**，Debug 不做优化 |
| `MARKETING_VERSION ||= '1.0.0'` | 三方 framework 缺版本号，上传 App Store 会被拒 |

`pre_install` 里那句也值得讲：

```ruby
Pod::Installer::Xcode::TargetValidator.send(:define_method,
  :verify_no_static_framework_transitive_dependencies) {}
```

这是**把 CocoaPods 的一个校验直接删掉**（动态 framework 依赖静态库的传递性检查）。这类 hack 要能说清代价：**它绕过的是一个真实存在的风险——静态库被多个动态库各自链接一份，会导致符号重复**。属于"知道自己在绕什么"的取舍，而不是抄来的咒语。

### 6.2 `install!` 选项

掌上大学的 Podfile 第一行：

```ruby
install! 'cocoapods', :disable_input_output_paths => true
```

| 选项 | 作用 |
|---|---|
| `disable_input_output_paths` | 不给脚本阶段生成 input/output 文件列表。**注意这是双刃剑**：列表太长时能避免 Xcode 报错和路径过长问题，但**代价是脚本阶段每次编译都会执行**（Xcode 靠 input/output 判断能否跳过） |
| `generate_multiple_pod_projects` | 每个 Pod 单独一个 xcodeproj，**大型工程能明显改善 Xcode 卡顿和索引速度** |
| `incremental_installation` | 增量安装，只重新生成变化的部分，加快 `pod install` |

> `disable_input_output_paths => true` 与「给 Run Script 配 input/output files 避免每次都跑」是直接冲突的。工程里开了它，就意味着那三个 `[CP]` 脚本每次编译都会执行——**这是一个可以主动讲的权衡点**。

---

## 7. 插件机制与二进制化

CocoaPods 有插件体系（`cocoapods-plugins`），常用的方向：

| 插件 | 作用 |
|---|---|
| `cocoapods-binary` / `cocoapods-binary-cache` | **把 pod 预编译成 framework 缓存**，clean build 不再重编源码 |
| `cocoapods-hmap-prebuilt` | 用 header map 替代头文件搜索路径，加快 OC 头文件查找 |
| `cocoapods-packager` | 把 pod 打成静态库 |
| `cocoapods-art` / 私有源 | 企业内部制品仓库 |

二进制化是编译优化里**收益最大的一刀**，原理是把"每次都编译源码"换成"下载预编译产物"：

1. CI 上按 commit / podspec 版本为 key 预编译并上传缓存
2. 本地 `pod install` 时优先命中缓存
3. 正在开发的模块才用源码

代价也要讲清：**调试体验变差（需要保留 dSYM 或支持一键切源码）、缓存失效策略要设计、CI 要改造**。

---

## 8. CocoaPods Trunk 只读（2026-12）

这是**时效性考点**，被问到能答出来会很占优势：

- **是什么**：CocoaPods 官方 Spec 仓库（Trunk）转为只读，**不能再发布新版本的公共 Pod**
- **不受影响的**：已发布版本仍可安装；**私有 Spec 源和 `:git` 引用完全不受影响**
- **真正的影响**：三方库的安全修复、新系统适配将只通过 SPM 提供

应对方案（按优先级）：

1. **盘点依赖的 SPM 支持情况**，闭源 SDK 逐个和厂商确认
2. **新组件优先走 SPM**
3. 存量组件制定**自底向上**的迁移计划，过渡期共存
4. 必要时自建 Spec 镜像维持过渡

> 对掌上大学这种 **90 个 pod、其中 44 个是 `:git` 私有组件**的工程，冲击比听起来小得多——**私有组件那部分不受影响**，压力集中在 40 多个公共三方库上。这个判断能体现你真的评估过而不是背结论。

---

## 9. 常见坑

| 坑 | 原因 | 处理 |
|---|---|---|
| **`The sandbox is not in sync`** | Pods 目录与 Podfile.lock 不一致 | `pod install`；通常是 pull 了别人改的 Podfile |
| **手写构建设置覆盖了 Pods 注入的** | 没写 `$(inherited)` | 所有自定义设置都带上 `$(inherited)` |
| **改静态库后资源全丢** | 资源改成了独立 bundle | 资源访问改成先定位 bundle |
| **`pod update` 误升全部依赖** | 把 `install` 和 `update` 搞混 | 日常只用 `pod install`；升级用 `pod update <Pod>` |
| **多个动态库各自链接同一个静态库** | 符号重复 | 这正是 `verify_no_static_framework_transitive_dependencies` 要拦的 |
| **`:branch => 'master'` 导致版本漂移** | 分支引用没有版本语义 | **发版时锁 tag**，lock 文件里记的 commit 才是唯一保障 |
| **Ruby 环境问题** | 系统 Ruby 与 gem 权限 | 用 rbenv / bundler 固定 CocoaPods 版本，并把 Gemfile.lock 提交 |
| **`.xcodeproj` 冲突频繁** | CocoaPods 是侵入式的 | XcodeGen / Tuist 用配置生成工程 |
| **组件间循环依赖** | podspec 互相 dependency | 协议下沉到独立的协议库 |

---

## 10. 高频面试题（附答案）

### Q1：`pod install` 的完整流程是什么？

解析 Podfile → 读 Podfile.lock 作为约束 → Molinillo 回溯算法解析依赖版本 → 从 Spec 源取 podspec 并下载源码（走 `~/Library/Caches/CocoaPods` 缓存）→ 生成 Pods.xcodeproj（每个 Pod 一个 target、xcconfig、modulemap、umbrella header、dummy.m、资源 bundle target）→ 修改用户工程生成 xcworkspace，注入 xcconfig 和三个 `[CP]` 脚本阶段 → 执行 pre/post install hook → 写 Podfile.lock 和 Manifest.lock。

### Q2：Podfile.lock 和 Manifest.lock 有什么区别？为什么要提交 Podfile.lock？

内容一样，位置和职责不同。Podfile.lock 在工程根目录、提交进 Git，代表"团队约定的版本"；Manifest.lock 在 Pods 目录，代表"磁盘上实际是什么"。`[CP] Check Pods Manifest.lock` 脚本 diff 两者来判断是否需要重新 `pod install`。提交 Podfile.lock 是为了可复现构建——尤其用 `:git + :branch` 引用时，**只有 lock 记录了具体 commit**。

### Q3：`pod install` 和 `pod update` 的区别？

`pod install` 尊重 Podfile.lock，lock 里有的严格按 lock 装，只解析新增的；`pod update` 忽略 lock，在 Podfile 的版本规则内拉最新。日常应该只用 `pod install`，升级用 `pod update <具体的Pod>`。

### Q4：为什么每个 Pod 都有一个空的 `dummy.m`？

静态库不允许一个目标文件都没有，空的 `.a` 在链接时会出问题。CocoaPods 给每个 target 塞一个空 OC 类，保证至少产出一个 `.o`。

### Q5：`import` 一个 Pod 为什么能成立？modulemap 是干什么的？

modulemap 告诉 Clang "这些头文件构成一个模块"，umbrella header 是模块的统一入口，里面 `#import` 了所有 public header。Swift 通过 Clang 导入器读 modulemap，把 OC 模块映射成 Swift 接口。没有 modulemap 就只能按文件 `#import`，不能按模块 `import`。

### Q6：`use_frameworks!` 加不加有什么区别？

不加是静态库（`.a`），加了是动态 framework，`:linkage => :static` 是静态 framework。区别在链接时机、启动耗时、包体积和**资源处理方式**：动态库资源在 framework 内部；静态库资源要打成独立 bundle，代码里定位方式不同。纯 Swift 库必须以 framework 形式存在。

### Q7：`$(inherited)` 是什么？不写会怎样？

xcconfig 里表示"继承上一层级的值"。CocoaPods 靠它把自己的 `OTHER_LDFLAGS`、`HEADER_SEARCH_PATHS` 等追加进来。如果你在 Xcode 里手写了一个不带 `$(inherited)` 的值，就会把 Pods 注入的全部覆盖，表现为"pod 装了但链接不到符号"。

### Q8：`post_install` 通常用来做什么？为什么不能只改主工程？

统一修改所有 Pod target 的构建设置。因为 Pods 是一个独立生成的工程，主工程的设置不会传递进去；而且每次 `pod install` 都会重新生成，手改会丢，只有写在 `post_install` 里才是持久的。典型用途：统一最低系统版本、关 Bitcode、排除模拟器 arm64、Debug 设 `-Onone`、修三方库缺版本号。

### Q9：依赖冲突是怎么产生的？CocoaPods 怎么解？

两个库对同一个依赖声明了互斥的版本区间。Molinillo 用带回溯的深度优先搜索尝试所有组合，都失败就报冲突，并打印回溯路径。解法：放宽版本约束、升级其中一方、用 `subspec` 只引需要的部分，或 fork 后自己维护 podspec。

### Q10：`disable_input_output_paths` 是干什么的？有什么代价？

不给脚本阶段生成 input/output 文件列表。好处是列表过长时能避免 Xcode 报错；**代价是脚本阶段每次编译都会执行**，因为 Xcode 正是靠 input/output 判断能否跳过。所以它和"给 Run Script 配 input/output 加快编译"是冲突的，是个权衡。

### Q11：CocoaPods 的编译速度问题怎么优化？

`generate_multiple_pod_projects`（改善 Xcode 索引和卡顿）、`incremental_installation`（加快 `pod install`）、**二进制化插件**（最大的一刀，把稳定库预编译成 framework 缓存）、`post_install` 里统一 Debug 编译设置、静态链接省掉 Embed Frameworks 脚本阶段。

### Q12：CocoaPods 和 SPM 的核心区别？

CocoaPods 是 Ruby 工具、中心化、侵入式（生成 Pods 工程并改你的工程），构建设置灵活、支持混编和 subspec、资源方案成熟；SPM 是官方工具链、去中心化（直接用 Git URL）、非侵入，支持插件和宏，但同一 target 不能混编 OC/Swift、构建设置自定义能力弱、二进制只能是 xcframework。详见《02-SwiftPackageManager.md》。

### Q13：Trunk 只读对你的项目影响多大？

要分开看。私有 Spec 源和 `:git` 引用**完全不受影响**，所以自研组件那部分没有压力；影响集中在公共三方库——它们的安全修复和新系统适配会只走 SPM。应对是盘点 SPM 支持情况、新组件优先 SPM、存量自底向上迁移、闭源 SDK 和厂商确认、必要时自建镜像过渡。

### Q14：怎么做多仓库组件的本地开发？

用 `:path` 把远端依赖替换成本地路径，改完立刻生效，不用发版本。工程化的做法是把本地路径配置单独放一个文件（不提交），用脚本在 `pod install` 时按需替换 Podfile——见下一节。

---

## 11. 结合项目

### 11.1 工程现状（实测于 2026-09）

| 项 | 数据 |
|---|---|
| pod 总数 | **90** |
| `:git` 私有组件 | **44** |
| `:path` 本地库 | 2（UGCKit、BeautySettingKit） |
| 版本号固定的公共库 | 44 |
| **预编译二进制（xcframework/framework）** | **11**（高德三件套、腾讯 IM/音视频、友盟、微信 SDK） |
| 链接方式 | `use_frameworks!`（全动态） |
| Spec 源 | Gitee 镜像 + 自建私有源 `hu-private-podspecs` |

### 11.2 `./pod` 封装脚本（很好的面试素材）

工程根目录有一个 `./pod` 脚本，把日常动作串成了一条流水：

```bash
./pod install          # 同步版本 + 按 localconfig 替换 Podfile + pod install
./pod install ops <单号>  # 按部署单同步组件版本
```

它做了三件事：

1. **`sync_ops_release.py`**：按部署单号同步各组件应该用哪个版本
2. **`sync_code_fast_version.py`**：同步各组件代码/版本
3. **`replace_podfile.py`**：读 `Podfile.localconfig`，把远端依赖替换成本地路径依赖

`Podfile.localconfig`（不提交，每人一份）长这样：

```ruby
# 业务
pod 'HUWorkModule',   :path => '../Module/HUWorkModule'
pod 'HUStoreModule',  :path => '../Module/HUStoreModule'
# 中间层
pod 'HURouter',        :path => '../Module/HURouter'
pod 'HUFoundationKit', :path => '../Module/HUFoundationKit'
```

**这套机制解决的是组件化最现实的痛点**：几十个仓库，改一个基础库不用发版本、不用改 Podfile，本地改完立刻生效；而且因为配置文件不提交，每个人可以只把自己在改的模块切成源码。

> 讲的时候可以点出它和"源码 + 二进制混合开发"的关系：**这套已经实现了"远端 ↔ 本地源码"的切换，但缺的是"二进制缓存"那一层**——没在改的模块目前仍然是拉源码编译。这是个现成的、说得清的下一步。

### 11.3 可以主动讲的三个判断

1. **`disable_input_output_paths => true` 是个权衡**：避免了路径过长问题，代价是三个 `[CP]` 脚本每次编译都执行。
2. **`:branch => 'master'` 有版本漂移风险**：44 个私有组件都是分支引用，两个人在不同时间 `pod install` 可能拿到不同代码，只有 Podfile.lock 里记录的 commit 是唯一保障。**发版时应该锁 tag**。
3. **90 个 pod 只有 11 个是预编译二进制**：其余全是源码编译，这是编译耗时的主要来源，也是二进制化的空间。

### 11.4 相关文档

- 包体积、编译优化的完整答法：《常问/高频难答题.md》03、04
- SPM 与迁移路线：《02-SwiftPackageManager.md》
- 组件化颗粒度：《常问/高频难答题.md》02
