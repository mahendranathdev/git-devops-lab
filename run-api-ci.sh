#!/usr/bin/env bash
# Use a dedicated Linux lab worker with an unused loopback port.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export PORT=${PORT-18080}
if [[ ! $PORT =~ ^[1-9][0-9]{0,4}$ ]] || (( PORT > 65535 )); then
    echo 'Invalid PORT' >&2
    exit 2
fi
work=$(mktemp -d)
server_pid=''
cleanup() {
    if [[ -n $server_pid ]]; then
        kill "$server_pid" 2>/dev/null || true
        wait "$server_pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
HOME="$work" python -m uvicorn issue_api:app --host 127.0.0.1 \
    --port "$PORT" --workers 1 >"$work/server.log" 2>&1 &
server_pid=$!
for attempt in {1..30}; do
    if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
    if grep -q 'Uvicorn running on' "$work/server.log"; then
        bash check-api.sh
        kill -0 "$server_pid"
        echo 'CI lab passed'
        exit 0
    fi
    sleep 0.5
done
echo 'Lab server exited or did not start within 15 seconds.' >&2
tail -n 8 "$work/server.log" >&2
exit 1
