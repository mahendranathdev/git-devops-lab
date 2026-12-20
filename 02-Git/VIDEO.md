# Course notes

## [01:04 · Why keep versions?](https://youtu.be/mAFoROnOfHs?t=64)

Imagine a Nagios check starts timing out after a change. A commit gives you a named point in history. Compare two snapshots to see which line changed and read the message to learn why. Git only has history for changes you recorded.

```bash
git log --oneline -- check.sh
```

A short commit message such as “Increase timeout for slow sites” explains the reason better than “update”.

## [04:01 · Git and GitHub](https://youtu.be/mAFoROnOfHs?t=241)

Git records versions on your computer. GitHub hosts a shared repository and adds review, issues and automation. You can create commits while offline. Your teammates see them after you publish to a remote they can access.

```bash
git --version
git remote -v
```

An empty remote list is normal in a freshly initialized repo.

## [05:41 · Working tree, index, HEAD and origin](https://youtu.be/mAFoROnOfHs?t=341)

Your working tree holds editable files. The index is the snapshot prepared for the next normal commit. HEAD usually points to the current branch, which points to its latest commit. origin is a conventional name for a remote. origin/main is your local record of the remote branch at last synchronization.

```bash
git status -sb
git branch -vv
```

A clean working tree does not guarantee that GitHub has your latest commits.

## [09:37 · Install and check Git](https://youtu.be/mAFoROnOfHs?t=577)

On a personal Rocky Linux lab VM, check the version first. If Git is missing, install it with DNF. On Windows, Git Bash lets you follow the shell examples. The exercises assume a modern Git with switch and restore.

```bash
git --version
sudo dnf install git
git --version
```

Skip installation if Git is already available. Run the remaining labs as your normal user.

## [11:57 · Create the numbered files](https://youtu.be/mAFoROnOfHs?t=717)

Use a new practice folder. The shell creates files here. Git has no snapshots of them yet. The next lesson initializes this folder.

```bash
mkdir git-number-lab && cd git-number-lab
touch 1.txt 2.txt
pwd
ls -la
```

touch creates a missing file. On an existing file it updates timestamps without replacing contents.

## [14:41 · Initialize and configure](https://youtu.be/mAFoROnOfHs?t=881)

Continue in git-number-lab. The hidden .git directory stores repository metadata. The -b flag chooses the initial branch name. The example identity applies only inside this practice repo.

```bash
git init -b main
git config user.name "Mahendranath"
git config user.email "lab@example.com"
git status --short
```

Use your intended author address before publishing. Author information does not sign you in to GitHub.

## [16:04 · Connect a remote repository](https://youtu.be/mAFoROnOfHs?t=964)

For an existing local project, create an empty GitHub repository without a starter README. Replace YOUR-USER with your account. Add the URL once. The command only records an address. Push after creating the first commit.

```bash
git remote add origin https://github.com/YOUR-USER/git-number-lab.git
git remote -v
```

If origin already exists, inspect its URL before changing anything.

## [18:05 · Clone an existing project](https://youtu.be/mAFoROnOfHs?t=1085)

For a project already on GitHub, start in the parent directory instead. Clone creates a working copy, downloads history and normally configures origin. The final argument names a new folder.

```bash
git clone https://github.com/YOUR-USER/git-number-lab.git second-copy
cd second-copy
git remote -v
```

Choose either the init path or the clone path. Continue the numbered-file exercise in your original folder.

## [20:20 · Read git status](https://youtu.be/mAFoROnOfHs?t=1220)

In short output, the first column describes the index compared with HEAD. The second describes the working file compared with the index. Two question marks mean untracked. A in column one means staged for addition.

```bash
git status
git status --short
```

AM means you staged a new file and edited it again. Both versions exist at once.

## [21:43 · Stage and then edit again](https://youtu.be/mAFoROnOfHs?t=1303)

Write one value and stage it. Replace the value on disk. The first diff below shows only the change from 5 to 10. The cached diff shows the 5 selected for the first commit.

```bash
echo timeout=5 > 1.txt
git add 1.txt
echo timeout=10 > 1.txt
git status --short
git diff
git diff --cached
```

Replay steps 1–6. The shell operator > replaces file contents. Only use these sample files.

## [23:40 · Choose which changes to stage](https://youtu.be/mAFoROnOfHs?t=1420)

These are alternatives. A path picks a file. A dot covers the current directory and its descendants, including tracked deletions. -A without a path covers the whole working tree. -u updates tracked paths only. -p lets you select parts of a change.

```bash
git add 1.txt
git add .
git add -A
git add -u
git add -p
```

To preserve the previous example, skip these alternatives for now. Review git diff --cached before committing. Keep credentials out of the index.

## [24:30 · Unstage without losing edits](https://youtu.be/mAFoROnOfHs?t=1470)

After you have a commit, either command below copies that committed version back into the index. Your file stays as edited. For a brand-new staged file before the first commit, git rm --cached can remove it from the index if its content matches the working file.

```bash
git restore --staged 1.txt
git reset HEAD -- 1.txt
```

These are alternatives. A path-specific reset leaves your branch pointer alone.

## [30:22 · Commit a snapshot](https://youtu.be/mAFoROnOfHs?t=1822)

Continue directly from the 21:43 exercise. The first commit records 5. Read it with git show and compare it to the file on disk. Stage again and commit the second version.

```bash
git commit -m "Set initial timeout"
git show HEAD:1.txt
cat 1.txt
git add 1.txt
git commit -m "Increase timeout to 10 seconds"
```

The first show prints timeout=5 and cat prints timeout=10. After commit two, 1.txt is clean. 2.txt may still be untracked.

## [32:00 · Find your author settings](https://youtu.be/mAFoROnOfHs?t=1920)

Git reads configuration from multiple levels. A local identity is useful if work and personal projects use different email addresses. --show-origin tells you which configuration file supplied a value.

```bash
git config --show-origin --get user.name
git config --show-origin --get user.email
```

The --global option sets a default for your user account. Local settings can override it.

## [34:13 · Undo a private commit](https://youtu.be/mAFoROnOfHs?t=2053)

HEAD^ refers to the first parent. In a disposable repo with at least two commits, --soft moves the branch back one commit while keeping the index. --mixed also resets the index, leaving edits on disk. Pick one, never run both in sequence here.

```bash
git reset --soft HEAD^
git reset --mixed HEAD^
```

git reset HEAD alone leaves the branch at the same commit. Avoid --hard while learning because it can discard tracked changes. Prefer revert on shared history.

## [35:32 · Remove a tracked file](https://youtu.be/mAFoROnOfHs?t=2132)

For a tracked, clean sample file, git rm removes the working copy and stages its deletion. Inspect the staged change before committing. Previous commits still contain the old file.

```bash
git rm 2.txt
git diff --cached --stat
```

If 2.txt is still untracked in your lab, Git cannot remove it as a tracked path. Check git ls-files first.

## [37:00 · Keep a file locally with rm --cached](https://youtu.be/mAFoROnOfHs?t=2220)

Suppose a harmless generated log was already committed. Add its path to .gitignore and remove the file from the index. The file remains on this computer. Commit the staged deletion and ignore rule together.

```bash
echo demo.log >> .gitignore
git rm --cached demo.log
git add .gitignore
git status --short
```

Ignore rules alone do not untrack a file. Old commits retain its contents. Never use a real secret for this exercise.

## [39:50 · Read history](https://youtu.be/mAFoROnOfHs?t=2390)

A short commit ID identifies a snapshot. --graph draws ancestry. --decorate labels branches. --all includes other local references. The second command shows what the current commit changed.

```bash
git log --oneline --graph --decorate --all
git show --stat HEAD
```

Press q to exit the terminal pager. Copy a short ID to inspect a specific revision.

## [40:58 · Create a development branch](https://youtu.be/mAFoROnOfHs?t=2458)

A branch is a movable name pointing to a commit. The first command creates development at the current commit. The star in the branch listing still marks your original branch.

```bash
git branch development
git branch
```

Creating a branch and switching to it are separate actions unless you use switch -c or checkout -b.

## [43:53 · Switch and add a feature](https://youtu.be/mAFoROnOfHs?t=2633)

Start with the development branch created above. checkout development changes the active branch. The modern equivalent is git switch development. The new commit advances development while main stays behind.

```bash
git checkout development
echo "Health probe" > 3.txt
git add 3.txt
git commit -m "Add probe notes"
git switch main
ls
```

The committed 3.txt disappears on main because that snapshot lacks it. Uncommitted work can follow a switch or block it.

## [45:50 · Merge into the right branch](https://youtu.be/mAFoROnOfHs?t=2750)

Switch to the destination first. Merge takes the named source branch into your current branch. If main has no new independent commits, Git can fast-forward its pointer. Diverged histories may require a merge commit.

```bash
git switch main
git merge development
git log --oneline --graph --all
cat 3.txt
```

Ask yourself which branch should receive the change. That is where you should stand before merging.

## [47:43 · Create and resolve a conflict](https://youtu.be/mAFoROnOfHs?t=2863)

Start on clean main with 1.txt tracked. Two branches change the same line differently. The final merge should pause. Read the two versions between the conflict markers and decide which setting is correct.

```bash
git switch -c slow-check
echo timeout=20 > 1.txt
git add 1.txt
git commit -m "Allow slow sites"
git switch main
echo timeout=15 > 1.txt
git add 1.txt
git commit -m "Cap wait at 15 seconds"
git merge slow-check
git status
cat 1.txt
```

For this exercise choose 15. Replace the entire file with echo timeout=15 > 1.txt, run git add 1.txt and git commit -m "Resolve timeout at 15 seconds". To cancel an in-progress merge use git merge --abort.

## [52:13 · Inspect a past snapshot](https://youtu.be/mAFoROnOfHs?t=3133)

With a clean worktree and a parent commit, detach HEAD to inspect an older tree. You are looking directly at a commit. Switch back when finished. For a single file you can use git show HEAD^:1.txt without switching.

```bash
git switch --detach HEAD^
git status
git switch main
```

If you decide to keep new work while detached, create a branch there with git switch -c investigate before leaving.

## [54:26 · Choose the right diff](https://youtu.be/mAFoROnOfHs?t=3266)

Read these comparisons in order. Plain diff shows unstaged edits. Cached diff shows staged changes against HEAD. The last command compares two committed versions of one file.

```bash
git diff
git diff --cached
git diff HEAD^ HEAD -- 1.txt
```

An empty plain diff can mean all edits are staged. Check status too. Untracked files normally do not appear in diff.

## [55:50 · Publish a branch](https://youtu.be/mAFoROnOfHs?t=3350)

After making a commit, review your tracked files and confirm the destination. With permission and authentication, push main to origin. The -u flag sets the branch used for future tracking.

```bash
git remote -v
git ls-files
git push -u origin main
git branch -vv
```

If the push is rejected, fetch and inspect the other history. Avoid forcing an update over a teammate’s work.

## [58:43 · Fetch versus pull](https://youtu.be/mAFoROnOfHs?t=3523)

Suppose a teammate updated the remote README. Fetch downloads the new commits and updates origin/main, leaving your working files alone. Inspect the incoming changes. Pull fetches again and integrates according to the selected strategy.

```bash
git switch main
git fetch origin
git log --oneline HEAD..origin/main
git diff HEAD origin/main
git pull --ff-only
```

--ff-only stops if the branches diverged. If you just fetched, git merge --ff-only origin/main integrates the fetched state without another download.

## [1:00:24 · Restore a local file](https://youtu.be/mAFoROnOfHs?t=3624)

Plain restore replaces the working file with its indexed version. It discards that file’s unstaged edits. First inspect the diff. Use the second command only when you intend to throw those edits away.

```bash
git diff -- 1.txt
git restore -- 1.txt
```

If you staged 5 then edited to 10, restore brings back 5. Adding --staged instead changes the index and keeps the working file.

## [1:03:16 · Pause work with stash](https://youtu.be/mAFoROnOfHs?t=3796)

An urgent incident interrupts a feature. Save tracked edits plus untracked files with -u. List entries and inspect the newest patch. Apply restores the changes but keeps the entry.

```bash
git stash push -u -m "Draft timeout changes"
git stash list
git stash show -p 'stash@{0}'
git stash apply 'stash@{0}'
```

Use git stash pop instead of apply when you want Git to remove the entry after successful application. Conflicts can leave it in the list. A stash is local.

## [1:09:47 · Reverse a shared change](https://youtu.be/mAFoROnOfHs?t=4187)

On a clean branch, review the latest ordinary commit. If it introduced a bad configuration, revert applies an inverse change as a new commit. The earlier change remains visible to teammates.

```bash
git show --stat HEAD
git revert --no-edit HEAD
git log -2 --oneline
```

Use only for an ordinary commit you intend to reverse. Merge commits require a mainline decision. Reverting Git history alone does not automatically redeploy a server.

## [1:12:18 · Rebase a private feature](https://youtu.be/mAFoROnOfHs?t=4338)

Imagine main has a dark-mode change and your unpublished feature has an independent UI edit. Rebase replays your feature commits on the updated base, usually creating new IDs. Merge instead preserves their identities.

```bash
git fetch origin
git switch feature
git rebase origin/main
git log --oneline --graph --all
```

Replace feature with your own branch name. For conflicts, edit the file, stage it and run git rebase --continue. Use git rebase --abort to stop. Avoid rewriting shared commits.

## [1:16:48 · Open a pull request](https://youtu.be/mAFoROnOfHs?t=4608)

Push your feature branch. On GitHub, choose main as the base and your feature as the compare branch. Read the changed files, describe the problem, include tests and ask for review. New commits pushed to that branch update the same open request.

```bash
git switch feature
git push -u origin feature
```

A pull request proposes a change for review. git pull updates your local branch. After the PR is merged, switch to main and run git pull --ff-only.
