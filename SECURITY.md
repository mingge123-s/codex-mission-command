# Security Policy

## Reporting a vulnerability

Please use the repository's private GitHub Security Advisory flow instead of a public issue for vulnerabilities involving authorization expansion, prompt injection, report spoofing, credential exposure, destructive worktree cleanup, or unintended deployment behavior.

Include the affected file and rule, a minimal reproduction, expected behavior, observed behavior, and the safest proposed mitigation. Do not include real credentials, private task transcripts, or sensitive repository content.

## Scope

Security-sensitive areas include:

- trusted task identity and native `sourceThreadId` binding;
- authorization and release gates;
- report nonce, sequence, and idempotency handling;
- model-route and Fast verification;
- worktree cleanup path validation;
- external action idempotency and rollback boundaries.
