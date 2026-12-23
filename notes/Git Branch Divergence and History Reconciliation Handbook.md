# Git Branch Divergence and History Reconciliation Handbook

**Project:** VAK.life  
**Repository:** `vakvirus-kabali/vak.life`  
**Branches:** `master` and `dev`  
**Source control:** Git and GitHub  
**Incident date:** 23 December 2026  
**Document status:** Initial draft

---

## 1. Purpose

This handbook documents the Git branch divergence encountered between `master` and `dev`, the investigation performed, the root cause, and the procedure used to reconcile the branch histories.

The objective is to establish a repeatable approach for future Git synchronization issues while preserving:

- Commit history and traceability.
- Protected branch configurations.
- Linear history requirements.
- Existing application code.
- CI/CD workflow integrity.

This procedure is also intended to provide a reusable engineering reference for future projects.

## 2. Initial Problem

The `master` and `dev` branches had developed separate commit histories.

Although both branches contained identical final application files, GitHub reported that they had diverged.

The initial investigation identified:

- `master` contained production integration commits.
- `dev` contained development implementation commits.
- Both branches had independent commits after their common ancestor.
- An earlier synchronization PR (#10) had been merged using **Squash and merge**.

The squash operation created a new single-parent commit on `dev` instead of preserving the original `master` commit as an ancestor.

Consequently, the branch histories remained disconnected even though their final file contents were identical.

## 3. Investigation and Root Cause

### 3.1 Initial branch comparison

GitHub's comparison showed:

- Different commit histories.
- Multiple commits present on each branch but absent from the other.
- A common ancestor dating from before the recent development and production integrations.

The important distinction was between:

**File snapshot:** The actual content of files at a particular commit.

**Commit history:** The sequence and relationships of commits leading to that snapshot.

Identical file snapshots do not necessarily mean that two branches have connected Git histories.

### 3.2 Why Squash and merge caused the problem

The earlier PR #10, `Sync/master into dev`, was merged using Squash and merge.

A squash merge combines changes into a new commit.

It does not preserve the original source commits as parents of the resulting commit.

Therefore, even though the synchronization produced matching file contents, it did not establish the required parent-child relationship between the original branch histories.

### 3.3 Branch protection investigation

The repository allowed all three merge methods:

- Create a merge commit.
- Squash and merge.
- Rebase and merge.

However, both protected branches had **Require linear history** enabled.

This setting prevents merge commits from being introduced into matching protected branches.

The investigation also identified that GitHub initially reported rebase conflicts on PR #11.

After the branch was updated, GitHub reported no conflicts and enabled the merge operation.

## 4. Resolution Procedure

The objective was to connect both histories without modifying the application files.

### Step 1 — Inspect repository merge settings

Navigate to:

`Repository → Settings → General → Pull Requests`

Verify the available merge methods.

### Step 2 — Inspect branch protection

Navigate to:

`Repository → Settings → Branches`

Inspect the protection rules for both `master` and `dev`.

Verify:

- Require status checks to pass before merging.
- Require branches to be up to date before merging.
- Require linear history.
- Other existing security and review requirements.

Do not disable protection rules without understanding the impact.

### Step 3 — Identify the appropriate merge method

For PR #11, the required operation was a genuine merge commit to connect the two existing histories.

Because linear history was enabled on `master`, the merge commit option was unavailable.

For this one-time reconciliation, linear history was temporarily disabled on `master` only.

The other branch protections were retained.

### Step 4 — Update and inspect PR #11

The pull request was:

**Dev → master**

GitHub initially reported:

`This branch cannot be rebased due to conflicts.`

After updating the branch, GitHub reported:

`No conflicts with base branch.`

All required CI checks passed.

### Step 5 — Merge using Create a merge commit

PR #11 was merged using:

**Create a merge commit**

This preserved both original branch histories as parents of the resulting commit.

The merge commit was:

`39f2ffd04aedf2e353e8ab5f20f0da0fbfc215b5`

Its parents were:

- Previous master: `55533c0cf45617e984a3a89b43c385a047b5b0d4`
- Previous dev: `4b07d8a29bede2d4c4af97cdc3356a8164d6f6a8`

### Step 6 — Restore branch protection

Immediately after the merge, **Require linear history** was re-enabled on `master`.

The existing protection on `dev` was retained.

Both branches remain protected.

## 5. Verification Commands

Run these commands from the local repository on Kabali.

### 5.1 Refresh remote branch information

```bash
git fetch origin
```

Purpose: Updates local references to the latest remote branches without modifying the working tree.

### 5.2 Inspect branch status

```bash
git branch -vv
git status -sb
```

Purpose: Displays local branches, their upstream references and working-tree status.

### 5.3 Compare branch histories

```bash
git log --oneline --graph --decorate --all
```

Purpose: Displays the commit graph and helps identify whether branch histories are connected.

### 5.4 Compare commits between branches

```bash
git rev-list --left-right --count origin/dev...origin/master
```

Purpose: Counts commits unique to each branch.

The output format is:

```text
<commits unique to dev> <commits unique to master>
```

### 5.5 Compare actual file changes

```bash
git diff --stat origin/dev origin/master
git diff --name-status origin/dev origin/master
```

Purpose: Determines whether the branches contain actual file-content differences.

### 5.6 Inspect the merge commit

```bash
git show --no-patch --pretty=raw 39f2ffd
```

Purpose: Displays the merge commit metadata, including its parent commits.

Expected result: Two parent entries corresponding to the previous `master` and `dev` commits.

## 6. Final Verified Repository State

Following PR #11:

| Item | Verified result |
|---|---|
| PR #11 | Merged |
| Merge method | Create a merge commit |
| Merge commit | `39f2ffd` |
| Master HEAD | `39f2ffd` |
| Dev HEAD | `4b07d8a` |
| Dev commits ahead of master | 0 |
| Master commits ahead of dev | 4 |
| File differences | 0 |
| Common merge base | `4b07d8a` |
| Master protected | Yes |
| Dev protected | Yes |
| Linear history restored | Confirmed by project owner |

**Interpretation:** The branches are no longer divergent. `dev` is an ancestor of `master`, and `dev` is four commits behind `master`.

This is a normal ancestor relationship, not divergence.

## 7. CI/CD Verification

The merge into `master` triggered the production workflow.

GitHub Actions run:

`51304644171`

Verification results:

| Pipeline job | Result |
|---|---|
| CI - Build and Verification | Passed |
| Production image publishing | Passed |
| Development image publishing | Skipped |
| Development deployment | Skipped |
| Production deployment | Passed |
| Production health verification | Passed |

The workflow completed successfully.

This confirms that the merge was not only integrated into GitHub but also passed the configured production deployment and health-verification steps.

[Production GitHub Actions run](https://github.com/vakvirus-kabali/vak.life/actions/runs/51304644171)

## 8. Lessons and Future Operating Rules

1. **Do not assume identical files mean identical Git histories.** Always inspect both commit relationships and file differences.

2. **Understand merge methods before merging.** Squash, rebase and merge-commit operations produce different commit histories.

3. **Preserve branch protection.** Do not permanently disable linear history merely to resolve a synchronization issue.

4. **Inspect the pull request before merging.** Review the source branch, target branch, mergeability, CI checks and actual file differences.

5. **Verify the resulting commit graph.** Confirm the expected parent relationships after a history-reconciliation operation.

6. **Verify CI/CD separately.** A merged PR does not automatically prove that production deployment succeeded.

7. **Keep development and production responsibilities separate.** `dev` remains the integration and development deployment branch; `master` remains the production branch.

8. **Document exceptional operations.** Any temporary relaxation of branch protection must be limited, justified and restored immediately.

## 9. Future Synchronization Considerations

The current repository state has `dev` behind `master` by four commits, with no file differences.

Before the next development cycle, establish a controlled method to bring `dev` up to date with `master`.

Because both branches require linear history, do not assume that another merge commit is an acceptable synchronization method.

The future procedure must be tested against the actual branch protection rules and must preserve the intended commit history without force-pushing protected branches.

Do not repeat the previous squash-based synchronization without first checking its effect on commit ancestry.

## 10. Reusability Classification

| Engineering asset | Classification |
|---|---|
| Git branch comparison commands | Reusable |
| Commit graph inspection | Reusable |
| Merge strategy decision process | Reusable |
| Branch protection operating procedure | Reusable |
| PR-based history reconciliation | Adaptable |
| VAK.life branch names and commit references | Project-specific |

**Boilerplate candidate:** Git branch synchronization and divergence troubleshooting procedure.

This can eventually be incorporated into the VAK Engineering Boilerplate repository after validation in additional projects.

---

**Engineering principle:**

Build Once, Document Once, Automate Once, Reuse Everywhere.