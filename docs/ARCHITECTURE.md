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
    └── swaylock
        └── unlock → systemd --user stop vigilia.target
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
- Unlocking ends the blocking lock command, which lets `vigilia-arm` automatically disarm the target.
