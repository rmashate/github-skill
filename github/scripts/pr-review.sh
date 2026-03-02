#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: pr-review.sh <pr-number> [--repo owner/name]

Fetch PR diff, CI status, and comments. Output JSON summary.
USAGE
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

pr_number=""
repo=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      repo="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      if [[ -z "$pr_number" ]]; then
        pr_number="$1"
        shift
      else
        echo "Unexpected argument: $1" >&2
        usage
        exit 1
      fi
      ;;
  esac
done

if [[ -z "$pr_number" ]]; then
  usage
  exit 1
fi

repo_args=()
if [[ -n "$repo" ]]; then
  repo_args=(--repo "$repo")
fi

json_escape() {
  python3 -c 'import json,sys; s=sys.stdin.read(); print(json.dumps(s)[1:-1])'
}

pr_json=$(gh pr view "$pr_number" "${repo_args[@]}" \
  --json number,title,author,headRefName,baseRefName,mergeable,reviewDecision,state,url,comments,reviews,additions,deletions,changedFiles,statusCheckRollup)

head_ref=$(printf '%s' "$pr_json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("headRefName", ""))')

ci_json="[]"
ci_warning=""
if [[ -n "$head_ref" ]]; then
  ci_json=$(gh run list "${repo_args[@]}" --branch "$head_ref" --limit 20 \
    --json databaseId,workflowName,status,conclusion,event,createdAt,updatedAt,url)
else
  ci_warning="headRefName unavailable; CI runs not queried"
fi

diff_patch=$(gh pr diff "$pr_number" "${repo_args[@]}" --patch)

diff_patch_escaped=$(printf '%s' "$diff_patch" | json_escape)

generated_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)

printf '{\n'
printf '  "pr": %s,\n' "$pr_json"
printf '  "diff_patch": "%s",\n' "$diff_patch_escaped"
printf '  "ci_runs": %s,\n' "$ci_json"
if [[ -n "$ci_warning" ]]; then
  printf '  "warnings": ["%s"],\n' "$(printf '%s' "$ci_warning" | json_escape)"
else
  printf '  "warnings": [],\n'
fi
if [[ -n "$repo" ]]; then
  printf '  "repo": "%s",\n' "$(printf '%s' "$repo" | json_escape)"
else
  printf '  "repo": null,\n'
fi
printf '  "generated_at": "%s"\n' "$generated_at"
printf '}\n'
