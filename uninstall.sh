#!/usr/bin/env bash

set -euo pipefail

PURGE=false
[[ "${1:-}" == "--purge" ]] && PURGE=true

CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_BASE="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_BASE="${XDG_STATE_HOME:-$HOME/.local/state}"

systemctl --user stop vigilia.target >/dev/null 2>&1 || true

rm -f "$CONFIG_BASE/systemd/user/vigilia.target" \
      "$CONFIG_BASE/systemd/user/vigilia-motion.service" \
      "$CONFIG_BASE/systemd/user/vigilia-power.service" \
      "$CONFIG_BASE/systemd/user/vigilia-inhibit.service"
rm -rf "$DATA_BASE/vigilia"
rm -f "$HOME/.local/bin/vigilia-arm" \
      "$HOME/.local/bin/vigilia-disarm" \
      "$HOME/.local/bin/vigilia-status" \
      "$HOME/.local/bin/vigilia-test-notify"

if $PURGE; then
    rm -rf "$CONFIG_BASE/vigilia" "$STATE_BASE/vigilia"
fi

systemctl --user daemon-reload
printf 'Vigilia uninstalled. Recordings were left untouched.\n'
