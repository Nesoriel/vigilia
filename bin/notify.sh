#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

MODE="${1:-text}"
TITLE="${2:-Vigilia}"
MESSAGE="${3:-}"
PRIORITY="${4:-3}"
FILE="${5:-}"

if [[ -z "${NTFY_TOPIC:-}" ]]; then
    exit 0
fi

NTFY_URL="${NTFY_URL:-https://ntfy.sh}"
URL="${NTFY_URL%/}/${NTFY_TOPIC}"
CURL_ARGS=(
    --fail
    --silent
    --show-error
    --connect-timeout 5
    --max-time 30
    --retry 2
)

if [[ -n "${NTFY_TOKEN:-}" ]]; then
    CURL_ARGS+=( -H "Authorization: Bearer ${NTFY_TOKEN}" )
fi

case "$MODE" in
    text)
        curl "${CURL_ARGS[@]}" \
            -H "Title: ${TITLE}" \
            -H "Priority: ${PRIORITY}" \
            --data-binary "$MESSAGE" \
            "$URL"
        ;;
    file)
        [[ -f "$FILE" ]] || {
            echo "Attachment does not exist: $FILE" >&2
            exit 1
        }
        curl "${CURL_ARGS[@]}" \
            -T "$FILE" \
            -H "Filename: $(basename -- "$FILE")" \
            -H "Title: ${TITLE}" \
            -H "Message: ${MESSAGE}" \
            -H "Priority: ${PRIORITY}" \
            "$URL"
        ;;
    *)
        echo "Unknown notification mode: $MODE" >&2
        exit 2
        ;;
esac
