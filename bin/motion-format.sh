#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

CONFIG_FILE="${1:-$VIGILIA_CONFIG_HOME/motion.conf}"
PROBE_ATTEMPTS=3
PROBE_INTERVAL_SECONDS=1
ACTUAL_SIZE=""
PIXEL_FORMAT=""

read_config_value() {
    local key="$1"
    local value

    value="$(awk -v key="$key" '$1 == key { print $2; exit }' "$CONFIG_FILE" 2>/dev/null)"
    [[ -n "$value" ]] || return 1
    printf '%s\n' "$value"
}

DEVICE="$(read_config_value video_device)" || {
    log_event "CAMERA_FORMAT_UNKNOWN" "reason=missing_video_device config=$CONFIG_FILE"
    exit 0
}
REQUESTED_WIDTH="$(read_config_value width)" || {
    log_event "CAMERA_FORMAT_UNKNOWN" "device=$DEVICE reason=missing_width"
    exit 0
}
REQUESTED_HEIGHT="$(read_config_value height)" || {
    log_event "CAMERA_FORMAT_UNKNOWN" "device=$DEVICE reason=missing_height"
    exit 0
}

for ((attempt = 1; attempt <= PROBE_ATTEMPTS; attempt++)); do
    ACTUAL_SIZE=""
    PIXEL_FORMAT=""
    FORMAT_OUTPUT="$(v4l2-ctl -d "$DEVICE" --get-fmt-video 2>/dev/null)" || FORMAT_OUTPUT=""

    if [[ -n "$FORMAT_OUTPUT" ]]; then
        ACTUAL_SIZE="$(awk -F: '/Width\/Height/ { gsub(/[[:space:]]/, "", $2); print $2; exit }' <<< "$FORMAT_OUTPUT")"
        PIXEL_FORMAT="$(awk -F"'" '/Pixel Format/ { print $2; exit }' <<< "$FORMAT_OUTPUT")"
    fi

    if ((attempt < PROBE_ATTEMPTS)); then
        sleep "$PROBE_INTERVAL_SECONDS"
    fi
done

if [[ ! "$ACTUAL_SIZE" =~ ^[0-9]+/[0-9]+$ || -z "$PIXEL_FORMAT" ]]; then
    log_event "CAMERA_FORMAT_UNKNOWN" \
        "requested=${REQUESTED_WIDTH}x${REQUESTED_HEIGHT} device=$DEVICE reason=v4l2_query_failed_or_unparseable"
    exit 0
fi

ACTUAL_SIZE="${ACTUAL_SIZE//\//x}"
DETAIL="requested=${REQUESTED_WIDTH}x${REQUESTED_HEIGHT} actual=$ACTUAL_SIZE format=$PIXEL_FORMAT device=$DEVICE"

if [[ "$ACTUAL_SIZE" == "${REQUESTED_WIDTH}x${REQUESTED_HEIGHT}" ]]; then
    log_event "CAMERA_FORMAT_ACTIVE" "$DETAIL"
else
    log_event "CAMERA_FORMAT_DEGRADED" "$DETAIL"
fi
