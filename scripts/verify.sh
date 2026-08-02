#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

required=(
    AGENTS.md
    README.md
    install.sh
    uninstall.sh
    config/motion.conf.in
    config/vigilia.env.example
    systemd/user/vigilia.target
    systemd/user/vigilia-motion.service
    systemd/user/vigilia-power.service
    systemd/user/vigilia-inhibit.service
)

for path in "${required[@]}"; do
    [[ -e "$path" ]] || {
        printf 'missing required path: %s\n' "$path" >&2
        exit 1
    }
done

mapfile -t shell_files < <(
    {
        printf '%s\n' install.sh uninstall.sh
        find bin scripts -maxdepth 1 -type f -print
    } | sort -u
)

for file in "${shell_files[@]}"; do
    [[ -f "$file" ]] || continue
    bash -n "$file"

    first_line="$(head -n 1 "$file")"
    if [[ "$first_line" != '#!/usr/bin/env bash' && "$first_line" != '#!/bin/bash' ]]; then
        printf 'invalid or missing Bash shebang: %s\n' "$file" >&2
        exit 1
    fi
done

printf 'bash syntax: ok (%d files)\n' "${#shell_files[@]}"

./scripts/test-motion-format.sh
./scripts/test-lock-lifecycle.sh

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -x "${shell_files[@]}"
    printf 'shellcheck: ok\n'
else
    printf 'shellcheck: skipped (not installed)\n'
fi

if grep -RInE '^(stream_port|webcontrol_port)[[:space:]]+[1-9][0-9]*' config; then
    printf 'network control/stream port is enabled in a default config\n' >&2
    exit 1
fi

printf 'default network exposure: disabled\n'
printf 'verification: passed\n'
