#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: ci-check.sh [--repo owner/name] (--branch <branch> | --pr <number>)

Check CI runs and fetch failed logs. Output JSON summary.
USAGE
}

repo=""
branch=""
pr_number=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      repo="$2"
      shift 2
      ;;
    --branch)
      branch="$2"
      shift 2
      ;;
    --pr)
      pr_number="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unexpected argument: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [[ -z "$branch" && -z "$pr_number" ]]; then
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

if [[ -n "$pr_number" ]]; then
  pr_json=$(gh pr view "$pr_number" "${repo_args[@]}" --json headRefName)
  branch=$(printf '%s' "$pr_json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("headRefName", ""))')
  if [[ -z "$branch" ]]; then
    echo "Failed to resolve headRefName for PR $pr_number" >&2
    exit 1
  fi
fi

runs_json=$(gh run list "${repo_args[@]}" --branch "$branch" --limit 20 \
  --json databaseId,workflowName,status,conclusion,event,createdAt,updatedAt,url)

export RUNS_JSON="$runs_json"

run_lines=$(python3 - <<'PY'
import json,os
runs=json.loads(os.environ.get("RUNS_JSON", "[]"))
for r in runs:
  conc=(r.get("conclusion") or "")
  status=(r.get("status") or "")
  if status == "completed" and conc not in ("success", "skipped", "neutral"):
    print(f"{r.get('databaseId')}\t{r.get('workflowName','')}\t{conc}")
PY
)

failed_logs_json="["
first=1
if [[ -n "$run_lines" ]]; then
  while IFS=$'\t' read -r run_id workflow_name conclusion; do
    log_text=$(gh run view "$run_id" "${repo_args[@]}" --log-failed || true)
    log_escaped=$(printf '%s' "$log_text" | json_escape)
    if [[ $first -eq 0 ]]; then
      failed_logs_json+=","
    fi
    failed_logs_json+="{\"id\":${run_id},\"workflow\":\"$(printf '%s' "$workflow_name" | json_escape)\",\"conclusion\":\"$(printf '%s' "$conclusion" | json_escape)\",\"log\":\"${log_escaped}\"}"
    first=0
  done <<< "$run_lines"
fi
failed_logs_json+="]"

generated_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)

printf '{\n'
printf '  "branch": "%s",\n' "$(printf '%s' "$branch" | json_escape)"
if [[ -n "$repo" ]]; then
  printf '  "repo": "%s",\n' "$(printf '%s' "$repo" | json_escape)"
else
  printf '  "repo": null,\n'
fi
if [[ -n "$pr_number" ]]; then
  printf '  "pr": %s,\n' "$pr_number"
else
  printf '  "pr": null,\n'
fi
printf '  "runs": %s,\n' "$runs_json"
printf '  "failed_logs": %s,\n' "$failed_logs_json"
printf '  "generated_at": "%s"\n' "$generated_at"
printf '}\n'
