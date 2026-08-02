#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
OUTPUT="${1:-$ROOT/artifacts/vigilia-diagnostics-$TIMESTAMP.txt}"

mkdir -p "$(dirname -- "$OUTPUT")"
umask 077

section() {
    printf '\n## %s\n\n' "$1"
}

run() {
    printf '$'
    printf ' %q' "$@"
    printf '\n'
    "$@" 2>&1 || true
}

{
    printf '# Vigilia diagnostics\n'
    printf 'generated_at=%s\n' "$(date --iso-8601=seconds)"
    printf 'repository=%s\n' "$ROOT"

    section "Repository"
    run git -C "$ROOT" status --short --branch
    run git -C "$ROOT" rev-parse HEAD

    section "System"
    run uname -a
    if [[ -r /etc/os-release ]]; then
        cat /etc/os-release
    fi
    run systemctl --version

    section "Tool versions"
    run bash --version
    run motion -h
    run v4l2-ctl --version
    run hermes --version

    section "Video devices"
    run v4l2-ctl --list-devices
    for device in /dev/video*; do
        [[ -e "$device" ]] || continue
        run v4l2-ctl -d "$device" --all
    done

    section "Power supplies"
    for supply in /sys/class/power_supply/*; do
        [[ -d "$supply" ]] || continue
        printf '[%s]\n' "$(basename "$supply")"
        for field in type online status capacity manufacturer model_name; do
            if [[ -r "$supply/$field" ]]; then
                printf '%s=%s\n' "$field" "$(cat "$supply/$field")"
            fi
        done
        printf '\n'
    done

    section "Vigilia services"
    run systemctl --user --no-pager --full status \
        vigilia.target \
        vigilia-motion.service \
        vigilia-power.service \
        vigilia-inhibit.service

    section "Recent journal"
    run journalctl --user \
        -u vigilia.target \
        -u vigilia-motion.service \
        -u vigilia-power.service \
        -u vigilia-inhibit.service \
        -n 250 --no-pager

    section "Recent event timeline"
    event_log="${XDG_STATE_HOME:-$HOME/.local/state}/vigilia/events.tsv"
    if [[ -r "$event_log" ]]; then
        tail -n 100 "$event_log"
    else
        printf 'event log not found: %s\n' "$event_log"
    fi

    section "Capture metadata"
    capture_dir="$HOME/Videos/Vigilia"
    if [[ -d "$capture_dir" ]]; then
        find "$capture_dir" -maxdepth 1 -type f \
            -printf '%TY-%Tm-%Td %TH:%TM:%TS size=%s name=%f\n' | sort | tail -n 100
    else
        printf 'capture directory not found: %s\n' "$capture_dir"
    fi

    section "Privacy note"
    printf '%s\n' \
        'This report intentionally does not read vigilia.env, ntfy topics/tokens, image contents, or video contents.' \
        'Review hostnames, usernames, device serials, home paths, and journal text before sharing.'
} > "$OUTPUT"

chmod 600 "$OUTPUT"
printf 'diagnostics written to %s\n' "$OUTPUT"
