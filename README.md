# Codex Mission Command

**Run Codex Desktop like a mission command center—parallel work, active reporting, no polling.**

[简体中文](README.zh-CN.md)

Codex Mission Command is an opinionated Agent Skill for coordinating multiple Codex Desktop tasks. The user sets direction; the current task acts as chief of staff; each execution unit owns one bounded task and reports back through Codex's native task messaging.

> Community project. Not affiliated with or endorsed by OpenAI. This is a software-work orchestration skill, not a real-world military, weapons, or combat-planning tool.

## Why it is different

- **Active reporting:** units send one compact v2 report to the chief of staff through native background follow-ups. If the chief is busy, Codex can hold the report in its native input queue.
- **No polling by default:** `wait_threads` and `read_thread` are bounded fallbacks, not the normal reporting loop.
- **One outcome, one row:** implementation, recon, release, and rework units roll up into a single commander-facing outcome row.
- **Parallel by default:** independent work packages run concurrently; only real dependencies and shared release locks serialize work.
- **Adaptive assurance:** implementation, self-check, tests, and rework stay in the same unit task. A0/A1 gates avoid creating an inspector task for every small change.
- **Opinionated routing:** Terra/max is the default for formal units and internal subagents; Sol/high is reserved for evidence-backed exceptions. Fast is expected when available.
- **Controlled delivery:** merge, deployment, verification, and safe rollback stay inside an explicit action authority envelope.
- **Safe worktree lifecycle:** writable units use isolated Git worktrees and remove completed worktrees only after strict durability and cleanliness checks.

## Mental model

```mermaid
flowchart LR
    U["User / Commander"] --> C["Current task / Chief of Staff"]
    C --> A["Chinese-named Unit A"]
    C --> B["Chinese-named Unit B"]
    C --> R["Release Unit"]
    A -- "native task report" --> Q["Codex input queue"]
    B -- "native task report" --> Q
    R -- "native task report" --> Q
    Q --> C
    C --> T["One fixed outcome table"]
    T --> U
```

## Requirements

- Codex Desktop with task/thread creation and cross-task messaging capabilities.
- Access to the requested GPT-5.6 model routes on your account. Availability is account- and host-dependent.
- Windows PowerShell for the bundled routing and safe-worktree cleanup helpers. The policy is portable; the current helper scripts are Windows-first.
- Git when coordinating repository work.

The skill relies on product capabilities that may evolve. It fails closed when task identity, native source binding, model routing, or Fast status cannot be verified.

## Install

```powershell
git clone https://github.com/mingge123-s/codex-mission-command.git
Copy-Item -Recurse -Force `
  .\codex-mission-command\mission-command `
  "$env:USERPROFILE\.codex\skills\mission-command"
```

Start a new Codex task after installation so the skill catalog refreshes.

## Quick start

Explicitly invoke the skill and provide a concrete objective and scope:

```text
Use $mission-command for this action.
Goal: finish the dashboard import flow and release it.
Scope: this repository and the configured staging environment.
Acceptance: tests pass, the import flow works in Chromium/Playwright, and staging health checks pass.
```

The skill does not create tasks merely because it is installed or mentioned in quoted content. A real action requires a direct user instruction with a recognizable objective and scope.

## Reporting behavior

Each unit sends one compact, machine-parseable report to the chief of staff. The chief verifies the native source task, report ID, sequence, action code, unit code, and nonce before accepting evidence.

When multiple reports are already delivered in one chief-of-staff turn, processing priority is:

1. current user direction;
2. blocked/decision/CCIR/incident reports;
3. normal progress and completion claims.

Normal reports are ingested individually but produce at most one consolidated user-facing status refresh per turn.

## Repository layout

```text
mission-command/
├── SKILL.md
├── agents/openai.yaml
├── references/
└── scripts/
```

The repository-level documentation and validation workflow are intentionally kept outside the installable `mission-command/` directory.

## Validate

```powershell
pwsh -NoProfile -File .\tools\validate-package.ps1
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). For security-sensitive reports, follow [SECURITY.md](SECURITY.md).

## License

License selection is pending the repository owner's explicit approval. Until a license file is added, copyright is reserved and reuse rights are not granted.
