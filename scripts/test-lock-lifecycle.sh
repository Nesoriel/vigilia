#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMPDIR_TEST="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

FAKE_BIN="$TMPDIR_TEST/bin"
CONFIG_HOME="$TMPDIR_TEST/config"
DATA_HOME="$TMPDIR_TEST/data"
STATE_HOME="$TMPDIR_TEST/state"
RUNTIME_HOME="$TMPDIR_TEST/runtime"
SCENARIO_HOME="$TMPDIR_TEST/scenario"
FAKE_SYSTEMCTL_LOG="$SCENARIO_HOME/systemctl.log"
FAKE_NOCTALIA_LOG="$SCENARIO_HOME/noctalia.log"
FAKE_NOCTALIA_STATUS_INDEX="$SCENARIO_HOME/noctalia-status-index"
FAKE_SWAYLOCK_LOG="$SCENARIO_HOME/swaylock.log"
FAKE_NOTIFY_LOG="$SCENARIO_HOME/notify.log"
HOME_ROOT="$TMPDIR_TEST/home"

mkdir -p "$FAKE_BIN" "$CONFIG_HOME/vigilia" "$DATA_HOME/bin" \
    "$STATE_HOME/vigilia" "$RUNTIME_HOME" "$SCENARIO_HOME" \
    "$HOME_ROOT/.local/share/vigilia/bin"
install -m 755 "$ROOT/bin/vigilia-arm" "$DATA_HOME/bin/vigilia-arm"
install -m 755 "$ROOT/bin/vigilia-disarm" "$DATA_HOME/bin/vigilia-disarm"
install -m 755 "$ROOT/bin/notify.sh" "$DATA_HOME/bin/notify.sh"
install -m 755 "$ROOT/bin/common.sh" "$DATA_HOME/bin/common.sh"

cat > "$HOME_ROOT/.local/share/vigilia/bin/notify.sh" <<'EOF'
#!/usr/bin/env bash

printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$FAKE_NOTIFY_LOG"
EOF
chmod 755 "$HOME_ROOT/.local/share/vigilia/bin/notify.sh"

cat > "$FAKE_BIN/systemctl" <<'EOF'
#!/usr/bin/env bash

printf '%s\n' "$*" >> "$FAKE_SYSTEMCTL_LOG"

case "${1:-}" in
    is-active)
        [[ "${2:-}" == "--quiet" ]] && shift 2
        [[ "${FAKE_SERVICES_ACTIVE:-0}" == 1 ]]
        ;;
    start|stop)
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
EOF
chmod 755 "$FAKE_BIN/systemctl"

cat > "$FAKE_BIN/logger" <<'EOF'
#!/usr/bin/env bash

exit 0
EOF
chmod 755 "$FAKE_BIN/logger"

cat > "$FAKE_BIN/notify-send" <<'EOF'
#!/usr/bin/env bash

exit 0
EOF
chmod 755 "$FAKE_BIN/notify-send"

cat > "$FAKE_BIN/noctalia" <<'EOF'
#!/usr/bin/env bash

if [[ "$1 $2 $3" == "msg session lock" ]]; then
    [[ "${FAKE_NOCTALIA_REQUEST_FAIL:-0}" != 1 ]] || exit 1
    printf 'lock-requested\n' >> "$FAKE_NOCTALIA_LOG"
    exit 0
fi

if [[ "$1 $2" == "msg status" ]]; then
    if [[ -n "${FAKE_NOCTALIA_FORCE_UNLOCK_FILE:-}" &&
        -e "$FAKE_NOCTALIA_FORCE_UNLOCK_FILE" ]]; then
        printf '{"locked":false}\n'
        exit 0
    fi
    index=0
    [[ -r "$FAKE_NOCTALIA_STATUS_INDEX" ]] && index="$(<"$FAKE_NOCTALIA_STATUS_INDEX")"
    if [[ -n "${FAKE_NOCTALIA_FAIL_STATUS_AFTER:-}" &&
        "$index" -ge "$FAKE_NOCTALIA_FAIL_STATUS_AFTER" ]]; then
        exit 2
    fi
    IFS=, read -r -a states <<< "$FAKE_NOCTALIA_STATES"
    if ((index >= ${#states[@]})); then
        index=$((${#states[@]} - 1))
    fi
    printf '{"locked":%s}\n' "${states[$index]}"
    printf '%s\n' "$((index + 1))" > "$FAKE_NOCTALIA_STATUS_INDEX"
    exit 0
fi

exit 2
EOF
chmod 755 "$FAKE_BIN/noctalia"

cat > "$FAKE_BIN/swaylock" <<'EOF'
#!/usr/bin/env bash

printf 'swaylock-called\n' >> "$FAKE_SWAYLOCK_LOG"
sleep "${FAKE_SWAYLOCK_SLEEP:-0}"
exit 0
EOF
chmod 755 "$FAKE_BIN/swaylock"

write_env() {
    cat > "$CONFIG_HOME/vigilia/vigilia.env" <<EOF
LOCK_BACKEND="$1"
LOCK_COMMAND="${2:-swaylock}"
LOCK_ACQUIRE_TIMEOUT_SECONDS=3
LOCK_POLL_INTERVAL_SECONDS=0
LOCK_COMMAND_ACQUIRE_DELAY_SECONDS=${3:-1}
EOF
}

run_arm() {
    : > "$FAKE_SYSTEMCTL_LOG"
    : > "$FAKE_NOCTALIA_LOG"
    : > "$FAKE_SWAYLOCK_LOG"
    : > "$FAKE_NOTIFY_LOG"
    : > "$FAKE_NOCTALIA_STATUS_INDEX"
    PATH="$FAKE_BIN:$PATH" \
        HOME="$HOME_ROOT" \
        XDG_CONFIG_HOME="$CONFIG_HOME" \
        XDG_DATA_HOME="$DATA_HOME" \
        XDG_STATE_HOME="$STATE_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_HOME" \
        FAKE_SYSTEMCTL_LOG="$FAKE_SYSTEMCTL_LOG" \
        FAKE_NOCTALIA_LOG="$FAKE_NOCTALIA_LOG" \
        FAKE_NOCTALIA_STATUS_INDEX="$FAKE_NOCTALIA_STATUS_INDEX" \
        FAKE_SWAYLOCK_LOG="$FAKE_SWAYLOCK_LOG" \
        FAKE_NOTIFY_LOG="$FAKE_NOTIFY_LOG" \
        FAKE_SERVICES_ACTIVE=1 \
        "$DATA_HOME/bin/vigilia-arm"
}

run_disarm() {
    PATH="$FAKE_BIN:$PATH" \
        HOME="$HOME_ROOT" \
        XDG_CONFIG_HOME="$CONFIG_HOME" \
        XDG_DATA_HOME="$DATA_HOME" \
        XDG_STATE_HOME="$STATE_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_HOME" \
        FAKE_SYSTEMCTL_LOG="$FAKE_SYSTEMCTL_LOG" \
        "$DATA_HOME/bin/vigilia-disarm"
}

assert_event() {
    grep -F "$1" "$STATE_HOME/vigilia/events.tsv" >/dev/null
}

wait_for_event() {
    local expected="$1"
    local deadline=$((SECONDS + 5))

    until grep -F "$expected" "$STATE_HOME/vigilia/events.tsv" >/dev/null; do
        if ((SECONDS >= deadline)); then
            printf 'Timed out waiting for event: %s\n' "$expected" >&2
            return 1
        fi
        sleep 0.05
    done
}

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia
FAKE_NOCTALIA_STATES='false,true,true,false' run_arm
assert_event $'ARMED\tservices=motion,power,inhibit backend=noctalia'
assert_event $'LOCK_ACQUIRED\tbackend=noctalia'
assert_event $'DISARMED\treason=unlock backend=noctalia'
grep -Fx 'lock-requested' "$FAKE_NOCTALIA_LOG" >/dev/null
grep -F $'text\tVigilia armed\tCamera monitoring, power monitoring, and sleep inhibition are active.\t3' \
    "$FAKE_NOTIFY_LOG" >/dev/null

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia swaylock 1 0.05
force_unlock_file="$SCENARIO_HOME/force-unlock"
rm -f "$force_unlock_file"
FAKE_NOCTALIA_STATES='true' \
    FAKE_NOCTALIA_FORCE_UNLOCK_FILE="$force_unlock_file" run_arm &
arm_pid=$!
wait_for_event $'LOCK_ACQUIRED\tbackend=noctalia'
run_disarm
sleep 0.2
if kill -0 "$arm_pid" 2>/dev/null; then
    touch "$force_unlock_file"
fi
set +e
wait "$arm_pid"
manual_status=$?
set -e
test "$manual_status" -eq 143
assert_event $'DISARMED\treason=manual'
if grep -F $'DISARMED\treason=unlock backend=noctalia' "$STATE_HOME/vigilia/events.tsv"; then
    printf 'Manual disarm must not later be recorded as an unlock\n' >&2
    exit 1
fi
test "$(grep -c $'\tDISARMED\t' "$STATE_HOME/vigilia/events.tsv")" -eq 1

: > "$STATE_HOME/vigilia/events.tsv"
sleep 30 &
unrelated_pid=$!
printf '%s\n' "$unrelated_pid" > "$RUNTIME_HOME/vigilia-arm.pid"
printf '0\n' > "$RUNTIME_HOME/vigilia-arm.start-time"
run_disarm
if ! kill -0 "$unrelated_pid" 2>/dev/null; then
    printf 'A stale arm PID file must not terminate an unrelated process\n' >&2
    exit 1
fi
kill "$unrelated_pid"
wait "$unrelated_pid" 2>/dev/null || true
assert_event $'DISARMED\treason=manual'

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia
set +e
FAKE_NOCTALIA_STATES='false,false,false,false' run_arm
timeout_status=$?
set -e
test "$timeout_status" -eq 1
assert_event $'LOCK_FAILED\tbackend=noctalia reason=acquire_timeout'
if grep -F $'DISARMED\treason=unlock backend=noctalia' "$STATE_HOME/vigilia/events.tsv"; then
    printf 'Noctalia acquire timeout must not be recorded as unlock\n' >&2
    exit 1
fi

grep -F 'stop vigilia.target' "$FAKE_SYSTEMCTL_LOG" >/dev/null

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia
set +e
FAKE_NOCTALIA_REQUEST_FAIL=1 FAKE_NOCTALIA_STATES='false' run_arm
request_status=$?
set -e
test "$request_status" -eq 1
assert_event $'LOCK_FAILED\tbackend=noctalia reason=lock_request_failed'

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia
set +e
FAKE_NOCTALIA_STATES='true' FAKE_NOCTALIA_FAIL_STATUS_AFTER=1 run_arm
lost_status=$?
set -e
test "$lost_status" -eq 1
assert_event $'LOCK_ACQUIRED\tbackend=noctalia'
assert_event $'LOCK_FAILED\tbackend=noctalia reason=status_unavailable_after_acquire'
if grep -F $'DISARMED\treason=unlock backend=noctalia' "$STATE_HOME/vigilia/events.tsv"; then
    printf 'Noctalia status loss after acquisition must not be recorded as unlock\n' >&2
    exit 1
fi

: > "$STATE_HOME/vigilia/events.tsv"
write_env noctalia
set +e
FAKE_NOCTALIA_FAIL_STATUS_AFTER=0 FAKE_NOCTALIA_STATES='false' run_arm
unavailable_status=$?
set -e
test "$unavailable_status" -eq 1
assert_event $'LOCK_FAILED\tbackend=noctalia reason=status_unavailable'
if grep -F $'DISARMED\treason=unlock backend=noctalia' "$STATE_HOME/vigilia/events.tsv"; then
    printf 'Noctalia status loss before acquisition must not be recorded as unlock\n' >&2
    exit 1
fi

: > "$STATE_HOME/vigilia/events.tsv"
write_env command swaylock 0
FAKE_SWAYLOCK_SLEEP=0.1 run_arm
assert_event $'LOCK_ACQUIRED\tbackend=command'
assert_event $'DISARMED\treason=unlock backend=command'
grep -Fx 'swaylock-called' "$FAKE_SWAYLOCK_LOG" >/dev/null

: > "$STATE_HOME/vigilia/events.tsv"
write_env unsupported
set +e
run_arm
status=$?
set -e
test "$status" -eq 1
assert_event $'LOCK_FAILED\tbackend=unsupported reason=unsupported_backend'

grep -Fx 'LOCK_BACKEND="noctalia"' "$ROOT/config/vigilia.env.example" >/dev/null
grep -F 'msg session lock' "$ROOT/bin/vigilia-arm" >/dev/null

echo 'lock lifecycle: passed'
