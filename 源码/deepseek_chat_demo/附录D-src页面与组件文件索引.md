# 附录 D：src 页面与组件逐文件索引

从入口、应用布局到通用组件、聊天输入、消息、Markdown、搜索、设置和侧边栏。

共 **114** 个文件。路径均相对于 `chat-demo/src/`。表格逐一列出 `.tsx`、`.ts`、`.css`、`.d.ts` 和其他文件；CSS 类型声明不是运行时代码。

## `app`

| 文件 | 作用 |
| --- | --- |
| `app/App.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `app/App.tsx` | 应用根组件，选择当前会话并组合侧边栏、会话页、设置等 |
| `app/global.css` | 页面基础排版、全局元素和响应式布局样式 |
| `app/theme.css` | 全局颜色、字体、尺寸等主题设计变量 |
| `app/theme.ts` | 读取与应用深浅色主题，监听系统主题变化 |
| `app/viewport.ts` | 判断移动端视口并处理移动端滚动、键盘可视区域 |

## `components/base`

| 文件 | 作用 |
| --- | --- |
| `components/base/Button.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Button.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/base/Button.tsx` | 通用按钮 |
| `components/base/IconButton.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/IconButton.tsx` | 带图标的通用按钮 |
| `components/base/Menu.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Menu.tsx` | 弹出菜单及菜单选项 |
| `components/base/Modal.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Modal.tsx` | 通用模态弹窗 |
| `components/base/Select.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Select.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/base/Select.tsx` | 通用下拉选择框 |
| `components/base/Toast.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Toast.tsx` | 全局轻提示显示组件 |
| `components/base/Tooltip.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/base/Tooltip.tsx` | 悬浮提示组件 |
| `components/base/anchored.ts` | 浮层定位、点击外部关闭和延迟打开的 Hook |
| `components/base/icons.tsx` | 项目使用的 SVG 图标组件集合 |
| `components/base/toastState.ts` | Toast 的 Zustand 状态及显示入口 |

## `components/chatInput`

| 文件 | 作用 |
| --- | --- |
| `components/chatInput/ChatInput.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/chatInput/ChatInput.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/chatInput/ChatInput.tsx` | 聊天输入框，提交问题、附件、思考与搜索开关 |
| `components/chatInput/DraftAttachments.tsx` | 草稿附件列表及上传状态展示 |
| `components/chatInput/DragMask.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/chatInput/DragMask.tsx` | 文件拖拽检测与全屏拖放遮罩 |
| `components/chatInput/Spectrum.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/chatInput/Spectrum.tsx` | 录音时的实时频谱显示 |
| `components/chatInput/VoiceButton.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/chatInput/VoiceButton.tsx` | 录音、转写状态的按钮 |
| `components/chatInput/useVoiceInput.ts` | 控制录音、调用 ASR、把转写文字交回输入框 |

## `components/files`

| 文件 | 作用 |
| --- | --- |
| `components/files/FileCard.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/files/FileCard.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/files/FileCard.tsx` | 文件卡片，显示名称、大小、预览或操作状态 |
| `components/files/FileIcon.tsx` | 按文件扩展名选择图标 |
| `components/files/useFileView.ts` | 从草稿 File 或 IndexedDB 原件生成预览地址并清理临时 URL |

## `components/markdown`

| 文件 | 作用 |
| --- | --- |
| `components/markdown/CodeBlock.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/markdown/CodeBlock.tsx` | 代码块标题栏、复制、Prism 高亮和 Mermaid 切换 |
| `components/markdown/Link.tsx` | 校验链接地址，渲染链接并将 Markdown 图片显示为链接 |
| `components/markdown/Markdown.tsx` | Markdown 渲染入口：节流、解析 AST、调用渲染器 |
| `components/markdown/MarkdownAstRenderer.tsx` | 将 Markdown AST 节点映射成 React 元素 |
| `components/markdown/MathFormula.tsx` | KaTeX 行内和块级公式显示 |
| `components/markdown/MermaidDiagram.tsx` | 流式绘制 Mermaid 图，处理未完成语法与错误 |
| `components/markdown/highlight.css` | Prism 语法高亮 token 在深浅色主题下的颜色 |
| `components/markdown/markdown.css` | Markdown 标题、段落、列表、表格、链接等排版样式 |
| `components/markdown/useThrottleMarkdownRender.ts` | 按渲染耗时节流流式 Markdown 更新 |

## `components/messages`

| 文件 | 作用 |
| --- | --- |
| `components/messages/AssistantMessage.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/AssistantMessage.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/AssistantMessage.tsx` | 助手消息主体，组合正文、过程、错误提示和操作区 |
| `components/messages/BranchSwitcher.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/BranchSwitcher.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/BranchSwitcher.tsx` | 切换同一消息的不同版本或分支 |
| `components/messages/CopyButton.tsx` | 复制文本按钮 |
| `components/messages/MessageFile.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/MessageFile.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/MessageFile.tsx` | 已发送消息中的文件附件展示 |
| `components/messages/MessageList.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/MessageList.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/MessageList.tsx` | 当前分支消息列表与滚动跟随 |
| `components/messages/ReadAloudButton.tsx` | 助手回复的朗读与停止按钮 |
| `components/messages/ReadingBars.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/ReadingBars.tsx` | 朗读加载或播放时的动态指示 |
| `components/messages/ReplyArea.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/ReplyArea.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/ReplyArea.tsx` | 思考、搜索、阅读链接等过程时间线 |
| `components/messages/UserMessage.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/messages/UserMessage.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/messages/UserMessage.tsx` | 用户消息正文、附件和编辑或分支操作 |
| `components/messages/scrollContext.ts` | 消息列表滚动到底部函数的 React Context |
| `components/messages/thinking.markdown.css` | 思考过程区域中的 Markdown 专用排版 |
| `components/messages/useReplyView.ts` | 把原始助手内容块转换成正文、步骤、引用等视图 |

## `components/search`

| 文件 | 作用 |
| --- | --- |
| `components/search/CitationLink.tsx` | 正文中的来源引用角标 |
| `components/search/FallbackImage.tsx` | 图片加载失败时显示后备内容 |
| `components/search/HoverCard.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/search/HoverCard.tsx` | 搜索结果等内容的悬浮卡片 |
| `components/search/SearchPanel.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/search/SearchPanel.tsx` | 搜索结果和网页来源的侧面板 |
| `components/search/SiteLogo.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/search/SiteLogo.tsx` | 网站图标及多个来源缩略图 |
| `components/search/SourceCard.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/search/SourceCard.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/search/SourceCard.tsx` | 单条网页来源卡片 |
| `components/search/searchPanelState.ts` | 搜索面板的 Zustand 开关与来源状态 |

## `components/session`

| 文件 | 作用 |
| --- | --- |
| `components/session/MobileHeader.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/session/MobileHeader.tsx` | 移动端会话顶栏 |
| `components/session/SessionView.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/session/SessionView.tsx` | 会话页面，组合标题、消息列表和输入框 |
| `components/session/Welcome.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/session/Welcome.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/session/Welcome.tsx` | 新对话欢迎页面 |

## `components/settings`

| 文件 | 作用 |
| --- | --- |
| `components/settings/ApiKeyField.tsx` | API Key 输入、编辑与确认界面 |
| `components/settings/Settings.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/settings/Settings.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/settings/SettingsDialog.tsx` | 设置弹窗，承载语言、主题、数据等配置 |
| `components/settings/settingsDialogState.ts` | 设置弹窗开关及缺少 API Key 时的引导 |
| `components/settings/useApiKeyForm.ts` | 用 GET /models 校验 Key 并保存 |

## `components/sider`

| 文件 | 作用 |
| --- | --- |
| `components/sider/CollapsedSider.tsx` | 折叠状态的侧边栏入口 |
| `components/sider/SessionItem.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/sider/SessionItem.tsx` | 单个会话条目，选择、重命名和删除入口 |
| `components/sider/Sider.module.css` | 对应组件的局部样式，类名由 CSS Module 隔离 |
| `components/sider/Sider.module.css.d.ts` | 对应 CSS Module 的类名类型声明，供 TypeScript 检查 |
| `components/sider/Sider.tsx` | 桌面端与移动端会话侧边栏 |
| `components/sider/mobileSiderState.ts` | 移动端侧边栏抽屉状态 |

## `根目录`

| 文件 | 作用 |
| --- | --- |
| `env.d.ts` | 构建期 API 地址和资源模块的 TypeScript 声明 |
| `index.html` | 打包时使用的 HTML 页面模板 |
| `main.tsx` | React 挂载入口，预加载 KaTeX、初始化主题并渲染 App |

## `i18n`

| 文件 | 作用 |
| --- | --- |
| `i18n/en.ts` | 英文文案 |
| `i18n/index.ts` | 翻译类型、语言选择与翻译 Hook |
| `i18n/zh.ts` | 简体中文文案 |
