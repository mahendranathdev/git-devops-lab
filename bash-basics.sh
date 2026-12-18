#!/usr/bin/env bash
# Run with Bash. This drill needs no server and makes no network requests.
set -u
service=${1:-issue-api}
if (( $# > 0 )); then shift; fi
codes=("$@")
if (( ${#codes[@]} == 0 )); then codes=(200 502 200); fi

report_status() {
    local name=$1 code=$2
    if [[ $code == 200 ]]; then
        printf 'PASS  %s  HTTP %s\n' "$name" "$code"
        return 0
    fi
    printf 'FAIL  %s  HTTP %s\n' "$name" "$code" >&2
    return 1
}

failures=0
for code in "${codes[@]}"; do
    if [[ ! $code =~ ^[1-5][0-9]{2}$ ]]; then
        printf 'Invalid HTTP status: %s\n' "$code" >&2
        exit 2
    fi
    if ! report_status "$service" "$code"; then
        failures=$((failures + 1))
    fi
done
printf 'Checks: %d | Failures: %d\n' "${#codes[@]}" "$failures"
if (( failures > 0 )); then exit 1; fi
exit 0
