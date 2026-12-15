#!/usr/bin/env bash
set -euo pipefail
lab=$(mktemp -d)
echo "Practice folder: $lab"
cd "$lab"
git init -b main
git config user.name "Practice User"
git config user.email "lab@example.com"
echo Linux > server.txt
git add server.txt
echo DevOps > server.txt
git commit -m "Record Linux baseline"
cat server.txt
git show :server.txt
git show HEAD:server.txt
git add server.txt
git commit -m "Record DevOps edit"
cat > monitor.sh <<'SCRIPT'
#!/usr/bin/env bash
echo "Server health"
hostname
uptime
free -h
df -h
date
SCRIPT
chmod +x monitor.sh
./monitor.sh
git add monitor.sh
git commit -m "feat: add Linux server monitoring"
git switch -c feature-cpu
echo 'lscpu' >> monitor.sh
git diff
git add monitor.sh
git commit -m "feat: add CPU information"
git switch main
git merge --ff-only feature-cpu
echo 'uname -r' >> monitor.sh
git stash push -m "Add kernel information"
git stash list
git stash pop
git add monitor.sh
git commit -m "feat: display kernel version"
git tag -a v1.0.0 -m "Linux monitoring version 1.0"
git log --oneline --graph --all --decorate
git status --short
