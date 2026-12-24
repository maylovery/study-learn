# Cordis 教程导读：七章到底在做什么

对应原文：[Cordis 教程目录](https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/cordis-tutorial/index.zh.md)；本机目录：`deepseek/deepseek-harness-fast/docs/cordis-tutorial/`。

官方教程是**动手练习**，不是要求你先看懂整个仓库。前六章先用一个小程序理解 Cordis，第七章才把插件接入 Harness。教程示例不需要 API 密钥，但要先按开发指南安装仓库依赖。

| 章节 | 你实际在学什么 | 先记住的句子 |
| --- | --- | --- |
| 1. 第一个插件 | 写一个函数，让加载器运行它 | 插件通过 `apply(ctx)` 进入系统 |
| 2. 生命周期与 effect | 插件被移除时清理注册 | 装上的东西要能卸下来 |
| 3. 服务 | 给别的插件提供能力，用 `inject` 声明依赖 | 插件通过 `ctx` 协作 |
| 4. 事件 | 在某件事发生时通知、拦截或接力 | 事件是扩展时机 |
| 5. 配置 | 从 YAML 读取设置并检查输入 | 行为可以由配置决定 |
| 6. 组合与 HMR | 将多个插件组成应用，修改后重载 | 应用是插件树 |
| 7. 进入 Harness | 把真实工具注册给 AI 使用 | 前六章知识终于接到产品里 |

## 第一章的代码，逐行翻译

```ts
import type { Context } from '@deepseek-ai/cordis'
export const name = 'hello'
export function apply(ctx: Context) {
  console.log('hello from my first plugin')
}
```

- `import type`：只告诉 TypeScript `ctx` 是什么类型；运行时不额外执行这个导入。
- `name`：给插件一个便于识别的名字。
- `apply(ctx)`：加载器装上插件时调用的函数。`ctx` 是系统交给插件的上下文。
- `console.log(...)`：在终端打印一句话，用于证明插件真的运行了。

同目录的 `cordis.yml` 写 `- name: './hello.ts'`，意思是“加载这个插件文件”。运行命令里的 `node` 是 JavaScript 运行环境，`--import tsx` 让它能直接运行教程的 TypeScript，后面的 `vendor/cordis/bin.js` 是教程用的启动器。初学时无需记住整条命令的内部原理，先观察“配置 → 加载插件 → 调用 apply → 打印”的关系。

## 推荐做法

一章一章做，每章只回答两个问题：**我新增了什么能力？是谁调用了它？** 若暂时不懂 `interface`、泛型或“声明合并”，先照教程写；它们主要帮助 TypeScript 检查代码，第 3、5 章会逐步解释。

**下一步：**打开本机 `deepseek/deepseek-harness-fast/docs/cordis-tutorial/01-first-plugin.zh.md`，先用纸笔画出 `cordis.yml → Loader → apply(ctx)`，再考虑运行命令。
