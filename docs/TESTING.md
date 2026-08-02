# Testing Vigilia on real hardware

This is the acceptance plan for the current Arch Linux / CachyOS baseline. Run it on a laptop you own or administer, in a controlled room, with no bystanders in the camera frame.

## Test record

Record these before changing code:

```text
Date/time:
Tester/profile:
Vigilia commit:
OS and kernel:
Desktop/compositor:
Laptop model:
Camera device:
Power-supply device:
Motion version:
Hermes version:
Notification mode: disabled / ntfy public / ntfy self-hosted
```

Use `./scripts/collect-diagnostics.sh` to capture non-secret system evidence. Review the file before attaching it to an issue or pull request.

## 0. Stop conditions

Stop and report a blocker if:

- the camera LED remains active after explicit disarm;
- the lock screen cannot be exited normally;
- the system begins suspending or shutting down unexpectedly;
- test commands would overwrite existing user configuration;
- a command requests credentials that are not required for the case;
- testing would record another person without consent.

## 1. Static verification

```bash
./scripts/verify.sh
```

Expected:

- every Bash script passes `bash -n`;
- executable project scripts have a Bash shebang;
- required repository files exist;
- ShellCheck findings are shown when ShellCheck is installed.

A ShellCheck warning must be evaluated; do not blindly suppress it.

## 2. Installation and idempotence

From a clean clone:

```bash
./install.sh
./install.sh
vigilia-status
```

Expected:

- the second installation does not destroy or silently replace an existing `vigilia.env`;
- user units are installed and reload successfully;
- program commands resolve from `~/.local/bin`;
- the target is inactive before arming.

Do not use `uninstall.sh --purge` until any pre-existing configuration and evidence have been backed up.

## 3. Notification channel

When ntfy is configured:

```bash
vigilia-test-notify
```

Expected: one notification arrives with the configured topic and no secret appears in terminal output, journal, or git status.

When ntfy is intentionally disabled, local-only mode must remain functional.

## 4. Camera and motion event

Confirm the correct V4L2 device first:

```bash
v4l2-ctl --list-devices
v4l2-ctl -d /dev/video0 --list-formats-ext
```

Arm Vigilia, wait for the lock screen, then make one deliberate movement in view of the camera. Avoid repeated motion for at least the configured `event_gap`.

Expected:

- `vigilia-motion.service` remains active while armed;
- the latest `CAMERA_FORMAT_ACTIVE`, `CAMERA_FORMAT_DEGRADED`, or `CAMERA_FORMAT_UNKNOWN` event records the requested and observable V4L2 outcome; a `DEGRADED` or `UNKNOWN` result is a finding, not a silent pass;
- one event begins in `events.tsv`;
- one representative picture is saved;
- one movie is completed after the event gap;
- remote notification behavior matches the configuration;
- no Motion web-control or stream listener is opened.

Check listeners without assuming a specific port:

```bash
ss -lntup
```

If several notifications are produced for one deliberate event, record timestamps and event IDs before changing thresholds.

## 5. AC disconnect and reconnect

Identify the kernel power-supply entry:

```bash
for p in /sys/class/power_supply/*; do
  printf '%s type=%s online=%s status=%s capacity=%s\n' \
    "$(basename "$p")" \
    "$(cat "$p/type" 2>/dev/null || true)" \
    "$(cat "$p/online" 2>/dev/null || true)" \
    "$(cat "$p/status" 2>/dev/null || true)" \
    "$(cat "$p/capacity" 2>/dev/null || true)"
done
```

While Vigilia is armed, unplug the charger once, wait at least ten seconds, and reconnect it once.

Expected:

- exactly one `AC_DISCONNECTED` event;
- exactly one later `AC_RECONNECTED` event;
- disconnect duration is plausible for the measured interval;
- battery percentage and status are recorded when exposed by the kernel;
- camera monitoring continues throughout the power event;
- notification failure, if any, is separately logged and does not erase the power event.

Record whether power is barrel-jack or USB-C PD. Docking stations and multi-source USB-C systems may expose different kernel devices and require a separate issue.

## 6. Lock and disarm lifecycle

Confirm the configured backend before arming:

```bash
grep -E '^(LOCK_BACKEND|LOCK_COMMAND|NOCTALIA_COMMAND)=' ~/.config/vigilia/vigilia.env
```

For Niri + Noctalia v5, use `LOCK_BACKEND="noctalia"` and do not substitute `swaylock`. Arm with:

```bash
vigilia-arm
```

Expected while locked:

- `vigilia.target`, motion, power, and inhibit services are active;
- idle/sleep inhibition is present;
- the camera indicator matches Motion activity.
- for Noctalia, an initial `LOCK_ACQUIRED backend=noctalia` event exists before the unlock; `noctalia msg session lock` returning alone is not evidence of locking.

Unlock normally.

Expected after unlock:

- the target and all three services become inactive;
- the camera indicator turns off promptly;
- a `DISARMED` event is recorded;
- for Noctalia, `DISARMED reason=unlock backend=noctalia` occurs only after `LOCK_ACQUIRED`; any `LOCK_FAILED` is a failed/cancelled lifecycle, not a pass;
- a second `vigilia-disarm` is harmless.

Also test explicit disarm from another terminal or trusted remote session while locked.

## 7. Network failure

With local evidence paths writable, temporarily make ntfy unreachable by using a controlled invalid URL or disconnecting networking. Trigger one motion or power event.

Expected:

- the event remains in the local TSV and journal;
- the monitoring service does not crash-loop solely because notification delivery failed;
- a notification failure is visible as a separate event;
- no token is printed.

Restore networking and configuration after the test. Offline replay is a roadmap feature, not a current acceptance requirement unless implemented by the tested change.

## 8. Evidence review

```bash
vigilia-status
column -t -s $'\t' ~/.local/state/vigilia/events.tsv
journalctl --user -u 'vigilia-*' --since today --no-pager
find ~/Videos/Vigilia -maxdepth 1 -type f -printf '%TY-%Tm-%Td %TH:%TM:%TS %s %f\n' | sort
```

Verify that event ordering is internally consistent. Do not commit captures or real event logs.

## Result template

```markdown
### Environment
- Commit:
- OS/kernel:
- Laptop/camera/power source:

### Cases
- [ ] Static verification
- [ ] Install/idempotence
- [ ] Notification
- [ ] Motion event
- [ ] AC disconnect/reconnect
- [ ] Lock/disarm lifecycle
- [ ] Network failure

### Evidence
- Diagnostics attachment:
- Relevant event lines:
- Relevant journal excerpt:

### Findings
1. ...

### Blockers or follow-ups
- ...
```
