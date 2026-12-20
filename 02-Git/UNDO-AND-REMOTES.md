# Git reset, revert, fork, fetch and push

[Home](../README.md) · [HEAD explained](HEAD.md) · [Undo lab](#undo-lab) · [Remote lab](#remote-lab) · [Linux flock](#linux-flock)

A deployment config used port 8080. Your last commit changed it to 9090. You need to undo that decision. **Should the change stay ready to commit, stay only in your editor, disappear from your files, or be reversed in shared history?** That question selects the command.

## Choose the command

Assume a clean checkout at commit B, with B’s parent A. Each row starts independently at B. These are the commit forms of reset, without a file path.

| Goal | Command | Current commit | Index | Working file | Short status |
|---|---|---|---|---|---|
| Rewrite my local commit | `git reset --soft HEAD~1` | A | 9090 | 9090 | `M  app.conf` |
| Choose what to stage again | `git reset --mixed HEAD~1` | A | 8080 | 9090 | ` M app.conf` |
| Discard the local experiment | `git reset --hard HEAD~1` | A | 8080 | 8080 | clean |
| Cancel a published change | `git revert --no-edit HEAD` | New C | 8080 | 8080 | clean |

### Three places to inspect

```mermaid
flowchart TD
    W["Working tree · file on disk"] -->|git add| I["Index · next snapshot"]
    I -->|git commit| H["Committed snapshot at HEAD"]
    W -->|compare to index| D["git diff"]
    I -->|compare to HEAD| S["git diff --cached"]
    W -->|compare to HEAD| T["git diff HEAD"]
```

- **HEAD** usually points to the checked-out branch. That branch names a commit. With detached HEAD, the commit is referenced directly. HEAD~1 follows one first-parent link.
- **Index** means staging area. It stores the snapshot proposed for the next ordinary commit. Editing a file after git add leaves its staged version unchanged.
- **Working tree** means the files you edit. Plain git diff reports unstaged tracked differences. Newly untracked files appear in git status.
- In short status, the first column describes the index compared with HEAD. The second describes your working tree compared with the index. An M in each column means you staged a change and edited the file again.

### What actually moves?

```mermaid
flowchart TD
    B["Start at B · port 9090"] --> Q{"Keep B in this branch history?"}
    Q -->|Yes| R["Revert B · add inverse commit C"]
    Q -->|No| A["Reset branch tip to A · port 8080"]
    A --> S["Soft · leave index and files alone"]
    A --> M["Mixed · reset index to A"]
    A --> H["Hard · reset index and tracked files to A"]
```

A reset changes the current branch locally. It leaves other branches and GitHub alone. A displaced commit can remain reachable through other references or the local reflog. A revert applies the inverse patch on top of the current state, normally recording a new commit. Reverting an older commit can preserve later unrelated changes and can conflict with overlapping ones.

**Before undoing real work**, inspect `git status`, `git diff`, `git diff --cached` and `git log -3 --oneline`. A backup branch saves a commit only. Save uncommitted work separately, for example with `git stash push -u -m "Before reset"` and confirm it appears in `git stash list`. That includes untracked files but excludes ignored files. Keep separate backups of anything irreplaceable.

## Undo lab

Use Bash with Git 2.28 or newer. Run the blocks in order in the same terminal. The lab creates a temporary directory and uses a different branch per experiment so each command starts from the same commit. Never paste the hard reset into a project you care about.

### 1. Create a repeatable starting point

```bash
lab=$(mktemp -d) && cd "$lab" || exit 1
git init -b main
git config user.name "Practice User"
git config user.email "practice@example.invalid"
echo 'PORT=8080' > app.conf
git add app.conf
git commit -m "A - use port 8080"
echo 'PORT=9090' > app.conf
git add app.conf
git commit -m "B - try port 9090"
git branch baseline
git log --oneline --decorate
```

The baseline branch pins B. The helper below reads the same path from all three places. An empty status means the tracked snapshots agree and there are no reported untracked files.

```bash
inspect_port_lab() {
    git log -1 --format='%s'
    printf 'HEAD    ' && git show HEAD:app.conf
    printf 'Index   ' && git show :app.conf
    printf 'Disk    ' && cat app.conf
    git status --short
}
inspect_port_lab
```

Expect 9090 three times. Predict which numbers will change before running each block.

### 2. Soft reset keeps the next commit ready

```bash
git switch -c soft-demo baseline
git reset --soft HEAD~1
inspect_port_lab
git diff --cached
git diff
git commit -m "Use 9090 for the staging service"
```

Expect 8080, 9090, 9090. The staged diff shows the port change. The ordinary diff is empty. The replacement commit needs no additional add. For just the last message, git commit --amend is shorter. Soft reset can also combine several unpublished commits by moving back multiple parents and committing once.

### 3. Mixed reset lets you stage again

```bash
git switch -c mixed-demo baseline
git reset --mixed HEAD~1
inspect_port_lab
git diff --cached
git diff
git add app.conf
git commit -m "Restage the port change"
```

Expect 8080, 8080, 9090. The change is now unstaged. Mixed is the default, so `git reset HEAD~1` does the same thing. Use `git add -p` for interactive selection of individual hunks. A newly added file absent from the target commit can become untracked.

**Only want to unstage one file?** Use `git restore --staged app.conf` or `git reset HEAD -- app.conf`. The path form copies that index entry from HEAD without moving your branch. In contrast, `git reset HEAD~1` moves the branch.

### 4. Hard reset and rescue

**Data loss warning.** Hard reset overwrites staged and unstaged tracked changes. Untracked paths that obstruct checkout can also be removed. It does not generally clean every untracked file. In this block the 7070 edit is intentionally disposable.

```bash
git switch -c hard-demo baseline
echo 'PORT=7070' > app.conf
inspect_port_lab
git reset --hard HEAD~1
inspect_port_lab
git reflog -4
git show --stat ORIG_HEAD
git branch rescued-port ORIG_HEAD
git show rescued-port:app.conf
```

Before reset, expect 9090, 9090, 7070. Afterwards all three show 8080. The rescued branch recovers committed 9090. The 7070 edit was never committed, so the reflog cannot bring it back.

ORIG_HEAD is the pre-reset tip here. Later operations can replace it. If time has passed, inspect `git reflog`, identify the correct commit by message and hash, verify it with git show, then create a new branch at that hash. Reflog entries are local and expire.

### 5. Revert preserves history

```bash
git switch -c revert-demo baseline
git revert --no-edit HEAD
inspect_port_lab
git log -3 --oneline
git diff baseline~1 HEAD
```

Expect three 8080 values and an empty diff. The snapshots match, but the histories differ.

```mermaid
flowchart TD
    R["revert-demo"] --> C["C · inverse of B · 8080"]
    C -->|parent| B["B · 9090"]
    K["baseline"] --> B
    B -->|parent| A["A · 8080"]
    H["hard-demo"] --> A
```

The arrows point to parents. You can still inspect B and see when the rollback happened. The flag --no-edit accepts Git’s generated message. A revert changes source history. A running service only changes when your deployment process applies the new version.

### 6. Revert an older commit while keeping later work

```bash
git switch -c shared-demo baseline
echo 'LOG_LEVEL=info' > logging.conf
git add logging.conf
git commit -m "Add independent logging settings"
git revert --no-edit baseline
cat app.conf logging.conf
git log --oneline -4
```

The port is back at 8080 and logging stays at info. Here baseline names the commit you want to undo. Resetting to A would also move the branch behind the logging change.

If a revert conflicts, run `git status`, resolve the listed files, stage each resolved path and run `git revert --continue`. To cancel an in-progress revert, use `git revert --abort`. For a merge, first inspect its parent order with `git show -s --format='%P' MERGE_HASH`. The command `git revert -m 1 MERGE_HASH` reverses the merge relative to parent one. Verify that this is the line you intend to keep. Reverting a merge does not remove its ancestry, so merging the same commits again may not restore the changes.

## Fork, fetch, pull and push

| Term | Direction | What it does |
|---|---|---|
| GitHub fork | Original GitHub repository to your GitHub account | Creates a related repository under your account when permissions allow. |
| git clone | Remote to computer | Creates a local repository and usually checks out its default branch. |
| git fetch origin | Remote to local Git data | Downloads missing objects and updates configured remote-tracking refs such as origin/main. Your checked-out main and files stay put under normal configuration. |
| git pull --ff-only | Remote to current branch | Fetches and permits only a fast-forward update when integration is needed. Diverged history is refused. |
| git push -u origin feature | Local branch to remote branch | Publishes commits and sets the tracking relationship after success. Uncommitted file edits stay local. |
| Pull request | GitHub branch to proposed base branch | Asks maintainers to review and merge your changes. Opening one does not itself merge the branches. |

```mermaid
flowchart TD
    U["Original GitHub project · upstream"] -->|Fork on GitHub| F["Your GitHub fork · origin"]
    F -->|git clone| L["Local repository"]
    U -->|git fetch upstream| T["Local upstream/main"]
    T -->|git merge --ff-only upstream/main| M["Local main"]
    L --> M
    M -->|git switch -c feature| D["Local feature branch"]
    D -->|git push -u origin feature| F
    F -->|Pull request| U
```

**Origin** and **upstream** are conventional remote names. Your current repository can have just origin. A remote named upstream is separate from a branch’s upstream tracking setting. Check actual mappings with `git remote -v` and `git branch -vv`. A fork is optional when you can already push branches to the same repository.

## Remote lab

Continue in the same Bash session. This exercise creates a local bare repository, which accepts pushes like a remote, and two clones. It never contacts GitHub.

### 7. Publish a change from one clone

```bash
cd "$lab" || exit 1
git init --bare -b main "$lab/server.git"
git remote add origin "$lab/server.git"
git push -u origin main
git clone "$lab/server.git" "$lab/alex"
git clone "$lab/server.git" "$lab/sam"
cd "$lab/alex" || exit 1
git config user.name "Alex"
git config user.email "alex@example.invalid"
echo 'PORT=8181' > app.conf
git add app.conf
git commit -m "Set port to 8181"
git push origin main
```

The first push explicitly names main even though shared-demo was checked out. Only main was published. Alex’s second push advances the server’s main. Sam’s clone does not automatically update.

### 8. Fetch first and inspect before merging

```bash
cd "$lab/sam" || exit 1
git remote -v
git fetch origin
git branch -vv
git log --oneline main..origin/main
git diff main origin/main -- app.conf
cat app.conf
git show origin/main:app.conf
git merge --ff-only origin/main
cat app.conf
```

After fetch, Sam’s disk still reads 9090. The local reference origin/main now shows 8181. The merge advances main and updates the disk to 8181. The range main..origin/main lists commits reachable from origin/main that local main lacks.

```mermaid
flowchart TD
    A["Alex pushes 8181"] --> S["Server main · 8181"]
    S -->|Sam fetches| O["Sam origin/main · 8181"]
    M["Sam main · 9090"] -->|fast-forward| N["Sam main · 8181"]
    O -->|target| N
```

### 9. Push a separate feature safely

```bash
git config user.name "Sam"
git config user.email "sam@example.invalid"
git switch -c docs/port
echo 'The service listens on 8181.' > PORT.md
git add PORT.md
git commit -m "Document the service port"
git push -u origin docs/port
git branch -vv
git ls-remote --heads origin
```

The server now has main and docs/port. Publishing the branch left main unchanged. On GitHub you could now open a pull request. If a push is rejected because remote work has advanced, fetch and compare with `git log --oneline --left-right HEAD...@{upstream}` on a tracking branch. Integrate the other work according to the team’s workflow. Avoid force-pushing shared history after reset.

### GitHub fork workflow

For a project you want to contribute to, choose **Fork** on GitHub, select your account and create the fork. Substitute the actual repository URLs and default branch in this example. The first URL is your fork, the second is the original. Use a fresh directory.

```bash
git clone https://github.com/YOUR-ACCOUNT/PROJECT.git
cd PROJECT || exit 1
git remote add upstream https://github.com/ORIGINAL-OWNER/PROJECT.git
git fetch upstream
git switch main
git merge --ff-only upstream/main
git push origin main
git switch -c docs/clarify-port
# Edit README.md and save your changes first.
git add README.md
git diff --cached
git commit -m "Clarify the service port"
git push -u origin docs/clarify-port
```

Open a pull request from your fork’s docs/clarify-port into the original project’s main branch. If the fast-forward fails, stop and compare histories before continuing.

## Linux flock

Linux flock is a file-locking utility. It is useful when a backup scheduled every five minutes sometimes takes eight minutes. Two cooperating jobs can use the same exclusive lock to avoid overlapping. It is independent of Git and GitHub.

### 10. Simulate a busy backup lock on Linux

Run with Bash and util-linux in the same temporary lab. File descriptor 9 holds the first lock. The second command opens the same path independently and attempts to acquire another lock.

```bash
lockfile="$lab/backup.lock"
(
    flock -x 9 || exit 1
    if flock -n -E 75 "$lockfile" echo "Second job started"; then
        echo "Unexpected second lock"
    else
        echo "Second attempt returned $?"
    fi
) 9>"$lockfile"
flock -n "$lockfile" echo "Lock released. Backup can run."
```

Expect return code 75 followed by the successful message. The subshell closes descriptor 9 on exit. The file may remain on disk after the lock is released. Deleting a live lock file can let another process lock a different file at the same path.

| Option | Purpose |
|---|---|
| `-x` | Exclusive access, the default. |
| `-s` | Shared access for cooperating readers. |
| `-n` | Fail immediately if busy. |
| `-w 30` | Wait at most 30 seconds. |
| `-E 75` | Choose exit code 75 for a lock conflict or timeout. |

Example for an existing backup script in a writable, private directory on one Linux host:

```bash
flock -n -E 75 "$HOME/backup.lock" bash "$HOME/backup.sh"
```

All competing jobs must use the same lock. An unrelated program can ignore an advisory lock. Independent local locks on different hosts cannot coordinate a cluster.

## Interview check

<details>
<summary>I committed too early and want to add a forgotten file. Which reset?</summary>

Soft reset keeps the index intact. Stage the missing file and commit again. For a single unpublished commit, staging the file and using git commit --amend is also enough.

</details>

<details>
<summary>Why does a fetch show new commits but my editor still shows the old code?</summary>

Fetch updated the remote-tracking reference. Your working tree follows the checked-out local branch. Compare the two snapshots before merging.

</details>

<details>
<summary>Can I always recover a hard reset with reflog?</summary>

No. Reflog records previous reference positions and may help recover committed snapshots. It does not make a backup of unstaged file contents.

</details>

[Git reset](https://git-scm.com/docs/git-reset) · [Git revert](https://git-scm.com/docs/git-revert) · [Git fetch](https://git-scm.com/docs/git-fetch) · [Git push](https://git-scm.com/docs/git-push) · [GitHub forks](https://docs.github.com/en/get-started/quickstart/fork-a-repo) · [flock manual](https://man7.org/linux/man-pages/man1/flock.1.html)
