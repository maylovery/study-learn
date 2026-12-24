# 海外社交 IM · iOS 客户端高级工程师 —— 面试题与延伸建议

> 岗位来源：BOSS 直聘「iOS 客户端高级工程师」（浙江享脉信息科技有限公司宁波分公司，互联网，100–499 人）。
> 文档结构：**一、岗位解读** → **题目目录** → **二、面试题与答案（每题下面直接跟答案）** → **三、延伸建议**。
> 快速定位：在编辑器中搜索题号，例如 `### 36.`；或搜索分组，例如 `## F.`。
> 与《总结/Claude技能/13-IM与音视频》的关系：那份偏通用 IM/音视频原理，本份按这个 JD 做了**自研 IM 链路 + 海外网络 + 聊天 UI + 国际化**的深挖，重复的基础题只保留了 JD 明确点名的部分。

---

## 一、岗位解读

### 1.1 JD 关键词拆解

| JD 条目 | 关键词 | 面试官真正想确认的 |
|---|---|---|
| 职责 1 | 单聊、群聊、会话列表、已读未读、撤回、回复、转发、@、表情、图片、语音、视频、文件、Push | 你是否完整做过一个聊天产品的**全功能**，而不仅是接入 SDK |
| 职责 2 / 要求 3 | 长连接、发送队列、ACK、seq、重试、离线补拉、漫游、多端同步、未读数、会话状态同步 | **自研 IM 链路**的设计能力（这是本岗核心，权重最高） |
| 职责 3 / 要求 4 | 弱网、断网重连、网络切换、跨国高延迟、代理/VPN、后台限制、Push 唤醒；HTTP、WebSocket、TCP、TLS、DNS | 海外网络环境的实战经验与网络基础 |
| 职责 4 / 要求 5 | 列表性能、富媒体、表情面板、输入框、语音、图片视频预览、文件上传下载 | 聊天页的细节体验与性能 |
| 职责 5 / 要求 8 | 架构、模块化、稳定性、可维护性、可测试性、扩展性 | 能否独立负责复杂模块设计 |
| 职责 6 / 要求 5、7 | 启动、流畅度、内存、包体积、崩溃、卡顿、耗电、流量；Instruments、Crash 堆栈、抓包 | 性能与问题定位的方法论 |
| 职责 7 | 多语言、多时区、多机型、多系统版本、多渠道 | 国际化与兼容性经验 |
| 职责 8 | 日志、埋点、链路追踪、Crash 分析、性能监控、线上定位工具 | 可观测性建设 |
| 要求 6 | SQLite、CoreData、Realm、MMKV、UserDefaults、Keychain、文件缓存 | 存储选型与 IM 数据库设计 |
| 要求 9 | 英文文档、海外 SDK、App Store、APNs、Firebase | 海外平台与生态 |

### 1.2 你的匹配度（基于掌上大学项目）

| 维度 | 你已有的 | 差距 |
|---|---|---|
| IM 业务 | 腾讯 IM SDK + TUIKit 源码化深度定制、自定义消息卡片、会话与业务联动、IM 错误 Sentry 上报（白名单 + 独立限流） | 长连接、ACK、seq、同步由 SDK 完成，**没有自研链路的一手经验** → 必须在原理上答透，最好有 Demo |
| 社交 / 社区 | 社区模块、寝室空间、投票组件 | 匹配 |
| 性能 / 稳定性 / 可观测 | Sentry 升级、组件治理、编译与包体积分析 | 匹配，是优势 |
| 架构 | 58+ 组件的组件化、路由/服务协议、组件库治理 | 高于岗位要求，是优势 |
| 海外 | 基本无（国内产品） | Firebase、FCM、多语言、RTL、时区、GDPR、海外网络 → 需要补 |
| 存储 | MMKV、Keychain | IM 数据库设计（SQLite/WCDB/GRDB）需要补实操 |

### 1.3 定位提醒
- JD 要求“3 年以上”，你有 13 年，面试官可能会担心**稳定性、薪资预期、是否愿意写一线代码**。建议主动表达：愿意深入一线 IM 核心链路，同时能带来架构治理、稳定性体系和 AI 研发提效经验；并在沟通中确认岗位级别（是否有 IM 模块负责人 / Tech Lead 的空间）。

---

## 题目目录


**A. IM 整体架构与协议（职责 2、要求 3）**

- 1. 如果让你从零设计一个海外社交 App 的 iOS IM 客户端，你会怎么分层？各层职责是什么？
- 2. 长连接协议如何选型：TCP 私有协议、WebSocket、MQTT、QUIC？海外场景你怎么选？
- 3. 设计一个 IM 二进制协议的包格式。如何处理粘包/拆包？如何做协议版本兼容？
- 4. 从 App 启动到“可以收发消息”，长连接建立的完整流程是什么？
- 5. 心跳怎么设计？前台、后台、弱网下有什么不同？
- 6. 断网重连策略怎么设计？如何避免重连风暴和“假在线”？

**B. 消息收发链路（职责 2、要求 3）**

- 7. 消息发送队列怎么设计？所有会话共用一个串行队列还是分会话？
- 8. 描述消息发送的状态机，以及 ACK 超时重试的策略。App 被杀后正在发送的消息怎么办？
- 9. 如何保证消息不丢、不重、有序？clientMsgId、serverMsgId、seq 分别起什么作用？
- 10. seq 应该按会话递增还是按用户递增？客户端如何检测 seq 空洞并补拉？
- 11. 离线补拉和消息漫游有什么区别？首次登录、换设备、清空本地数据后分别怎么拉取？
- 12. 图片、语音、视频、文件这类富媒体消息，发送流程与文本消息有什么不同？上传失败怎么处理？
- 13. 长连接推送的消息和离线同步拉取的消息如何去重？APNs 推送和长连接消息如何去重？

**C. 多端同步、未读数与会话（职责 1、2）**

- 14. 多端同步要同步哪些东西？自己在另一台设备发出的消息、已读、删除、撤回如何同步？
- 15. 未读数怎么计算才能准确？会话未读、总未读、App 角标、免打扰分别怎么处理？
- 16. 会话列表的数据结构与排序怎么设计？置顶、草稿、@我、免打扰、大量会话时的性能？
- 17. 单聊和群聊的已读未读分别怎么实现？群聊已读为什么贵？
- 18. 撤回怎么实现？对方离线、多端、超时、被引用的消息被撤回，这些边界怎么处理？
- 19. 回复（引用）、转发（逐条 / 合并转发）、@ 的数据结构怎么设计？
- 20. 群聊消息风暴（大群短时间大量消息）客户端怎么扛？读扩散和写扩散对客户端有什么影响？

**D. 本地存储（要求 6）**

- 21. IM 本地数据库选型：SQLite（FMDB/GRDB/WCDB）、CoreData、Realm 怎么选？为什么？
- 22. 设计消息表、会话表的表结构和索引。按用户分库还是按会话分表？
- 23. SQLite 多线程读写怎么做？WAL 模式是什么？事务在批量入库中的作用？
- 24. 数据库升级迁移、损坏恢复、加密分别怎么做？
- 25. 聊天记录全文搜索怎么实现？中文、阿拉伯文等多语言分词怎么处理？
- 26. MMKV、UserDefaults、Keychain、文件缓存分别适合存 IM 里的什么数据？

**E. Push 与后台（职责 1、3，要求 9）**

- 27. 描述 APNs 推送从服务端到用户看到通知的完整流程。device token 什么时候会变？
- 28. Notification Service Extension 在 IM 中能做什么？有哪些限制？如何和主 App 共享数据？
- 29. App 进入后台后长连接会怎样？iOS 后台限制下，IM 如何尽可能保证消息及时？
- 30. 静默推送（content-available）能用来“唤醒拉消息”吗？有什么限制？
- 31. 音视频来电如何在后台/被杀状态下提醒用户？PushKit 与 CallKit 的关系和限制？
- 32. Firebase Cloud Messaging 在 iOS 上和 APNs 是什么关系？接入要注意什么？

**F. 海外复杂网络（职责 3、要求 4）**

- 33. 海外跨国高延迟场景，客户端能做哪些优化？
- 34. DNS 解析在海外有哪些问题？HTTPDNS / DoH 怎么用？
- 35. 如何判断当前是弱网？弱网下 IM 客户端应该调整哪些行为？
- 36. Wi-Fi 与蜂窝网络切换时，长连接会发生什么？客户端如何处理？
- 37. 用户开了代理或 VPN，长连接可能出现哪些问题？怎么排查和兼容？
- 38. 什么是 IPv6-only 网络？为什么 App Store 审核会关注？客户端要注意什么？
- 39. 从 TCP 三次握手、TLS 握手的角度，分析一次建连的耗时构成；TLS 1.3 和 0-RTT 带来了什么？
- 40. HTTP/1.1、HTTP/2、HTTP/3 的区别？HTTP/3 对海外移动网络有什么意义？
- 41. WebSocket 的握手过程、帧结构、ping/pong 是怎样的？iOS 上用 URLSessionWebSocketTask 还是三方库？
- 42. 超时和重试策略怎么设计？哪些请求能重试？什么是幂等？
- 43. 海外用户反馈“消息发不出去”，你如何抓包和定位？

**G. 聊天 UI 与交互（职责 4、要求 5）**

- 44. 聊天列表用 UITableView 还是 UICollectionView？最新消息在底部，你怎么布局？
- 45. 上拉加载历史消息时，如何保证列表不跳动？
- 46. 收到新消息时的滚动策略怎么设计？用户正在翻看历史消息时怎么办？
- 47. 消息 cell 的高度计算与缓存怎么做？文本、表情、@、链接混排怎么预排版？
- 48. 图片消息：发送前压缩、占位尺寸、缩略图/原图、下采样、GIF/WebP 分别怎么处理？
- 49. 语音消息：录制、编码格式、时长限制、波形、播放管理、听筒/扬声器切换、来电中断怎么做？
- 50. 表情面板与输入框：系统键盘与表情面板切换不跳动、输入框高度自适应、@ 人整体删除怎么实现？
- 51. 文件上传下载：大文件分片、断点续传、后台下载、进度、完整性校验怎么做？
- 52. 图片视频预览器（点开大图、手势缩放、下滑关闭、转场动画）怎么实现？如何控制内存？
- 53. Diffable Data Source 适合聊天页吗？有什么坑？

**H. 架构、模块化与可测试性（职责 5、要求 8）**

- 54. IM 核心（SDK 层）和 UI 层如何解耦？对外暴露什么样的接口？
- 55. 如何设计“消息类型插件化”，新增一种消息类型不修改核心代码？
- 56. IM 核心的线程模型怎么设计？网络、数据库、回调分别在哪个线程？用 Swift Concurrency 的话怎么设计？
- 57. 如何给 IM 核心链路写单元测试？（例如重连、ACK 超时、seq 补拉）

**I. 性能与稳定性（职责 6、要求 5、7）**

- 58. IM App 的启动优化重点是什么？如何让会话列表“秒开”？
- 59. 聊天页内存怎么控制？几万条消息的会话怎么办？
- 60. 聊天页滑动卡顿，你会用什么工具、按什么步骤定位？
- 61. IM 常见的崩溃类型有哪些？多线程导致的崩溃怎么定位？
- 62. IM App 的耗电和流量怎么优化？
- 63. 海外 App 为什么更关注包体积？你会怎么做？
- 64. 讲一次你用 Instruments 定位问题的完整过程。

**J. 国际化与兼容性（职责 7）**

- 65. 多语言方案怎么做？复数、占位符顺序、App 内切换语言怎么处理？
- 66. 如何支持阿拉伯语等 RTL 语言？聊天气泡、输入框、图片、手势要注意什么？
- 67. 多时区下消息时间怎么存、怎么显示？客户端时钟不准怎么办？
- 68. 多机型、多系统版本兼容怎么做？最低支持版本如何决策？
- 69. 多渠道 / 多地区上架要注意什么？（App Store 地区、审核、测试分发）

**K. 可观测性（职责 8、要求 7）**

- 70. IM 客户端应该监控哪些核心指标？
- 71. 如何追踪“一条消息从 A 发出到 B 收到”的全链路？
- 72. 客户端日志系统怎么设计？如何按用户回捞日志？
- 73. Firebase Crashlytics、Analytics、Performance 与自研 / Sentry 怎么选？dSYM 怎么管理？

**L. iOS 基础（要求 2）**

- 74. GCD 和 Operation 在 IM 场景各自适合做什么？
- 75. 长连接的读写应该放在常驻线程（RunLoop）上，还是 GCD / Network.framework？为什么？
- 76. CocoaPods 与 SPM 如何选择？海外 SDK（Firebase 等）集成有什么注意点？

**M. 海外合规与协作（要求 9、职责 9）**

- 77. 海外社交 App 需要关注哪些隐私合规？（GDPR、ATT、隐私清单、账号删除、未成年人）
- 78. 社交产品的内容安全与风控，客户端能配合做什么？
- 79. 客户端与服务端的 IM 协议如何演进和灰度，保证新旧版本兼容？

**N. 项目深挖与动机**

- 80. 你们项目用的是腾讯 IM SDK，没有自研链路，你怎么证明能胜任这个岗位？
- 81. 讲一个你处理过的 IM 相关线上问题。
- 82. 你有 13 年经验，为什么考虑这个“高级工程师”岗位？你能给团队带来什么？

---

## 二、面试题与答案


---

## A. IM 整体架构与协议（职责 2、要求 3）


### 1. 如果让你从零设计一个海外社交 App 的 iOS IM 客户端，你会怎么分层？各层职责是什么？

**答案：**

```
┌───────────────────────────────────────────────────────────────┐
│ UI 层：会话列表、聊天页、联系人、群资料、消息 cell（按类型插件化）        │
├───────────────────────────────────────────────────────────────┤
│ 业务服务层（对 UI 暴露的 SDK 接口）                                     │
│   MessageService：发送 / 撤回 / 转发 / 已读 / 拉历史                   │
│   ConversationService：会话列表、未读数、置顶、免打扰、草稿              │
│   GroupService、UserService、SearchService                        │
│   事件分发：新消息、会话变化、连接状态（Delegate / AsyncStream / Combine）│
├───────────────────────────────────────────────────────────────┤
│ 消息核心层：发送队列、状态机、ACK 匹配、重试、seq 同步、去重、多端事件处理  │
├───────────────────────────────────────────────────────────────┤
│ 连接层：长连接管理（建连、鉴权、心跳、重连、网络切换）、请求-响应匹配       │
│ 协议层：包头编解码、Protobuf、压缩、加密                                │
├───────────────────────────────────────────────────────────────┤
│ 存储层：消息库、会话库、媒体文件缓存、KV（MMKV）、Keychain（token）        │
│ 媒体层：上传下载（分片、断点）、压缩转码、缩略图                           │
├───────────────────────────────────────────────────────────────┤
│ 基础设施：日志（xlog 类）、埋点、APM、配置下发、网络探测、线程调度          │
└───────────────────────────────────────────────────────────────┘
```
要点：
- **IM 核心不依赖 UIKit**，可以单独编译成模块并被 NSE（通知扩展）部分复用；
- **数据流单向**：网络收到消息 → 核心层去重/排序 → 先写数据库 → 再通知 UI（UI 永远以数据库为准，避免内存与数据库不一致）；
- 连接层与业务解耦：短连接（HTTP）用于登录、拉历史、上传等非实时请求，长连接用于实时收发与推送；
- 每层接口可 Mock，便于测试。


### 2. 长连接协议如何选型：TCP 私有协议、WebSocket、MQTT、QUIC？海外场景你怎么选？

**答案：**

| 方案 | 优点 | 缺点 |
|---|---|---|
| TCP + 私有二进制协议 | 包小、完全可控（心跳、压缩、优先级）、主流大厂方案 | 需要自研网关；部分网络（企业代理、公共 Wi-Fi）只放行 80/443 |
| WebSocket（over TLS 443） | 基于 HTTP 升级，**穿透代理和防火墙能力强**、Web/客户端统一、iOS 原生支持 | 有 HTTP 握手开销；帧头略大；仍受 TCP 队头阻塞影响 |
| MQTT | 发布订阅、QoS、协议成熟 | 为 IoT 设计，IM 的会话/同步语义需要自己加 |
| QUIC（HTTP/3 或自定义） | 0-RTT/1-RTT 建连、无队头阻塞、**连接迁移**（切网不断） | 部分网络封 UDP，需要回退 TCP；实现复杂 |

海外场景建议：**以 WebSocket over TLS（443 端口）为主**，协议体用 Protobuf 二进制帧；有条件时增加 QUIC 通道并在 UDP 被封时自动回退；网关多地域部署。回答时强调“**可回退、多通道竞速**”的思路比“选哪一个”更重要。


### 3. 设计一个 IM 二进制协议的包格式。如何处理粘包/拆包？如何做协议版本兼容？

**答案：**

```
┌────────┬────────┬────────┬────────┬──────────┬──────────┬────────────┐
│ magic  │ version│ flags  │ cmd    │ seqId    │ bodyLen  │ body       │
│ 2 byte │ 1 byte │ 1 byte │ 2 byte │ 4 byte   │ 4 byte   │ bodyLen    │
└────────┴────────┴────────┴────────┴──────────┴──────────┴────────────┘
flags：是否压缩、是否加密、是否需要 ACK
cmd：命令字（登录、心跳、发消息、ACK、同步、踢下线、通知……）
seqId：客户端请求序号，用于匹配响应（不是消息 seq）
body：Protobuf
```
粘包/拆包：TCP 是字节流，读到的数据可能是半个包或多个包。维护接收缓冲区，**先读够包头 → 取出 bodyLen → 缓冲区长度 ≥ 包头 + bodyLen 才切出一个完整包**，剩余数据留在缓冲区。WebSocket 本身有消息边界，不需要处理粘包，但仍需要命令字和请求 ID。
```swift
struct FrameDecoder {
    private var buffer = Data()
    private let headerLength = 14

    mutating func append(_ data: Data) -> [Frame] {
        buffer.append(data)
        var frames: [Frame] = []
        while buffer.count >= headerLength {
            let bodyLen = Int(buffer.readUInt32(at: 10))              // 大端读取 bodyLen
            guard bodyLen <= 10 * 1024 * 1024 else { buffer.removeAll(); break }   // 防御异常长度
            guard buffer.count >= headerLength + bodyLen else { break }             // 半包：等待更多数据
            let packet = buffer.prefix(headerLength + bodyLen)
            frames.append(Frame(packet))
            buffer.removeFirst(headerLength + bodyLen)                // 剩余数据可能是下一个包（粘包）
        }
        return frames
    }
}
```
版本兼容：包头带 `version`；body 使用 Protobuf（新增字段向后兼容，旧客户端忽略未知字段，**不复用、不修改字段编号**）；未知 cmd 客户端忽略并记录日志；登录时上报客户端协议版本，服务端按版本下发能力开关；未知消息类型在 UI 显示“请升级版本查看”。


### 4. 从 App 启动到“可以收发消息”，长连接建立的完整流程是什么？

**答案：**

1. **获取接入点**：请求调度服务（HTTP）获取就近网关地址列表（按地域、运营商、历史质量排序），本地缓存上次可用地址；
2. **DNS**：优先使用调度返回的 IP 或 HTTPDNS 结果，失败回退系统 DNS；
3. **建连竞速**：同时（或错开 200~300ms）向 2~3 个地址发起连接，**谁先成功用谁**（Happy Eyeballs 思想，也兼顾 IPv4/IPv6）；
4. **TCP 握手 + TLS 握手**（WebSocket 还有 HTTP Upgrade）；
5. **登录鉴权**：发送 token、设备 ID、客户端版本、上次同步位点；服务端校验后返回服务器时间（用于时钟校准）、心跳间隔、需要同步的信息；
6. **同步**：按本地保存的 seq 拉取离线消息、会话变化、已读回执等；
7. **重发**：把本地“发送中”的消息按顺序重新投递；
8. **状态对外**：连接状态变为“已连接”，UI 隐藏“连接中…”。
每一步都打点耗时（调度、DNS、TCP、TLS、登录、同步），用于分析海外建连慢在哪里。


### 5. 心跳怎么设计？前台、后台、弱网下有什么不同？

**答案：**

- 作用：检测连接是否可用（发现“假在线”）、保持 NAT/运营商网关映射不被回收、让服务端更新在线状态。
- 策略：
  1. 基础间隔由服务端下发（如 30~60s）；
  2. **智能心跳**：在最小值和最大值之间逐步增大间隔，探测当前网络的 NAT 超时，失败回退，并按网络（Wi-Fi SSID / 蜂窝）缓存结果；
  3. **有数据收发时推迟心跳**（任何上行包都可以视为心跳）；
  4. 心跳超时（例如连续 2 次未收到响应）判定断线，立即重连；
  5. 前台正常心跳；进入后台后 iOS 很快挂起 App，心跳无意义，**依赖 APNs**，回到前台立即发送一次心跳/探测；
  6. 弱网下适当缩短超时判断，避免长时间“假在线”。
- 顺便用心跳往返时间估计 RTT，作为弱网判断依据。


### 6. 断网重连策略怎么设计？如何避免重连风暴和“假在线”？

**答案：**

```swift
final class ReconnectPolicy {
    private var attempt = 0
    func nextDelay() -> TimeInterval {
        attempt += 1
        let base = min(pow(2, Double(attempt - 1)), 32)          // 1, 2, 4, 8, 16, 32, 32...
        let jitter = Double.random(in: 0...(base * 0.3))           // 随机抖动，避免大量客户端同时重连
        return base + jitter
    }
    func reset() { attempt = 0 }
}
```
触发条件：心跳超时、读写错误、服务端主动断开、`NWPathMonitor` 报告网络从不可用变为可用、网络接口切换、App 回到前台。
策略要点：
- **网络恢复、回到前台时立即重连并重置退避**（不要傻等退避时间）；
- 无网络时暂停重连，只监听网络恢复；
- 服务端下发“稍后重连 N 秒”指令（过载保护）；
- 被踢下线（其他设备登录、token 失效）**不重连**，走登出流程；
- 重连成功后执行登录 → 同步 → 重发发送中的消息；
- 连接状态对 UI 可见（“连接中…/网络不可用”），但短暂断开（如 2 秒内恢复）不闪烁提示。
避免“假在线”：以心跳响应为准，而不是 socket 状态；`NWConnection` 的 `viabilityUpdateHandler` 可以感知路径不可达。


---

## B. 消息收发链路（职责 2、要求 3）


### 7. 消息发送队列怎么设计？所有会话共用一个串行队列还是分会话？

**答案：**

- **按会话保证顺序**：同一会话内的消息必须按发送顺序到达服务端（否则对方看到的顺序错乱），不同会话之间可以并发。实现：每个会话一个串行子队列（或者全局队列 + 会话维度的“前一条未完成则等待”）。
- **全局并发限制**：限制同时在途的消息数（如 5 个），避免弱网下大量请求互相拖慢。
- **持久化**：消息先写入数据库（状态 `sending`）再入队，App 被杀或崩溃后，下次启动/重连时从数据库恢复发送中的消息。
- **媒体消息两阶段**：先上传文件（可以并发，受上传并发数限制）→ 拿到 URL 后进入会话的有序发送队列。注意：上传慢的图片不应阻塞后面的文本消息太久——常见做法是消息在服务端的顺序以“发送时刻”（进入队列时分配的本地顺序号）为准，或者产品上接受媒体消息在上传完成后才占位。需要和产品、服务端对齐。
- **优先级**：ACK 回执、已读上报等控制包优先于普通消息。


### 8. 描述消息发送的状态机，以及 ACK 超时重试的策略。App 被杀后正在发送的消息怎么办？

**答案：**

```swift
enum SendState {
    case pending          // 已入库，排队中
    case uploading(Double)// 媒体上传中（进度）
    case sending          // 已发出，等待 ACK
    case sent             // 收到 ACK（带 serverMsgId、seq、服务端时间）
    case failed(reason: SendFailure)   // 可重试失败 / 不可重试失败
}

enum SendFailure { case timeout, network, uploadFailed, rejected(code: Int) }  // rejected：被拉黑、敏感词、已退群等，不重试
```
流程：
1. 生成 `clientMsgId`（UUID）→ 写库（pending）→ UI 立即显示（带发送中 loading）；
2. 发出后启动 ACK 计时器（例如 10~15 秒，弱网可动态调整）；
3. 收到 ACK：用 `clientMsgId` 找到本地消息，更新为 `sent`，写入 `serverMsgId`、`seq`、服务端时间（**以服务端时间作为排序和显示依据**，并可能调整消息在列表中的位置）；
4. 超时：若连接仍可用，自动重试（使用**同一个 clientMsgId**）最多 N 次（如 3 次），间隔递增；若连接断开，挂起等待重连后自动重发；
5. 超过重试次数或超出时间窗口（如 2 分钟）：标记 `failed`，显示红色感叹号，用户可手动重发；
6. 服务端返回业务拒绝：直接失败并提示原因，不重试。
App 被杀后：启动时把数据库中 `sending` 状态且超过一定时间的消息标记为 failed（或者在重连后自动重发，按产品要求决定；自动重发时间过久的消息可能对用户造成困扰，一般设置一个时间窗口）。
**ACK 丢失但服务端已存储**：客户端重发同一 `clientMsgId`，服务端识别重复后直接返回已存在的 `serverMsgId` 和 seq，不会产生两条消息。


### 9. 如何保证消息不丢、不重、有序？clientMsgId、serverMsgId、seq 分别起什么作用？

**答案：**

| 目标 | 手段 |
|---|---|
| 不丢（上行） | 先落库再发送；ACK + 超时重试；重连后重发；失败可手动重发 |
| 不丢（下行） | 服务端先持久化再推送；客户端收到后回 ACK（或基于 seq 的位点上报）；**推送丢了由 seq 增量同步兜底** |
| 不重 | `clientMsgId` 让服务端对重试去重；`serverMsgId` 唯一索引让客户端对“推送 + 同步”重复收到的消息去重 |
| 有序 | 服务端为会话分配严格递增的 `seq`，客户端按 seq 排序；本地发送中的消息暂按本地时间排在最后，ACK 后按服务端 seq/时间校正 |

三个 ID：
- **clientMsgId**：客户端生成，发送端去重、ACK 匹配本地消息；
- **serverMsgId**：服务端生成的全局唯一 ID，客户端存储去重、撤回/引用等操作的目标；
- **seq**：会话（或用户收件箱）内的连续递增序号，用于排序、检测丢失、增量同步、分页漫游。


### 10. seq 应该按会话递增还是按用户递增？客户端如何检测 seq 空洞并补拉？

**答案：**

两种 seq（很多系统同时存在）：

| | 会话 seq | 用户（收件箱）seq |
|---|---|---|
| 含义 | 某个会话内消息的连续序号 | 某个用户所有“需要同步的事件”的连续序号（新消息、已读、撤回、会话变化） |
| 用途 | 会话内排序、漫游分页、检测会话内丢消息、未读数计算（maxSeq − readSeq） | 多会话的增量同步：客户端只需记录一个位点 |
| 群聊 | 群消息只写一份，按群会话 seq 读（读扩散） | 用户 seq 适合单聊与通知类事件 |

空洞检测与补拉：
```swift
/// 收到会话 conv 的新消息时调用
func onReceive(_ msg: Message, conv: Conversation) {
    let localMax = conv.maxSeq
    if msg.seq <= localMax { return }                                // 已存在或更旧：去重
    if msg.seq > localMax + 1 {                                      // 出现空洞：中间有消息没收到
        let missing = (localMax + 1)..<msg.seq
        syncEngine.pull(conv: conv.id, seqRange: missing)            // 按范围补拉，合并入库（带去重）
    }
    store.insert(msg)                                                // 先入库（可以标记“前面有空洞”）
    conv.maxSeq = max(localMax, msg.seq)
}
```
细节：补拉请求要**合并与限流**（短时间多个空洞合并为一次请求）；补拉失败保留空洞标记，下次同步继续；本地删除的消息不能被当成空洞反复拉取（删除记录要保留 seq 位点，或使用“已删除”标记）；撤回、系统消息也占用 seq。


### 11. 离线补拉和消息漫游有什么区别？首次登录、换设备、清空本地数据后分别怎么拉取？

**答案：**

| | 离线补拉（增量同步） | 消息漫游（历史消息） |
|---|---|---|
| 场景 | 客户端离线期间产生的**新**消息/事件 | 本地没有的**历史**消息（新设备、重装、清空本地、翻很早的记录） |
| 触发 | 登录、重连、回到前台、收到“有新消息”的通知 | 用户进入会话并向上翻页、打开搜索定位 |
| 方式 | 从本地位点（用户 seq / 各会话 maxSeq）向后拉，分批直到追平 | 从某个 seq 向前（倒序）分页拉取 |
| 数据量 | 可能很大（长时间离线），需要分批、限速 | 按页（如 20~50 条） |

不同情况：
- **首次登录 / 换设备**：不应把全部历史拉下来。先拉**会话列表**（每个会话带最后一条消息、未读数、maxSeq），用户进入某个会话时再漫游最近一页；
- **长时间离线**：会话列表 + 每个会话最近 N 条；若某会话离线消息超过阈值（如 1000 条），只拉最近一页，中间用“空洞标记”，用户向上翻时再按需漫游，避免一次性拉取卡顿和流量浪费；
- **清空本地数据**：同首次登录；
- 服务端可以提供“会话级摘要同步”接口，减少请求数。


### 12. 图片、语音、视频、文件这类富媒体消息，发送流程与文本消息有什么不同？上传失败怎么处理？

**答案：**

1. 本地处理：图片压缩（按长边限制和质量，保留原图选项）、生成缩略图、读取宽高（占位用）；视频压缩转码、截取首帧、时长；语音编码；文件计算大小与哈希；
2. 写库（pending）并立即在 UI 显示本地资源（缩略图/首帧），显示上传进度；
3. **上传**到对象存储（S3/CloudFront 或各地域存储）：小文件直传，大文件分片 + 断点续传；使用预签名 URL；上传前可以用哈希做秒传；
4. 上传成功得到 URL（以及服务端生成的缩略图 URL）→ 组装消息 body → 进入会话发送队列 → ACK；
5. 失败处理：上传失败标记为“上传失败”，重试时**跳过已完成的分片**；如果文件已上传成功而消息发送失败，重发时不再重新上传（本地记录已上传的 URL）；
6. 接收方：先显示缩略图和占位尺寸，点击后下载原图/视频；根据网络（蜂窝/低数据模式）决定是否自动下载。


### 13. 长连接推送的消息和离线同步拉取的消息如何去重？APNs 推送和长连接消息如何去重？

**答案：**

- **长连接推送 vs 同步拉取**：两条路径可能收到同一条消息，入库时以 `serverMsgId`（数据库唯一索引）或“会话 + seq”去重，`INSERT OR IGNORE`；更新会话 maxSeq 取最大值。
- **APNs vs 长连接**：
  - App 在前台且长连接在线时，服务端通常**不发 APNs**（服务端知道在线状态），或者客户端在 `userNotificationCenter(_:willPresent:)` 中根据消息 ID 判断已通过长连接收到而不展示系统通知；
  - 用户点击推送打开 App 时，推送 payload 只作为“跳转到哪个会话”的依据，消息内容以同步拉取入库为准；
  - NSE 中如果写入了消息（用于展示或预存），主 App 同步时同样按 `serverMsgId` 去重。


---

## C. 多端同步、未读数与会话（职责 1、2）


### 14. 多端同步要同步哪些东西？自己在另一台设备发出的消息、已读、删除、撤回如何同步？

**答案：**

需要同步的事件：

| 事件 | 处理 |
|---|---|
| 自己在其他设备发出的消息 | 服务端把消息同时投递给发送者的其他在线设备（下行时标记为“自己发送”），离线设备通过 seq 同步拿到 |
| 已读 | 一端上报会话已读位点（readSeq），服务端广播给自己的其他端，其他端更新未读数并清除通知 |
| 撤回 | 作为一条“撤回事件”（占用 seq）下发，所有端替换原消息为提示 |
| 删除 | “仅自己删除”同步到自己的其他端；“双向删除”作为事件下发 |
| 会话操作 | 置顶、免打扰、草稿（可选）、会话删除，作为用户级同步事件 |
| 群资料、好友关系 | 版本号增量同步 |

关键设计：**所有“状态变化”都事件化并带 seq**，客户端通过同一套增量同步机制获取，而不是每种状态单独拉接口；本地先乐观更新 UI，失败时回滚。


### 15. 未读数怎么计算才能准确？会话未读、总未读、App 角标、免打扰分别怎么处理？

**答案：**

- **以服务端为准**：会话未读 = 会话 maxSeq − 自己的 readSeq − （这之间自己发送的消息、不计入未读的系统消息、撤回的消息等）。服务端在同步时下发每个会话的未读数，客户端缓存。
- **客户端实时维护**：收到新消息（非自己发送、非当前正在查看的会话）时本地 +1；进入会话时本地清零并上报 readSeq；同步完成后以服务端结果校正。
- **总未读**：非免打扰会话的未读之和；免打扰会话只显示小红点不计数（或单独计数，看产品）。
- **App 角标**：
  - 前台由 App 设置（`UNUserNotificationCenter.setBadgeCount`，iOS 16+）；
  - 后台由 APNs payload 的 `badge` 字段设置（服务端计算），或 NSE 中基于共享数据库计算后设置 `bestAttemptContent.badge`；
  - 多端已读后，服务端可以发送更新角标的推送。
- **一致性问题**：@我 的消息被撤回后未读数要减回来；多端同时操作；会话删除后未读清零；大群（例如 99+）只显示上限。


### 16. 会话列表的数据结构与排序怎么设计？置顶、草稿、@我、免打扰、大量会话时的性能？

**答案：**

```sql
CREATE TABLE conversation (
    conv_id        TEXT PRIMARY KEY,
    type           INTEGER NOT NULL,     -- 单聊 / 群聊 / 系统
    target_id      TEXT NOT NULL,
    last_msg_id    TEXT,                 -- 最后一条消息（冗余存储摘要，避免列表页联表查询）
    last_msg_digest TEXT,
    last_msg_time  INTEGER,              -- 服务端时间（毫秒）
    unread_count   INTEGER DEFAULT 0,
    at_me_count    INTEGER DEFAULT 0,    -- @我 未读数
    is_pinned      INTEGER DEFAULT 0,
    pinned_time    INTEGER DEFAULT 0,
    is_muted       INTEGER DEFAULT 0,
    draft          TEXT,
    draft_time     INTEGER,
    max_seq        INTEGER DEFAULT 0,
    read_seq       INTEGER DEFAULT 0,
    update_time    INTEGER               -- 用于排序：max(last_msg_time, draft_time)
);
CREATE INDEX idx_conv_sort ON conversation(is_pinned DESC, pinned_time DESC, update_time DESC);
```
排序：置顶在前（按置顶时间）→ 其余按 `update_time` 倒序（草稿时间也参与排序）。
性能：会话多（几千个）时，只查询首屏 + 分页；新消息只更新对应一行，UI 做**单行移动/刷新**（`moveRow` + `reloadRows`）而不是 reloadData；短时间大量更新做节流合并（如 200ms）；摘要（“[图片]”、“张三: 你好”、@我 高亮）在写库时生成，列表不临时计算；头像、昵称从用户缓存读取并批量预加载。


### 17. 单聊和群聊的已读未读分别怎么实现？群聊已读为什么贵？

**答案：**

- **单聊**：接收方进入会话时上报 readSeq（或最后一条已读消息的时间），服务端通知发送方；发送方把 seq ≤ readSeq 的自己发出的消息都标记为“已读”。存储上只需要会话维度记录“对方已读到的 seq”，渲染时比较即可，不必逐条存状态。
- **群聊**：需要知道每条消息被哪些成员读过 → 每条消息 × 每个成员的状态，存储和推送成本高（N 人群 M 条消息）。优化：只对小群或特定消息（群公告、@所有人）开启；只返回已读人数，点击时再拉列表；成员按会话上报 readSeq（服务端根据成员的 readSeq 计算某条消息的已读人数，而不是逐条记录）；限制群规模。
- 客户端：可见消息批量上报（进入会话 / 滚动到底部 / App 回到前台时），节流，避免每条消息一个请求。


### 18. 撤回怎么实现？对方离线、多端、超时、被引用的消息被撤回，这些边界怎么处理？

**答案：**

- 实现：发送“撤回指令”（目标 serverMsgId）→ 服务端校验（发送者本人或管理员、时间限制如 2 分钟）→ 生成撤回事件（占用会话 seq）→ 投递给会话所有成员和自己的其他端。
- 客户端收到撤回事件：把原消息替换为“xxx 撤回了一条消息”（保留消息位置和 seq），删除本地媒体缓存；自己撤回的文本消息可以提供“重新编辑”。
- 边界：
  - **对方离线**：撤回事件通过 seq 同步到达，原消息与撤回事件可能在同一批同步中，按 seq 顺序处理即可（先插入后替换，或直接合并）；
  - **撤回事件先于原消息到达**（乱序/补拉）：记录“待撤回的 serverMsgId”，原消息到达时直接以撤回状态入库；
  - **超时**：客户端先做时间判断（使用校准后的服务端时间），服务端最终校验；
  - **被引用的消息被撤回**：引用卡片显示“原消息已撤回”，引用数据中只存原消息的 ID 和摘要，渲染时查询原消息状态；
  - **推送**：已经展示的系统通知需要移除（`removeDeliveredNotifications(withIdentifiers:)`，通知 identifier 使用消息 ID）；未读数、@我计数需要回退；
  - 会话列表最后一条消息的摘要要更新。


### 19. 回复（引用）、转发（逐条 / 合并转发）、@ 的数据结构怎么设计？

**答案：**

```swift
struct MessageBody: Codable {
    var type: MessageType                 // text, image, voice, video, file, merged, recall, system...
    var content: Data                     // 各类型自己的内容（Protobuf / JSON）
    var quote: QuoteInfo?                 // 回复引用
    var mentions: [Mention]?              // @
    var forwardFrom: ForwardInfo?         // 转发来源（可选展示“转发自”）
}

struct QuoteInfo: Codable {
    let serverMsgId: String               // 被引用消息 ID：点击可跳转定位
    let senderId: String
    let digest: String                    // 摘要快照：原消息被撤回、删除或本地没有时仍可展示
    let type: MessageType
}

struct Mention: Codable {
    let userId: String                    // "all" 表示 @所有人
    let range: NSRange                    // 在文本中的 UTF-16 范围（与服务端约定编码单位）
}

struct MergedForwardContent: Codable {    // 合并转发
    let title: String                     // “张三和李四的聊天记录”
    let summaries: [String]               // 前几条摘要，用于卡片展示
    let messages: [ForwardedMessage]      // 完整消息（或只存 ID 列表 + 服务端存储的引用）
}
```
要点：
- **@ 的范围**要统一编码单位（UTF-16 或 Unicode 标量），否则 emoji 会导致高亮错位；更稳妥的方式是文本中使用占位符（如 `@{uid}`）由客户端替换展示；
- @我 需要服务端在消息元数据中标记，用于会话列表“[有人@我]”和通知提醒，客户端不应只靠解析文本判断；
- **逐条转发**：复制消息内容作为新消息发送（媒体复用 URL，不重新上传）；**合并转发**：生成一个合并消息，内容是被转发消息的快照，打开后展示独立的聊天记录页；
- 转发时需要重新检查权限（例如对方不是好友、群禁言）。


### 20. 群聊消息风暴（大群短时间大量消息）客户端怎么扛？读扩散和写扩散对客户端有什么影响？

**答案：**

客户端手段：
1. **批量处理**：网络收到的消息先进入内存缓冲，按时间窗（如 100~200ms）或数量批量解析、批量事务入库；
2. **合并刷新**：会话列表和聊天页按节流窗口统一刷新；非当前会话只更新会话行，不创建 cell；
3. **不在当前页面的会话不做预排版**，进入时再做；当前会话的消息后台预排版；
4. **只保留窗口数据**：聊天页内存中只保存最近 N 条，超过的从内存释放；
5. **通知降级**：免打扰群不弹通知；大量消息只提醒一次；
6. **同步策略**：大群离线消息多时，只同步最近一页 + 未读数，其余漫游；
7. 超大群（万人）通常采用读扩散：客户端按群 seq 拉取，服务端不为每个成员写收件箱；客户端要能处理“只拿到未读数和最新消息，历史按需拉”的模型。


---

## D. 本地存储（要求 6）


### 21. IM 本地数据库选型：SQLite（FMDB/GRDB/WCDB）、CoreData、Realm 怎么选？为什么？

**答案：**

| 方案 | 特点 | IM 适用性 |
|---|---|---|
| SQLite + FMDB | 老牌 OC 封装，简单 | 可用，但需要自己处理 ORM、线程、迁移 |
| **SQLite + GRDB**（Swift） | 类型安全、DatabasePool（WAL 多读单写）、迁移、FTS5、Combine/async 观察 | Swift 项目推荐，Signal-iOS 使用 |
| **WCDB**（腾讯） | 基于 SQLite 与 SQLCipher，ORM、加密、**损坏修复**、多线程、中文分词 FTS | 微信在用，IM 场景非常成熟 |
| CoreData / SwiftData | Apple 官方对象图管理、与 SwiftUI 集成 | 大数据量批量写入、复杂查询、跨线程上下文管理不如 SQLite 直接；可用但不是 IM 首选 |
| Realm | 对象数据库、读写快、MVCC、响应式 | 对象线程绑定（跨线程要冻结/重新获取）、文件体积膨胀需压缩、官方已宣布停止维护云同步服务，长期维护有顾虑 |

推荐回答：**SQLite 系（GRDB 或 WCDB）**。理由：IM 数据是大量结构化记录，需要复杂查询（按会话分页、按 seq 范围、全文搜索）、批量事务写入、可控的索引与迁移，SQLite 最可控、生态成熟、可加密可修复。


### 22. 设计消息表、会话表的表结构和索引。按用户分库还是按会话分表？

**答案：**

```sql
-- 每个登录用户一个数据库文件：/Library/Application Support/IM/<uid_hash>/im.db
CREATE TABLE message (
    local_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    client_msg_id  TEXT NOT NULL,
    server_msg_id  TEXT,                          -- 发送成功前为空
    conv_id        TEXT NOT NULL,
    seq            INTEGER,                       -- 发送成功前为空
    sender_id      TEXT NOT NULL,
    type           INTEGER NOT NULL,
    body           BLOB NOT NULL,                 -- 消息内容（Protobuf）
    status         INTEGER NOT NULL,              -- pending/sending/sent/failed/recalled
    is_self        INTEGER NOT NULL,
    server_time    INTEGER,                       -- 服务端时间（毫秒）
    local_time     INTEGER NOT NULL,              -- 本地创建时间（发送中排序用）
    extra          BLOB                           -- 本地字段：已播放、下载路径、翻译结果……
);
CREATE UNIQUE INDEX idx_msg_client ON message(client_msg_id);
CREATE UNIQUE INDEX idx_msg_server ON message(server_msg_id) WHERE server_msg_id IS NOT NULL;   -- 去重
CREATE INDEX idx_msg_conv_seq ON message(conv_id, seq);                                        -- 会话内分页
CREATE INDEX idx_msg_conv_time ON message(conv_id, server_time);
CREATE INDEX idx_msg_status ON message(status) WHERE status IN (0, 1);                         -- 启动时快速找发送中的消息
```
- **按用户分库**：多账号隔离、登出清理方便、单库不过大；
- **按会话分表**：消息量极大时可以考虑（每个会话一张表查询快，但表数量多、管理复杂），一般“单表 + 联合索引 + 定期归档”足够；
- 媒体文件不存数据库，只存路径/URL；
- body 用二进制（Protobuf），新增字段不需要改表；
- 分页查询使用 `seq`（或时间）游标而不是 `OFFSET`（大偏移量性能差）：`WHERE conv_id = ? AND seq < ? ORDER BY seq DESC LIMIT 20`。


### 23. SQLite 多线程读写怎么做？WAL 模式是什么？事务在批量入库中的作用？

**答案：**

- **WAL（Write-Ahead Logging）**：写操作先追加到 `-wal` 文件，读操作读取数据库文件 + WAL 中已提交的内容。效果：**读不阻塞写、写不阻塞读**，多个读连接可以并发，写仍然串行。定期 checkpoint 把 WAL 合并回主库。
- 连接模型：一个写连接（串行队列）+ 多个读连接（连接池）。GRDB 的 `DatabasePool`、WCDB 内置此模型；FMDB 用 `FMDatabaseQueue`（串行）。
- **事务批量写入**：同步拉取 500 条消息，逐条 insert 每条都要落盘（fsync），很慢；放在一个事务中只提交一次，速度提升一两个数量级，并且保证原子性（消息与会话更新要么都成功要么都失败）。
- 注意：
  - 不要在主线程执行数据库操作（首屏可以用内存缓存 + 异步查询）；
  - 长事务会阻塞 checkpoint，导致 WAL 文件膨胀；
  - 如果数据库放在 **App Group 共享容器**（给 NSE 读写），进入后台时持有数据库锁可能导致系统以 `0xdead10cc` 终止 App —— 需要在进入后台前结束事务、或使用 `beginBackgroundTask` 争取时间、或让 NSE 只写入独立的小文件由主 App 合并。


### 24. 数据库升级迁移、损坏恢复、加密分别怎么做？

**答案：**

- **迁移**：使用 `PRAGMA user_version` 记录版本，按版本顺序执行迁移脚本（GRDB 的 `DatabaseMigrator`）；只加列/加表，不直接删除重要数据；大表迁移（例如重建索引）放后台并显示进度，避免启动卡死；迁移前备份关键数据；迁移失败要有降级（例如清空本地缓存重新同步 —— 因为 IM 数据以服务端为准，本地可以视为缓存，但未发送的消息要保护）。
- **损坏恢复**：原因包括磁盘满、写入中途被杀、系统异常。手段：`PRAGMA integrity_check` 检测；WCDB 的备份与修复工具（定期备份元数据，损坏时逐页扫描恢复）；最终兜底：删除数据库重新从服务端同步，并上报事件。
- **加密**：SQLCipher（WCDB 内置）对数据库文件整体加密；密钥随机生成存 Keychain（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`，保证锁屏后 NSE 也能访问）；敏感字段也可以单独加密；注意加密对性能有一定影响。
- 另外：设置数据库文件的 Data Protection 等级要与 NSE 后台访问需求匹配。


### 25. 聊天记录全文搜索怎么实现？中文、阿拉伯文等多语言分词怎么处理？

**答案：**

- SQLite **FTS5** 虚拟表：`CREATE VIRTUAL TABLE message_fts USING fts5(content, conv_id UNINDEXED, local_id UNINDEXED, tokenize = '...')`，写消息时同步写入可搜索的纯文本（去掉表情标记、@ 占位）。
- 分词：默认 `unicode61` 分词器按空格/标点切分，对**中文、日文、泰文**这类无空格语言效果差：
  - 使用 **trigram 分词器**（FTS5 内置，按 3 字符切分，支持任意语言子串匹配，索引较大）；
  - 或自定义分词器（WCDB 提供中文分词，或基于 `NLTokenizer` 在写入前分词后存储）；
  - 阿拉伯语等 RTL 语言有空格分隔，unicode61 可用，但要处理变音符号和字母变体（归一化）。
- 性能：建索引在后台批量进行；搜索结果按会话聚合并分页；关键词高亮使用 FTS5 的 `highlight()` / `snippet()`。
- 服务端搜索：本地只有部分历史时，可以结合服务端搜索（隐私政策允许的前提下）。


### 26. MMKV、UserDefaults、Keychain、文件缓存分别适合存 IM 里的什么数据？

**答案：**

| 存储 | 适合存 |
|---|---|
| Keychain | 登录 token、数据库加密密钥、设备唯一标识（卸载重装后仍在，需要处理首次启动清理） |
| MMKV | 高频小数据：各种同步位点（用户 seq）、配置开关、草稿缓存、最近表情、服务端时间偏移 |
| UserDefaults | 少量低频配置（语言、主题） |
| SQLite | 消息、会话、联系人、群成员 |
| 文件（Caches / Application Support） | 图片、语音、视频、文件缓存（Caches 可被系统清理，适合可重新下载的缓存；用户下载的文件放 Documents / Application Support 并排除 iCloud 备份） |
| App Group 共享容器 | NSE / 主 App 共享的少量数据（未读数、token、昵称头像缓存） |


---

## E. Push 与后台（职责 1、3，要求 9）


### 27. 描述 APNs 推送从服务端到用户看到通知的完整流程。device token 什么时候会变？

**答案：**

1. App 请求通知权限（`UNUserNotificationCenter.requestAuthorization`），调用 `registerForRemoteNotifications`；
2. 系统与 APNs 建立连接，返回 **device token**（`didRegisterForRemoteNotificationsWithDeviceToken`）；
3. App 把 token（和环境 sandbox/production、设备 ID、App 版本、语言、时区）上报给自己的服务端，与用户绑定；
4. 需要推送时，服务端通过 **HTTP/2** 调用 APNs Provider API，认证方式推荐 **Token-based（.p8 密钥 + JWT）**（不会过期、一个 key 可用于多个 App），或证书（.p12，每年过期）；
5. APNs 投递到设备（设备离线时保留最后一条，按 `apns-collapse-id` 合并、`apns-expiration` 过期）；
6. 系统展示通知（带 `mutable-content: 1` 时先经过 NSE 修改）；用户点击 → App 通过 `didReceive response` 处理跳转。
token 可能变化的情况：重装 App、恢复备份到新设备、系统升级、sandbox 与 production 环境不同（开发包和线上包的 token 不能混用）。所以**每次启动都调用注册并上报**，服务端以最新 token 为准，APNs 返回 `410 Unregistered` 时删除失效 token；登出时解绑。
payload 要点：`alert`（标题、正文，支持 `loc-key` 本地化）、`badge`、`sound`、`thread-id`（通知分组，按会话）、`category`（快捷回复等动作）、`interruption-level`（iOS 15+，time-sensitive 等）、自定义字段（会话 ID、消息 ID）。


### 28. Notification Service Extension 在 IM 中能做什么？有哪些限制？如何和主 App 共享数据？

**答案：**

IM 中的用途：
1. **解密**端到端加密或服务端加密的通知内容；
2. **根据本地数据修改展示**：用本地昵称备注替换发送者名字、隐私模式下隐藏内容（“你收到一条新消息”）；
3. **下载富媒体附件**（图片、视频缩略图）作为通知附件；
4. **通信通知**（iOS 15+ Communication Notification）：使用 `INSendMessageIntent` 让通知显示发送者头像；
5. **更新角标**：基于共享数据计算总未读；
6. **统计推送到达率**；
7. 预先把消息写入共享存储，主 App 启动时更快展示。
限制：
- 执行时间约 **30 秒**，超时调用 `serviceExtensionTimeWillExpire` 需要立即提交已有内容；
- **内存限制很小**（远低于主 App，通常只有几十 MB 以内），不能加载大库、不能解码大图、不能初始化完整 IM SDK；
- 只处理带 `mutable-content: 1` 且包含 alert 的推送；静默推送不经过 NSE；
- 独立进程：通过 **App Group** 共享容器（UserDefaults suite、文件、SQLite）和 **Keychain Access Group** 共享 token 与密钥；
- 访问共享 SQLite 要注意锁（与主 App 并发），可以只读或写入独立的暂存文件。
```swift
final class NotificationService: UNNotificationServiceExtension {
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttempt: UNMutableNotificationContent?

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        bestAttempt = request.content.mutableCopy() as? UNMutableNotificationContent
        guard let content = bestAttempt else { return contentHandler(request.content) }

        let shared = UserDefaults(suiteName: "group.com.example.im")
        if let senderId = content.userInfo["sender_id"] as? String,
           let remark = shared?.string(forKey: "remark_\(senderId)") {
            content.title = remark                                          // 使用本地备注名
        }
        let unread = (shared?.integer(forKey: "total_unread") ?? 0) + 1
        shared?.set(unread, forKey: "total_unread")
        content.badge = NSNumber(value: unread)                              // 更新角标
        contentHandler(content)
    }

    override func serviceExtensionTimeWillExpire() {
        if let handler = contentHandler, let content = bestAttempt { handler(content) }   // 超时前提交
    }
}
```


### 29. App 进入后台后长连接会怎样？iOS 后台限制下，IM 如何尽可能保证消息及时？

**答案：**

事实：App 进入后台后通常几秒内被挂起，socket 不再收发；`beginBackgroundTask` 只能额外争取有限时间（通常约 30 秒）用于收尾；系统不允许普通 App 在后台维持长连接（VoIP 保活已被禁止）。
策略：
1. **后台消息依赖 APNs**：服务端检测到客户端连接断开（心跳超时或客户端进入后台时主动上报状态）后，改为推送；客户端进入后台时发送“进入后台”状态，让服务端更快切换到推送；
2. 进入后台时用 `beginBackgroundTask` 完成：正在发送的消息、未提交的已读上报、数据库事务收尾；
3. 回到前台（`sceneWillEnterForeground`）立即检测连接 → 重连 → 增量同步，并先展示本地数据；
4. 点击推送打开时，立即拉取对应会话；
5. 可选：`BGAppRefreshTask` 在系统允许的时机做少量同步（时机不保证，不能作为实时手段）；
6. 通知扩展负责后台时的展示和角标；
7. 在用户侧说明：关闭通知权限、低电量模式、专注模式会影响提醒（引导开启通知）。


### 30. 静默推送（content-available）能用来“唤醒拉消息”吗？有什么限制？

**答案：**

`content-available: 1` 且没有 alert/sound/badge 的推送，系统可以在后台唤醒 App 约 30 秒执行代码（`application(_:didReceiveRemoteNotification:fetchCompletionHandler:)`）。
限制：
- 优先级必须为低（`apns-priority: 5`），**系统会节流**（按设备电量、网络、App 使用频率决定，频繁发送会被丢弃或延迟）；
- **用户在多任务界面划掉 App 后，静默推送不会唤醒 App**；
- 低电量模式、后台 App 刷新关闭时不投递；
- 不保证到达，也不保证及时。
结论：可以作为“预同步”的辅助手段（例如提前拉取消息让打开更快），**不能作为消息实时提醒的主要手段**，用户可见的新消息提醒必须使用普通 alert 推送（配合 NSE）。


### 31. 音视频来电如何在后台/被杀状态下提醒用户？PushKit 与 CallKit 的关系和限制？

**答案：**

- **PushKit（VoIP 推送）**：高优先级，能在 App 被杀状态下唤醒 App；
- **限制**（iOS 13+）：收到 VoIP 推送后**必须立即调用 CallKit 的 `reportNewIncomingCall`**，否则 App 被系统终止，多次违规后系统可能不再投递 VoIP 推送 → VoIP 推送只能用于真实来电，不能用于普通消息保活；
- **CallKit**：提供系统级来电界面（锁屏接听）、与系统电话互相打断的处理、通话记录；需要在报告来电后建立 RTC 连接，并处理“用户已接听但媒体还没连接”的状态；
- 取消来电：主叫挂断时，服务端再发一个 VoIP 推送，客户端报告通话结束（这个推送同样要求先报告一个来电或正确处理状态，常见做法是用普通推送或长连接通知取消）；
- 海外可以正常使用 CallKit（中国大陆地区对 CallKit 有政策限制，上架中国区时需要处理）；
- 音频会话要配合 CallKit 的 `provider(_:didActivate:)` 回调激活。


### 32. Firebase Cloud Messaging 在 iOS 上和 APNs 是什么关系？接入要注意什么？

**答案：**

- **FCM 在 iOS 上底层仍然通过 APNs 投递**：需要把 APNs 认证密钥（.p8）上传到 Firebase 控制台；App 获取 APNs token 后交给 Firebase SDK，SDK 换取 **FCM registration token**，服务端用 FCM token 发送，Firebase 再转发给 APNs。
- 好处：服务端 iOS/Android 统一一套推送接口、主题订阅、控制台分析；代价：多一层转发（延迟与可控性）、依赖 Google 服务。
- 注意：
  - Firebase 默认使用 **method swizzling** 接管 AppDelegate 的推送回调，可以在 Info.plist 中关闭（`FirebaseAppDelegateProxyEnabled = NO`）改为手动转发，避免与其他 SDK（如自研推送、其他厂商 SDK）冲突；
  - FCM token 会刷新，需要监听 `messaging(_:didReceiveRegistrationToken:)` 并上报；
  - 通知展示仍然由 APNs payload 决定（FCM 的 `notification` 字段会被转换），NSE 同样适用；
  - 数据合规：GDPR 下 Firebase Analytics 需要用户同意，推送本身属于功能性服务。


---

## F. 海外复杂网络（职责 3、要求 4）


### 33. 海外跨国高延迟场景，客户端能做哪些优化？

**答案：**

1. **就近接入**：多地域部署接入网关（北美、欧洲、东南亚、中东），通过调度服务/GeoDNS/Anycast 让用户连到最近节点，网关之间走云厂商内网或专线回源；
2. **全球加速**：CDN（媒体文件）、云厂商全球加速网络；
3. **建连优化**：多地址竞速；TLS 1.3（1-RTT）+ 会话复用；保持长连接复用，减少建连次数；HTTP 请求开启 HTTP/2 / HTTP/3；
4. **协议优化**：Protobuf、压缩（大包）、减少往返（合并请求、登录时一次返回同步信息）；
5. **乐观更新**：发送消息立即显示、已读/置顶等操作先改本地再上报，让 RTT 高的用户也感觉流畅；
6. **超时自适应**：根据测得的 RTT 调整 ACK 超时和重试间隔，避免高延迟网络中频繁误判超时导致重复发送；
7. **媒体**：上传到最近地域的存储，接收方从最近的 CDN 下载；按网络选择清晰度；
8. **度量**：按国家/地区统计建连耗时、消息 RTT、送达率，找到需要加节点的地区。


### 34. DNS 解析在海外有哪些问题？HTTPDNS / DoH 怎么用？

**答案：**

海外 DNS 问题：
- 解析慢（跨国递归）、运营商 DNS 劫持或污染（部分地区）、GeoDNS 调度不准（用户使用了第三方公共 DNS，解析到远离用户的节点）、缓存过期导致连接到下线节点。
方案：
- **HTTPDNS**：客户端通过 HTTPS 向调度服务查询 IP（可以带上客户端 IP 与地区信息，调度更准），本地缓存（按 TTL）、预解析、失败回退系统 DNS；
- **DoH（DNS over HTTPS）**：iOS 14+ 可以通过 `NEDNSSettingsManager`（系统级，需要网络扩展配置）或在应用内自己实现 DoH 查询；
- **长连接直接使用调度服务返回的 IP 列表**，绕开 DNS；
- HTTPS 请求直连 IP 时要处理证书校验和 SNI（见《07-性能优化/05》）；
- 保留多个 IP，失败时快速切换；
- **iCloud Private Relay** 开启时 DNS 与出口 IP 由 Apple 中继处理，GeoIP 调度可能不准，需要测试。


### 35. 如何判断当前是弱网？弱网下 IM 客户端应该调整哪些行为？

**答案：**

判断依据（组合使用）：
- 心跳 / ping 往返时间（RTT）持续高于阈值（例如 > 800ms）；
- 请求超时率、ACK 超时率上升；
- `URLSessionTaskMetrics` 中 TCP/TLS/TTFB 耗时；
- `NWPath` 的 `isExpensive`（蜂窝/个人热点）、`isConstrained`（低数据模式）、接口类型；
- 下行吞吐量（下载速度）。
弱网下的策略：
1. **UI 提示**“网络不稳定”，但消息依然可以发送（排队）；
2. **延长 ACK 超时**、降低重试频率，避免重复发送加剧拥塞；
3. **降级媒体**：图片发送时更高压缩、接收时只加载缩略图、暂停视频自动下载与自动播放；
4. **优先级调度**：先发文本消息和控制包，媒体上传排后；
5. **减少非必要流量**：延后埋点上报、头像等非关键资源；
6. **合并请求**：已读上报批量；
7. 大文件上传使用更小的分片、失败重传当前分片；
8. 弱网恢复后自动恢复正常策略。


### 36. Wi-Fi 与蜂窝网络切换时，长连接会发生什么？客户端如何处理？

**答案：**

现象：Wi-Fi 切蜂窝（或反向）时，本地 IP 变化，原有 TCP 连接实际上已经失效（旧路径不可用），但 socket 可能不会立刻报错，形成“假连接”，直到心跳超时才发现。
处理：
```swift
import Network

final class NetworkWatcher {
    private let monitor = NWPathMonitor()
    private var lastInterface: NWInterface.InterfaceType?
    var onChange: ((NWPath) -> Void)?

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let interface = path.availableInterfaces.first?.type
            if path.status == .satisfied, interface != self.lastInterface {
                self.onChange?(path)          // 接口变化：主动重建长连接，而不是等心跳超时
            }
            self.lastInterface = interface
        }
        monitor.start(queue: DispatchQueue(label: "im.network.monitor"))
    }
}
```
- 收到路径变化后**立即重连**（关闭旧连接、重置退避），重连后同步并重发发送中的消息；
- 使用 `NWConnection` 时，`betterPathUpdateHandler` 会在出现更好的路径（例如 Wi-Fi 恢复）时通知，可以平滑迁移（先建立新连接再关闭旧连接）；
- 进行中的上传下载：支持断点续传的任务在新网络上继续；
- 从 Wi-Fi 切到蜂窝时，重新评估媒体自动下载策略；
- QUIC 支持连接迁移，切网不需要重建连接；
- URLSession 的 `waitsForConnectivity = true` 可以让普通请求在没有网络时等待而不是立即失败；
- 系统层面的 Wi-Fi Assist（Wi-Fi 信号差时自动使用蜂窝）也会造成路径变化。


### 37. 用户开了代理或 VPN，长连接可能出现哪些问题？怎么排查和兼容？

**答案：**

可能的问题：

| 情况 | 现象 | 处理 |
|---|---|---|
| 系统 HTTP 代理 | URLSession（包括 WebSocket）默认走代理；自建 TCP socket 不走代理 → 某些网络必须走代理时直连失败 | WebSocket over 443 更容易通过代理（CONNECT 隧道）；自建 TCP 时提供 WebSocket 回退通道 |
| 代理不支持 WebSocket 升级 / 长时间连接被代理切断 | 连接频繁断开 | 缩短心跳间隔、快速重连、回退长轮询 |
| VPN 改变出口地区 | 调度到远端节点、延迟高、风控误判 | 调度基于测速而不只是 GeoIP；风控结合设备信息 |
| VPN 导致 MTU 变小 | 大包分片丢失，TLS 握手卡住、大消息发不出去 | 控制单包大小、压缩；检测到握手超时切换通道 |
| VPN 连接/断开 | 相当于网络切换 | 同第 36 题 |
| 部分国家/网络屏蔽 | 连不上特定域名/IP | 多域名、多 IP、多协议（TCP/WebSocket/QUIC）竞速与回退 |
| 抓包工具（Charles、Proxyman）| 证书锁定导致连不上 | 仅 Debug 包允许用户证书 |

排查：客户端日志记录系统代理配置（`CFNetworkCopySystemProxySettings`）、是否处于 VPN（`NWPath` 接口类型为 `.other`，或检测 utun 接口）、每个建连阶段的耗时与错误码，按“是否代理/VPN”维度统计失败率。


### 38. 什么是 IPv6-only 网络？为什么 App Store 审核会关注？客户端要注意什么？

**答案：**

- 部分移动运营商和苹果审核环境是 **IPv6-only 网络**，通过 **NAT64/DNS64** 访问 IPv4 服务：DNS64 把只有 A 记录的域名合成 AAAA 地址，NAT64 网关做地址转换。
- App Store 自 2016 年起要求 App 在 IPv6-only 网络下正常工作（审核在该环境测试）。
- 客户端注意：
  1. **不要硬编码 IPv4 地址**（例如直接连 `1.2.3.4`），IPv6-only 网络下无法直连；如果调度服务返回 IPv4 地址，要通过 `getaddrinfo` 让系统合成 IPv6 地址（或让服务端直接支持 IPv6）；
  2. 使用高层 API（URLSession、Network.framework），它们自动处理 IPv6 与 Happy Eyeballs；
  3. 自己写 socket 时使用 `AF_INET6` 兼容地址族，不要假设 `sockaddr_in`；
  4. 不要用 IPv4 专用的可达性判断。
- 测试：macOS “互联网共享”中勾选“创建 NAT64 网络”，手机连接该热点测试。


### 39. 从 TCP 三次握手、TLS 握手的角度，分析一次建连的耗时构成；TLS 1.3 和 0-RTT 带来了什么？

**答案：**

- **TCP 三次握手**：SYN → SYN+ACK → ACK，耗时约 **1 个 RTT**。跨国 RTT 200ms 时约 200ms。
- **TLS 1.2**：ClientHello → ServerHello + 证书 + 密钥交换 → 客户端密钥交换 + Finished → 服务端 Finished，约 **2 个 RTT**；
- **TLS 1.3**：ClientHello 中直接携带密钥交换参数，约 **1 个 RTT**；会话恢复可以 **0-RTT**（客户端在第一个包中就携带加密的应用数据）；
- 一次冷建连（DNS + TCP + TLS 1.2 + WebSocket Upgrade + 登录）在 RTT 200ms 的网络中可能超过 1 秒，所以：长连接复用、TLS 1.3、会话复用、竞速建连、登录合并同步请求都很重要。
- **0-RTT 的风险**：0-RTT 数据**可能被重放**（攻击者截获后重复发送），因此只能用于**幂等**请求（例如查询），不能用于发送消息、支付等非幂等操作。
- TCP Fast Open 也可以减少握手往返，但中间设备兼容性差。


### 40. HTTP/1.1、HTTP/2、HTTP/3 的区别？HTTP/3 对海外移动网络有什么意义？

**答案：**

| | HTTP/1.1 | HTTP/2 | HTTP/3 |
|---|---|---|---|
| 传输 | TCP | TCP | **QUIC（UDP）** |
| 并发 | 每个连接同时一个请求（队头阻塞），浏览器多开连接 | 单连接多路复用、头部压缩 HPACK | 多路复用、头部压缩 QPACK |
| 队头阻塞 | 应用层 | 应用层解决，**TCP 层仍有**（丢一个包阻塞所有流） | 无（每个流独立重传） |
| 建连 | TCP + TLS | TCP + TLS | 1-RTT，恢复时 0-RTT |
| 网络切换 | 断开重连 | 断开重连 | **连接迁移**（Connection ID，不依赖 IP） |

对海外移动网络的意义：丢包率高、RTT 高、频繁切换网络的环境中，HTTP/3 减少了队头阻塞与建连耗时，切网不断连，接口与媒体下载更稳定。iOS 15+ 的 URLSession 支持 HTTP/3（服务端需要支持并通过 Alt-Svc 或 HTTPS DNS 记录告知）。注意部分网络屏蔽 UDP，需要能回退 TCP（系统会自动处理）。


### 41. WebSocket 的握手过程、帧结构、ping/pong 是怎样的？iOS 上用 URLSessionWebSocketTask 还是三方库？

**答案：**

- **握手**：客户端发送 HTTP GET，带 `Upgrade: websocket`、`Connection: Upgrade`、`Sec-WebSocket-Key`（随机 base64）、`Sec-WebSocket-Version: 13`；服务端返回 `101 Switching Protocols`，`Sec-WebSocket-Accept` = base64(SHA1(key + 固定 GUID))。之后在同一个 TCP 连接上以帧通信。
- **帧结构**：`FIN`（是否最后一帧）、`opcode`（0x1 文本、0x2 二进制、0x8 关闭、0x9 ping、0xA pong、0x0 续帧）、`MASK`（**客户端发给服务端的帧必须掩码**）、payload 长度（7 位 / 16 位 / 64 位扩展）、masking key、payload。
- **ping/pong**：协议层心跳，对端收到 ping 必须回 pong；但很多 IM 仍会用应用层心跳（可以携带业务信息、便于服务端统计）。
- iOS 选择：
  - **`URLSessionWebSocketTask`**（iOS 13+）：系统原生、自动走系统代理、支持 HTTP/2 相关特性、无三方依赖；API 基于回调/async，`sendPing(pongReceiveHandler:)`；缺点是细节控制少（例如对底层 TCP 选项）；
  - **`NWConnection` + `NWProtocolWebSocket`**（Network.framework）：更底层、可以感知路径变化与可达性，适合需要精细控制的长连接；
  - Starscream / SocketRocket：历史项目常用，兼容低版本。
  新项目推荐原生方案（二选一），并封装在连接层接口之后，便于替换。
```swift
final class WebSocketClient {
    private var task: URLSessionWebSocketTask?
    func connect(url: URL, token: String) {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        task = URLSession.shared.webSocketTask(with: request)
        task?.resume()
        receive()
    }
    private func receive() {
        task?.receive { [weak self] result in
            switch result {
            case .success(.data(let data)): self?.handle(data)          // 二进制帧：Protobuf
            case .success(.string): break
            case .failure(let error): self?.handleDisconnect(error)     // 触发重连
            @unknown default: break
            }
            self?.receive()                                              // 继续监听下一帧
        }
    }
    func send(_ data: Data) async throws { try await task?.send(.data(data)) }
    private func handle(_ data: Data) {}
    private func handleDisconnect(_ error: Error) {}
}
```


### 42. 超时和重试策略怎么设计？哪些请求能重试？什么是幂等？

**答案：**

- **分层超时**：建连超时（例如 10s）、请求超时（按接口类型 10~30s）、ACK 超时（按 RTT 自适应）；超时时间应基于网络质量动态调整，而不是一个固定值。
- **重试条件**：只对**可重试错误**（超时、连接断开、5xx、特定错误码）重试；4xx 业务错误、鉴权失败不重试（鉴权失败走 token 刷新流程）。
- **幂等**：同一操作执行一次和执行多次的结果相同。查询天然幂等；发送消息通过 clientMsgId 让服务端去重后变成幂等；支付、创建订单需要幂等 key。**只有幂等（或已做去重）的请求才能自动重试**。
- **退避**：指数退避 + 抖动；限制最大次数与总时长；
- **重试预算**：全局限制重试比例，避免服务端故障时客户端重试放大流量（重试风暴）；
- 用户可感知的操作：重试期间显示状态，最终失败给出可操作的提示。


### 43. 海外用户反馈“消息发不出去”，你如何抓包和定位？

**答案：**

1. **先看数据**：通过用户 ID 查客户端上报的日志与指标——连接状态、建连各阶段耗时和错误码、ACK 超时记录、网络类型、是否代理/VPN、所在国家、App 版本、系统版本；用 traceId/clientMsgId 在服务端网关与消息服务日志中查这条消息是否到达；
2. **日志回捞**：下发指令让该用户上传最近的本地日志（xlog）；
3. **分类判断**：没有建连成功（DNS/TLS/网络屏蔽/代理）→ 建连成功但鉴权失败（token、时钟偏差导致签名失效）→ 发送成功但无 ACK（服务端处理慢/丢失）→ 有 ACK 但对方收不到（投递/推送问题）；
4. **复现**：Network Link Conditioner 模拟高延迟和丢包；使用 VPN 切到用户所在地区；在 IPv6-only 热点测试；
5. **抓包**：
   - HTTP/WebSocket（TLS）：Charles / Proxyman 安装证书（Debug 包关闭证书锁定）；
   - 底层 TCP/UDP：Mac 上通过 `rvictl -s <UDID>` 创建虚拟接口，用 Wireshark / tcpdump 抓取设备所有流量，查看三次握手、重传、RST、TLS 握手失败、MTU 分片等；
   - Xcode 的 Network Instrument 查看 URLSession 请求时序；
6. **修复后验证**：按地区、网络类型对比送达率与建连成功率。


---

## G. 聊天 UI 与交互（职责 4、要求 5）


### 44. 聊天列表用 UITableView 还是 UICollectionView？最新消息在底部，你怎么布局？

**答案：**

- **UICollectionView** 更灵活（自定义布局、Compositional Layout、复杂 cell 动画、横向扩展如多选、Diffable），**UITableView** 简单成熟。两者都可以，复杂聊天产品多用 CollectionView。
- 最新消息在底部的布局方案：
  1. **倒置列表**（推荐）：`collectionView.transform = CGAffineTransform(scaleX: 1, y: -1)`，cell 的 contentView 也翻转回来；数据源倒序（最新消息 index 0 在“顶部”，视觉上在底部）。优点：加载历史就是在尾部追加，**天然不跳动**；新消息插入 index 0；内容不足一屏时自然贴底。注意：滚动指示器位置、键盘弹起时的 inset、`contentInsetAdjustmentBehavior`、无障碍（VoiceOver 顺序）需要处理；
  2. 正常方向 + 手动滚动到底部 + 插入历史时修正 offset（见 45 题）。
- 聊天场景需要自己控制：键盘弹起时列表内容上移（修改 contentInset 并保持底部可见）、交互式收起键盘（`keyboardDismissMode = .interactive`）。


### 45. 上拉加载历史消息时，如何保证列表不跳动？

**答案：**

```swift
func prependHistory(_ older: [ChatMessage]) {
    let oldContentHeight = collectionView.contentSize.height
    let oldOffsetY = collectionView.contentOffset.y

    UIView.performWithoutAnimation {
        messages.insert(contentsOf: older, at: 0)
        collectionView.reloadData()               // 或 performBatchUpdates 插入 section/item
        collectionView.layoutIfNeeded()           // 立即计算新的 contentSize（依赖高度已预先计算好）
        let delta = collectionView.contentSize.height - oldContentHeight
        collectionView.contentOffset.y = oldOffsetY + delta   // 保持用户看到的内容位置不变
    }
}
```
要点：高度必须提前算好（自适应高度在插入后变化会导致跳动）；在滚动减速中插入要避免与惯性冲突（可以等减速结束或者直接设置 offset）；倒置列表方案不需要这些处理。触发时机：距离顶部小于一定距离时预加载，而不是滚动到顶才加载。


### 46. 收到新消息时的滚动策略怎么设计？用户正在翻看历史消息时怎么办？

**答案：**

- 用户**在底部附近**（距离底部 < 一定阈值）：新消息到来自动平滑滚动到底部；
- 用户**正在查看历史**：不滚动，底部显示“N 条新消息 ↓”按钮，点击后滚动到底部；
- 自己发送的消息：总是滚动到底部；
- 批量到达时合并为一次插入 + 一次滚动（节流 100~200ms），避免连续动画卡顿；
- 进入会话时如果有大量未读：显示“N 条未读 ↑”，点击定位到第一条未读消息（需要能加载指定 seq 附近的消息）；
- 键盘弹起时保持底部消息可见。


### 47. 消息 cell 的高度计算与缓存怎么做？文本、表情、@、链接混排怎么预排版？

**答案：**

- **布局模型**：每条消息生成一个 `MessageLayout`（气泡 frame、文本布局、头像位置、时间标签是否显示、总高度），在**后台串行队列**计算，结果缓存（按 `clientMsgId` + 宽度 + 字号 + 语言方向作为 key）；cell 只负责按布局赋值。
- **文本混排**：解析表情码（`[微笑]` → 图片 attachment）、@ 高亮（点击属性）、链接识别（`NSDataDetector`，异步）、手机号/邮箱；生成 `NSAttributedString` 后用 TextKit/CoreText 计算尺寸；
- 缓存失效：屏幕旋转/iPad 分屏宽度变化、动态字体变化、语言方向变化、消息内容变化（撤回、编辑）；
- 超长文本折叠（“展开全文”）；
- 更极致：异步绘制文本（YYText / Texture 思路），减少主线程排版耗时。


### 48. 图片消息：发送前压缩、占位尺寸、缩略图/原图、下采样、GIF/WebP 分别怎么处理？

**答案：**

- **发送前**：读取 EXIF 方向并修正；按长边限制（如 1280 / 2048）和质量压缩；HEIC 转 JPEG（兼容 Android 与 Web）；保留“原图”选项；去除敏感 EXIF（GPS 位置）保护隐私；计算宽高用于占位；
- **占位尺寸**：消息体中携带宽高，接收方在下载前就能按比例计算气泡大小（限制最大/最小宽高，超长图裁剪显示），**避免图片加载后 cell 高度变化导致跳动**；
- **缩略图/原图**：列表显示服务端生成的缩略图（或 CDN 按尺寸裁剪）；点开预览时渐进加载原图；
- **下采样**：本地大图用 ImageIO 生成缩略图，避免完整解码（内存 = 宽 × 高 × 4）；
- **GIF/WebP/动图**：只在可见时播放、离屏暂停；限制帧缓存；大动图显示首帧；
- 下载与缓存：图片缓存库（Kingfisher/SDWebImage）+ 磁盘缓存上限 + 按会话清理；
- 弱网/蜂窝：可配置“仅 Wi-Fi 自动下载原图”。


### 49. 语音消息：录制、编码格式、时长限制、波形、播放管理、听筒/扬声器切换、来电中断怎么做？

**答案：**

- **录制**：`AVAudioRecorder`（或 `AVAudioEngine` 需要实时处理时）；设置 `AVAudioSession` category 为 `.playAndRecord`；请求麦克风权限；按住说话 + 上滑取消 + 松开发送；最短时长（例如 < 1 秒提示太短）与最长时长（如 60 秒，倒计时提醒）；
- **格式**：AAC（m4a，iOS 原生编解码、兼容性好）是常见选择；Opus 在低码率下音质更好、适合语音，但需要额外编解码库或确认系统支持情况；与 Android、Web 端统一格式；
- **波形**：录制时通过 `averagePower(forChannel:)` 采样音量生成波形数组，随消息发送（接收方无需解码即可显示）；
- **播放管理**：全局单例播放器，同一时间只播放一条；**连续播放**下一条未读语音；已播放状态本地记录（小红点）；
- **听筒/扬声器**：默认扬声器；开启距离传感器（`UIDevice.current.isProximityMonitoringEnabled = true`），靠近耳朵时切换到听筒（`overrideOutputAudioPort(.none)` 配合 `.voiceChat` 模式）；插入耳机/蓝牙时走对应设备；
- **中断**：监听 `AVAudioSession.interruptionNotification`（来电、闹钟、其他 App 播放音乐）暂停播放/结束录制；`routeChangeNotification`（拔出耳机时暂停）；播放结束后 `setActive(false, options: .notifyOthersOnDeactivation)` 恢复其他 App 的音乐；
- 与视频播放、音视频通话共用 AudioSession 时需要统一管理（这正是掌上大学 `HUAudioManager` 解决的问题）。


### 50. 表情面板与输入框：系统键盘与表情面板切换不跳动、输入框高度自适应、@ 人整体删除怎么实现？

**答案：**

- **键盘与面板切换不跳动**：
  1. 监听 `keyboardWillChangeFrameNotification`，用通知中的 `duration` 和 `curve` 做输入栏动画；
  2. 切换到表情面板时：先把输入栏底部约束设置为面板高度（与键盘高度一致），再 `resignFirstResponder`，让键盘收起动画与面板出现同步；
  3. 从面板切回键盘：`becomeFirstResponder`，在键盘出现的回调中隐藏面板；
  4. 或者使用 `textView.inputView = emojiPanel` 替换系统键盘（最简单，动画由系统处理，但面板高度受系统约束）；
  5. iOS 15+ 可以使用 `view.keyboardLayoutGuide` 简化布局。
- **输入框高度自适应**：`UITextView` 关闭滚动，根据 `sizeThatFits` 计算高度，限制最大行数（超过后开启滚动），高度变化时同步调整列表 inset 保持底部可见。
- **表情**：自定义表情以文本码（如 `[微笑]`）存储和传输，输入框中用 `NSTextAttachment` 显示图片；复制、删除时要作为一个整体；系统 emoji 直接是 Unicode 字符（注意字形簇长度）。
- **@ 人**：输入 `@` 弹出成员选择 → 插入“@昵称 ”并记录对应的 userId 与范围；删除时判断光标位于 @ 片段末尾则整段删除（在 `textView(_:shouldChangeTextIn:replacementText:)` 中处理）；编辑文本后同步调整其他 @ 片段的范围；发送时生成 mentions 数据。
- **草稿**：退出会话时保存草稿（包括 @ 信息），会话列表显示“[草稿]”。
- 其他：粘贴图片、快捷回复（引用）预览条、中文等输入法的 `markedTextRange`（未确定输入时不要做 @ 检测和字数统计）。


### 51. 文件上传下载：大文件分片、断点续传、后台下载、进度、完整性校验怎么做？

**答案：**

- **分片上传**：文件按固定大小（如 1~5MB）切片，初始化上传获得 uploadId → 并发上传分片（限制并发数）→ 合并；每个分片记录状态，失败只重传失败分片；
- **断点续传**：本地持久化上传任务（文件路径、uploadId、已完成分片），App 重启或网络恢复后继续；下载使用 HTTP `Range` 请求，或 `URLSessionDownloadTask` 的 `resumeData`；
- **后台传输**：`URLSessionConfiguration.background(withIdentifier:)`，App 挂起或被系统终止后由系统继续传输，完成后通过 `application(_:handleEventsForBackgroundURLSession:completionHandler:)` 唤醒；注意后台 session 只支持上传文件（不能用 data），且系统会根据电量和网络择机执行；
- **进度**：`Progress`/代理回调，节流更新 UI；
- **完整性**：上传前计算哈希（可用于秒传），下载后校验大小与哈希；
- **大文件读取**：用 `FileHandle` 分块读取，不要一次性加载进内存；
- **存储**：下载的文件放在 Application Support 或 Documents（用户希望保留），标记不备份到 iCloud；提供存储空间管理（按会话清理缓存）；
- **打开文件**：`UIDocumentInteractionController` / QuickLook 预览，分享到其他 App。


### 52. 图片视频预览器（点开大图、手势缩放、下滑关闭、转场动画）怎么实现？如何控制内存？

**答案：**

- 结构：全屏 `UIPageViewController` 或横向 CollectionView 翻页；每页一个 `UIScrollView`（缩放）+ `UIImageView`；视频页使用 `AVPlayerLayer`；
- 手势：双击放大/还原（以点击位置为中心 `zoom(to:animated:)`）；捏合缩放；**下滑关闭**：拖动时图片跟随手指并缩小、背景透明度渐变，超过阈值关闭，否则回弹；与 scrollView 的滚动冲突需要在未放大时才响应下滑手势；
- 转场：自定义 `UIViewControllerAnimatedTransitioning`，从聊天气泡中的缩略图 frame 放大到全屏（关闭时反向回到对应 cell，cell 可能已滚动出屏幕则淡出）；
- 加载：先显示已缓存的缩略图，再加载原图并显示进度；超大图下采样或分块加载（`CATiledLayer`）；
- **内存**：只保留当前页与前后各一页的原图，其余释放；GIF 离屏暂停；视频离开当前页暂停并释放播放器；收到内存警告时清理缓存；
- 其他：长按保存（相册权限、保存原图）、识别二维码、转发、定位到聊天位置。


### 53. Diffable Data Source 适合聊天页吗？有什么坑？

**答案：**

优点：以快照描述数据，**避免 `performBatchUpdates` 数据源与更新不一致导致的崩溃**；自动计算插入/删除动画；可以在后台线程构建快照。
坑：
1. **item 标识必须唯一且稳定**：用 `clientMsgId`（发送中与发送成功后保持不变），不能用可能变化的 serverMsgId；标识重复直接崩溃；
2. **内容变化不会自动刷新**：标识相同但内容改变（发送状态、撤回、已读）需要调用 `reconfigureItems`（iOS 15+）或 `reloadItems`；
3. 大量数据时 diff 计算有开销（数千条以上）：限制内存中的消息窗口，或者增量操作快照（`appendItems`、`insertItems(beforeItem:)`）而不是每次重建全量快照；
4. 插入历史时同样需要处理滚动位置（`apply` 后修正 offset，或使用倒置列表）；
5. 高频更新要节流合并。
结论：适合聊天页，但要设计好标识和更新方式。


---

## H. 架构、模块化与可测试性（职责 5、要求 8）


### 54. IM 核心（SDK 层）和 UI 层如何解耦？对外暴露什么样的接口？

**答案：**

- IM 核心作为独立模块（例如 `IMCore`，不依赖 UIKit），对外提供**服务接口 + 事件流 + 数据模型**：
```swift
public protocol IMClient: AnyObject {
    var connectionState: AsyncStream<ConnectionState> { get }
    func login(token: String) async throws
    func logout() async
    var messages: MessageService { get }
    var conversations: ConversationService { get }
}

public protocol MessageService {
    func send(_ draft: MessageDraft, to conversationId: String) -> AsyncStream<SendProgress>   // 发送进度与状态
    func recall(serverMsgId: String) async throws
    func markRead(conversationId: String, upTo seq: Int64) async
    func loadHistory(conversationId: String, before seq: Int64?, limit: Int) async throws -> [Message]
    func events(for conversationId: String) -> AsyncStream<MessageEvent>                      // 新消息、状态变化、撤回
}
```
- UI 层（IMKit）只依赖协议，通过 ViewModel 订阅事件、调用服务；
- 模型分层：核心层的 `Message`（存储/协议模型）→ UI 层的展示模型（布局、格式化文本），UI 不直接修改核心模型；
- 业务定制（自定义消息、会话扩展字段）通过插件注册，不修改核心；
- 好处：核心可以单独测试、可以替换 UI（SwiftUI 重写）、NSE 或其他 App 可以复用核心的一部分；也能在需要时替换底层实现（例如从第三方 SDK 迁移到自研）。


### 55. 如何设计“消息类型插件化”，新增一种消息类型不修改核心代码？

**答案：**

```swift
public protocol MessageContent: Codable {
    static var type: Int { get }               // 消息类型编号，与服务端约定
    var digest: String { get }                  // 会话列表摘要：“[位置]”
    var searchableText: String? { get }         // 全文搜索内容
}

public protocol MessageCellProvider {
    associatedtype Content: MessageContent
    static var reuseIdentifier: String { get }
    static func layout(for content: Content, context: LayoutContext) -> MessageLayout   // 后台计算布局
    static func configure(cell: UICollectionViewCell, content: Content, layout: MessageLayout)
}

final class MessageRegistry {
    private var decoders: [Int: (Data) throws -> any MessageContent] = [:]
    func register<C: MessageContent>(_ type: C.Type) {
        decoders[C.type] = { try ProtobufOrJSONDecoder().decode(C.self, from: $0) }
    }
    func decode(type: Int, data: Data) -> any MessageContent {
        (try? decoders[type]?(data)) ?? UnsupportedContent(type: type)   // 未知类型：显示“请升级查看”
    }
}
```
新增一种消息（例如“位置”“红包”“礼物”）：定义 Content + CellProvider → 注册，核心的收发、存储、同步逻辑不变。服务端新增的类型，旧版本客户端显示兜底 cell。


### 56. IM 核心的线程模型怎么设计？网络、数据库、回调分别在哪个线程？用 Swift Concurrency 的话怎么设计？

**答案：**

| 工作 | 线程 / 隔离 |
|---|---|
| 网络读写（socket 回调） | 连接层专用串行队列（或 Network.framework 的队列） |
| 协议编解码、消息去重、状态机、ACK 匹配 | IM 核心串行队列（保证状态修改有序、不需要到处加锁） |
| 数据库写 | 单独的写串行队列（事务批量） |
| 数据库读 | 读连接池（并发） |
| 布局计算、富文本排版 | 后台布局队列 |
| UI 更新 | 主线程（批量、节流） |
| 媒体压缩、上传下载 | 独立的 OperationQueue（限制并发） |

Swift Concurrency 版本：
```swift
actor MessageEngine {                                   // 核心状态（发送队列、pending ACK、seq 位点）由 actor 隔离
    private var pendingAcks: [String: PendingMessage] = [:]
    private let store: MessageStore                     // 内部使用 GRDB DatabasePool
    private let connection: ConnectionManager

    func send(_ msg: OutgoingMessage) async throws {
        try await store.insert(msg, status: .pending)   // 先落库
        pendingAcks[msg.clientMsgId] = PendingMessage(msg)
        try await connection.write(msg.encoded())
    }
    func handleAck(_ ack: Ack) async {
        guard pendingAcks.removeValue(forKey: ack.clientMsgId) != nil else { return }   // 重复 ACK 忽略
        await store.markSent(ack)
    }
}
@MainActor final class ChatViewModel { /* 订阅事件，批量刷新 UI */ }
```
注意 actor 重入：`await` 之后状态可能已变化（例如 ACK 在落库完成前到达），状态检查要放在 await 之后重新判断；避免在 actor 中执行阻塞操作。


### 57. 如何给 IM 核心链路写单元测试？（例如重连、ACK 超时、seq 补拉）

**答案：**

可测试性前提：**依赖注入**（连接、存储、时钟、随机数、网络状态都通过协议注入）。
```swift
protocol Clock { func now() -> Date; func sleep(_ seconds: TimeInterval) async throws }
final class TestClock: Clock {                 // 可控时钟：测试中“快进”时间，不用真的等待
    var current = Date(timeIntervalSince1970: 0)
    func now() -> Date { current }
    func sleep(_ seconds: TimeInterval) async throws { current += seconds }
}

final class MockConnection: ConnectionProtocol {
    var sentFrames: [Frame] = []
    var onWrite: ((Frame) -> Void)?
    func write(_ frame: Frame) async throws { sentFrames.append(frame); onWrite?(frame) }
    func simulateReceive(_ frame: Frame) { /* 回调给引擎 */ }
    func simulateDisconnect() { }
}
```
测试用例示例（Swift Testing）：
- 协议编解码：半包、粘包、超长包、未知 cmd；
- 发送状态机：发送后未收到 ACK，时钟前进 15 秒 → 自动重试且 clientMsgId 相同；重试 3 次后状态为 failed；
- 重复 ACK、乱序 ACK 不会导致状态错误；
- seq 空洞：本地 maxSeq=10，收到 seq=13 → 发出补拉 11..<13 请求；补拉返回后按顺序入库、去重；
- 重连：断开后按 1、2、4 秒退避重试；网络恢复事件触发立即重连并重置退避；被踢下线不重连；
- 未读数：收到他人消息 +1、自己消息不变、撤回 @我 的消息后 @计数回退；
- 数据库：迁移脚本在旧版本数据上执行正确（使用内存数据库 + 旧版本 fixture）。
另外可以做**集成测试**：本地启动一个简易 WebSocket 服务端（或使用录制的交互脚本）跑完整的登录—同步—收发流程。


---

## I. 性能与稳定性（职责 6、要求 5、7）


### 58. IM App 的启动优化重点是什么？如何让会话列表“秒开”？

**答案：**

- 启动路径精简：只初始化崩溃监控、日志、存储、IM 核心（不等待连接成功）；Firebase Analytics、广告等延迟；
- **会话列表先读本地数据库**（首屏 20 条，异步查询，结果可以提前在启动任务中准备）立即展示，同时后台建连与同步，同步完成后局部刷新；
- 头像、昵称使用本地缓存，缺失的批量请求；
- 数据库打开和迁移不阻塞主线程（大迁移显示进度或延迟执行）；
- 首屏不创建聊天页相关的重对象（表情资源、播放器）；
- 度量：冷启动到会话列表首帧、到“连接成功”、到“同步完成”三个时间点分别打点。


### 59. 聊天页内存怎么控制？几万条消息的会话怎么办？

**答案：**

- **消息窗口化**：内存中只保留当前可见区域附近的若干条（例如 200 条）的模型与布局，滚动时从数据库分页加载、远离的释放；数据库查询使用 seq 游标分页；
- 布局缓存有上限（LRU）；
- 图片：列表只加载缩略图并下采样；图片缓存设置内存上限；离屏 GIF 暂停并释放帧；
- 视频：列表中只显示首帧，播放器单例复用；
- 离开聊天页释放大资源；
- 监控：进入大会话前后的内存峰值、OOM 率按页面归因。


### 60. 聊天页滑动卡顿，你会用什么工具、按什么步骤定位？

**答案：**

1. 用 **Instruments → Animation Hitches** 确认是 Commit Hitch（主线程）还是 Render Hitch（GPU）；
2. **Time Profiler**（主线程、Invert Call Tree、隐藏系统库）找热点：常见是富文本排版、`boundingRect` 计算、图片解码、`NSDataDetector` 同步识别、Auto Layout、cell 中创建 DateFormatter、同步读数据库；
3. 模拟器 **Color Blended Layers / Off-screen Rendered** 检查气泡圆角、阴影、透明混合；
4. 线上：卡顿监控（RunLoop 或 MetricKit/Sentry App Hang）按页面聚合堆栈；
5. 优化：后台预排版 + 高度缓存、图片后台解码下采样、气泡使用预渲染的可拉伸图片（`resizableImage`）或 `CAShapeLayer` 避免离屏渲染、减少视图层级、批量刷新；
6. 用同样的指标验证（Hitch Time Ratio 降到 5ms/s 以下）。


### 61. IM 常见的崩溃类型有哪些？多线程导致的崩溃怎么定位？

**答案：**

常见类型：
- `NSInternalInconsistencyException`：列表批量更新时数据源与操作不一致（多个来源同时刷新）；
- 多线程访问同一个消息数组/字典（数据竞争），随机崩溃在 `objc_release`、Swift 集合的内部函数；
- 野指针：delegate/回调中访问已释放的 cell 或 ViewController；
- 字符串范围越界：@、表情、链接高亮的 NSRange 计算错误（emoji UTF-16 问题）；
- 数据库并发访问导致的崩溃或锁超时；
- 音频会话/相机状态异常；
- 解析服务端异常数据（强制解包、类型转换）；
- NSE 内存超限被系统杀掉（不会有普通崩溃日志）。
多线程崩溃定位：Debug 下开启 **Thread Sanitizer**；关键数据结构加 `dispatchPrecondition(condition: .onQueue(queue))` 断言；审查“谁在什么线程修改数据源”；把 UI 数据源修改统一收敛到主线程、核心状态收敛到单一串行队列/actor；Swift 6 严格并发检查可以把大部分数据竞争变成编译错误。


### 62. IM App 的耗电和流量怎么优化？

**答案：**

耗电：
- 前台心跳间隔合理（智能心跳），后台不维持连接；
- 批量处理与批量上报，减少 CPU 与射频唤醒；
- 语音/视频播放结束及时释放音频会话；距离传感器只在播放语音时开启；
- 位置共享类功能控制定位精度与频率；
- 页面不可见时暂停动画与 GIF。
流量（海外用户对流量敏感，部分地区流量昂贵）：
- Protobuf + 压缩；增量同步而不是全量拉取；
- 媒体自动下载策略：蜂窝网络 / `isConstrained`（低数据模式）/ `isExpensive` 下只下载缩略图，提供“仅 Wi-Fi 自动下载”设置；
- 图片按显示尺寸从 CDN 获取；视频不自动预加载；
- 头像等资源使用 HTTP 缓存（ETag）；
- 设置中提供流量统计与“节省流量模式”。


### 63. 海外 App 为什么更关注包体积？你会怎么做？

**答案：**

为什么更敏感：新兴市场（东南亚、南美、中东、非洲）用户的设备存储小、网络差、流量贵，包越大下载转化率越低；蜂窝网络下大包下载需要确认。
做法：
- 删除无用资源与代码；图片压缩与 Asset Catalog；
- 表情包、贴纸、滤镜、多语言大资源（例如各语言的语音包）**按需下载**；
- 控制三方 SDK 数量（每个海外 SDK——广告、归因、统计——都会增加体积）；
- 编译选项：`-Osize`、Dead Code Stripping、Strip Symbols；
- 定期检查 App Store Connect 的各机型下载大小，CI 设置体积卡口。
（详见《07-性能优化/01-包体积优化》。）


### 64. 讲一次你用 Instruments 定位问题的完整过程。

**答案：**

“在一个群聊页面快速滑动时明显掉帧。先用 Animation Hitches 录制，发现主要是 Commit Hitch；切到 Time Profiler，主线程中 `NSAttributedString boundingRect` 和 `NSDataDetector matches` 占了大头，原因是 cell 配置时同步做链接识别和高度计算。改为数据入库后在后台串行队列做预排版并缓存布局，cell 只赋值；再用 Allocations 发现 GIF 表情在离屏后仍在解码帧，改为离屏暂停。优化后同一场景 Hitch Ratio 从约 xx ms/s 降到 5 ms/s 以下，并在卡顿监控中该页面的卡顿次数明显下降。”


---

## J. 国际化与兼容性（职责 7）


### 65. 多语言方案怎么做？复数、占位符顺序、App 内切换语言怎么处理？

**答案：**

- **String Catalog（.xcstrings，Xcode 15+）**：集中管理所有语言，Xcode 自动提取代码中的字符串，显示翻译状态；支持**复数变体**和**设备变体**；
```swift
// 代码中直接使用字面量，由 String Catalog 管理翻译
Text("\(count) new messages")                       // SwiftUI
label.text = String(localized: "\(count) new messages")   // UIKit
// 在 String Catalog 中为 count 配置复数规则：
//   英语：one → "%lld new message"，other → "%lld new messages"
//   阿拉伯语有 zero/one/two/few/many/other 六种形式，俄语有 one/few/many/other
```
- **占位符顺序**：不同语言语序不同，使用带位置的占位符（`%1$@ 邀请了 %2$@`），不要拼接字符串；
- **格式化**：数字、货币、日期、单位使用 `Locale` 感知的格式化（`formatted()`、`NumberFormatter`、`MeasurementFormatter`），不要手写“,”分隔符；
- **App 内切换语言**：iOS 13+ 系统设置中支持为单个 App 选择语言（在 Info.plist 声明支持的语言后，引导用户跳转 `UIApplication.openSettingsURLString`）——这是苹果推荐方式；如果产品要求 App 内即时切换，需要自己加载对应语言的 bundle 并重建界面（维护成本高、系统组件仍显示系统语言）；
- **服务端文案**：推送（`loc-key`/`loc-args` 由客户端本地化，或服务端按用户语言下发）、系统消息（下发模板 + 参数，由客户端本地化）；
- **测试**：Scheme 中的 Double-Length Pseudolanguage（检查截断）、Accented Pseudolanguage；截图自动化覆盖主要语言；
- 翻译流程：导出 XLIFF / 接入翻译平台，CI 检查缺失翻译。


### 66. 如何支持阿拉伯语等 RTL 语言？聊天气泡、输入框、图片、手势要注意什么？

**答案：**

- **布局**：使用 `leading`/`trailing` 而不是 `left`/`right` 约束（SnapKit 的 `leading`/`trailing`），系统会在 RTL 下自动镜像；手写 frame 的布局需要根据 `effectiveUserInterfaceLayoutDirection` 计算；
- **聊天气泡**：LTR 中“自己在右、对方在左”，RTL 中应该镜像为“自己在左、对方在右”（遵循系统方向）；气泡尖角图片需要翻转（`imageFlippedForRightToLeftLayoutDirection()`）；
- **文本**：`NSTextAlignment.natural`；混合方向文本（阿拉伯语中夹英文、数字、@用户名）要注意双向算法，必要时插入 Unicode 方向标记（LRM/RLM、FSI/PDI 隔离）；输入框根据输入内容的语言自动调整方向；
- **图标**：有方向含义的图标（返回箭头、发送按钮、进度方向）需要镜像，无方向含义的（播放、搜索）不镜像；SF Symbols 会自动处理大部分；
- **手势**：侧滑返回方向、左滑删除会话、横向翻页顺序在 RTL 下相反；
- **CollectionView 自定义布局**：`flipsHorizontallyInOppositeLayoutDirection` 返回 true；
- **语音波形、进度条**：方向跟随布局；
- **测试**：Scheme 中选择 Right-to-Left Pseudolanguage，或把 App 语言设置为阿拉伯语；
- 数字：阿拉伯语地区可能使用阿拉伯-印度数字，格式化时使用 Locale。


### 67. 多时区下消息时间怎么存、怎么显示？客户端时钟不准怎么办？

**答案：**

- **存储**：所有时间以服务端生成的 **UTC 毫秒时间戳**存储和传输，不存本地格式化后的字符串，不使用客户端本地时间作为消息时间；
- **显示**：根据用户当前时区与 Locale 格式化：今天显示“14:30”（遵循 12/24 小时制设置）、昨天显示“昨天”、一周内显示星期、更早显示日期；使用 `DateFormatter.setLocalizedDateFormatFromTemplate("MMMd jm")`、`Date.FormatStyle`、`RelativeDateTimeFormatter`，不要写死格式；
- **消息时间分组**：相邻消息间隔超过 5 分钟显示时间标签，按用户本地时区计算“是否同一天”；
- **时区变化**：监听 `NSSystemTimeZoneDidChange` / `significantTimeChangeNotification`（跨时区旅行、午夜跨天）刷新时间显示；
- **客户端时钟不准**：登录时服务端返回服务器时间，计算偏移 `offset = serverTime - localTime`（考虑 RTT 取中值），本地需要“当前时间”的地方使用校准后的时间：发送中消息的临时排序、撤回时间限制判断、token/签名的时间戳、“刚刚”的相对时间显示。用户手动修改系统时间不会导致消息乱序；
- **日历**：部分地区使用非公历（伊斯兰历、佛历），使用 `Calendar.current` 而不是假设公历；一周起始日不同。


### 68. 多机型、多系统版本兼容怎么做？最低支持版本如何决策？

**答案：**

- **最低版本决策**：参考 App Store Connect 与埋点中用户的系统版本分布（Apple 公布的系统版本占比），权衡新 API 带来的开发效率（例如 iOS 15 的 `UIButton.Configuration`、iOS 16 的 `UIHostingConfiguration`、iOS 17 的 `@Observable`）与用户覆盖；海外新兴市场旧设备比例可能更高，决策前看数据；
- **API 可用性**：`if #available` / `@available` 分支，封装兼容层，避免散落在业务代码中；
- **机型**：不同屏幕尺寸（SE 小屏、Pro Max、iPad 分屏与台前调度）、刘海/灵动岛安全区、低内存机型（降级动画与缓存）；使用 Auto Layout 与 size class；
- **性能分级**：根据设备内存/芯片分级，低端机关闭部分动效、降低图片质量、减少预加载；
- **测试矩阵**：最低版本 + 主流版本 + 最新 beta；小屏 + 大屏 + iPad；云真机补充覆盖；每年 WWDC 后用 beta 系统回归（例如 iOS 26 Liquid Glass 的适配）；
- **崩溃与卡顿按系统版本/机型聚合**，发现特定版本问题。


### 69. 多渠道 / 多地区上架要注意什么？（App Store 地区、审核、测试分发）

**答案：**

- **App Store 地区**：可以按国家/地区选择上架；不同地区的定价、税务、内容分级、法律要求不同（例如某些地区对社交、约会类应用有额外审核或需要资质）；
- **本地化元数据**：App 名称、描述、截图、关键词按语言提供；
- **审核**：社交/UGC 应用必须提供举报、屏蔽用户、内容过滤、用户协议（审核指南 1.2），并支持应用内删除账号；
- **分发测试**：TestFlight 内部/外部测试（外部测试可以按地区邀请海外测试用户）；
- **分阶段发布**：按比例放量，观察各地区崩溃与核心指标；
- **多渠道**：iOS 主要是 App Store；欧盟地区因《数字市场法案》（DMA）允许替代应用市场分发（按苹果在欧盟的相关政策执行），如有需要需评估；
- **归因与渠道统计**：使用 SKAdNetwork / AdAttributionKit 与第三方归因 SDK，注意 ATT 授权；
- **地区化功能开关**：通过配置中心按国家开关功能（合规差异）。


---

## K. 可观测性（职责 8、要求 7）


### 70. IM 客户端应该监控哪些核心指标？

**答案：**

| 类别 | 指标 |
|---|---|
| 连接 | 建连成功率、建连耗时（调度/DNS/TCP/TLS/登录各阶段 P50/P90）、在线时长占比、断线次数/小时、重连耗时、心跳超时率 |
| 发送 | 消息发送成功率、ACK 耗时分布、重试率、最终失败率（按失败原因）、媒体上传成功率与耗时 |
| 接收 | 端到端送达耗时（发送端时间 → 接收端入库时间，基于服务端时间校准）、同步耗时、空洞补拉次数 |
| 推送 | 推送到达率（NSE 统计）、推送点击率、token 失效率 |
| 体验 | 会话列表首屏耗时、聊天页打开耗时、聊天页卡顿率、图片加载耗时与失败率 |
| 稳定性 | 崩溃率、OOM 率、NSE 崩溃/超时率、数据库错误率 |

所有指标支持按**国家/地区、网络类型、运营商、是否代理/VPN、App 版本、系统版本、机型**切分。


### 71. 如何追踪“一条消息从 A 发出到 B 收到”的全链路？

**答案：**

- 每条消息从创建开始携带 **traceId**（可以直接使用 clientMsgId 或另外生成），在客户端本地日志记录关键节点：创建 → 入库 → 上传开始/结束 → 入发送队列 → 写 socket → 收到 ACK；
- 发送时 traceId 放入协议头，服务端网关、消息服务、存储、推送服务在日志中记录同一个 traceId，以及各自的处理时间；
- 接收端记录：收到推送/同步 → 解析 → 入库 → 展示 → 已读上报；
- 通过 traceId 在日志平台串联一条消息的完整时间线，定位慢在哪一段、丢在哪一段；
- 客户端节点时间使用校准后的服务端时间，便于跨端对齐；
- 对全量消息只做采样上报（例如 1%），用户反馈问题时通过日志回捞获取完整数据；
- 与 Sentry 等平台的分布式追踪结合（掌上大学 Sentry 升级中的 `SentryTraceIdManager` 就是同样的思路）。


### 72. 客户端日志系统怎么设计？如何按用户回捞日志？

**答案：**

- **高性能写入**：mmap 映射缓冲区（写日志 = 写内存，崩溃不丢失）、流式压缩、加密（参考腾讯 Mars xlog）；
- **异步**：日志格式化与写入在后台串行队列，避免阻塞主线程；
- **分级与模块**：debug/info/warn/error + 模块标签（connection、message、sync、push、db、ui）；
- **结构化字段**：时间（本地 + 校准服务端时间）、线程、traceId、会话 ID、网络类型；
- **脱敏**：不记录消息正文、token、手机号，只记录 ID 与长度；
- **文件管理**：按天滚动、总容量上限（如 100MB）、过期删除；
- **回捞**：服务端通过配置或长连接指令下发“上传某用户某时间段的日志”，客户端在 Wi-Fi 或用户同意时压缩上传；也可以在“意见反馈”入口让用户主动上传；
- **NSE 日志**：写入 App Group 容器，主 App 统一上传；
- 合规：隐私政策中说明日志收集，日志保存期限。


### 73. Firebase Crashlytics、Analytics、Performance 与自研 / Sentry 怎么选？dSYM 怎么管理？

**答案：**

| | Firebase（Crashlytics / Analytics / Performance） | Sentry | 自研 |
|---|---|---|---|
| 接入成本 | 低，免费额度大 | 中（SaaS 或自建） | 高 |
| 能力 | 崩溃聚合、非致命错误、自定义日志与 key；Analytics 事件漏斗；Performance 网络与自定义 trace | 崩溃、错误、Breadcrumb、性能追踪、分布式追踪、App Hang、Session Replay 等 | 完全定制（IM 专属指标、日志回捞） |
| 数据 | 在 Google，受 GDPR 同意限制 | SaaS 或自建（数据可控） | 自有 |
| 适合 | 海外 App 快速建立基础监控 | 需要更强的错误上下文与服务端联动 | IM 核心链路指标、日志 |

实践：**崩溃用 Crashlytics 或 Sentry 二选一为主**（避免多个崩溃 SDK 冲突，见《08-稳定性与APM》）；IM 核心指标与日志回捞自研；Analytics 用于产品数据。
dSYM：CI 打包后自动上传（Crashlytics 使用 `upload-symbols` 脚本 / Run Script，Sentry 使用 `sentry-cli debug-files upload`）；归档每个版本的 dSYM；监控平台的“缺失 dSYM”告警；三方动态库的 dSYM 一并上传。


---

## L. iOS 基础（要求 2）


### 74. GCD 和 Operation 在 IM 场景各自适合做什么？

**答案：**

- **GCD**：轻量，适合核心状态串行队列、socket 回调队列、数据库写队列、延迟任务（ACK 超时使用 `DispatchSourceTimer` 或 `asyncAfter`）、`DispatchGroup` 等待多个任务。
- **OperationQueue**：适合需要**依赖、取消、最大并发数、优先级**的任务：媒体上传/下载队列（限制并发 3~5 个、取消某条消息的上传、上传完成后再执行发送 Operation 的依赖关系）、图片压缩队列。
- 自定义异步 Operation 需要正确管理 `isExecuting`/`isFinished` 的 KVO（见《03-多线程与并发》）。
- 新代码中也可以用 Swift Concurrency 的 TaskGroup + 并发限制 + Task 取消实现同样的效果。


### 75. 长连接的读写应该放在常驻线程（RunLoop）上，还是 GCD / Network.framework？为什么？

**答案：**

- 早期基于 `NSStream`/`CFSocket` 的实现需要把 stream 调度到一个**有 RunLoop 的常驻线程**（AFNetworking 2.x、早期 CocoaAsyncSocket 的 RunLoop 版本），因为这些 API 通过 RunLoop Source 回调。
- 现代方案：`URLSessionWebSocketTask`（回调在 delegate queue）、`Network.framework`（`NWConnection.start(queue:)` 指定 GCD 队列回调）、`CocoaAsyncSocket` 的 GCD 版本（GCDAsyncSocket），**不需要维护常驻线程**，由 GCD 串行队列保证回调顺序，更简单、不占用固定线程。
- 推荐：Network.framework 或 URLSession + 串行队列；需要理解 RunLoop 的原因是维护老代码、以及理解“为什么子线程中 NSTimer/performSelector:afterDelay: 不工作”这类问题（心跳定时器不要依赖子线程 RunLoop，改用 `DispatchSourceTimer`）。


### 76. CocoaPods 与 SPM 如何选择？海外 SDK（Firebase 等）集成有什么注意点？

**答案：**

- **趋势**：CocoaPods Trunk 已宣布在 2026 年底转为只读，新项目优先 **SPM**；存量项目逐步迁移（见《10-工程效能与测试》）。
- **Firebase**：官方推荐 SPM 集成，按需添加产品（Crashlytics、Messaging、Analytics、RemoteConfig），不要全部引入以免增加体积；`GoogleService-Info.plist` 按环境区分（Debug/Release 不同项目）；Crashlytics 需要在 Build Phases 中配置 dSYM 上传脚本；注意 method swizzling 与其他 SDK 的冲突。
- **其他海外 SDK**（Facebook/Google 登录、AppsFlyer/Adjust 归因、AdMob）：检查隐私清单与签名要求、ATT 依赖、是否在同意前初始化（GDPR）、包体积、是否提供 XCFramework 与 arm64 模拟器切片、是否 swizzle AppDelegate。
- 统一在一个“第三方服务封装层”中初始化与调用，业务不直接依赖 SDK，便于替换与合规开关。


---

## M. 海外合规与协作（要求 9、职责 9）


### 77. 海外社交 App 需要关注哪些隐私合规？（GDPR、ATT、隐私清单、账号删除、未成年人）

**答案：**

| 要求 | 要点 |
|---|---|
| **GDPR**（欧盟）/ UK GDPR | 合法依据与明确同意（分析、广告类数据需要同意，未同意前不初始化相关 SDK）；数据最小化；用户权利：访问、导出、更正、删除；数据跨境传输合规；隐私政策；数据泄露通知；儿童数据特殊保护 |
| **CCPA / CPRA**（加州） | 告知收集的数据类别、“不出售/共享我的个人信息”选项 |
| **ATT**（iOS 14.5+） | 跨 App 跟踪或获取 IDFA 前必须请求授权；未授权不得用其他手段跟踪 |
| **Privacy Manifest** | App 与三方 SDK 声明收集的数据类型、Required Reason API 原因；隐私营养标签如实填写 |
| **账号删除** | 支持创建账号的 App 必须提供应用内删除账号入口（审核指南 5.1.1(v)） |
| **未成年人** | COPPA（美国，13 岁以下）、各国年龄限制；社交产品通常需要年龄门槛与家长同意 |
| **UGC 审核要求** | 举报、屏蔽用户、内容过滤、用户协议（审核指南 1.2） |
| **数据本地化** | 部分国家要求数据存储在境内，影响服务端部署与客户端接入点 |
| **加密出口合规** | 使用加密需要在 App Store Connect 中如实声明（`ITSAppUsesNonExemptEncryption`） |

客户端要做的：同意管理（Consent Management）组件、SDK 延迟初始化、设置中的隐私选项、数据导出与删除入口、日志与埋点脱敏。


### 78. 社交产品的内容安全与风控，客户端能配合做什么？

**答案：**

- **举报与屏蔽**：消息长按举报（附带上下文消息 ID）、屏蔽用户后本地不再展示其消息与会话；
- **风险提示**：服务端下发“对方可能是诈骗账号”“请勿轻易转账/透露个人信息”等提示消息，客户端以系统提示样式展示；陌生人消息折叠到“消息请求”；
- **内容过滤**：发送前本地轻量敏感词提示（最终以服务端审核为准）；图片发送后服务端审核不通过时，客户端替换为“内容违规已被屏蔽”；
- **链接安全**：点击外部链接前检查（服务端安全扫描结果）、显示跳转确认；
- **设备与环境信息**：在合规前提下上报设备指纹、越狱/模拟器/重签名检测结果、异常行为（短时间大量发消息、批量加好友）供风控模型使用；
- **频率限制**：客户端对发送频率做基础限制并处理服务端限流错误码；
- **端到端加密场景**：服务端看不到内容，需要依赖用户举报（附带被举报消息的内容由举报人上传）；
- 与风控、安全团队约定错误码与处理 UI，避免“静默失败”。


### 79. 客户端与服务端的 IM 协议如何演进和灰度，保证新旧版本兼容？

**答案：**

- **协议兼容原则**：Protobuf 只增不改（新增字段、新增枚举值、新增 cmd），客户端对未知字段/枚举/cmd/消息类型有兜底；删除字段时保留编号（`reserved`）；
- **能力协商**：登录时客户端上报协议版本与支持的能力列表（例如支持“消息编辑”“表情回应”），服务端据此决定下发的消息形式（对不支持的旧客户端下发降级文本“xxx 编辑了一条消息”）；
- **功能开关**：新功能由服务端配置按版本、地区、用户比例开启；
- **双写与回滚**：服务端新旧格式并存一段时间；客户端新逻辑可以通过开关回退；
- **强制升级**：安全或协议不兼容时，通过配置提示或强制升级（慎用）；
- **联调与契约**：协议文件（.proto）放在共享仓库，CI 生成各端代码，变更需要评审；
- **发布**：客户端分阶段发布 + 服务端灰度，观察核心指标（送达率、崩溃率）后放量；
- **Android/iOS 对齐**：同一协议、同一套状态机文档与测试用例，避免两端行为不一致（例如未读数计算规则）。


---

## N. 项目深挖与动机


### 80. 你们项目用的是腾讯 IM SDK，没有自研链路，你怎么证明能胜任这个岗位？

**答案：**

“我在掌上大学负责的 IM 是基于腾讯 IM SDK 和源码化的 TUIKit 做深度定制的，所以长连接、ACK、seq 这些底层由 SDK 实现。但在这个过程中，我需要处理的问题都绕不开这些机制：比如自定义业务消息卡片的收发与兼容、会话列表与业务数据联动、IM 错误的监控——我们在 Sentry 升级里专门为 IM 错误做了用户白名单和独立限流，Swift 与 OC 模块统一日志入口，就是为了定位弱网和同步问题。为了补齐自研链路的经验，我自己实现了一个 IM Demo（GitHub 链接）：WebSocket 长连接、Protobuf 协议、持久化发送队列与 ACK 重试、基于 seq 的空洞补拉、GRDB 存储和倒置聊天列表，并写了状态机和重连的单元测试。另外我读过 Mars 的智能心跳与 OpenIM 的同步实现。我可以现场把消息发送与同步的时序画出来。再加上我在大型工程架构、稳定性和性能方面的经验，可以帮助 IM 模块在可维护性和可观测性上更进一步。”
（Demo 与阅读经历请以实际完成情况为准。）


### 81. 讲一个你处理过的 IM 相关线上问题。

**答案：**

- **现象**：例如“部分用户反馈群聊中的 @ 高亮错位，偶发崩溃”/“弱网用户消息重复”/“IM 错误日志把 Sentry 配额打满，真正的问题看不到”。
- **定位**：日志 / Sentry 聚合 → 发现集中在包含 emoji 的消息 / 特定网络 / 特定版本 → 复现 → 根因（NSRange 按 Character 计算 / ACK 超时后未用同一 clientMsgId 重试 / 服务端异常时 IM 错误洪峰）。
- **解决**：修复 + 兜底（范围校验）/ 去重 / 按类型限流 + 白名单 + Breadcrumb 保留现场。
- **结果与沉淀**：崩溃消失、配额恢复、问题定位时间缩短；把规则写进代码规范和 AI Review 检查项。
挑一个你真实经历过的讲，准备好被追问每个细节。


### 82. 你有 13 年经验，为什么考虑这个“高级工程师”岗位？你能给团队带来什么？

**答案：**

“我看重的是这个岗位的业务方向：海外社交 IM 对消息链路、弱网体验和性能的要求非常高，是一个可以把技术做深的领域，也和我在社区、IM、稳定性上的经历契合。经验年限对我来说不是负担：我愿意在一线写核心代码，同时能带来一些团队可能需要的东西——大型工程的模块化治理经验、稳定性和可观测性体系、以及用 AI 工具提升研发效率的实践。我也想了解这个岗位在团队中的定位，比如 IM 模块是否需要一个负责人来推动架构演进，这样我可以更好地判断我能发挥的价值。”
要点：真诚、聚焦业务与技术兴趣，不贬低前公司；主动澄清级别与期望，避免面试官默认“你会嫌岗位低”。


---

## 三、延伸建议

### 3.1 最优先：做一个“小而完整”的 IM Demo（2~3 周）
这是弥补“没有自研链路”的最有效方式，面试时可以直接讲设计并展示代码。

| 模块 | 建议实现 | 对应题目 |
|---|---|---|
| 服务端 | 用 Go / Node.js 写一个最小服务：WebSocket 接入、登录鉴权、消息落库、会话 seq、ACK、按 seq 拉取 | 1–11 |
| 连接层 | `URLSessionWebSocketTask` 或 `NWConnection`；心跳、指数退避 + 抖动重连、`NWPathMonitor` 监听网络切换 | 4–6、35–36 |
| 协议 | Protobuf（SwiftProtobuf）+ 自定义包头；请求 ID 匹配响应 | 3 |
| 消息层 | 发送队列（持久化到 DB）、状态机、ACK 超时重试、clientMsgId 去重、seq 空洞补拉 | 7–13 |
| 存储 | GRDB（或 WCDB）：消息表、会话表、FTS5 搜索、WAL | 21–25 |
| UI | 倒置 CollectionView、历史加载不跳动、文本/图片/语音三种消息 cell、表情面板 | 44–50 |
| 测试 | 协议编解码、状态机、seq 补拉、重连退避的单测（注入 Clock、Mock Socket） | 57 |
| 可观测 | 连接成功率、建连耗时、消息端到端耗时打点，traceId 串联 | 70–71 |

放在个人 GitHub（不要包含公司代码），README 画出分层架构图与消息时序图。

### 3.2 阅读开源实现（按优先级）

| 项目 | 看什么 |
|---|---|
| **Tencent Mars** | STN 长连接模块（智能心跳、多地址竞速建连、网络切换处理）、xlog 日志 |
| **OpenIM iOS SDK / Server** | 基于 seq 的消息同步、会话与未读数的完整开源实现，最贴近这个 JD |
| **Signal-iOS** | GRDB 数据库设计、消息发送队列（MessageSender）、端到端加密、Notification Service Extension |
| **Telegram-iOS** | MTProto 协议、Postbox 存储、Texture（AsyncDisplayKit）聊天列表性能 |
| **WCDB** | 数据库损坏修复、加密、多线程 |

阅读方式：带着第二部分的题目去找答案，每个项目整理一页笔记。

### 3.3 补海外生态
1. **Firebase**：Crashlytics（dSYM 上传）、Cloud Messaging（与 APNs 的关系、token 刷新）、Remote Config、Analytics 的同意模式。自己在 Demo 中接一遍。
2. **APNs**：p8 Token 认证、sandbox/production、Notification Service Extension + App Group 共享数据库、通知分组（threadIdentifier）、通信通知（Communication Notification，显示发送者头像）。
3. **国际化**：String Catalog（.xcstrings）、复数、`Locale`/`Calendar`/`TimeZone`、`RelativeDateTimeFormatter`；在 Scheme 中用 **Right-to-Left Pseudolanguage** 与 **Double-Length Pseudolanguage** 检查布局。
4. **海外网络测试**：Network Link Conditioner（高延迟 / 丢包 / 3G）、Mac 共享 NAT64 网络测试 IPv6-only、开启 VPN / 系统代理测试长连接、iCloud Private Relay 下的表现。
5. **合规**：GDPR（数据导出、删除、同意管理）、ATT、隐私清单、App Store 应用内删除账号要求、面向未成年人的要求。

### 3.4 准备 5 个“能讲 5 分钟”的故事（STAR）

| 故事 | 来源 | 对应 JD |
|---|---|---|
| TUIKit 源码化与深度定制：自定义消息卡片、会话与业务联动、升级合并策略 | 掌上大学 IM | 职责 1、4、5 |
| IM 错误的可观测治理：Sentry 白名单、网络与 IM 错误独立限流、Breadcrumb、TraceId | Sentry 升级 | 职责 8 |
| 聊天 / 列表性能：预排版、高度缓存、批量合并刷新、图片下采样 | 商城瀑布流 / IM | 职责 4、6 |
| 音频会话冲突：语音消息、通话、短视频、播放器统一管理 | HUAudioManager | 职责 4 |
| 大型工程的模块化治理：HUTools 整库下线 | 组件库治理 | 职责 5 |

每个故事都准备“遇到的最大困难”和“量化结果”（没有数据就讲具体案例，不要编造）。

### 3.5 两周冲刺计划

| 天数 | 内容 |
|---|---|
| 第 1~3 天 | 精读第四部分 A~F 的答案，画出 IM 分层图、发送时序图、同步时序图，能脱稿讲清楚 |
| 第 4~10 天 | 做 3.1 的 Demo（连接层 → 消息层 → 存储 → UI） |
| 第 11~12 天 | 读 Mars STN 与 OpenIM 同步逻辑，补海外生态（3.3） |
| 第 13 天 | G~M 部分过一遍，准备 3.4 的故事 |
| 第 14 天 | 模拟面试：随机抽 20 题口述，录音回听 |

### 3.6 面试时可以反问的问题
1. IM 是完全自研，还是基于第三方 SDK（如腾讯云 IM、融云、Agora Chat）二次开发？长连接用的是 TCP 私有协议还是 WebSocket？
2. 主要海外市场是哪些地区？（中东意味着 RTL 与本地化，东南亚 / 南美意味着弱网与低端机）
3. 客户端 Swift 与 OC 的比例？是否使用 SwiftUI？最低支持的 iOS 版本？
4. 团队规模、iOS 人数、IM 模块的 owner 是谁？这个岗位的级别和成长空间？
5. 目前 IM 客户端最大的痛点是什么（消息到达率、弱网、性能、崩溃）？
6. 线上值班与发版节奏？

### 3.7 简历针对性调整
- 项目经历中把 **IM 相关工作**前置：TUIKit 深度定制、自定义消息、IM 错误监控治理、聊天列表性能。
- 专业技能加一条：“熟悉 IM 客户端核心机制（长连接、ACK、seq 同步、离线补拉、多端同步、未读数），有 IM 客户端 Demo 实现（附 GitHub）”——**只有做完 Demo 后再写后半句**。
- 如有海外相关经验（哪怕是 Demo 中接入 Firebase、做了多语言 / RTL），也写上，命中“海外 App 优先”。

