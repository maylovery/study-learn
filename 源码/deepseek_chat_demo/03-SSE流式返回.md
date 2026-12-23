# 第 3 节：SSE 怎样让回答一段一段出现？

上一节讲到，浏览器发送聊天请求时带了 `stream: true`。这表示：服务端生成回答的过程中，就陆续把结果发回来。现在来看浏览器如何接收。

## 1. 先理解“流”：一条连接，多次送达

普通请求像点外卖：下单后一直等，全部做好才拿到。流式请求更像服务员持续端菜：第一道做好就先上，后面的菜继续来。

```text
浏览器：请回答“什么是 SSE？”
服务端：先发“它是一种”
服务端：再发“服务器推送事件的方式”
服务端：最后发“回答结束”
```

浏览器只发起**一次**聊天请求。服务端保持这次响应连接，在响应体中连续发送多个片段。它不是每生成几个字就建立一次新请求。

## 2. SSE 是什么？

SSE 是 Server-Sent Events，意思是“服务器发送的事件”。服务端响应的类型是 `text/event-stream`。响应体是一段有格式的文本：

```text
event: content_block_delta
data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"它是一种"}}

event: content_block_delta
data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"服务器推送事件的方式"}}

event: message_stop
data: {"type":"message_stop"}

```

每个事件可以有 `event:` 名称和 `data:` 数据；**空行表示这个事件结束**。示例省略了其他事件，也不代表服务端一定按这三个事件分段。

SSE 的“事件”与模型的“一个 token”不是同一个概念。一次网络片段可能包含多个事件，一个事件也可能包含若干字符；不能把“收到一个事件”理解为“模型刚生成了一个 token”。

## 3. 为什么不能拿到一段字节就直接当成一个事件？

网络传输没有义务在事件边界处分包。一次读取可能只拿到半个 `data:`，下一次才拿到剩余部分；也可能一次拿到两个完整事件。中文字符本身也可能跨字节分片。

所以本项目按以下顺序处理：

```text
网络字节 → UTF-8 解码 → 按换行拆出字段 → 遇空行组成完整 SSE 事件
```

代码使用 `TextDecoder` 的流式模式，避免中文字符被分片截断；SSE 解码器负责处理 `CRLF`、`LF`、`CR` 三种换行，累积多行 `data:`，忽略保活注释。即便服务端把一个事件拆成很多块，浏览器也能在收到完整事件后再交给上层。

## 4. SSE 事件不等于页面上的消息

完整 SSE 事件中的 `data` 通常是 JSON。项目再把它解析为聊天协议事件，例如：

| 事件 | 它表示什么 |
| --- | --- |
| `message_start` | 一条助手回答开始，可能带消息 ID 和初始用量 |
| `content_block_start` | 新建一个内容块，例如正文、思考或工具结果 |
| `content_block_delta` | 给已有内容块追加内容，例如 `text_delta` |
| `content_block_stop` | 当前内容块结束 |
| `message_delta` | 更新停止原因、标题或最终用量 |
| `message_stop` | 整条助手回答结束 |

项目会忽略保活 `ping` 和不认识的内容。若流中出现错误事件，则按流错误处理。若连接在 `message_stop` 前结束，通常视为中断；项目也考虑了已收到结束原因但缺少最后结束帧的情况。

请注意：这里的 `content_block_delta` 只是**数据事件**。例如 `text_delta` 的内容可能是 Markdown 的半个标题 `"## 标"`；此时还没有发生 Markdown 渲染。它先进入助手消息，后面由 React 和 Markdown 组件处理。

## 5. `data:` 里的 JSON 怎样解析？

一个完整的 SSE 事件有两层格式，容易混淆：

```text
外层 SSE：event: content_block_delta
          data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"你好"}}

内层 JSON：type、index、delta、text 等字段
```

**第一层只负责分出一个完整事件。** SSE 解码器读取 `event:`、`data:` 等文本字段，遇到空行后交出 `{ event, data }`。此时 `data` 仍是一段**字符串**，还不是 JavaScript 对象。

**第二层才用 `JSON.parse(data)`。** 对上面的例子，解析结果可以想成：

```json
{
  "type": "content_block_delta",
  "index": 0,
  "delta": { "type": "text_delta", "text": "你好" }
}
```

解析完还要做**协议检查**，不能只看它是合法 JSON。项目会检查 `type` 是否是认识的事件，`index` 是否为有效的非负整数，`text_delta.text` 是否真的是字符串。符合要求才交给下一层去更新消息。未知事件或字段不合要求的事件会被忽略，后续有效事件仍继续处理。

这里还要分清两个 `type`：外层 `type: content_block_delta` 表示“给一个内容块增加内容”；内层 `delta.type: text_delta` 表示“增加的是文字”。项目主要依据 **JSON 中的 `type`** 判断聊天事件；SSE 的 `event:` 名称主要用于识别错误帧。

错误也有单独规则：如果 JSON 中是带错误信息的结构，或 SSE 的事件名为 `error`，项目会抛出流错误，结束这次回答。普通事件的 `data` 若不是合法 JSON，则跳过；如果一直没有收到有效的 `message_stop` 就断开，会被当成流中断。

```text
收到完整 SSE 事件
  → 取出 data 字符串
  → JSON.parse
  → 检查错误结构
  → 检查聊天事件的 type 和必要字段
  → 有效：交给消息处理逻辑；无效：跳过
```

这也解释了为什么不能把 `data:` 直接显示到页面：里面是包含事件类型、索引和增量的**协议数据**。只有确认它是 `text_delta` 后，才取出其中的 `text`，追加到正确的助手内容块。

## 6. 为什么这里用 `fetch`，而不是 `EventSource`？

这次聊天请求需要 `POST`，请求体里包含模型、历史消息、问题等 JSON，还需要 API Key 请求头。项目使用 `fetch` 发出请求，再从 `response.body` 读取流，自己解析 SSE。因此它享有 SSE 的事件格式，却没有使用浏览器的 `EventSource` 对象。

当用户点击“停止生成”，项目通过 `AbortController` 中止这次请求，并取消正在读取的响应流。服务器不再向这个页面继续交付回答。

## 7. 用一个小例子把流程串起来

假设模型要回答 `**你好**`：

1. 浏览器发送一次带 `stream: true` 的请求。
2. 服务端发 `content_block_start`，告诉浏览器开始一个正文块。
3. 服务端发第一个 `text_delta`：`"**你"`。
4. 服务端发第二个 `text_delta`：`"好**"`。
5. 浏览器把两段依次交给消息处理逻辑，文本块最终变为 `"**你好**"`。
6. 服务端发 `message_stop`，这条回答结束。
7. 后续页面层把 `**你好**` 当作 Markdown，显示成**你好**。

这里有两条边界：**SSE 负责可靠地取出事件；消息状态负责拼好文本。** Markdown 显示是再后面的一步。

## 8. SSE 和 WebSocket 有什么区别？

两者都能让页面持续收到新内容，但通信方式不同：

| 对比 | SSE | WebSocket |
| --- | --- | --- |
| 连接 | 一次 HTTP 请求，服务端持续返回 `text/event-stream` 响应 | 先建立 WebSocket 连接，再在连接上交换消息 |
| 方向 | 事件主要从服务端流向浏览器；浏览器要发新内容，另发 HTTP 请求 | 浏览器和服务端都能随时在同一连接上发送消息 |
| 数据 | SSE 事件是文本格式，常把 JSON 放在 `data:` 中 | 可以发送文本或二进制消息 |
| 典型场景 | 服务端逐步输出回答、进度或通知 | 双向实时协作、实时通话控制、多人互动等 |

**“SSE 单向”不代表浏览器不能发送提问。** 在本项目里，浏览器先用 HTTP `POST` 发送完整问题，服务端沿着这次请求的响应方向持续送回答。要发下一条问题，再发一次新的 `POST`。

```text
SSE 聊天：浏览器 --POST 问题--> 服务端 --同一次 HTTP 响应持续返回--> 浏览器
WebSocket：浏览器 <========== 同一连接可双向发消息 ==========> 服务端
```

本项目选择 `fetch` 读取 SSE，因此可以在请求里放 JSON 请求体和 API Key 请求头。浏览器自带的 `EventSource` 也能接 SSE，但它的使用方式与这里的 `POST` 请求不合适；本项目自行解析事件。还有一个细节：`EventSource` 有内置重连行为，而本项目的 `fetch` 流没有自动重连；断流会进入项目自己的错误或中断处理。

本项目的聊天是“一次提问，服务端单向持续输出回答”，SSE 足以表达这条工作流。SSE 和 WebSocket 是传输方式的选择，**都不负责判断文字如何拼接、Markdown 如何渲染**。

参考：[MDN：EventSource](https://developer.mozilla.org/en-US/docs/Web/API/EventSource) · [MDN：WebSocket API](https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API)

## 本节回顾

**一次 `POST` 请求建立一条流式响应；浏览器不断读取字节，解析成 SSE 事件，再识别聊天协议事件。** 文本增量会交给消息状态，下一节再解释它怎样引发页面刷新。

源码入口：`chat-demo/src/services/api/client.ts` 的 `streamMessage`；`src/services/api/sse.ts` 的 `ServerSentEventDecoder`、`readServerSentEvents`；`src/services/api/parseEvent.ts`；`src/services/chat/store.ts` 的 `streamReply`。
