# Contributing

The first release targets Arch Linux/CachyOS and systemd user sessions.

Before submitting changes:

```bash
bash -n install.sh uninstall.sh bin/*
```

Keep shell scripts compatible with Bash and avoid introducing privileged background services unless the design clearly requires them.
