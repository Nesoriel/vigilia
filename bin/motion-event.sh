#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

ACTION="${1:-unknown}"
EVENT_ID="${2:-unknown}"
FILE="${3:-}"

notify_event() {
    "$SCRIPT_DIR/notify.sh" "$@" >/dev/null 2>&1 || {
        log_event "NOTIFY_FAILED" "title=${2:-unknown}"
        return 0
    }
}

case "$ACTION" in
    start)
        log_event "MOTION_START" "event=$EVENT_ID"
        notify_event text "Vigilia detected movement" \
            "Camera motion detected; event: $EVENT_ID" 4
        ;;
    picture)
        log_event "PICTURE_SAVED" "event=$EVENT_ID file=$FILE"
        notify_event file "Vigilia motion capture" \
            "Movement detected; event: $EVENT_ID" 5 "$FILE"
        ;;
    movie)
        log_event "MOVIE_SAVED" "event=$EVENT_ID file=$FILE"
        ;;
    camera-lost)
        log_event "CAMERA_LOST" "camera unavailable"
        notify_event text "Vigilia camera unavailable" \
            "The camera was disconnected, disabled, or cannot be read." 5
        ;;
    camera-found)
        log_event "CAMERA_FOUND" "camera available"
        notify_event text "Vigilia camera restored" \
            "The camera is available again." 3
        ;;
    *)
        log_event "UNKNOWN_MOTION_EVENT" \
            "action=$ACTION event=$EVENT_ID file=$FILE"
        ;;
esac
