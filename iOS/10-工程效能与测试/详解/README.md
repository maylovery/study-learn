# 工程效能与测试详解

《10-工程效能与测试/要点.md》中包管理部分的展开。每篇包含：原理与底层实现 → 真实产物示例 → 常见坑 → 高频面试题（附答案）→ 结合掌上大学项目。

| # | 文档 | 核心内容 | 项目数据 |
|---|---|---|---|
| 01 | [CocoaPods 原理](01-CocoaPods原理.md) | `pod install` 七步流程、Molinillo 回溯解析、生成的产物逐个拆解（xcconfig/modulemap/umbrella/dummy.m/资源 bundle）、两个 lock 文件、install vs update、静态库与动态库、hook 与 `install!` 选项、插件与二进制化、Trunk 只读 | 90 个 pod、44 个私有组件、11 个预编译二进制、`./pod` + `Podfile.localconfig` 本地开发机制 |
| 02 | [Swift Package Manager](02-SwiftPackageManager.md) | 与 CocoaPods 的九维对照、`Package.swift` 逐项拆解、版本规则、五种 target、资源与 `Bundle.module` 原理、binaryTarget 与 checksum、插件与宏、`Package.resolved` 位置、九条限制、五步迁移路线 | 依赖分类盘点与迁移难度评级、私有组件迁移固定清单 |

> 说明：
> - 两篇里的产物示例（xcconfig、modulemap、`post_install`、`Podfile.localconfig`）全部取自掌上大学工程实际文件，不是构造的例子；引用的统计数据实测于 2026-09，**面试前重新确认**。
> - SPM 每个 Swift 版本都在变（语言模式、traits、混编 target 支持等），标注"以官方文档为准"的地方请再查一次最新资料。
> - 包体积、编译优化、组件化颗粒度这三题的完整答法在《常问/高频难答题.md》的 02、03、04。
