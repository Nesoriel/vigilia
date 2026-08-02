#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMPDIR_TEST="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

grep -Fx 'width 640' "$ROOT/config/motion.conf.in" >/dev/null
grep -Fx 'height 480' "$ROOT/config/motion.conf.in" >/dev/null
if grep -qE '^v4l2_palette[[:space:]]' "$ROOT/config/motion.conf.in"; then
    printf 'default config must not select a device-specific V4L2 palette\n' >&2
    exit 1
fi

CONFIG_HOME="$TMPDIR_TEST/config"
DATA_HOME="$TMPDIR_TEST/data"
STATE_HOME="$TMPDIR_TEST/state"
FAKE_BIN="$TMPDIR_TEST/bin"

mkdir -p "$CONFIG_HOME/vigilia" "$DATA_HOME/bin" "$STATE_HOME/vigilia" "$FAKE_BIN"
install -m 755 "$ROOT/bin/common.sh" "$DATA_HOME/bin/common.sh"
install -m 755 "$ROOT/bin/motion-format.sh" "$DATA_HOME/bin/motion-format.sh"
install -m 755 "$ROOT/bin/vigilia-status" "$DATA_HOME/bin/vigilia-status"

cat > "$FAKE_BIN/v4l2-ctl" <<'EOF'
#!/usr/bin/env bash

if [[ "${FAKE_V4L2_FAIL:-0}" == 1 ]]; then
    exit 1
fi

width="${FAKE_WIDTH:-640}"
height="${FAKE_HEIGHT:-480}"
format="${FAKE_FORMAT:-YUYV}"

if [[ -n "${FAKE_V4L2_SEQUENCE:-}" ]]; then
    state_file="${FAKE_V4L2_STATE_FILE:?}"
    count=0
    [[ -r "$state_file" ]] && count="$(<"$state_file")"
    IFS=, read -r -a samples <<< "$FAKE_V4L2_SEQUENCE"
    sample_index="$count"
    if ((sample_index >= ${#samples[@]})); then
        sample_index=$((${#samples[@]} - 1))
    fi
    IFS=: read -r size format <<< "${samples[$sample_index]}"
    IFS=x read -r width height <<< "$size"
    printf '%s\n' "$((count + 1))" > "$state_file"
fi

cat <<FORMAT
Format Video Capture:
    Width/Height      : $width/$height
    Pixel Format      : '$format' (YUYV 4:2:2)
FORMAT
EOF
chmod 755 "$FAKE_BIN/v4l2-ctl"

cat > "$FAKE_BIN/logger" <<'EOF'
#!/usr/bin/env bash

exit 0
EOF
chmod 755 "$FAKE_BIN/logger"

cat > "$FAKE_BIN/systemctl" <<'EOF'
#!/usr/bin/env bash

printf 'inactive\n'
EOF
chmod 755 "$FAKE_BIN/systemctl"

cat > "$FAKE_BIN/motion" <<'EOF'
#!/usr/bin/env bash

exit 0
EOF
chmod 755 "$FAKE_BIN/motion"

write_config() {
    cat > "$CONFIG_HOME/vigilia/motion.conf" <<EOF
video_device /dev/video-test
width $1
height $2
EOF
}

run_probe() {
    PATH="$FAKE_BIN:$PATH" \
        XDG_CONFIG_HOME="$CONFIG_HOME" \
        XDG_DATA_HOME="$DATA_HOME" \
        XDG_STATE_HOME="$STATE_HOME" \
        FAKE_V4L2_STATE_FILE="$STATE_HOME/v4l2-count" \
        "$DATA_HOME/bin/motion-format.sh" "$CONFIG_HOME/vigilia/motion.conf"
}

assert_event() {
    local expected="$1"

    grep -F "$expected" "$STATE_HOME/vigilia/events.tsv" >/dev/null
}

write_config 640 480
FAKE_WIDTH=640 FAKE_HEIGHT=480 FAKE_FORMAT=YUYV run_probe
assert_event $'CAMERA_FORMAT_ACTIVE\trequested=640x480 actual=640x480 format=YUYV device=/dev/video-test'

write_config 1280 720
FAKE_WIDTH=640 FAKE_HEIGHT=480 FAKE_FORMAT=YUYV run_probe
assert_event $'CAMERA_FORMAT_DEGRADED\trequested=1280x720 actual=640x480 format=YUYV device=/dev/video-test'

write_config 640 480
FAKE_V4L2_FAIL=1 run_probe
assert_event $'CAMERA_FORMAT_UNKNOWN\trequested=640x480 device=/dev/video-test reason=v4l2_query_failed_or_unparseable'

rm -f "$STATE_HOME/v4l2-count"
write_config 640 480
FAKE_V4L2_SEQUENCE='320x240:YUYV,640x480:YUYV,640x480:YUYV' run_probe
tail -n 1 "$STATE_HOME/vigilia/events.tsv" | grep -F \
    $'CAMERA_FORMAT_ACTIVE\trequested=640x480 actual=640x480 format=YUYV device=/dev/video-test' >/dev/null
test "$(<"$STATE_HOME/v4l2-count")" -ge 3

cat > "$CONFIG_HOME/vigilia/motion.conf" <<'EOF'
video_device /dev/video-test
width 640
EOF
set +e
run_probe
missing_height_status=$?
set -e
test "$missing_height_status" -eq 0
assert_event $'CAMERA_FORMAT_UNKNOWN\tdevice=/dev/video-test reason=missing_height'

STATUS_OUTPUT="$(PATH="$FAKE_BIN:$PATH" XDG_STATE_HOME="$STATE_HOME" \
    "$DATA_HOME/bin/vigilia-status")"
grep -F 'Latest camera format:' <<< "$STATUS_OUTPUT" >/dev/null
grep -F $'CAMERA_FORMAT_UNKNOWN\tdevice=/dev/video-test reason=missing_height' \
    <<< "$STATUS_OUTPUT" >/dev/null

cat > "$CONFIG_HOME/vigilia/motion.conf" <<'EOF'
width 1280
height 720
EOF
INSTALL_OUTPUT="$(HOME="$TMPDIR_TEST/home" XDG_CONFIG_HOME="$CONFIG_HOME" \
    XDG_DATA_HOME="$DATA_HOME" PATH="$FAKE_BIN:$PATH" "$ROOT/install.sh")"
grep -F "Existing Motion configuration preserved: $CONFIG_HOME/vigilia/motion.conf" \
    <<< "$INSTALL_OUTPUT" >/dev/null
grep -F 'Its requested format may differ from the current template; inspect CAMERA_FORMAT_* events after arming.' \
    <<< "$INSTALL_OUTPUT" >/dev/null

printf 'motion format probe: passed\n'
