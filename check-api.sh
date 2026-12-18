#!/usr/bin/env bash
# Run against a local lab instance of the FastAPI issue tracker.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
port=${PORT-8000}
if [[ ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
    printf 'PORT must be 1 to 65535 without leading zeros.\n' >&2
    exit 2
fi
for tool in python curl; do
    if ! command -v "$tool" >/dev/null; then
        printf 'Missing command: %s\n' "$tool" >&2
        exit 2
    fi
done
if ! python -m unittest -v test_issue_api; then
    printf 'Unit tests failed. Skipping HTTP checks.\n' >&2
    exit 1
fi

check_path() {
    local path=$1 status
    if status=$(curl -q --fail --silent --show-error --noproxy '*' --max-time 5 \
        -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port$path"); then
        if [[ $status == 200 ]]; then
            printf 'PASS  %s  HTTP %s\n' "$path" "$status"
            return 0
        fi
        printf 'Expected HTTP 200 for %s, got %s\n' "$path" "$status" >&2
    else
        local rc=$?
        printf 'Request failed for %s, curl %s, got %s\n' "$path" "$rc" "$status" >&2
    fi
    return 1
}
check_path /
check_path /api/v1/issues
printf 'Unit tests and both HTTP checks passed.\n'
