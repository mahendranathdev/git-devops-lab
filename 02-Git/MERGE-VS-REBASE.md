# Git merge vs rebase and conflict resolution

[Home](../README.md) · [HEAD](HEAD.md) · [Undo and remotes](UNDO-AND-REMOTES.md) · [Practice lab](#practice-lab) · [Conflict checklist](#conflict-checklist) · [Team workflow](#team-workflow)

**The decision** is whether to keep the existing commits connected by a merge or replay a branch’s changes on a new base. Both can produce exactly the same files. The history tells a different story.

Imagine you maintain a web service. Production now requires at least three replicas. Your feature raises the count to four and adds a health endpoint. Both branches edited the same line. Which value should ship, and how will Git record the decision?

## Read the graphs

In these diagrams arrows run from older commits to newer commits. A branch name labels its current tip. A is the common ancestor, the last shared snapshot.

```mermaid
flowchart LR
    A["A · replicas 2"] --> B["B · replicas 3 · main"]
    A --> C["C · replicas 4"]
    C --> D["D · health endpoint · feature"]
```

### Merge keeps both paths

With feature checked out, `git merge main` integrates main into feature. The current branch receives the result. Main stays at B. To integrate feature into main, switch to main first and run `git merge feature`.

```mermaid
flowchart LR
    A["A"] --> B["B · main"]
    A --> C["C"]
    C --> D["D"]
    D -->|first parent| M["M · feature"]
    B -->|second parent| M
```

Git compares the common ancestor A with D and B. It can usually combine edits to separate lines automatically. When both sides changed the same line differently, it may need your decision. Here M records the resolved snapshot and has two parents. M^1 is D, the old tip of the current branch. M^2 is B, the tip brought in. The IDs of A, B, C and D stay intact.

**Fast-forward exception.** If the current branch is already an ancestor of the incoming branch, a normal merge can simply move the current branch pointer forward. No merge commit is required. Use `--ff-only` to refuse divergence or `--no-ff` to request a merge commit even when fast-forwarding would be possible. If the incoming history is already included, Git can simply report that it is up to date.

### Rebase replays the feature commits

With feature checked out, `git rebase main` takes the feature changes since A and replays them on B, one commit at a time. The diagram shows the result for this example.

```mermaid
flowchart LR
    A["A"] --> B["B · main"]
    B --> X["C′ · replicas 4"]
    X --> Y["D′ · feature"]
    A -.-> C["C · old history"]
    C -.-> D["D · old tip"]
```

C′ has a new parent, B. D′ has C′ as its parent. Parent IDs are part of commit identity, so both IDs change here. The old commits stay reachable if another branch points to them. In this lab we keep the original branch as a backup. A rebase may also skip a change already present upstream. Rebasing feature onto main does not advance main.

| Question | Merge | Rebase |
|---|---|---|
| What changes on divergence? | A merge commit connects both tips | Feature commits are replayed on a new base |
| Existing commit IDs | Preserved | Replayed commits normally get new IDs |
| When do conflicts appear? | During the combined merge | At each conflicting replayed commit |
| Finish a resolution | `git merge --continue` | `git rebase --continue` |
| Cancel in progress | `git merge --abort` | `git rebase --abort` |
| Typical use | Integrating shared work while preserving history | Updating your own unpublished branch for linear review |

## Practice lab

Use Bash with Git 2.28 or newer. Run the numbered sections in order in the **same terminal**. The lab uses a temporary directory with no remote. It deliberately stops for two conflicts. The blocks are designed for an interactive shell without automatic exit on error. Avoid running them in a deployment pipeline.

### 1. Create a shared starting point

```bash
lab=$(mktemp -d) && cd "$lab" || exit 1
pwd
git init -b main
git config user.name "Git Practice"
git config user.email "practice@example.invalid"
git config merge.conflictStyle merge
git config rerere.enabled false
echo 'REPLICAS=2' > service.env
git add service.env
git commit -m "A - start with two replicas"
git switch -c feature
echo 'REPLICAS=4' > service.env
git add service.env
git commit -m "C - scale to four replicas"
echo 'HEALTH_PATH=/health' >> service.env
git add service.env
git commit -m "D - add health endpoint"
git switch main
echo 'REPLICAS=3' > service.env
git add service.env
git commit -m "B - raise production minimum to three"
git log --oneline --graph --decorate --all
git merge-base main feature
git status --short
```

The merge base is A. Short status should print nothing. The local configuration selects ordinary conflict markers and disables automatic reuse of an earlier resolution so you can practice twice.

### 2. Trigger a merge conflict

```bash
git switch -c merge-demo feature
git merge main
```

Expect a content conflict in service.env and a nonzero exit. Git has paused. Do not start another merge or pull. Inspect all three versions first.

```bash
git status
git diff --name-only --diff-filter=U
git diff
cat service.env
git ls-files -u
git show :1:service.env
git show :2:service.env
git show :3:service.env
```

In this example the working file looks like this.

```text
<<<<<<< HEAD
REPLICAS=4
HEALTH_PATH=/health
=======
REPLICAS=3
>>>>>>> main
```

The opening marker starts the current side. The separator divides the alternatives. The closing marker names the incoming side. Marker placement can vary with the context and Git configuration. Read the complete file before selecting a side.

| Index stage | Meaning in this merge | Expected contents |
|---|---|---|
| `:1:` | Common base A | 2 replicas |
| `:2:` | Ours, merge-demo at D | 4 replicas and health path |
| `:3:` | Theirs, main at B | 3 replicas |

The stage numbers are index entries for an unresolved path. They are different from HEAD~1 or HEAD^2, which navigate commit history. Some conflict types lack a stage, for example when one side deleted a file.

### 3. Resolve by checking the actual requirement

Our deployment needs at least three replicas and the feature needs four. Four satisfies both, and the health path must survive. If three were a hard maximum, this would require a different decision. Git cannot infer operational requirements.

In a real file, edit the conflicting region in your editor and preserve unrelated lines. The following command replaces **only the two-line lab file**. The test function checks its intended content.

```bash
printf 'REPLICAS=4\nHEALTH_PATH=/health\n' > service.env
check_service_lab() {
    test "$(cat service.env)" = "$(printf 'REPLICAS=4\nHEALTH_PATH=/health\n')"
}
check_service_lab && echo "Configuration matches requirements"
git diff --check
git add service.env
git diff --cached --check
git diff --cached
git diff --name-only --diff-filter=U
git status
```

The unresolved list should be empty. Staging tells Git the resolution is ready. It does not prove the configuration is correct. Here the final file matches the pre-merge feature version, so the staged diff against HEAD can be empty. Git still has a second parent to record.

```bash
GIT_EDITOR=true git merge --continue
git show -s --format='%h %s%nParents: %P' HEAD
git log --oneline --graph --decorate --all
git diff HEAD^2 HEAD -- service.env
```

The one-command editor setting accepts the generated message without opening an editor. Plain `git merge --continue` is fine if you prefer to edit the message. Expect two parent hashes. Comparing with the second parent shows what changed relative to main.

### 4. Trigger a rebase conflict from the same feature

```bash
git switch -c rebase-demo feature
git rebase main
```

Expect Git to pause while replaying C. D has not been replayed yet. This is why the health line should be absent at this stage.

```bash
git status
git rebase --show-current-patch
cat service.env
git show :1:service.env
git show :2:service.env
git show :3:service.env
```

The final marker includes an abbreviated commit ID that will differ on your machine.

```text
<<<<<<< HEAD
REPLICAS=3
=======
REPLICAS=4
>>>>>>> abc1234 (C - scale to four replicas)
```

**Why do the sides look reversed?** Git starts with the new base and applies a feature commit onto it. During this stop, HEAD points at B. At later stops it may point at an already replayed commit.

| Operation in this lab | Ours, stage 2 | Theirs, stage 3 |
|---|---|---|
| Merge main into merge-demo | Feature tip D | Main tip B |
| Replay C onto main | Main tip B | Feature commit C being replayed |

### 5. Finish just this commit and let Git replay the next one

```bash
echo 'REPLICAS=4' > service.env
git add service.env
git diff --cached --check
git diff --cached
git status
GIT_EDITOR=true git rebase --continue
cat service.env
check_service_lab && echo "Configuration matches requirements"
git log --oneline --graph --decorate --all
```

The staged change for C is three replicas to four. D then appends the health path. If another conflict appears, inspect that commit, resolve it, stage and continue again. Avoid a separate manual commit during a normal rebase conflict. Use `git rebase --skip` only after confirming you intend to omit the **whole current patch**.

### 6. Prove the files match while the histories differ

```bash
git diff --exit-code merge-demo rebase-demo && echo "Identical tracked files"
git rev-parse merge-demo rebase-demo
git rev-parse 'merge-demo^{tree}' 'rebase-demo^{tree}'
git rev-list --count main..merge-demo
git rev-list --count main..rebase-demo
git range-diff main..feature main..rebase-demo
```

Expect two different commit IDs but two identical tree IDs. The tree represents the tracked snapshot. The commit also records parents and metadata. The counts are 3 for merge-demo, including the merge commit, and 2 for rebase-demo. Range-diff helps review how the patches changed during replay.

### 7. Practice cancelling and fast-forwarding

These commands deliberately cause a conflict and cancel it twice. Both attempts start on a fresh branch from the original feature. Run only inside the disposable lab.

```bash
git switch -c cancel-demo feature
git merge main
git merge --abort
git rebase main
git rebase --abort
test "$(git rev-parse HEAD)" = "$(git rev-parse feature)" && echo "Original tip restored"
git status --short
git switch -c ff-demo main
git merge --ff-only rebase-demo
test "$(git rev-parse HEAD)" = "$(git rev-parse rebase-demo)" && echo "Fast-forward without a new commit"
```

Fast-forward succeeds because B is already an ancestor of D′. Main remains unchanged because ff-demo was checked out.

## Conflict checklist

```mermaid
flowchart TD
    A["Git pauses"] --> B["git status and git diff"]
    B --> C{"Continue the operation?"}
    C -->|No| D["Abort the active merge or rebase"]
    C -->|Yes| E["Edit files and run relevant tests"]
    E --> F["Stage each resolution and inspect the diff"]
    F --> G{"Unresolved paths left?"}
    G -->|Yes| E
    G -->|No| H["Continue the active operation"]
    H -->|Another replay conflict| B
    H -->|Finished| J["Verify history and run the full test suite"]
```

1. Start from a clean worktree. Save existing work first. An abort may be unable to reconstruct unrelated edits made before or during a merge.
2. Identify the operation with `git status`. Use `git diff --name-only --diff-filter=U` to list unresolved files.
3. Read the base and both sides. For a rebase inspect `git rebase --show-current-patch`. Ask what behavior must survive.
4. Edit the result and remove the conflict markers. Avoid blindly keeping both alternatives, especially duplicate YAML keys, ports or environment variables.
5. Run the relevant application tests. Stage individual resolved paths. Check `git diff --cached --check` for newly introduced markers and whitespace problems. Review the staged diff.
6. Continue with the command matching the operation. Check status and history again. Run the full test suite before publishing.

| Situation | Action |
|---|---|
| Both sides added a file | Combine the required content and use `git add PATH`. A common base version may be missing. |
| One side deleted a file | If deletion is intended, use `git rm PATH`. To retain it, restore or edit the intended version and use `git add PATH`. |
| One whole side is correct | While unmerged, choose either `git restore --ours -- PATH` or `git restore --theirs -- PATH`, inspect, then stage. This overwrites the working copy of that path, including manual edits. |
| Binary file | Pick the correct artifact or regenerate it from its source, then stage. Text markers cannot combine binary data. |
| You chose the wrong resolution | Before finishing, consider aborting and retrying after saving work you want. After a completed operation, abort no longer applies. Inspect `git reflog` and create a recovery branch at the verified old tip. |
| Git reports no conflict but tests fail | Different lines can still describe incompatible behavior. Check dependent settings and integration tests. |

## Team workflow

Choose **one** workflow. These examples assume a local feature branch and a remote called origin with a main branch. They are examples for a real project, separate from the offline lab.

**Shared feature branch.** Coordinate with teammates, start clean and integrate the latest main while keeping their existing IDs.

```bash
git switch feature
git status
git fetch origin
git log --oneline --left-right HEAD...origin/main
git merge origin/main
# Resolve and test before pushing.
git push origin feature
```

**Unpublished personal branch.** Start clean, keep a backup reference, refresh the remote-tracking branch, then replay. Choose an unused backup name.

```bash
git switch feature
git status
git branch backup/feature-before-rebase
git fetch origin
git rebase origin/main
# Resolve and test before publishing for the first time.
git push -u origin feature
```

A backup branch preserves committed history only. If the old feature commits were already published, a normal push may be rejected after rebase. Prefer a new branch or a merge for shared work. On a personal branch where rewriting is agreed, `--force-with-lease` checks an expected remote tip. Review the remote commits first. A lease is not a substitute for coordination. Never use a blind force push to bypass a rejection on shared main.

## Interview check

<details>
<summary>Does merge always create a commit?</summary>

No. It can fast-forward when the current tip is an ancestor of the incoming tip. It can also do nothing when the incoming work is already included.

</details>

<details>
<summary>Why can rebase ask me to resolve a conflict several times?</summary>

It applies commits individually. Several commits may touch the same lines, and each patch has its own expected starting state. Resolve only the intent of the current patch each time.

</details>

<details>
<summary>Why does Git ask me to add a file it already tracks?</summary>

During a conflict the index can hold separate versions of that path. Git add replaces those entries with your chosen snapshot, marking the path resolved.

</details>

[Git merge](https://git-scm.com/docs/git-merge) · [Git rebase](https://git-scm.com/docs/git-rebase) · [Git restore](https://git-scm.com/docs/git-restore) · [Git range-diff](https://git-scm.com/docs/git-range-diff)
