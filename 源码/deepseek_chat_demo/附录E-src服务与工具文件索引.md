# 附录 E：src 服务与工具逐文件索引

从 API 协议、聊天状态和历史归档，到语音、位置、设置和通用工具。

共 **45** 个文件。路径均相对于 `chat-demo/src/`。表格逐一列出 `.tsx`、`.ts`、`.css`、`.d.ts` 和其他文件；CSS 类型声明不是运行时代码。

## `services/api`

| 文件 | 作用 |
| --- | --- |
| `services/api/client.ts` | 封装 fetch、鉴权、Key 校验、文件上传和消息流请求 |
| `services/api/errors.ts` | 按状态码和错误内容分类 API 错误 |
| `services/api/parseEvent.ts` | 校验 SSE data 中的聊天协议 JSON 事件 |
| `services/api/speech.ts` | ASR 语音识别与 TTS 音频流请求 |
| `services/api/sse.ts` | 按 SSE 规则从响应字节流解析事件 |
| `services/api/types.ts` | Messages、Files、内容块、工具及流式事件类型 |

## `services`

| 文件 | 作用 |
| --- | --- |
| `services/attachments.ts` | 文件校验、上传队列、任务状态与补传辅助逻辑 |
| `services/location.ts` | 用户地区类型、标准化与显示名称 |
| `services/locationData.ts` | 省市及国家地区名称数据 |
| `services/settings.ts` | API Key、主题、语言、位置等本机设置状态和持久化 |
| `services/uploadExts.ts` | 允许上传的文件扩展名清单 |

## `services/chat`

| 文件 | 作用 |
| --- | --- |
| `services/chat/backup.ts` | 历史导出、导入和全部删除的业务入口 |
| `services/chat/branches.ts` | 消息分支关系、当前可见路径和版本切换 |
| `services/chat/db.ts` | IndexedDB 表结构与会话、附件读写 |
| `services/chat/describe.ts` | 把回复错误或特殊结束状态转成页面提示 |
| `services/chat/drafts.ts` | 按会话管理输入草稿及草稿附件 |
| `services/chat/latestReminder.ts` | 生成附加的时间、地区等 latest_reminder 信息 |
| `services/chat/reply.ts` | 把 SSE 增量合并为回复，并组装多轮请求消息 |
| `services/chat/sessionGroups.ts` | 把侧边栏会话按今天、昨天、月份等分组 |
| `services/chat/store.ts` | 聊天主 Zustand store：会话加载、缓存、发送、生成、保存 |
| `services/chat/types.ts` | 本地会话、用户消息、助手消息和附件的数据类型 |
| `services/chat/view.ts` | 把回复块整理为正文、思考、搜索步骤及引用来源 |

## `services/chat/history`

| 文件 | 作用 |
| --- | --- |
| `services/chat/history/README.md` | 历史 ZIP 导入导出格式及保留范围说明 |
| `services/chat/history/errors.ts` | 历史导入导出的专用错误类型和失败辅助函数 |
| `services/chat/history/exportArchive.ts` | 读取本地会话与文件，组织历史导出 ZIP |
| `services/chat/history/format.ts` | 历史归档 JSON 格式和字段类型 |
| `services/chat/history/importArchive.ts` | 校验归档并导入本地历史 |
| `services/chat/history/paths.ts` | 归档内清单、会话和图片路径规则 |
| `services/chat/history/schema.ts` | 校验归档 JSON 数据结构 |
| `services/chat/history/toArchive.ts` | 把本地会话转换为归档格式 |
| `services/chat/history/toLocal.ts` | 把归档会话转换为本地会话格式 |
| `services/chat/history/zipReader.ts` | 逐项读取和校验 ZIP 归档 |
| `services/chat/history/zipWriter.ts` | 写出 ZIP 归档并处理体积限制 |

## `services/markdown`

| 文件 | 作用 |
| --- | --- |
| `services/markdown/highlight.ts` | Prism 语言名映射与语法包按需加载 |
| `services/markdown/katex.ts` | KaTeX 与样式按需加载 |
| `services/markdown/mermaid.ts` | Mermaid 按需加载、初始化和 SVG 绘制 |
| `services/markdown/parse.ts` | Markdown 转 AST，并处理引用和特殊节点 |

## `services/speech`

| 文件 | 作用 |
| --- | --- |
| `services/speech/readAloud.ts` | TTS PCM 音频流解码、排程播放和停止 |
| `services/speech/recorder.ts` | 浏览器麦克风录音、时长限制及音频编码 |

## `utils`

| 文件 | 作用 |
| --- | --- |
| `utils/abort.ts` | 统一检查 AbortSignal 中止原因 |
| `utils/clipboard.ts` | 复制文本到剪贴板 |
| `utils/format.ts` | 日期格式化与月份键生成 |
| `utils/id.ts` | 生成本地唯一 ID |
| `utils/resizeUploadImage.ts` | 上传前检查图片尺寸并生成缩小副本 |
| `utils/url.ts` | 判断 URL 是否为可用网页地址 |
