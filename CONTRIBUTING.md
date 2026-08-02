# Contributing

The first release targets Arch Linux/CachyOS and systemd user sessions.

All contributors, including coding agents, must read `AGENTS.md`. Hardware changes must follow `docs/TESTING.md`. GitHub Issues are the canonical place for tasks, test results, blockers, and follow-up work.

Before submitting changes:

```bash
./scripts/verify.sh
```

Keep shell scripts compatible with Bash and avoid introducing privileged background services unless the design clearly requires them. Use a dedicated branch, keep pull requests focused, and include reproduction evidence plus verification results. A git worktree is optional when parallel isolation is useful.
