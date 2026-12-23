# 从 SSE 到 Markdown 页面：全链路概览

```text
API 返回字节流
  → 解码并拆出 SSE 事件
  → 对 data 字符串做 JSON.parse 和协议校验
  → 从有效事件中取出文本增量
  → 追加到助手消息的文本块
  → 更新会话状态
  → 整理正文、思考、搜索与引用
  → 将正文 Markdown 解析为 AST
  → 用 React 组件渲染到页面
```

## 第一段：网络内容变成消息

项目用 `fetch` 读取 `text/event-stream` 响应。SSE 解析器负责处理字节分片、换行和 `data:` 字段。协议解析器再确认事件类型。`content_block_start` 建立文本块；后续 `text_delta` 被追加到这个块。流正常以 `message_stop` 结束。

`data:` 最初只是字符串，不是页面文字。项目先解析 JSON，再检查外层 `type`、内容块 `index` 和内层 `delta.type`；只有有效的 `text_delta` 才取出 `delta.text`，追加到对应文本块。普通无效事件被跳过，错误帧会结束本轮。

收到增量后，应用先更新回复数据，再借助浏览器动画帧合并页面刷新。React 从 Zustand 会话状态中取得新消息。网络事件本身不会直接操作页面 DOM。

## 第二段：消息变成可展示的正文

一条助手消息可能包含正文、思考和搜索工具信息。`buildReplyView` 把它们整理成页面需要的结构。正文文本块拼成 Markdown 字符串；引用在对应位置加入 `[citation:N]` 标记。思考和工具步骤由页面的其他区域展示。

## 第三段：Markdown 变成页面元素

流式生成时，Markdown 组件会根据上次渲染耗时节流，避免每个小片段都完整解析。随后 `toMdAst` 用 Markdown 解析器生成 AST，并启用 GFM、数学公式语法；引用标记被换成引用节点。最后 `MarkdownAstRenderer` 按节点类型生成标题、段落、列表、表格、代码块等 React 元素。代码高亮用 Prism，公式用 KaTeX，Mermaid 代码块可以绘图。

Markdown 语法识别依靠 `fromMarkdown` 等第三方包；AST 到 React 的节点映射由项目自己编写，普通排版和代码高亮颜色主要由项目 CSS 控制。流式期间 Markdown 可能尚未写完，因此显示结构可能随新文本到达而调整。

正常结束后关闭节流，用完整文本再渲染一次，并把回复保存到 IndexedDB。用户问题和助手回答都会成为本地会话的一部分。

**分工记忆：SSE 管“内容怎样到达”，状态管理管“内容放在哪里”，Markdown 管“文字怎样显示”。**

这里有两处更新频率控制：动画帧合并 Zustand 状态写入；Markdown 组件按渲染耗时节流重新解析。两者都不丢弃已收到的文字。用户点击停止才会用 `AbortController` 取消网络请求。

详细说明：[第 3 节：SSE](03-SSE流式返回.md)、[第 4 节：状态与页面刷新](04-状态与页面刷新.md)、[第 5 节：Markdown 渲染](05-Markdown渲染.md)。

源码入口：`src/services/api/sse.ts`、`src/services/api/client.ts`、`src/services/chat/reply.ts`、`src/services/chat/view.ts`、`src/components/markdown/Markdown.tsx`、`src/services/markdown/parse.ts`、`src/components/markdown/MarkdownAstRenderer.tsx`。
