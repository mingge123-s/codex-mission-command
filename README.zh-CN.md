# Codex Mission Command

**把 Codex Desktop 变成任务式指挥所：并行执行、分队主动上报、参谋长无需轮询。**

[English](README.md)

Codex Mission Command 是一个有明确主张的 Codex Agent Skill。用户负责确定方向，当前任务担任参谋长，每个中文分队承接一个边界清楚的独立任务，并通过 Codex 原生任务消息向参谋长主动报告。

> 这是社区项目，与 OpenAI 无隶属或官方背书关系。它只用于软件与知识工作编排，不用于现实军事、武器或作战目标规划。

## 核心特点

- **主动上报**：分队通过原生后台 follow-up 发送一条简洁完整的 v2 战报；参谋长忙碌时可由 Codex 原生输入队列承接。
- **默认不轮询**：`wait_threads` 和 `read_thread` 只作有界容灾，不是日常收报方式。
- **每项成果只占一行**：实施、侦察、发布和返工分队都归并到统帅提出的同一项成果。
- **能并行就全部并行**：只有真实依赖、文件冲突和相同发布锁会阻塞任务。
- **自适应质量门**：实现、自检、测试和返工在原分队任务内闭环；使用 A0/A1 验收，不为每个小问题另建督察任务。
- **默认 Terra/max**：正式分队和内部 Subagent 默认使用 Terra/max；只有具备可核验证据的严格例外才使用 Sol/high；可用时要求 Fast。
- **参谋长自主交付**：在统帅明确的权限包内，参谋长可自主安排实现、PR、合并、上线、验证和安全回滚。
- **安全回收 worktree**：并行写分队使用独立 Git worktree；只有成果持久化、工作树干净且 HEAD 可追溯时才自动回收。

## 工作方式

```mermaid
flowchart LR
    U["统帅 / 用户"] --> C["当前任务 / 参谋长"]
    C --> A["中文分队 A"]
    C --> B["中文分队 B"]
    C --> R["发布分队"]
    A -- "原生任务战报" --> Q["Codex 输入队列"]
    B -- "原生任务战报" --> Q
    R -- "原生任务战报" --> Q
    Q --> C
    C --> T["固定格式成果态势表"]
    T --> U
```

## 环境要求

- 能创建任务并进行跨任务通信的 Codex Desktop。
- 账号与目标主机支持技能中请求的 GPT-5.6 模型路由。
- 当前辅助脚本以 Windows PowerShell 为主。
- 执行 Git 项目任务时需要 Git。

任务来源绑定、模型路由、Fast 状态或发布目标无法核验时，技能会故障关闭，不伪装成功。

## 安装

```powershell
git clone https://github.com/mingge123-s/codex-mission-command.git
Copy-Item -Recurse -Force `
  .\codex-mission-command\mission-command `
  "$env:USERPROFILE\.codex\skills\mission-command"
```

安装后新建一个 Codex 任务，让技能目录重新加载。

## 快速使用

显式调用技能，并给出具体目标与范围：

```text
使用 $mission-command 执行本次行动。
目标：完成看板导入流程并上线。
范围：当前仓库和已经配置好的测试环境。
验收：测试通过，Chromium/Playwright 实测导入可用，上线后健康检查通过。
```

仅仅安装技能、引用技能名称或在文件中出现指挥 marker，不会自动创建任务或扩大授权。

## 收报顺序

分队每个逻辑事件只发送一条完整战报。参谋长收到多条消息时按以下语义顺序处理：

1. 统帅当前指令；
2. 阻塞、待决策、CCIR、安全或生产事故；
3. 普通进度和完成声明。

普通报告逐条入账，但同一参谋长回合最多向统帅刷新一次合并态势。

## 验证发布包

```powershell
pwsh -NoProfile -File .\tools\validate-package.ps1
```

## 参与贡献

欢迎提交 Issue 和 Pull Request，详见 [CONTRIBUTING.md](CONTRIBUTING.md)。安全问题请按 [SECURITY.md](SECURITY.md) 私下报告。

## 许可证

许可证仍等待仓库所有者明确确认。在加入许可证文件前，默认保留全部版权，不授予复用权。
