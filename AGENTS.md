# Vigilia Project Instructions

These instructions apply to every human or AI contributor working in this repository.
Hermes Agent automatically loads this root `AGENTS.md` when it starts from the repository, so keep stable project rules here rather than in a one-off prompt or profile personality.

## Mission

Vigilia is a lightweight Linux laptop sentinel. It detects camera motion, records AC power disconnect/reconnect events, preserves a local evidence timeline, and optionally sends remote alerts.

The project is intended for alerting and evidence collection on equipment owned or administered by the user. It is not covert surveillance software and must not be presented as preventing physical access.

## Supported baseline

- Arch Linux / CachyOS
- systemd user services
- Wayland session
- Motion with a V4L2 camera
- Noctalia v5 for the current Niri lock lifecycle
- Bash scripts

Do not claim support for another distribution, compositor, lock screen, camera stack, or init system until it has been tested and documented.

## Architecture

Read `docs/ARCHITECTURE.md` before changing service boundaries.

- `vigilia-motion.service` owns camera monitoring.
- `vigilia-power.service` independently owns AC power events.
- `vigilia-inhibit.service` blocks idle/sleep while armed.
- `vigilia-arm` starts the target and owns the selected lock backend lifecycle.
- `motion-event.sh` and `power-watch.sh` append events and call `notify.sh`.

Keep camera and power monitoring independent. A failure in notification delivery must not prevent local logging.

## Safety and privacy rules

- Never enable microphone recording.
- Never enable Motion web control or a live-stream port by default.
- Never commit `vigilia.env`, ntfy topics/tokens, captures, event logs, diagnostics, or user home paths from real test output.
- Do not weaken lock-screen or full-disk-encryption guidance.
- Do not use `--yolo` for hardware tests or bypass command approval for privileged, destructive, or privacy-sensitive actions.
- Do not delete user captures, logs, or configuration unless the user explicitly requested purge behavior.
- Real-camera testing must be performed on the owner's device in a controlled setting. Avoid recording bystanders.

## Working method

1. Read the relevant source and documentation before editing.
2. Reproduce the problem or establish a measurable baseline.
3. Make the smallest coherent change that addresses the evidence.
4. Run static verification.
5. Run only the hardware tests relevant to the change.
6. Update documentation when behavior, configuration, or limitations change.
7. Open a focused pull request with evidence and remaining limitations.

Use a dedicated branch for code changes. A git worktree is optional when parallel isolation is useful; it is not required for ordinary sequential work. Do not make experimental changes directly on `main`.

## Required checks

Run from the repository root:

```bash
./scripts/verify.sh
```

For a hardware-affecting change, also follow `docs/TESTING.md` and collect a redacted report:

```bash
./scripts/collect-diagnostics.sh
```

A change is not complete merely because a service starts. Verify the observable behavior and the evidence timeline.

## Acceptance expectations

At minimum, the baseline implementation should demonstrate:

- install and uninstall are non-destructive and repeatable;
- all Bash files pass `bash -n`;
- Motion starts with the generated configuration;
- one controlled movement creates the expected event and capture;
- one controlled charger disconnect and reconnect creates two ordered events with plausible duration and battery data;
- unlocking automatically disarms the target;
- notification failure does not suppress local evidence;
- no web-control or stream port is exposed by default.

## Pull request standard

Use one pull request per coherent fix or feature. Include:

- problem and reproduction;
- observed evidence before the change;
- implementation summary;
- verification commands and results;
- hardware/OS details when relevant;
- privacy or security impact;
- known limitations and follow-up work.

Prefer commit subjects such as:

```text
fix: detect USB-C AC state changes
feat: queue notifications while offline
test: add power event acceptance checks
docs: document Niri hardware validation
```

## Task records

Use GitHub issues as the canonical task record. Put discoveries, blockers, test evidence, and handoff notes in issue or pull-request comments instead of relying on chat history. If a task is blocked, state the exact missing dependency or user action.

## Scope discipline

Do not add AI person detection, cloud storage, a GUI, multi-camera support, or cross-distribution packaging as incidental work. Those require a separate issue with a threat-model and resource-cost review.
