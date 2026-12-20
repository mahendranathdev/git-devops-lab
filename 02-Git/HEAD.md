# Git HEAD and detached HEAD

[Home](../README.md) · [Command handbook](COMMANDS.md) · [Practice lab](#practice-lab) · [Recovery](#recover-a-detached-commit) · [Quick reference](#quick-reference)

**HEAD answers “What do I have checked out?”** Normally it names a local branch, and that branch points to a commit. When detached, HEAD points directly to a commit. The difference matters when you make your next commit.

Imagine main and dev both point to C. You commit D. Which branch moves?

```mermaid
flowchart TD
    H["HEAD attached to dev"] --> D["dev"]
    D --> N["D · new commit"]
    N --> C["C · previous commit"]
    M["main"] --> C
    C --> B["B"]
    B --> A["A"]
```

Only dev advances. Follow the arrows from HEAD to find your checkout. Arrows between commits point back to parents.

```mermaid
flowchart TD
    H["Detached HEAD"] --> N["D · new commit"]
    N --> C["C · previous commit"]
    M["main"] --> C
    D["dev"] --> C
    C --> B["B"]
    B --> A["A"]
```

With detached HEAD, neither branch advances. D is a real commit. Create a branch pointing to D before switching away if you want to keep the work. Detachment is useful for testing an older release or reproducing a CI build.

## Read your current position

```bash
git status
git branch --show-current
git log -1 --oneline --decorate
git rev-parse HEAD
git symbolic-ref --short -q HEAD || echo "Detached HEAD"
```

- In `(HEAD -> main)`, the arrow identifies the active branch. Other labels at the same commit do not make those branches active.
- When detached, the branch name is blank but `git rev-parse HEAD` still returns a commit ID.
- Before the very first commit, HEAD can name a branch such as main with no commit yet. In that case `git rev-parse HEAD` fails. This is an **unborn branch**, different from detached HEAD.
- The working tree holds your files. The index holds your staged snapshot. HEAD usually resolves to the last checked-out commit. Editing or staging a file leaves HEAD in place.

## Practice lab

Use Bash on Linux or Git Bash with Git 2.28 or newer. Run the numbered blocks in order in one terminal. They create a disposable repository with local-only identity settings. No network, push or changes to your existing project are needed.

### 1. Create three versions

```bash
lab=$(mktemp -d) && cd "$lab" || exit 1
pwd
git init -b main
git config user.name "Git Lab"
git config user.email "lab@example.invalid"

echo "Version 1" > app.txt
git add app.txt
git commit -m "First commit"

echo "Version 2" >> app.txt
git add app.txt
git commit -m "Second commit"

echo "Version 3" >> app.txt
git add app.txt
git commit -m "Third commit"
git log --oneline --decorate
cat .git/HEAD
```

The first redirection creates the file. The double redirections append lines. The log starts with Third commit and the label `HEAD -> main`. The file contains `ref: refs/heads/main`. In a linked worktree use `cat "$(git rev-parse --git-path HEAD)"`. Let Git manage this file.

### 2. Read history without changing your files

```bash
git show HEAD:app.txt
git show HEAD~1:app.txt
git show HEAD~2:app.txt
git diff HEAD~1 HEAD -- app.txt
git status --short
```

| Expression | Expected lines |
|---|---|
| `HEAD:app.txt` | Version 1, Version 2, Version 3 |
| `HEAD~1:app.txt` | Version 1, Version 2 |
| `HEAD~2:app.txt` | Version 1 |

The colon selects a path inside a snapshot. The diff shows `+Version 3`. Short status should print nothing. To inspect a single file this is often simpler than checking out an older commit.

### 3. Switch branches and compare three snapshots

```bash
git switch -c dev
echo "Development version" >> app.txt
git add app.txt
echo "Unstaged experiment" >> app.txt
git show HEAD:app.txt
git show :app.txt
cat app.txt
git diff -- app.txt
git diff --cached -- app.txt
git diff HEAD -- app.txt
```

Count the lines. HEAD has three, the index has four and the working tree has five. Plain diff shows only the unstaged experiment. Cached diff shows only the staged development line. Diff against HEAD shows both additions.

```mermaid
flowchart TD
    W["Working tree · 5 lines"] -->|git add copies selected content| I["Index · 4 lines"]
    I -->|git commit records staged snapshot| C["Next commit"]
    H["HEAD"] --> D["dev"]
    D --> O["Current commit · 3 lines"]
    C -->|parent| O
```

Keep the staged line and discard only the disposable fifth line. The restore command below discards unstaged edits to this lab file.

```bash
git restore --worktree -- app.txt
git commit -m "Development changes"
git log --oneline --graph --all --decorate
git diff main dev -- app.txt
```

Dev has advanced. Main still points to the third commit. The diff shows one extra line.

### 4. Detach and run an experiment

```bash
git switch --detach HEAD~1
git status
git branch --show-current
cat .git/HEAD
git log -1 --oneline --decorate
cat app.txt
```

You reached the commit at main without attaching to main. The HEAD file now contains a commit ID. If you only wanted to inspect it, `git switch dev` would take you back. For this exercise stay detached.

```bash
echo "Temporary hotfix" >> app.txt
git add app.txt
git commit -m "Test hotfix while detached"
hotfix=$(git rev-parse HEAD)
git branch --contains HEAD
git log --oneline --graph --all --decorate
```

No local branch contains this new commit yet. The variable hotfix stores its full ID for the recovery exercise.

### 5. Keep the commit before leaving

```bash
git switch -c recovery-branch
git rev-parse HEAD
git switch dev
git log --graph --oneline --decorate --all
git show recovery-branch:app.txt
```

Creating the branch attaches HEAD at the same commit. Switching back to dev leaves the hotfix reachable through recovery-branch. The two branches now have different fourth lines.

```mermaid
flowchart TD
    H["HEAD"] --> D["dev"]
    D --> X["Development changes"]
    R["recovery-branch"] --> Y["Test hotfix"]
    X --> C["Third commit"]
    Y --> C
    M["main"] --> C
```

## Recover a detached commit

### 6. Practice leaving before creating a branch

This second experiment deliberately leaves a commit behind. Git may warn you when switching away. Continue in the disposable lab only.

```bash
git switch --detach main
echo "Second experiment" > experiment.txt
git add experiment.txt
git commit -m "Recover this experiment"
git switch dev
git reflog -5 --oneline
git show --stat 'HEAD@{1}'
```

Immediately after the switch, the previous HEAD position should show **Recover this experiment**. Verify that message before continuing. If you ran additional switches or commits, use the matching hash from the reflog instead of the numbered position.

```bash
git branch rescued-experiment 'HEAD@{1}'
git show rescued-experiment:experiment.txt
git branch --show-current
```

Expect Second experiment and dev. Creating a branch with `git branch` leaves your current checkout unchanged. The reflog is local and entries expire, so rescue important commits promptly. It cannot reconstruct arbitrary uncommitted edits.

### 7. Compare merge parents with previous positions

```bash
git switch main
git merge --no-ff dev -m "Merge development"
git log --oneline --graph --decorate --all
git show -s --format='%h %s' HEAD HEAD^1 HEAD^2 HEAD~2
git reflog -4
```

```mermaid
flowchart TD
    H["HEAD"] --> M["main"]
    M --> X["Merge development"]
    X -->|First parent| C["Third commit"]
    X -->|Second parent| D["Development changes"]
    D --> C
    C --> B["Second commit"]
    B --> A["First commit"]
```

The forced merge commit gives you two parents even though a fast-forward was possible. The first parent is where main was before the merge. The second is the tip merged from dev.

| Reference | How to follow it | Result here |
|---|---|---|
| `HEAD` or `@` | Current commit | Merge development |
| `HEAD^`, `HEAD^1`, `HEAD~1` | First parent | Third commit |
| `HEAD~2` | First parent twice | Second commit |
| `HEAD~3` | First parent three times | First commit |
| `HEAD^2` | Second parent directly | Development changes |
| `HEAD@{1}` | Previous local HEAD reflog entry | Third commit immediately after this merge |

**Remember** that `~` counts first-parent steps, `^` selects a parent and `@{n}` looks up a recorded position. A regular one-parent commit has no `^2`. After switching branches, the previous position may be on an entirely different line of work.

## Quick reference

| Command | What changes |
|---|---|
| `git show HEAD` | Displays commit information and changes. Use `git diff HEAD^1 HEAD` to compare a merge with its first parent. |
| `git rev-parse --short HEAD` | Prints an abbreviated commit ID. |
| `git diff HEAD` | Compares tracked working files with HEAD, including staged and unstaged differences. |
| `git restore --staged app.txt` | Resets the index entry to HEAD and keeps the working file. |
| `git switch dev` | Attaches HEAD to dev and updates the checkout if safe. |
| `git switch --detach HEAD~1` | Checks out the first parent directly. |
| `git switch -c keep-work` | Creates and switches to a branch at the current commit. |
| `git reflog` | Shows recorded local HEAD movements. |

### Undo choices

These are **alternatives** for a normal one-parent commit. Do not run them in sequence. With attached HEAD, reset moves the current branch. With detached HEAD, it moves HEAD directly.

| Command | Index after running | Working files after running |
|---|---|---|
| `git reset --soft HEAD~1` | Unchanged | Unchanged |
| `git reset --mixed HEAD~1` | Matches the parent | Unchanged |
| `git reset --hard HEAD~1` | Matches the parent | Tracked files reset to the parent. Local changes can be lost. |
| `git revert HEAD` | Normally clean after success | A new commit reverses the selected change. Conflicts are possible. |

Prefer revert for a shared commit when you want an auditable undo. Reverting a merge requires choosing a mainline parent. Hard reset can also remove untracked paths that obstruct checkout. Inspect status and save important work first.

### DevOps example

CI often checks out a specific commit in detached mode. To tag a local Docker build from a clean project with a Dockerfile, run the following there, outside this lab.

```bash
COMMIT_ID=$(git rev-parse --short=12 HEAD)
docker build -t "myapp:$COMMIT_ID" .
```

An image tag helps identify the source revision even when there is no branch name. Local edits can affect the build context, so check `git status --short` first. Record the full commit ID and image digest for precise traceability.

## Interview check

<details>
<summary>Can I commit in detached HEAD mode?</summary>

Yes. HEAD advances to the new commit, but no local branch advances. Create a branch at that commit to keep it easy to find.

</details>

<details>
<summary>If dev and main point to the same commit, does switching between them change anything?</summary>

Yes. The files may look identical, but HEAD names a different branch. Your next normal commit advances the branch you switched to.

</details>

<details>
<summary>Why can HEAD~1 and HEAD@{1} disagree?</summary>

The first follows history. The second follows your local movements. Switching from dev to main records dev’s old tip as the previous position, even if it is unrelated to the first parent of main.

</details>

[Git revisions](https://git-scm.com/docs/gitrevisions) · [Switch](https://git-scm.com/docs/git-switch) · [Reflog](https://git-scm.com/docs/git-reflog) · [Reset](https://git-scm.com/docs/git-reset)
