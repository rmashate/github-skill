# gh CLI Patterns

- Auth check: `gh auth status`
- PR diff: `gh pr diff <n> --patch`
- CI logs: `gh run view <id> --log-failed`
- API queries: `gh api repos/{owner}/{repo}/pulls`
- Create PR: `gh pr create --title '...' --body '...' --base main`
- Issue list: `gh issue list --label bug --state open --limit 20`

## Useful JSON Flags

- PR JSON: `gh pr view <n> --json number,title,author,headRefName,baseRefName,mergeable,reviewDecision,statusCheckRollup,comments,reviews`
- Issue JSON: `gh issue list --json number,title,labels,assignees,author,createdAt,updatedAt,body --limit 50`
- Run JSON: `gh run list --json databaseId,workflowName,status,conclusion,event,createdAt,updatedAt,url --limit 50`
