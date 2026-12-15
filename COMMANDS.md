# Git and GitHub commands

Choose commands individually. Examples include alternatives and destructive commands. Replace sample names, paths and commit hashes.

## Install and configure

Run only the installation line for your OS if needed. The global examples affect every repository for this user. Substitute your own identity.

- `sudo dnf install git -y` — Rocky Linux
- `sudo apt update && sudo apt install git -y` — Ubuntu or Debian
- `git --version` — Check the installed version
- `which git` — Find the executable
- `git config --global user.name "Mahendranath Prasannan"` — Default author
- `git config --global user.email "you@example.com"` — Default author email
- `git config --global init.defaultBranch main` — New repositories start on main
- `git config --global core.editor vim` — Choose Vim for messages
- `git config --list` — Effective settings. Keep private URLs out of screenshots.
- `git config --global --list` — Read user defaults
- `git config --system --list` — Read machine settings if present
- `git config --local --list` — Read repository overrides
- `git config --list --show-origin` — Find which file provided each setting
- `git config user.name` — Read effective author
- `git config user.email` — Read effective email

## Start and inspect

Use init for your own folder or clone for an existing repository. Replace OWNER and REPO. In short status, the left column is the index and the right is the working tree.

- `git init` — Initialize the current directory
- `git init -b main` — Initialize on main explicitly
- `ls -la .git` — HEAD identifies the checkout, objects holds data, refs holds names and index stores staging information
- `git clone https://github.com/OWNER/REPO.git` — Download a working copy
- `git clone https://github.com/OWNER/REPO.git my-project` — Choose a local name
- `git clone -b development --single-branch https://github.com/OWNER/REPO.git` — Select one branch
- `git clone --depth 1 https://github.com/OWNER/REPO.git` — Limit history for a quick checkout
- `git status` — Explain staged, unstaged and untracked files
- `git status -s` — ?? untracked, A added, M modified, D deleted, R renamed, UU unresolved, AM added then edited, MM staged and edited again
- `git status -sb` — Include branch information

## Choose changes and commit

Use a small focused commit. Common prefixes include feat, fix, docs, refactor, test, ci and chore. Review before staging broadly.

- `git add 1.txt` — Stage a snapshot of one file
- `git add 1.txt 2.txt` — Stage selected files
- `git add .` — Stage changes under the current directory
- `git add -A` — Stage additions, edits and deletions across the worktree
- `git add -u` — Update tracked files only
- `git add '*.txt'` — Stage matching text files
- `git add '*.sh'` — Stage matching scripts
- `git add scripts/` — Stage a directory
- `git add -p` — Choose individual hunks interactively
- `git commit -m "fix: prevent duplicate alerts"` — Record the staged snapshot
- `git commit -am "Update tracked files"` — Include tracked modifications and deletions
- `git commit --amend -m "Correct the message"` — Replace your latest private commit
- `git commit --amend --no-edit` — Include newly staged content and retain the message. This changes the commit ID.

## Read history and compare

HEAD normally points to the current branch. Use q to leave the pager. A comparison requires the named commits or branches to exist.

- `git log` — Full history reachable from HEAD
- `git log --oneline` — Compact history
- `git log -5 --oneline` — Latest five
- `git log --oneline --graph --all --decorate` — Visualize branches and tags
- `git log --author="Mahendranath"` — Filter by author
- `git log --grep="Docker"` — Search commit messages
- `git log -p` — Show patches
- `git log -- 1.txt` — History of one path
- `git log --since="7 days ago"` — Recent work
- `git show HEAD` — Current commit and its changes
- `git show HEAD~1` — First parent
- `git show HEAD~2` — Two first-parent steps back
- `git show HEAD~3` — Three first-parent steps back
- `git show HEAD^2` — Second parent of a merge, when present
- `git show HEAD:1.txt` — Read the committed file
- `git rev-parse HEAD` — Full current commit ID
- `git diff` — Unstaged changes to tracked files
- `git diff --cached` — Staged snapshot compared with HEAD
- `git diff --staged` — Same comparison
- `git diff HEAD` — All tracked working changes against HEAD
- `git diff HEAD~1 HEAD` — Compare adjacent commits
- `git diff main development` — Compare branch tips
- `git diff --name-only` — List unstaged changed paths
- `git diff --stat` — Summarize unstaged changes

## Unstage, undo and recover

Alternatives only. Work on a disposable branch. Review git status, git diff and git diff --cached first. A backup branch protects committed snapshots only.

- `git restore --staged 1.txt` — Unstage while keeping edits
- `git reset HEAD -- 1.txt` — Equivalent path reset
- `git restore 1.txt` — Discard unstaged edits by replacing the working file with its indexed version
- `git checkout -- 1.txt` — Older form that also discards unstaged edits
- `git restore --source=HEAD~1 -- 1.txt` — Replace the working file from an older commit
- `git reset --soft HEAD~1` — Move back one commit, retain index and worktree
- `git reset --mixed HEAD~1` — Move back, reset index and keep files
- `git reset HEAD~1` — Default mixed mode
- `git reset --hard HEAD~1` — Destructive. Moves back and overwrites tracked files. Uncommitted work may be lost permanently.
- `git revert HEAD` — Reverse an ordinary commit with a new commit
- `git revert --no-edit HEAD` — Use the default reverse message
- `git revert abc1234` — Substitute the actual ordinary commit ID
- `git reflog` — Look for earlier local positions before entries expire
- `git branch recovery abc1234` — Protect a recovered commit under a new name
- `git show abc1234` — Verify the recovered snapshot

## Files and exclusions

Use dummy files. Ignore rules apply to untracked paths. Removing a file from tracking does not remove old snapshots. Rotate any exposed credentials.

- `git rm 2.txt` — Delete a tracked file and stage its removal
- `git rm --cached 2.txt` — Keep the working file but stage removal from tracking
- `git rm -r --cached logs/` — Stop tracking the directory contents
- `git mv old.txt new.txt` — Rename and stage
- `git ls-files` — List indexed files
- `git status --ignored` — Inspect ignored paths
- `git check-ignore -v .env` — Identify the matching rule
- `git add .gitignore` — Stage ignore rules
- `git blame app.conf` — Find the last change to each line
- `git grep "timeout"` — Search tracked content

## Branches and merges

Examples are alternatives. Use main for stable code, feature/docker for a feature, bugfix/login for a fix or release/v1.0 for release prep. Switch to the destination before merging.

- `git branch` — Local branches
- `git branch development` — Create a name without switching
- `git switch development` — Switch branches
- `git switch -c feature-login` — Create and switch
- `git checkout -b feature-login` — Older create and switch form
- `git checkout main` — Switch back
- `git switch --detach abc1234` — Inspect an older snapshot
- `git switch -c investigate` — Keep detached work on a new branch
- `git branch --show-current` — Current branch name
- `git branch -r` — Remote-tracking names
- `git branch -a` — All branches
- `git branch -vv` — Upstreams and last known ahead or behind state
- `git branch -m new-branch-name` — Rename current local branch
- `git branch -d feature-login` — Delete a merged local branch after switching away
- `git merge development` — Integrate development into the current branch
- `git merge --ff-only development` — Stop if a merge commit would be needed
- `git merge --no-ff development` — Create a merge commit even when a fast-forward is available for new work
- `git merge --squash development` — Prepare combined changes for a separate commit
- `git merge --abort` — Cancel an unfinished merge

## Remotes and synchronization

Use your own repository and authenticate before publishing. Check the destination first. Never run every row in sequence.

- `git remote -v` — Check fetch and push URLs
- `git remote add origin https://github.com/OWNER/REPO.git` — Connect by HTTPS
- `git remote add origin git@github.com:OWNER/REPO.git` — Alternative SSH address
- `git remote set-url origin git@github.com:OWNER/REPO.git` — Change the URL of an existing remote
- `git remote show origin` — Inspect remote details
- `git remote rename origin upstream` — Rename the remote locally
- `git remote remove origin` — Disconnect locally, leaving the hosted repository intact
- `git push origin main` — Publish main
- `git push -u origin main` — Publish and set upstream
- `git push -u origin development` — Track the remote development branch
- `git push` — Push using configured defaults
- `git fetch` — Refresh remote-tracking references
- `git fetch origin` — Fetch from origin explicitly
- `git log --oneline HEAD..origin/main` — Incoming commits absent from HEAD
- `git diff HEAD origin/main` — Compare snapshots before integration
- `git merge --ff-only origin/main` — Integrate an already fetched tip if possible
- `git pull` — Fetch and integrate according to configuration
- `git pull --no-rebase origin main` — Integrate by merge or fast-forward
- `git pull --rebase origin main` — Reapply local work on the fetched base
- `git pull --ff-only` — Stop if histories diverge

## Pause, replay and release

Keep unfinished changes separate from published history. Rebase only private work unless coordinated with collaborators.

- `git stash` — Set aside tracked changes
- `git stash push -m "Docker draft"` — Label a stash
- `git stash push -u -m "Temporary work"` — Include untracked files
- `git stash list` — List entries newest first
- `git stash show -p` — Inspect newest patch
- `git stash apply` — Restore and retain the entry
- `git stash pop` — Restore and drop on success
- `git stash apply 'stash@{1}'` — Apply second entry
- `git stash drop 'stash@{1}'` — Remove second entry only when no longer needed
- `git rebase origin/main` — Replay the current branch on the fetched base
- `git rebase main` — Use local main instead
- `git rebase --continue` — Continue after staging a conflict resolution
- `git rebase --abort` — Return to the pre-rebase state
- `git cherry-pick abc1234` — Apply one selected commit
- `git cherry-pick --continue` — Finish after resolving conflicts
- `git cherry-pick --abort` — Cancel the sequence
- `git tag` — List release names
- `git tag -a v1.0.0 -m "First stable release"` — Create an annotated local tag
- `git push origin v1.0.0` — Publish a tag separately
- `git show v1.0.0` — Inspect tag and target
- `git help` — General help
- `git help commit` — Commit manual
- `git branch --help` — Branch manual

## GitHub CLI

Requires gh. After pushing a feature branch, open a PR with main as the base, inspect the diff, request review and check CI before merging. Replace example numbers with your own.

- `gh auth login` — Start interactive authentication
- `gh auth status` — Check account and host
- `gh repo list` — List repositories
- `gh repo view` — Inspect current repository
- `gh repo create` — Start guided creation
- `gh repo clone OWNER/REPO` — Clone a GitHub repository
- `gh pr create` — Open a review request
- `gh pr list` — List pull requests
- `gh pr view` — Show current PR
- `gh pr checks` — Inspect CI results
- `gh pr checkout 10` — Check out PR 10
- `gh issue list` — Find issues
- `gh issue create` — File an issue
- `gh run list` — Show workflow runs
- `gh run view` — Inspect a run
- `gh workflow list` — List configured workflows
- `gh release list` — List releases
- `gh release view` — Read the latest release
