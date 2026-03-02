#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: issue-triage.sh --repo owner/name [options]

Options:
  --label <label>       Filter by label (repeatable)
  --assignee <login>    Filter by assignee
  --milestone <name>    Filter by milestone
  --state <state>       open|closed|all (default: open)
  --search <query>      Additional search query
  --limit <n>           Max issues (default: 50)
  -h, --help            Show help
USAGE
}

repo=""
labels=()
assignee=""
milestone=""
state="open"
search_query=""
limit="50"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      repo="$2"
      shift 2
      ;;
    --label)
      labels+=("$2")
      shift 2
      ;;
    --assignee)
      assignee="$2"
      shift 2
      ;;
    --milestone)
      milestone="$2"
      shift 2
      ;;
    --state)
      state="$2"
      shift 2
      ;;
    --search)
      search_query="$2"
      shift 2
      ;;
    --limit)
      limit="$2"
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

if [[ -z "$repo" ]]; then
  usage
  exit 1
fi

json_escape() {
  local s="$1"
  s=${s//\\/\\\\}
  s=${s//"/\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  printf '%s' "$s"
}

labels_json="["
first=1
for lbl in "${labels[@]}"; do
  if [[ $first -eq 0 ]]; then
    labels_json+=","
  fi
  labels_json+="\"$(json_escape "$lbl")\""
  first=0
done
labels_json+="]"

args=(--repo "$repo" --state "$state" --limit "$limit" \
  --json number,title,labels,assignees,author,createdAt,updatedAt,body,url)

for lbl in "${labels[@]}"; do
  args+=(--label "$lbl")
done

if [[ -n "$assignee" ]]; then
  args+=(--assignee "$assignee")
fi
if [[ -n "$milestone" ]]; then
  args+=(--milestone "$milestone")
fi
if [[ -n "$search_query" ]]; then
  args+=(--search "$search_query")
fi

issues_json=$(gh issue list "${args[@]}")

generated_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)

export FILTER_REPO="$repo"
export FILTER_LABELS_JSON="$labels_json"
export FILTER_ASSIGNEE="$assignee"
export FILTER_MILESTONE="$milestone"
export FILTER_STATE="$state"
export FILTER_SEARCH="$search_query"
export FILTER_LIMIT="$limit"
export GENERATED_AT="$generated_at"
export ISSUES_JSON="$issues_json"

python3 - <<'PY'
import json,re,os

def opt(name):
  v = os.environ.get(name, "")
  return v if v else None

issues = json.loads(os.environ.get("ISSUES_JSON", "[]"))

rules = {
  "bug": [r"\\bbug\\b", r"error", r"crash", r"exception", r"stack trace"],
  "enhancement": [r"feature", r"enhancement", r"request", r"proposal"],
  "documentation": [r"docs?", r"documentation", r"readme"],
  "ci": [r"\\bci\\b", r"flaky", r"test failure", r"pipeline"],
  "security": [r"security", r"vuln", r"cve"],
  "refactor": [r"refactor", r"cleanup", r"tech debt"],
  "performance": [r"performance", r"slow", r"latency", r"throughput"],
}

suggestions = []
for issue in issues:
  text = (issue.get("title") or "") + "\n" + (issue.get("body") or "")
  text = text.lower()
  existing = {lbl["name"].lower() for lbl in issue.get("labels", [])}
  suggested = []
  for label, patterns in rules.items():
    if label.lower() in existing:
      continue
    for pat in patterns:
      if re.search(pat, text):
        suggested.append(label)
        break
  if suggested:
    suggestions.append({"number": issue.get("number"), "labels": suggested})

output = {
  "repo": os.environ.get("FILTER_REPO"),
  "filters": {
    "labels": json.loads(os.environ.get("FILTER_LABELS_JSON", "[]")),
    "assignee": opt("FILTER_ASSIGNEE"),
    "milestone": opt("FILTER_MILESTONE"),
    "state": opt("FILTER_STATE"),
    "search": opt("FILTER_SEARCH"),
    "limit": int(os.environ.get("FILTER_LIMIT", "50")),
  },
  "issues": issues,
  "suggested_labels": suggestions,
  "generated_at": os.environ.get("GENERATED_AT"),
}

print(json.dumps(output, ensure_ascii=True))
PY
