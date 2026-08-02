#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

DISCONNECT_FILE="$VIGILIA_STATE_HOME/ac-disconnected.epoch"

notify_event() {
    "$SCRIPT_DIR/notify.sh" "$@" >/dev/null 2>&1 || {
        log_event "NOTIFY_FAILED" "title=${2:-unknown}"
        return 0
    }
}

find_ac_online_file() {
    local device type

    if [[ -n "${VIGILIA_AC_PATH:-}" && -r "${VIGILIA_AC_PATH}" ]]; then
        printf '%s\n' "$VIGILIA_AC_PATH"
        return 0
    fi

    for device in /sys/class/power_supply/*; do
        [[ -r "$device/type" && -r "$device/online" ]] || continue
        type="$(<"$device/type")"
        if [[ "$type" == "Mains" ]]; then
            printf '%s\n' "$device/online"
            return 0
        fi
    done

    return 1
}

battery_info() {
    local battery capacity="unknown" status="unknown"

    for battery in /sys/class/power_supply/BAT*; do
        [[ -e "$battery" ]] || continue
        [[ -r "$battery/capacity" ]] && capacity="$(<"$battery/capacity")%"
        [[ -r "$battery/status" ]] && status="$(<"$battery/status")"
        printf 'battery=%s status=%s' "$capacity" "$status"
        return 0
    done

    printf 'battery=unknown status=unknown'
}

AC_FILE="$(find_ac_online_file)" || {
    log_event "POWER_WATCH_ERROR" "no type=Mains power supply found"
    notify_event text "Vigilia power monitor failed" \
        "No AC power status interface was found." 5
    exit 1
}

PREVIOUS="$(tr -d '\n' < "$AC_FILE")"
log_event "POWER_WATCH_STARTED" "source=$AC_FILE ac=$PREVIOUS $(battery_info)"

if [[ "$PREVIOUS" == "0" ]]; then
    date +%s > "$DISCONNECT_FILE"
    notify_event text "Vigilia: AC power is already offline" \
        "Monitoring started while AC power was disconnected; $(battery_info)" 4
fi

while sleep 1; do
    if [[ ! -r "$AC_FILE" ]]; then
        log_event "POWER_SOURCE_LOST" "source=$AC_FILE"
        sleep 5
        continue
    fi

    CURRENT="$(tr -d '\n' < "$AC_FILE")"
    [[ "$CURRENT" == "$PREVIOUS" ]] && continue

    case "${PREVIOUS}:${CURRENT}" in
        1:0)
            disconnected_at="$(date +%s)"
            printf '%s\n' "$disconnected_at" > "$DISCONNECT_FILE"
            detail="$(battery_info)"
            log_event "AC_DISCONNECTED" "$detail source=$AC_FILE"
            notify_event text "Vigilia: laptop power disconnected" \
                "AC power was disconnected; $detail" 5
            ;;
        0:1)
            reconnected_at="$(date +%s)"
            duration="unknown"
            if [[ -r "$DISCONNECT_FILE" ]]; then
                disconnected_at="$(<"$DISCONNECT_FILE")"
                if [[ "$disconnected_at" =~ ^[0-9]+$ ]]; then
                    duration="$((reconnected_at - disconnected_at))s"
                fi
                rm -f "$DISCONNECT_FILE"
            fi
            detail="$(battery_info)"
            log_event "AC_RECONNECTED" \
                "duration=$duration $detail source=$AC_FILE"
            notify_event text "Vigilia: laptop power restored" \
                "AC power was restored; outage duration: $duration; $detail" 3
            ;;
        *)
            log_event "AC_STATE_CHANGED" \
                "old=$PREVIOUS new=$CURRENT $(battery_info)"
            ;;
    esac

    PREVIOUS="$CURRENT"
done
