# Interview practice

Commands are illustrations. Review the target branch before running any change.

## 1. What is Git?

Git is a distributed version control system. I use it to record snapshots, compare revisions and recover earlier code. A normal full clone lets me work locally even when the network is down.

`git log --oneline`

## 2. What is the difference between Git and GitHub?

Git manages history on my machine. GitHub hosts repositories and adds reviews, issues and automated workflows. I can commit offline and push later.

`git remote -v`

## 3. What is the staging area?

The index holds the snapshot for the next ordinary commit. If I stage Linux and then type DevOps, the commit still records Linux unless I stage the file again.

`git diff --cached`

## 4. What is HEAD?

HEAD identifies my current checkout. Usually it points to a branch whose tip is my current commit. In detached mode it points directly to a commit.

`git rev-parse HEAD`

## 5. How do git add . and git add -A differ?

The dot limits staging to my current directory and its descendants. With no path, -A covers the entire worktree. Both include deletions in scope. At the root they usually have the same effect.

`git status --short`

## 6. How do fetch and pull differ?

Fetch updates my remote-tracking references without integrating them into my branch. Pull fetches and then tries to integrate. I fetch first when I want to inspect a teammate’s change.

`git fetch origin`

## 7. What is an upstream branch?

It is the branch my local branch tracks for comparisons and default integration. For example, setting main to track origin/main lets Git show whether I am ahead or behind after fetching.

`git branch -vv`

## 8. What is the difference between origin and main?

origin is a remote nickname. main is a branch name. origin/main is my local record of the last known main branch on that remote. These names are conventions.

`git remote show origin`

## 9. What is Git stash?

Stash temporarily saves unfinished tracked changes while I handle another task. I use -u when I also need untracked files. The stash is local to the repository.

`git stash push -u -m "Pause monitoring work"`

## 10. How do stash apply and pop differ?

Apply restores the changes and keeps the saved entry. Pop removes the entry after successful application. If pop hits a conflict, I inspect the stash list before doing anything else.

`git stash list`

## 11. What is a merge conflict?

Git cannot decide how to combine competing edits automatically. For example, two branches can change the same port to different values. A delete versus edit can also conflict.

`git status`

## 12. How do you resolve a merge conflict?

I inspect the disputed files, check what both sides intended, edit the final content, remove conflict markers, stage the result and test it. I review the staged diff and finish the merge with a commit.

`git diff --cached`

## 13. What is the difference between merge and rebase?

Merge combines histories while retaining the original commits. It can fast-forward or create a merge commit. Rebase replays my work on another base, usually changing commit IDs. I use it for private feature work.

`git log --graph --oneline --all`

## 14. What is the difference between reset and revert?

A commit-level reset moves my branch pointer and may also change the index and files. Revert adds a commit that reverses an earlier change. For a shared faulty commit I normally use revert.

`git revert HEAD`

## 15. What are soft, mixed and hard reset?

All three can move the branch. Soft preserves index and files. Mixed resets the index and preserves working files. Hard resets both and can destroy uncommitted work. I inspect status before choosing.

`git status`

## 16. How do you recover an accidentally lost commit?

I check the local reflog, inspect the candidate with git show and create a recovery branch at that ID. Recovery depends on the object still being available. Uncommitted work may be unrecoverable.

`git reflog`

## 17. What is cherry-pick?

It applies the change from a selected commit to my current branch, usually as a new commit. I might backport a specific monitoring fix to a release branch without merging every feature.

`git cherry-pick abc1234`

## 18. What is a pull request?

It is a proposal to integrate one branch into another. I provide the reason, changed files, test evidence and rollback plan. Reviewers and automated checks help decide whether to merge.

`gh pr checks`

## 19. What is the difference between clone and fork?

A clone makes a local working copy. A fork creates a separate hosted repository under another account or organization. For a contribution I can fork the original, clone my fork and submit a PR back.

`gh repo clone OWNER/REPO`

## 20. How does Git integrate with CI/CD?

A push or pull request can trigger a configured workflow. The runner checks out a revision, runs tests and builds an artifact. I link the build to the commit ID, then use deployment checks and a known good artifact for rollback.

`gh run list`
