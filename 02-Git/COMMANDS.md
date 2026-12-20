# Git and GitHub command handbook

[Home](../README.md) · [Interview practice](INTERVIEW.md) · [Labs](LABS.md)

Each section has a worked example and a command table. Choose individual rows as needed. Replace example names, paths and commit IDs. Never paste a whole reference table into a shell.

1. [Install and configure](#install-and-configure)
2. [Start and inspect](#start-and-inspect)
3. [Choose changes and commit](#choose-changes-and-commit)
4. [Read history and compare](#read-history-and-compare)
5. [Unstage, undo and recover](#unstage-undo-and-recover)
6. [Files and exclusions](#files-and-exclusions)
7. [Branches and merges](#branches-and-merges)
8. [Remotes and synchronization](#remotes-and-synchronization)
9. [Pause, replay and release](#pause-replay-and-release)
10. [GitHub CLI](#github-cli)

## Install and configure

Run only the installation line for your OS if needed. The global examples affect every repository for this user. Substitute your own identity.

### Which identity will Git use?


```mermaid
flowchart TD
A["Look up user.email"] --> B{"Local value set?"}
B -->|Yes| C["Use project email"]
B -->|No| D{"Global value set?"}
D -->|Yes| E["Use user default"]
D -->|No| F["Check system settings"]
```

For the usual file-based configuration, a project setting takes precedence over a global setting. A commit records author information. GitHub authentication controls permission to upload. Changing your email does not fix a rejected login.

```bash
git config --local user.email "lab@example.com"
git config --show-origin --get user.email
git config --get user.name
```

Run inside a practice repository. Expect the first lookup to show `.git/config` and the sample address. On a shared Linux machine check which operating system user is running Git before setting global defaults.

### Command reference

| Command | Purpose and effect |
|---|---|
| `sudo dnf install git -y` | Rocky Linux |
| `sudo apt update && sudo apt install git -y` | Ubuntu or Debian |
| `git --version` | Check the installed version |
| `which git` | Find the executable |
| `git config --global user.name "Mahendranath Prasannan"` | Default author |
| `git config --global user.email "you@example.com"` | Default author email |
| `git config --global init.defaultBranch main` | New repositories start on main |
| `git config --global core.editor vim` | Choose Vim for messages |
| `git config --list` | Effective settings. Keep private URLs out of screenshots. |
| `git config --global --list` | Read user defaults |
| `git config --system --list` | Read machine settings if present |
| `git config --local --list` | Read repository overrides |
| `git config --list --show-origin` | Find which file provided each setting |
| `git config user.name` | Read effective author |
| `git config user.email` | Read effective email |

[Back to contents](#git-and-github-command-handbook)


## Start and inspect

Use init for your own folder or clone for an existing repository. Replace OWNER and REPO. In short status, the left column is the index and the right is the working tree.

### Should I use init or clone?


```mermaid
flowchart TD
A{"Existing hosted project?"} -->|Yes| B["Clone once"]
A -->|No| C["Initialize your folder"]
B --> D["Inspect origin and branches"]
C --> E["Make a first commit"]
E --> F["Connect a remote when ready"]
```

Clone brings down history and usually sets up origin. A fork creates a separate hosted copy. You can clone your fork and add the original repository as a second remote.

```bash
git rev-parse --show-toplevel
git branch --show-current
git remote -v
git status -sb
```

If Git cannot find a repository, use `pwd` and inspect your location before initializing anything. Under `.git`, HEAD identifies your checkout, config stores local options, objects stores content and history, refs holds names, and hooks contains event scripts. The index appears when needed. Use Git commands to inspect these structures.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git init` | Initialize the current directory |
| `git init -b main` | Initialize on main explicitly |
| `ls -la .git` | HEAD identifies the checkout, objects holds data, refs holds names and index stores staging information |
| `git clone https://github.com/OWNER/REPO.git` | Download a working copy |
| `git clone https://github.com/OWNER/REPO.git my-project` | Choose a local name |
| `git clone -b development --single-branch https://github.com/OWNER/REPO.git` | Select one branch |
| `git clone --depth 1 https://github.com/OWNER/REPO.git` | Limit history for a quick checkout |
| `git status` | Explain staged, unstaged and untracked files |
| `git status -s` | ?? untracked, A added, M modified, D deleted, R renamed, UU unresolved, AM added then edited, MM staged and edited again |
| `git status -sb` | Include branch information |

[Back to contents](#git-and-github-command-handbook)


## Choose changes and commit

Use a small focused commit. Common prefixes include feat, fix, docs, refactor, test, ci and chore. Review before staging broadly.

### What goes into the next commit?


```mermaid
flowchart TD
W["Working file · what you edit"] -->|git add| I["Index · next snapshot"]
I -->|git commit| L["Local branch · saved commits"]
L -->|git push| G["GitHub branch"]
G -->|git fetch| R["origin/main · local tracking reference"]
R -->|git merge origin/main| L
I -->|git restore file| W
```

Run the [README exercise](../README.md) first. Continue in that temporary folder.

```bash
git diff -- server.txt
git diff --cached -- server.txt
git add server.txt
git diff --cached -- server.txt
git commit -m "docs: record DevOps change"
```

The first diff shows Linux replaced by DevOps. The first cached diff is empty. After staging, the cached diff shows the replacement. Committing now records DevOps.

| Selection | New files | Tracked edits | Tracked deletions |
|---|---|---|---|
| `git add .` | Under current directory | Under current directory | Under current directory |
| `git add -A` | Repository-wide | Repository-wide | Repository-wide |
| `git add -u` | No | Repository-wide | Repository-wide |

Ignored untracked files are normally skipped. For `git add -p`, answer `y` to stage a hunk, `n` to leave it out or `s` to split it when possible. An amend replaces the last commit, so review the staged content before amending.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git add 1.txt` | Stage a snapshot of one file |
| `git add 1.txt 2.txt` | Stage selected files |
| `git add .` | Stage changes under the current directory |
| `git add -A` | Stage additions, edits and deletions across the worktree |
| `git add -u` | Update tracked files only |
| `git add '*.txt'` | Stage matching text files |
| `git add '*.sh'` | Stage matching scripts |
| `git add scripts/` | Stage a directory |
| `git add -p` | Choose individual hunks interactively |
| `git commit -m "fix: prevent duplicate alerts"` | Record the staged snapshot |
| `git commit -am "Update tracked files"` | Include tracked modifications and deletions |
| `git commit --amend -m "Correct the message"` | Replace your latest private commit |
| `git commit --amend --no-edit` | Include newly staged content and retain the message. This changes the commit ID. |

[Back to contents](#git-and-github-command-handbook)


## Read history and compare

HEAD normally points to the current branch. Use q to leave the pager. A comparison requires the named commits or branches to exist.

### Which versions are being compared?


```mermaid
flowchart TD
H["HEAD · committed"] -->|git diff --cached| I["Index · selected"]
I -->|git diff| W["Working tree · edited"]
H -->|git diff HEAD| W
```

After the two commits above, inspect the change without switching branches.

```bash
git log --oneline --decorate -2
git show HEAD^:server.txt
git diff HEAD^ HEAD -- server.txt
git log -p -- server.txt
```

Expect the previous file to contain Linux and the patch to show a removed Linux line and an added DevOps line. The double dash ends revision arguments and starts path names. Press `q` to exit a pager.

At a merge, `HEAD^2` follows the second parent once. `HEAD~2` follows the first parent twice. They can lead to completely different snapshots.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git log` | Full history reachable from HEAD |
| `git log --oneline` | Compact history |
| `git log -5 --oneline` | Latest five |
| `git log --oneline --graph --all --decorate` | Visualize branches and tags |
| `git log --author="Mahendranath"` | Filter by author |
| `git log --grep="Docker"` | Search commit messages |
| `git log -p` | Show patches |
| `git log -- 1.txt` | History of one path |
| `git log --since="7 days ago"` | Recent work |
| `git show HEAD` | Current commit and its changes |
| `git show HEAD~1` | First parent |
| `git show HEAD~2` | Two first-parent steps back |
| `git show HEAD~3` | Three first-parent steps back |
| `git show HEAD^2` | Second parent of a merge, when present |
| `git show HEAD:1.txt` | Read the committed file |
| `git rev-parse HEAD` | Full current commit ID |
| `git diff` | Unstaged changes to tracked files |
| `git diff --cached` | Staged snapshot compared with HEAD |
| `git diff --staged` | Same comparison |
| `git diff HEAD` | All tracked working changes against HEAD |
| `git diff HEAD~1 HEAD` | Compare adjacent commits |
| `git diff main development` | Compare branch tips |
| `git diff --name-only` | List unstaged changed paths |
| `git diff --stat` | Summarize unstaged changes |

[Back to contents](#git-and-github-command-handbook)


## Unstage, undo and recover

Alternatives only. Work on a disposable branch. Review git status, git diff and git diff --cached first. A backup branch protects committed snapshots only.

### How can I undo this safely?


```mermaid
flowchart TD
A{"What needs undoing?"} -->|Staging| B["restore --staged"]
A -->|Unstaged edit| C["Review diff before restore"]
A -->|Shared commit| D["revert creates a new commit"]
A -->|Private commit| E["Inspect history and choose reset mode"]
```

Suppose a committed timeout moved from 5 to 10 and a further local edit sets 20. The index still holds 10. Each row starts from this same state.

| Operation | HEAD | Index | Working file |
|---|---|---|---|
| Before | 10 | 10 | 20 |
| Soft reset to parent | 5 | 10 | 20 |
| Mixed reset to parent | 5 | 5 | 20 |
| Hard reset to parent | 5 | 5 | 5 |

**Hard reset loses the unstaged 20.** A backup branch only protects committed history. To practise recovery on a clean disposable branch with two commits, run the following once.

```bash
git switch -c undo-practice
git branch before-reset
git reset --soft HEAD^
git diff --cached
git reflog -3
git branch recovered before-reset
git show --stat recovered
```

The removed commit remains reachable through both backup names. In an actual recovery, inspect the reflog and use the verified commit ID. For a bad shared commit, use revert and run the tests again. Reverting code alone does not roll back a deployed service.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git restore --staged 1.txt` | Unstage while keeping edits |
| `git reset HEAD -- 1.txt` | Equivalent path reset |
| `git restore 1.txt` | Discard unstaged edits by replacing the working file with its indexed version |
| `git checkout -- 1.txt` | Older form that also discards unstaged edits |
| `git restore --source=HEAD~1 -- 1.txt` | Replace the working file from an older commit |
| `git reset --soft HEAD~1` | Move back one commit, retain index and worktree |
| `git reset --mixed HEAD~1` | Move back, reset index and keep files |
| `git reset HEAD~1` | Default mixed mode |
| `git reset --hard HEAD~1` | Destructive. Moves back and overwrites tracked files. Uncommitted work may be lost permanently. |
| `git revert HEAD` | Reverse an ordinary commit with a new commit |
| `git revert --no-edit HEAD` | Use the default reverse message |
| `git revert abc1234` | Substitute the actual ordinary commit ID |
| `git reflog` | Look for earlier local positions before entries expire |
| `git branch recovery abc1234` | Protect a recovered commit under a new name |
| `git show abc1234` | Verify the recovered snapshot |

[Back to contents](#git-and-github-command-handbook)


## Files and exclusions

Use dummy files. Ignore rules apply to untracked paths. Removing a file from tracking does not remove old snapshots. Rotate any exposed credentials.

### Keep a generated file on disk


```mermaid
flowchart TD
A["Tracked log"] --> B{"Keep the local copy?"}
B -->|Yes| C["Ignore path and run git rm --cached"]
B -->|No| D["git rm removes the file"]
C --> E["Review staged changes"]
D --> E
```

Inside a clean practice repo, simulate a generated log that was already tracked.

```bash
echo sample > demo.log
git add demo.log
git commit -m "Track sample log"
echo demo.log >> .gitignore
git rm --cached demo.log
git add .gitignore
git diff --cached --stat
cat demo.log
git check-ignore -v demo.log
git commit -m "Keep generated logs local"
```

The file still prints sample. Git stages its removal from the next snapshot. See the [DevOps ignore file](../.gitignore) for Terraform state, environment files, keys and logs. Keep the provider lock file tracked. If a credential was committed, rotate it because older snapshots retain the data.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git rm 2.txt` | Delete a tracked file and stage its removal |
| `git rm --cached 2.txt` | Keep the working file but stage removal from tracking |
| `git rm -r --cached logs/` | Stop tracking the directory contents |
| `git mv old.txt new.txt` | Rename and stage |
| `git ls-files` | List indexed files |
| `git status --ignored` | Inspect ignored paths |
| `git check-ignore -v .env` | Identify the matching rule |
| `git add .gitignore` | Stage ignore rules |
| `git blame app.conf` | Find the last change to each line |
| `git grep "timeout"` | Search tracked content |

[Back to contents](#git-and-github-command-handbook)


## Branches and merges

Examples are alternatives. Use main for stable code, feature/docker for a feature, bugfix/login for a fix or release/v1.0 for release prep. Switch to the destination before merging.

### Which branch receives the merge?


```mermaid
flowchart TD
A["Common commit"] --> B["main · port 8081"]
A --> C["dev-port · port 9090"]
B --> D{"Same line changed?"}
C --> D
D -->|Conflicting values| E["Choose port and stage app.conf"]
E --> F["Merge commit on main"]
```

Run [conflict.sh](../conflict.sh) from the cloned handbook to see this case. It works inside a new temporary repository. During a real merge, inspect the file before choosing a value. HEAD is the current side of this ordinary merge.

```bash
git status --short
git diff -- app.conf
# Edit the disputed lines and remove all conflict markers.
git add app.conf
git diff --cached
git diff --cached --check
# Test the chosen port before committing.
git commit -m "Resolve application port conflict"
```

A fast-forward moves the branch tip when there is no independent work on the destination. A merge commit connects two histories. Squashing prepares one combined change without recording the source branch as a second parent. For a fresh private feature, `git switch -c feature/monitoring` creates and enters it. Use `git switch main` before merging into main.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git branch` | Local branches |
| `git branch development` | Create a name without switching |
| `git switch development` | Switch branches |
| `git switch -c feature-login` | Create and switch |
| `git checkout -b feature-login` | Older create and switch form |
| `git checkout main` | Switch back |
| `git switch --detach abc1234` | Inspect an older snapshot |
| `git switch -c investigate` | Keep detached work on a new branch |
| `git branch --show-current` | Current branch name |
| `git branch -r` | Remote-tracking names |
| `git branch -a` | All branches |
| `git branch -vv` | Upstreams and last known ahead or behind state |
| `git branch -m new-branch-name` | Rename current local branch |
| `git branch -d feature-login` | Delete a merged local branch after switching away |
| `git merge development` | Integrate development into the current branch |
| `git merge --ff-only development` | Stop if a merge commit would be needed |
| `git merge --no-ff development` | Create a merge commit even when a fast-forward is available for new work |
| `git merge --squash development` | Prepare combined changes for a separate commit |
| `git merge --abort` | Cancel an unfinished merge |

[Back to contents](#git-and-github-command-handbook)


## Remotes and synchronization

Use your own repository and authenticate before publishing. Check the destination first. Never run every row in sequence.

### What changed on GitHub?


```mermaid
flowchart TD
G["GitHub main · V2"] -->|git fetch origin| O["origin/main · V2"]
O --> D{"Can main fast-forward?"}
D -->|Yes| M["Advance local main to V2"]
D -->|No| R["Review both histories"]
R --> S["Choose merge or private rebase"]
```

Suppose your colleague committed a README update. On clean local main, inspect it before integrating.

```bash
git switch main
git fetch origin
git branch -vv
git log --oneline HEAD..origin/main
git diff HEAD origin/main
git merge --ff-only origin/main
```

| Stage | main | origin/main | GitHub main |
|---|---|---|---|
| Before fetching | V1 | V1 | V2 |
| After fetching | V1 | V2 | V2 |
| After successful fast-forward | V2 | V2 | V2 |

`git pull --ff-only` combines fetch with fast-forward integration. If histories diverge, inspect `git log --left-right --oneline HEAD...origin/main`. A rejected push is a reason to inspect the remote, not to force an update. In `git push -u origin main`, -u records the tracking relationship after a successful push.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git remote -v` | Check fetch and push URLs |
| `git remote add origin https://github.com/OWNER/REPO.git` | Connect by HTTPS |
| `git remote add origin git@github.com:OWNER/REPO.git` | Alternative SSH address |
| `git remote set-url origin git@github.com:OWNER/REPO.git` | Change the URL of an existing remote |
| `git remote show origin` | Inspect remote details |
| `git remote rename origin upstream` | Rename the remote locally |
| `git remote remove origin` | Disconnect locally, leaving the hosted repository intact |
| `git push origin main` | Publish main |
| `git push -u origin main` | Publish and set upstream |
| `git push -u origin development` | Track the remote development branch |
| `git push` | Push using configured defaults |
| `git fetch` | Refresh remote-tracking references |
| `git fetch origin` | Fetch from origin explicitly |
| `git log --oneline HEAD..origin/main` | Incoming commits absent from HEAD |
| `git diff HEAD origin/main` | Compare snapshots before integration |
| `git merge --ff-only origin/main` | Integrate an already fetched tip if possible |
| `git pull` | Fetch and integrate according to configuration |
| `git pull --no-rebase origin main` | Integrate by merge or fast-forward |
| `git pull --rebase origin main` | Reapply local work on the fetched base |
| `git pull --ff-only` | Stop if histories diverge |

[Back to contents](#git-and-github-command-handbook)


## Pause, replay and release

Keep unfinished changes separate from published history. Rebase only private work unless coordinated with collaborators.

### When an incident interrupts a feature


```mermaid
flowchart TD
A["Unfinished feature"] -->|stash push -u| B["Clean worktree"]
B --> C["Switch to the incident branch"]
C --> D["Finish the fix and return"]
D --> E{"Keep the saved entry?"}
E -->|Yes| F["stash apply"]
E -->|Drop on success| G["stash pop"]
```

Practise in a clean repository with a first commit. Use only dummy data.

```bash
echo pending > probe-draft.txt
git stash push -u -m "Draft probe"
git stash list
git stash show -p -u 'stash@{0}'
git stash apply 'stash@{0}'
cat probe-draft.txt
git stash list
```

The draft returns and the stash remains. Choose pop instead of apply if you want Git to remove the saved entry after successful application. If pop conflicts, check the list before trying again.

### Merge and rebase compared

```mermaid
flowchart TD
A["Common base"] --> B["main · B"]
A --> C["Private feature · C"]
B --> M["Merge result · parents B and C"]
C --> M
B --> R["Alternative rebase result · new C on B"]
```

For an unpublished branch use `git fetch origin`, switch to the feature, then run `git rebase origin/main`. Resolve conflicts, stage the resolutions, and continue. Choose cherry-pick when only a particular fix belongs on a release branch. A tag names a Git revision. A Docker tag names a published image and must be linked to the source revision by the build process.

### Command reference

| Command | Purpose and effect |
|---|---|
| `git stash` | Set aside tracked changes |
| `git stash push -m "Docker draft"` | Label a stash |
| `git stash push -u -m "Temporary work"` | Include untracked files |
| `git stash list` | List entries newest first |
| `git stash show -p` | Inspect newest patch |
| `git stash apply` | Restore and retain the entry |
| `git stash pop` | Restore and drop on success |
| `git stash apply 'stash@{1}'` | Apply second entry |
| `git stash drop 'stash@{1}'` | Remove second entry only when no longer needed |
| `git rebase origin/main` | Replay the current branch on the fetched base |
| `git rebase main` | Use local main instead |
| `git rebase --continue` | Continue after staging a conflict resolution |
| `git rebase --abort` | Return to the pre-rebase state |
| `git cherry-pick abc1234` | Apply one selected commit |
| `git cherry-pick --continue` | Finish after resolving conflicts |
| `git cherry-pick --abort` | Cancel the sequence |
| `git tag` | List release names |
| `git tag -a v1.0.0 -m "First stable release"` | Create an annotated local tag |
| `git push origin v1.0.0` | Publish a tag separately |
| `git show v1.0.0` | Inspect tag and target |
| `git help` | General help |
| `git help commit` | Commit manual |
| `git branch --help` | Branch manual |

[Back to contents](#git-and-github-command-handbook)


## GitHub CLI

Requires gh. After pushing a feature branch, open a PR with main as the base, inspect the diff, request review and check CI before merging. Replace example numbers with your own.

### From a feature branch to a reviewed change


```mermaid
flowchart TD
A["Feature commit"] -->|git push| B["GitHub feature branch"]
B -->|gh pr create| C["Pull request targeting main"]
C --> D{"Review and configured checks pass?"}
D -->|No| A
D -->|Yes| E["Merge approved change"]
E --> F["Deploy only if configured"]
```

Run these in a personal practice clone with write access. The first two commands inspect your account and destination. The final commands publish a branch and create a real pull request.

```bash
gh auth status
gh repo view
git switch -c feature/healthcheck
echo 'date' > healthcheck.sh
bash -n healthcheck.sh
git add healthcheck.sh
git diff --cached
git commit -m "feat: add timestamp check"
git push -u origin feature/healthcheck
gh pr create --base main --head feature/healthcheck --title "Add timestamp check" --body "Checked Bash syntax with bash -n."
gh pr view
gh pr checks
```

The base receives the change. The head supplies it. A repository without configured checks may report no checks. Use `gh run list` and `gh run view` to inspect configured workflow runs. After approval and merge, return to main and run `git pull --ff-only`.

### Command reference

| Command | Purpose and effect |
|---|---|
| `gh auth login` | Start interactive authentication |
| `gh auth status` | Check account and host |
| `gh repo list` | List repositories |
| `gh repo view` | Inspect current repository |
| `gh repo create` | Start guided creation |
| `gh repo clone OWNER/REPO` | Clone a GitHub repository |
| `gh pr create` | Open a review request |
| `gh pr list` | List pull requests |
| `gh pr view` | Show current PR |
| `gh pr checks` | Inspect CI results |
| `gh pr checkout 10` | Check out PR 10 |
| `gh issue list` | Find issues |
| `gh issue create` | File an issue |
| `gh run list` | Show workflow runs |
| `gh run view` | Inspect a run |
| `gh workflow list` | List configured workflows |
| `gh release list` | List releases |
| `gh release view` | Read the latest release |

[Back to contents](#git-and-github-command-handbook)
