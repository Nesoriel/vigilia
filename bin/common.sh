#!/usr/bin/env bash

set -u

VIGILIA_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}/vigilia"
VIGILIA_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}/vigilia"
VIGILIA_EVENT_LOG="$VIGILIA_STATE_HOME/events.tsv"
VIGILIA_ENV="$VIGILIA_CONFIG_HOME/vigilia.env"

mkdir -p "$VIGILIA_STATE_HOME"

if [[ -r "$VIGILIA_ENV" ]]; then
    # shellcheck disable=SC1090
    source "$VIGILIA_ENV"
fi

log_event() {
    local event="$1"
    local detail="${2:-}"
    local timestamp

    timestamp="$(date --iso-8601=seconds)"
    printf '%s\t%s\t%s\n' "$timestamp" "$event" "$detail" >> "$VIGILIA_EVENT_LOG"
    logger --tag vigilia -- "$event $detail"
}
