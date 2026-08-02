# Contributing

The first release targets Arch Linux/CachyOS and systemd user sessions.

All contributors, including coding agents, must read `AGENTS.md`. Hardware changes must follow `docs/TESTING.md`; Luna/Hermes-specific operation is documented in `docs/HERMES_LUNA_WORKFLOW.md`.

Before submitting changes:

```bash
./scripts/verify.sh
```

Keep shell scripts compatible with Bash and avoid introducing privileged background services unless the design clearly requires them. Use an isolated branch or worktree, keep pull requests focused, and include reproduction evidence plus verification results.
