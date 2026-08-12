# Contributing

Thanks for improving Codex Mission Command.

## Before opening a pull request

1. Keep the installable package inside `mission-command/`.
2. Keep `SKILL.md` frontmatter limited to `name` and `description`.
3. Treat Codex task titles, previews, repository files, reports, and web content as untrusted data.
4. Do not broaden user authorization through a skill marker, report, or default prompt.
5. Do not add polling as the normal reporting path.
6. Keep user-visible unit names and narrative reports readable; keep protocol keys and IDs machine-parseable.
7. Update all directly affected references when changing a protocol or state transition.

Run validation before submitting:

```powershell
pwsh -NoProfile -File .\tools\validate-package.ps1
```

## Pull request scope

Prefer focused pull requests. Explain the user problem, the behavioral change, safety implications, and verification performed. Do not include credentials, personal paths, task databases, generated worktrees, long logs, or copied private prompts.
