# 第 2 节：浏览器怎样请求 API？

## 1. 先分清三个角色

- **浏览器页面**：显示聊天界面、保存本机的会话、发起网络请求。
- **API 服务**：接收消息，调用模型，返回回答。
- **API Key**：访问 API 服务的凭据，类似通行证。

这个项目是静态前端应用，没有负责聊天的应用后端。默认情况下，是用户的浏览器直接请求 DeepSeek API。开发时运行的本地服务器主要负责提供页面文件；正式静态部署也不需要它来保存会话。

```text
用户输入 → 浏览器中的 chat-demo → DeepSeek API → 浏览器中的 chat-demo → 页面
```

## 2. API Key 从哪里来？

首次使用时，用户在设置里填写自己的 API Key。页面先调用 `GET /models` 检查这个 Key 能否使用；成功后才把它保存到**当前浏览器的 localStorage**。之后发聊天、上传和语音请求时，页面从设置中取出 Key，加到请求头中。

注意：API Key 是身份凭据；“输入 token、输出 token”是模型用量统计，二者不是同一件事。

因为请求直接从浏览器发出，用户可在自己的浏览器中看到自己填写的 Key。因此不能把多人共用的服务商密钥写死在这个前端项目里。面向多人提供服务时，通常需要自己的后端管理服务商密钥并转发请求。

## 3. 多轮聊天：之前说过的话从哪里来？

**前端会在每次发送时重新构造 `messages` 列表。** 之前的消息来自当前浏览器保存的会话，不是发送一个“会话 ID”让 API 自动找回历史。这里的“拼接”是把一条条结构化消息按顺序放进数组，并非把所有文字接成一个长字符串。

例如当前会话是：

```text
用户：什么是 SSE？
助手：SSE 是一种服务器向浏览器持续发送事件的方式。
用户：它和 WebSocket 有什么区别？
```

第二次请求的 `messages` 大致为：

```json
[
  { "role": "user", "content": "什么是 SSE？" },
  { "role": "assistant", "content": [{ "type": "text", "text": "SSE 是一种服务器向浏览器持续发送事件的方式。" }] },
  { "role": "user", "content": "它和 WebSocket 有什么区别？" }
]
```

其中，**服务端上一次给出的回答也会作为历史中的 `assistant` 消息带上**，这样模型才知道自己刚才答过什么。服务端不需要额外替前端拼接它。这个项目没有通过服务端会话 ID 取回整段聊天记录的流程。

但也不是无条件把本地所有消息都带上：

- 只取**当前会话、当前选中分支**的历史；其他会话和未选中的重答分支不参与本轮请求。
- 历史通常以“用户提问 + 可用的助手回答”成对保留。失败、没有正文的回复、安全拒绝的回复不会成为有效上下文。
- 历史助手的思考内容不会原样回传；正文会被整理后回传。阅读链接的一部分工具信息会按规则保留。
- 最后再加入本轮用户问题。若是“继续生成”，还可能在末尾加入已有助手回答作为续写前缀。

代码中没有看到按固定轮数或 token 数截断这些有效历史轮次的逻辑。因此会话变长时，请求体也可能变大，最终仍受 API 的上下文限制。

### 聊得一直很长，会不会“上下文爆炸”？

**会有这个风险。** 每次请求都会重新携带当前分支中符合条件的历史问答。比如第 2 轮带第 1 轮，第 100 轮可能带前 99 轮的有效内容；这里没有自动的“只保留最近几轮”或“旧对话压缩摘要”机制。

影响有三类：

1. **超过模型上下文上限**：API 可能拒绝请求，或无法继续处理完整历史。具体上限由接入的服务和模型决定。
2. **请求越来越重**：每轮重复发送历史，上传耗时和服务端处理量可能增加。
3. **费用可能增加**：输入 token 随历史增长；缓存命中可能改变实际计费，但不等于可以无限增长。

一个容易误解的地方是：`sessionCache` 的“只缓存少量会话详情”只控制浏览器内存占用，**不控制单次请求的上下文长度**。从 IndexedDB 重新读回一个很长的会话后，当前请求仍可能带上它的全部有效历史。

如果要把项目改成长期使用的聊天产品，可在构造 `messages` 前增加 token 预算：保留系统说明和本轮问题，优先保留最近的完整问答；更早的内容可做摘要，或明确截断。处理时要保持用户与助手消息成对，并考虑文件引用、工具结果也会占用上下文。**这些是改造建议，不是当前项目已经实现的功能。**

## 4. 一次聊天请求包含什么？

发送前，应用先准备附件，再把上述历史整理成 `messages`。请求发往 `POST /anthropic/v1/messages`。以下是**帮助理解的示意**，省略了部分可选字段：

```json
{
  "model": "deepseek-flash",
  "system": "助手的基本身份说明",
  "messages": ["当前分支的有效历史问答", "本轮用户问题"],
  "thinking": { "type": "disabled" },
  "tools": [{ "type": "deepseek_read_url", "name": "deepseek_read_url" }],
  "safety_check": { "level": "high" },
  "stream": true
}
```

实际请求中，`tools` 默认包含链接阅读工具；打开搜索开关时再加入搜索工具。应用还可能插入 `latest_reminder` 消息，或请求服务端生成会话标题。API Key 放在请求头 `x-api-key` 中，不放进 `messages`。`stream: true` 表示回答边生成边返回；具体如何拆解 SSE 事件放在下一节。

## 5. 图片和文件：先上传，再在消息中引用

图片或文档**不是直接塞进聊天请求的 JSON**。选择附件后，浏览器先通过 Files API 上传文件。API 服务返回一个 `file_id`，例如 `file_abc123`。聊天请求再用这个 ID 引用已上传的文件：

```json
{
  "role": "user",
  "content": [
    { "type": "image", "source": { "type": "file", "file_id": "file_abc123" } },
    { "type": "text", "text": "这张图片里有什么？" }
  ]
}
```

图片用 `image` 内容块，其他附件用 `document` 内容块。发送前若本轮文件没有可用的服务端 ID，应用会等待上传或尝试补传；历史消息中可用的文件引用也会随有效历史一起进入请求。

**模型如何拿到文件？** 前端把 `file_id` 交给 **API 服务**。这个 ID 对服务而言是一个已上传文件的引用；服务端负责按协议读取、解析文件，并将处理后的内容提供给模型。不能理解成“模型看到 ID 字符串后自己去浏览器取文件”。这个仓库只有前端代码，服务端解析文件的内部步骤不在项目中。

### 文件 ID 后面是 CDN 地址、Base64，还是二进制？

先把 `file_id` 想成“寄存柜取件码”：上传时，API 服务收下文件并给出取件码；聊天时，前端只交取件码。**取件码不是文件内容，也不是 CDN 地址。**

```text
浏览器上传文件 → API 服务保存/处理文件 → 返回 file_id
浏览器发送问题 + file_id → API 服务找到对应文件/处理结果 → 准备模型输入 → 返回回答
```

DeepSeek 的公开文档说明：需要解析的文档在**上传阶段**完成解析，解析成功才返回 `file_id`；`rich_layout_recognition` 会把文字及图表、图片等一起提供给模型。聊天阶段通过 `file_id` 引用这些内容。图片也可以在该 API 中使用文件 ID 引用。[DeepSeek 文件解析文档](https://api-docs.deepseek.com/zh-cn/guides/document_parsing/) · [DeepSeek Files API 文档](https://api-docs.deepseek.com/zh-cn/guides/files_api/)

至于服务端内部是从对象存储读取字节、生成临时地址、转成某种编码，还是调用内部视觉模型，**这个前端仓库和公开接口文档都没有给出完整实现，不能断定一定会拼 CDN 地址或 Base64**。Base64 只是网络接口传图片的一种表示方式，不是所有大模型“唯一能接受”的形式。模型最终接收的是服务端准备好的文本、图像等输入表示；`file_id` 主要是客户端与 API 服务之间的引用方式。

### 如果文件先上传到自己的服务器，怎样调用模型 API？

这时有**两个不同的文件 ID**：你的服务器返回的 `own_file_id`，以及模型服务 Files API 返回的 `provider_file_id`。模型服务不认识你自定义的 ID。你的服务端要先根据 `own_file_id` 找到文件，再选择模型服务支持的输入方式。

```text
浏览器 → 自家服务端：问题 + own_file_id
自家服务端：根据 own_file_id 找到文件
自家服务端 → 模型服务：问题 + 模型服务支持的图片/文档参数
```

以 DeepSeek 为例，可以选以下方式：

| 文件 | 你的服务端可以怎么做 | 发给 DeepSeek 的内容块 |
| --- | --- | --- |
| 图片 | 读出图片字节并编码 | `image_url` 块，值为 `data:image/jpeg;base64,...` |
| 图片 | 提供模型服务可访问的公开 URL | `image_url` 块，值为 `https://...` |
| 图片或文档 | 再上传到 DeepSeek Files API，取得其 `file_id` | 用模型服务返回的 ID 构造 `image` / `document` 文件块 |
| 文本文件 | 自己提取文字 | 作为文本内容交给模型；过长时仍须控制上下文 |

**示例一：图片以内联 Base64 发给 DeepSeek 的 Chat Completions API。** `BASE64_DATA` 是你的服务端读到图片后编码出的内容，不是自家文件 ID：

```json
{
  "model": "deepseek-flash",
  "messages": [{
    "role": "user",
    "content": [
      { "type": "text", "text": "这张图是什么？" },
      { "type": "image_url", "image_url": { "url": "data:image/jpeg;base64,BASE64_DATA" } }
    ]
  }]
}
```

**示例二：文档先上传 DeepSeek，再按本项目使用的 Anthropic 兼容 Messages 格式引用。** 这里必须是 DeepSeek 上传接口返回的 ID，不是 `own_file_id`：

```json
{
  "model": "deepseek-flash",
  "messages": [{
    "role": "user",
    "content": [
      { "type": "document", "source": { "type": "file", "file_id": "file-api-from-deepseek" } },
      { "type": "text", "text": "总结这份 PDF" }
    ]
  }]
}
```

示例二还需要 `anthropic-beta: files-api-2025-04-14` 请求头。若文件会在多轮中重复使用，你的后端可保存 `own_file_id → provider_file_id` 的映射，避免每轮都重新上传。具体字段随所选模型服务及接口协议变化，不能把 Chat Completions 的 `image_url` 块与 Messages 的 `document.source` 块混用。[DeepSeek 图像理解文档](https://api-docs.deepseek.com/zh-cn/guides/vision/) · [DeepSeek 文件解析文档](https://api-docs.deepseek.com/zh-cn/guides/document_parsing/)

## 6. 音频与聊天请求是什么关系？

语音输入走单独的 ASR 接口：浏览器录音，上传音频，拿回**识别后的文字**，填入输入框草稿。用户发送时，普通聊天请求带的是这段文字；本项目没有把录音文件 ID 作为聊天消息传给模型。

回复朗读走另一个 TTS 接口：把已有的回答文字送去合成音频，供浏览器播放。它不参与多轮聊天的 `messages` 构造。因此这里的“图片/文档输入”和“语音输入/朗读”虽然都属于多模态交互，网络流程并不相同。

## 7. 怎么换成自己的 API？

API 基础地址在构建配置中指定，默认是 `https://api.deepseek.com`。修改后要重新构建。目标服务还必须支持项目使用的接口和事件格式：`/models` 校验、Anthropic 兼容 Messages/Files、SSE，以及搜索、标题等扩展功能。浏览器直连还要求服务端允许跨域请求。

如果目标 API 格式不同，需要改请求组装和响应解析，单纯换地址不够。

## 本节回顾

**每次提问时，前端从本地会话选出有效历史问答，连同本轮问题重新构造请求。** 图片和文档先上传，再通过文件 ID 引用；语音先转文字。浏览器带上 API Key 发出流式请求后，才进入 SSE 解析和页面更新阶段。

源码入口：`chat-demo/rspack.config.ts` 的 `apiOrigin`；`src/services/settings.ts`；`src/components/settings/useApiKeyForm.ts`；`src/services/chat/store.ts` 的 `streamReply`、`prepareFiles`；`src/services/chat/reply.ts` 的 `getContextRounds`、`toRequestMessages`；`src/services/api/client.ts`；`src/components/chatInput/useVoiceInput.ts`；`src/services/api/speech.ts`。
