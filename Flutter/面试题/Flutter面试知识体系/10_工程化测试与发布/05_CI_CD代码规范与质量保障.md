# CI/CD、代码规范与质量保障

## 一句话结论

一条可靠的 Flutter 流水线应在可复现环境中依次完成依赖解析、格式与静态检查、测试、构建、签名和制品归档；发布权限与普通 CI 分离，所有质量门禁自动化且可追溯。

> 课程延伸：day22 讲解了测试和手工打包，本篇把这些步骤串成团队可重复执行的工程流水线。

## 1. 推荐流水线

```text
Pull Request
  → 固定 Flutter/Java/Ruby/Xcode 环境
  → flutter pub get
  → dart format --output=none --set-exit-if-changed .
  → flutter analyze
  → flutter test --coverage
  → 可选 Widget/Golden/Integration tests
  → 构建各平台 release 产物
  → 签名、扫描、归档 symbols 和制品
  → 内测/灰度/商店发布
  → 监控与回滚
```

PR 流水线追求快速反馈，发布流水线处理签名和部署。耗时集成测试可按层级在 PR、主干合并和夜间设备矩阵中分配。

## 2. 可复现构建

- 固定 Flutter SDK 版本和 channel，不直接追随 latest；
- 提交 App 的 `pubspec.lock`；
- 固定 JDK、Android SDK/NDK、Gradle、Ruby/CocoaPods 和 Xcode 镜像；
- 使用干净 Runner 验证，不依赖开发机全局状态；
- 记录构建命令、Git commit、Flavor、版本号和依赖清单；
- 缓存只用于提速，缓存失效不能改变构建结果。

升级工具链应由专门 PR 完成，附带双平台构建和关键回归，而不是在发布当天隐式升级。

## 3. 格式化、分析和 Lint

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Flutter 项目通常从 `flutter_lints` 开始，在 `analysis_options.yaml` 中按团队实际增加规则。规则要自动执行、逐步收紧；大批历史警告可先建立基线，不要长期允许新增警告。

格式问题交给 formatter，不在 Code Review 里反复争论。Analyzer 错误、warning 和项目规定的 lint 应作为合并门禁。

## 4. Code Review 重点

自动工具负责机械规则，人工评审关注：

- 需求和边界条件是否正确；
- 架构依赖是否合理，有无跨层耦合；
- 异步取消、生命周期和错误处理；
- 权限、隐私、日志和敏感数据；
- 列表、图片、动画和原生交互性能；
- 是否提供匹配风险的测试；
- 数据迁移、兼容性与回滚影响。

PR 应小而聚焦，描述背景、方案、测试证据和截图/录屏；生成代码和纯格式化尽量与业务改动分开。

## 5. Secrets 与签名安全

- Secret 不写入仓库、构建日志和普通缓存；
- 使用 CI Secret Store 或云密钥管理服务；
- fork PR 不获得发布密钥；
- 发布 Job 使用受保护环境、最小权限和人工审批；
- 临时恢复 keystore/certificate，结束后清理 Runner；
- 定期轮换 Token，审计谁在何时发布了什么版本。

能使用短期身份联合时，优先于长期静态 Token。

## 6. 制品与发布治理

一次构建产生的已验证制品应在各阶段晋级，避免测试后重新编译出不同二进制。归档：

- AAB/APK/IPA 或桌面/Web 产物；
- Dart split-debug-info、dSYM、R8 mapping；
- SBOM/依赖清单、许可证报告；
- 测试、覆盖率和性能报告；
- commit、版本、Flavor、构建环境元数据。

正式发布使用 tag 或不可变版本触发，设置并发锁，防止同一版本重复上传。

## 7. 质量门禁分层

| 阶段 | 建议门禁 |
| --- | --- |
| 本地/提交前 | format、analyze、相关单测 |
| Pull Request | 全量单元/Widget、关键 Golden、双平台编译冒烟 |
| 主干/夜间 | 集成测试、设备矩阵、性能基线、依赖扫描 |
| Release | production 构建、签名验证、升级测试、内测验收 |
| 发布后 | 崩溃率、ANR、启动/帧性能、业务指标和回滚阈值 |

覆盖率、Lint 数量和构建成功只是输入指标；最终仍要关注线上可靠性和用户体验。

## 8. CI 性能优化

- `pub`、Gradle、CocoaPods 缓存 key 包含 lockfile 和工具版本；
- format/analyze/unit test 可并行；
- Android、iOS、Web 构建使用矩阵 Job；
- 先运行快速门禁，失败后不启动昂贵设备测试；
- 根据变更路径选择任务，但核心共享代码变更必须覆盖全部平台；
- 定期验证无缓存构建，防止缓存掩盖缺失依赖。

不要缓存最终签名目录或包含 Secret 的文件。

## 9. 高频面试题

### Q1：Flutter CI 最基本的质量门禁是什么？

固定工具链后执行依赖解析、格式检查、静态分析和测试，并至少验证目标平台能构建；发布流程再增加签名、制品和符号归档。

### Q2：为什么要固定 Flutter 版本？

Flutter SDK 同时影响 Dart、Framework、Engine 和构建模板。浮动版本会让同一 commit 在不同时间产生不一致的分析、测试或二进制结果。

### Q3：CI 缓存可能带来什么问题？

错误 cache key 会复用与锁文件或工具链不匹配的依赖，掩盖构建配置缺失。缓存应可删除、可重建，不作为唯一数据来源。

### Q4：CI 与 CD 为什么要分权限？

PR 验证不需要商店和签名权限。将发布放入受保护 Job，可降低不可信代码、fork PR 或普通开发凭据泄漏造成的供应链风险。

## 易错点与自测

- CI 永远安装 latest Flutter。
- 在日志打印环境变量排查问题，泄漏 Secret。
- 测试一个产物，发布时重新构建另一个产物。
- 只看覆盖率，忽略断言质量和线上指标。
- [ ] 能设计 PR、夜间和 Release 三层流水线。
- [ ] 能说明哪些文件必须随版本归档。
- [ ] 能设计 Secret、审批和发布审计机制。

## 关联课程与官方资料

- 小马哥：day22 测试、编译模式与打包发布内容
- [Continuous delivery with Flutter](https://docs.flutter.dev/deployment/cd)
- [Customizing static analysis](https://dart.dev/tools/analysis)
- [dart format](https://dart.dev/tools/dart-format)
