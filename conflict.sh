#!/usr/bin/env bash
set -euo pipefail
lab=$(mktemp -d)
echo "Practice folder: $lab"
cd "$lab"
git init -b main
git config user.name "Practice User"
git config user.email "lab@example.com"
echo PORT=8080 > app.conf
git add app.conf
git commit -m "Configure port"
git switch -c dev-port
echo PORT=9090 > app.conf
git commit -am "Development port"
git switch main
echo PORT=8081 > app.conf
git commit -am "Change main port"
if git merge dev-port; then exit 1; fi
git status --short
cat app.conf
grep -q '^<<<<<<<' app.conf
echo PORT=9090 > app.conf
git add app.conf
git diff --cached
git commit -m "Resolve port conflict in favour of 9090"
git status --short
