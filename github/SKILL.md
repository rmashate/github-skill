---
name: github
description: GitHub operations via gh CLI for AI agent workflows. PR creation/review/merge, issue triage, CI status checks, failure log analysis, code review, and repository management. Use for any GitHub interaction including checking PR status, creating issues, reviewing code, or debugging CI failures.
---

# GitHub (gh CLI)

Use this skill to operate GitHub via the `gh` CLI for agent workflows. Keep actions explicit and reversible.

## Preconditions

- Ensure `gh auth status` succeeds before making API calls.
- Prefer a repo target via `--repo owner/name` or `GITHUB_REPO=owner/name`.

## PR Management

- Create PRs with `gh pr create --title '...' --body '...' --base main --head <branch>`.
- Review PRs with `scripts/pr-review.sh <pr-number> [--repo owner/name]`.
- Check CI with `scripts/ci-check.sh --branch <branch>` or `scripts/ci-check.sh --pr <number>`.
- Merge only when review decision is approving and CI is green.

## Issue Management

- List/filter with `scripts/issue-triage.sh --repo owner/name [filters]`.
- Create issues with `gh issue create --title '...' --body '...' --label ...`.
- Link issues to PRs with `gh pr edit <pr> --add-issue <issue-number>`.

## Code Review Workflow

1. Fetch diff: `gh pr diff <number> --patch`.
2. Check CI: `gh run list --branch <branch>`.
3. Fetch failure logs if needed: `gh run view <id> --log-failed`.
4. Post review: `gh pr review <number> --approve|--request-changes --body '...'`.

## Repository Operations

- Clone: `gh repo clone owner/name`.
- Fork: `gh repo fork owner/name --clone`.
- Create repo: `gh repo create owner/name --public|--private`.
- Branch ops: `gh repo set-default`, `gh repo view --json defaultBranchRef`.
- Release: `gh release create vX.Y.Z --title '...' --notes '...'`.

## Scripts

- `scripts/pr-review.sh`: Fetch PR diff, CI status, and comments. Output a structured JSON summary.
- `scripts/issue-triage.sh`: List issues with metadata and output label suggestions in JSON.
- `scripts/ci-check.sh`: List CI runs for a branch or PR and fetch failed logs. Output JSON.

Use `references/gh-patterns.md` for common `gh` CLI patterns and API calls.
