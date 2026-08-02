# Architecture

```text
vigilia-arm
    ├── systemd --user start vigilia.target
    │   ├── vigilia-motion.service
    │   │   └── Motion → motion-event.sh → notify.sh
    │   ├── vigilia-power.service
    │   │   └── power-watch.sh → notify.sh
    │   └── vigilia-inhibit.service
    │       └── systemd-inhibit
    └── lock backend
        ├── Noctalia v5 IPC → observed locked → observed unlocked → stop target
        └── blocking command → command exit after acquisition → stop target
```

## Evidence paths

- Event timeline: `~/.local/state/vigilia/events.tsv`
- Journal: `journalctl --user -u 'vigilia-*'`
- Captures: `~/Videos/Vigilia/`
- Remote evidence: the configured ntfy topic

## Design decisions

- Camera and AC power monitoring are independent services so a power event is still recorded when no motion event occurs.
- Web control and live-stream ports are disabled by default.
- The project uses user services and does not require a privileged daemon.
- The Noctalia backend treats `noctalia msg session lock` as a request only. It disarms after observing `locked=true` and then `locked=false` through `noctalia msg status`; an unavailable or failed state is recorded as `LOCK_FAILED`, never as unlock.
- The command backend retains blocking-lock compatibility, but a command that exits before its acquisition delay is a failed lock request rather than an unlock.
