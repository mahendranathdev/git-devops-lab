#!/usr/bin/env bash
# Only use with an isolated, local Docker daemon on a dedicated lab worker.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
commit=$(git rev-parse --short=12 HEAD)
suffix=$(python3 -c 'import secrets; print(secrets.token_hex(5))')
export LAB_TAG="$commit-$suffix"
export LAB_PORT=18081
dc=(docker compose -p "issueci-$suffix" -f compose.lab.yaml)
"${dc[@]}" config -q
cleanup() {
    local result=$?
    trap - EXIT
    if (( result != 0 )); then
        "${dc[@]}" logs --tail 30 api >&2 || true
    fi
    # Remove only this randomly named CI project's disposable data.
    "${dc[@]}" down -v || result=1
    exit "$result"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
"${dc[@]}" up --build --wait --wait-timeout 90
PATH="$PWD/.venv/bin:$PATH" PORT="$LAB_PORT" bash check-api.sh
echo "Checked local image issue-api-lab:$LAB_TAG"
