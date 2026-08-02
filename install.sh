#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}/vigilia"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/vigilia"
SYSTEMD_HOME="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
BIN_HOME="$HOME/.local/bin"
RECORDING_HOME="$HOME/Videos/Vigilia"

missing=()
for command in awk motion v4l2-ctl curl systemd-inhibit flock loginctl; do
    command -v "$command" >/dev/null 2>&1 || missing+=("$command")
done

if [[ -r "$CONFIG_HOME/vigilia.env" ]]; then
    # Existing users can retain only a legacy blocking lock command. New or
    # explicitly Noctalia-backed configurations must fail before installation
    # if the IPC client is unavailable.
    lock_backend="$(
        awk -F= '/^[[:space:]]*LOCK_BACKEND[[:space:]]*=/ {
            value=$2
            sub(/^[[:space:]]*/, "", value)
            sub(/[[:space:]]*$/, "", value)
            gsub(/^"/, "", value)
            gsub(/"$/, "", value)
            print value
            exit
        }' "$CONFIG_HOME/vigilia.env"
    )"
    lock_command_set="$(awk -F= '/^[[:space:]]*LOCK_COMMAND[[:space:]]*=/ { found=1 } END { print found ? 1 : 0 }' "$CONFIG_HOME/vigilia.env")"
else
    lock_backend="noctalia"
    lock_command_set=0
fi

if [[ "$lock_backend" == "noctalia" ||
    ( -z "$lock_backend" && "$lock_command_set" -eq 0 ) ]] &&
    ! command -v noctalia >/dev/null 2>&1; then
    missing+=("noctalia")
fi

if ((${#missing[@]} > 0)); then
    printf 'Vigilia installation is incomplete: missing commands: %s\n' \
        "${missing[*]}" >&2
    exit 1
fi

mkdir -p "$CONFIG_HOME" "$DATA_HOME/bin" "$SYSTEMD_HOME" \
    "$BIN_HOME" "$RECORDING_HOME"

install -m 755 "$ROOT"/bin/common.sh "$DATA_HOME/bin/common.sh"
install -m 755 "$ROOT"/bin/notify.sh "$DATA_HOME/bin/notify.sh"
install -m 755 "$ROOT"/bin/power-watch.sh "$DATA_HOME/bin/power-watch.sh"
install -m 755 "$ROOT"/bin/motion-event.sh "$DATA_HOME/bin/motion-event.sh"
install -m 755 "$ROOT"/bin/motion-format.sh "$DATA_HOME/bin/motion-format.sh"

for command in vigilia-arm vigilia-disarm vigilia-status vigilia-test-notify; do
    install -m 755 "$ROOT/bin/$command" "$BIN_HOME/$command"
done

for unit in "$ROOT"/systemd/user/*; do
    install -m 644 "$unit" "$SYSTEMD_HOME/$(basename -- "$unit")"
done

if [[ ! -e "$CONFIG_HOME/vigilia.env" ]]; then
    install -m 600 "$ROOT/config/vigilia.env.example" "$CONFIG_HOME/vigilia.env"
fi

if [[ ! -e "$CONFIG_HOME/motion.conf" ]]; then
    escaped_home="${HOME//&/\\&}"
    sed "s|@HOME@|$escaped_home|g" \
        "$ROOT/config/motion.conf.in" > "$CONFIG_HOME/motion.conf"
    chmod 600 "$CONFIG_HOME/motion.conf"
else
    printf 'Existing Motion configuration preserved: %s\n' "$CONFIG_HOME/motion.conf"
    printf '%s\n' \
        'Its requested format may differ from the current template; inspect CAMERA_FORMAT_* events after arming.'
fi

systemctl --user daemon-reload

printf 'Vigilia installed.\n'
printf 'Config: %s\n' "$CONFIG_HOME"
printf 'Run:    %s\n' "$BIN_HOME/vigilia-arm"
