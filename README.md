# Git & GitHub for DevOps

[167 command examples](COMMANDS.md) · [31 video chapters](VIDEO.md) · [20 interview answers](INTERVIEW.md) · [Practical labs](LABS.md)

[Git HEAD and detached HEAD](HEAD.md) · Seven-step practice lab, diagrams and commit recovery

[Git reset, revert, fork, fetch and push](UNDO-AND-REMOTES.md) · Ten practice steps, diagrams and Linux flock

[Git merge vs rebase and conflict resolution](MERGE-VS-REBASE.md) · Compare histories and resolve conflicts in a seven-step lab

[Operating systems for DevOps](OPERATING-SYSTEMS.md) · 77 playlist entries, diagrams and Linux exercises

[Python and FastAPI for DevOps](PYTHON-FASTAPI.md) · Issue tracker, syntax, video chapters and tests

## What does Git actually save?

A normal commit records the contents selected by the last `git add`. Follow one file through the diagram, then predict what each of the three read commands below will print.

```mermaid
flowchart TD
W["Working file · what you edit"] -->|git add| I["Index · next snapshot"]
I -->|git commit| L["Local branch · saved commits"]
L -->|git push| G["GitHub branch"]
G -->|git fetch| R["origin/main · local tracking reference"]
R -->|git merge origin/main| L
I -->|git restore file| W
```

### Try it in a new Linux practice directory

Use Bash and Git 2.28 or newer. The temporary directory keeps these changes separate from your existing work. The example identity applies only inside it.

```bash
mkdir -p ~/git-practice
cd "$(mktemp -d ~/git-practice/session-XXXXXX)"
git init -b main
git config user.name "Lab User"
git config user.email "lab@example.com"
echo Linux > server.txt
git add server.txt
echo DevOps > server.txt
git commit -m "Record the Linux baseline"
cat server.txt
git show :server.txt
git show HEAD:server.txt
git status --short
```

| After this action | File on disk | Index | Local HEAD | GitHub |
|---|---|---|---|---|
| Write Linux | Linux | Empty | No commit | Unchanged |
| Stage the file | Linux | Linux | No commit | Unchanged |
| Write DevOps | DevOps | Linux | No commit | Unchanged |
| Commit normally | DevOps | Linux | Linux | Unchanged |

**Why does status still report a modification?** The second write happened after staging. The commit saved Linux. The index still contains Linux and matches HEAD, so there is nothing staged for the next commit. The working file contains DevOps. No push occurred.

## Choose a command by task

1. [Install and configure](COMMANDS.md#install-and-configure)
2. [Start and inspect](COMMANDS.md#start-and-inspect)
3. [Choose changes and commit](COMMANDS.md#choose-changes-and-commit)
4. [Read history and compare](COMMANDS.md#read-history-and-compare)
5. [Unstage, undo and recover](COMMANDS.md#unstage-undo-and-recover)
6. [Files and exclusions](COMMANDS.md#files-and-exclusions)
7. [Branches and merges](COMMANDS.md#branches-and-merges)
8. [Remotes and synchronization](COMMANDS.md#remotes-and-synchronization)
9. [Pause, replay and release](COMMANDS.md#pause-replay-and-release)
10. [GitHub CLI](COMMANDS.md#github-cli)

## Run the practical labs

Clone the private repository using an account with access and a configured SSH key. The scripts run in separate temporary repositories. Inspect each script before running it as a regular Linux user.

```bash
git clone git@github.com:mahendranathdev/git-devops-lab.git
cd git-devops-lab
bash lab.sh
bash conflict.sh
```

The first lab builds a monitoring script, merges a CPU feature, stashes a kernel check and tags a release. The second deliberately creates a port conflict, then resolves it. Keep terminal output with host details private.

For the interactive version, open **web/git.html** in a browser after cloning. Keep the two JavaScript files beside it. You can also [open the hosted replay](https://devops-sprint-mp-2714.yellowdrift128.chatgpt.site/git.html) if you have access.
