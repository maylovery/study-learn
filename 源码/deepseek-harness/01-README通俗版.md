# README 通俗版：先知道自己在学什么

对应原文：[官方 README](https://github.com/deepseek-ai/deepseek-harness/blob/master/README.zh.md)；本机文件：`deepseek/deepseek-harness-fast/README.zh.md`。

## “agent harness”是什么意思？

`agent` 可以理解为“会为了完成任务而调用工具的 AI”。`harness` 是把模型、工具、运行规则、会话记录和界面接在一起的**执行框架**。所以 DeepSeek Harness 不是 DeepSeek 大模型本身，也不只是一个聊天页面。

比如你说“总结这个项目”：模型负责理解任务和写总结；Harness 负责把项目文件提供给工具、执行模型要求的读取操作、把结果送回模型，并把过程显示和保存。

## “一切皆插件”是什么意思？

想象一台可以换零件的机器。模型连接器、文件工具、会话记录、界面等是不同零件。Cordis 负责把这些零件装起来。这个说法强调**可组合、可替换**，不是说你刚开始必须会写插件。

## README 里的两种运行方式

| 原文 | 通俗解释 | 适合谁 |
| --- | --- | --- |
| `npx @deepseek-ai/dsh web` | 下载并运行已发布的 dsh，打开本机 Web 界面 | 先体验产品的人 |
| `pnpm install`、`pnpm run build`、`pnpm dsh web` | 安装这个仓库的依赖、构建，再运行本地源码版本 | 想读或修改源码的人 |

Web 界面默认地址是 `http://127.0.0.1:3080`。`127.0.0.1` 指你自己的电脑，不是一个公开网站。能打开页面还不等于 AI 已可工作：通常还要在设置中配置模型，并选一个工作区。具体步骤见[官方 Web UI 指南](https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/user/guide/index.zh.md)。

## 先别被 README 后半部分吓住

“开发者预览”表示接口和行为仍可能变化。“参与贡献”“引用”“许可证”是给提交代码、写论文或分发软件的人看的。入门阶段先理解它的用途和运行方式即可。

**自测：**能用自己的话说出“模型”和“Harness”分别做什么，就可以进入下一篇。
