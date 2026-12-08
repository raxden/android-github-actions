#!/usr/bin/env bash
# Compares the commit with the last successful run of the workflow on the branch.
#
# Env:
#   GH_TOKEN
#   REPO
#   CURRENT_SHA
#   WORKFLOW_REF
#   BRANCH
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${REPO?REPO is required}"
: "${CURRENT_SHA?CURRENT_SHA is required}"
: "${WORKFLOW_REF?WORKFLOW_REF is required}"
: "${BRANCH?BRANCH is required}"

# owner/repo/.github/workflows/<file>@refs/heads/<branch> -> <file>
path="${WORKFLOW_REF%%@*}"
WORKFLOW_FILE="${path##*/}"
if [[ "$path" != *".github/workflows/"* || -z "$WORKFLOW_FILE" ]]; then
  echo "::error::Cannot derive the workflow file from workflow_ref '${WORKFLOW_REF}'."
  exit 1
fi

last=$(gh api -X GET "repos/${REPO}/actions/workflows/${WORKFLOW_FILE}/runs" \
  -f status=success -f branch="$BRANCH" -f per_page=1 \
  --jq '.workflow_runs[0].head_sha // empty')

if [[ -z "$last" ]]; then
  echo "changed=true" >> "$GITHUB_OUTPUT"
  echo "No successful run yet: changed."
  exit 0
fi

if [[ "$last" == "$CURRENT_SHA" ]]; then
  echo "changed=false" >> "$GITHUB_OUTPUT"
  echo "${BRANCH} unchanged since ${last:0:7}."
  echo "\`${BRANCH}\` unchanged since the last successful run (\`${last:0:7}\`)." >> "$GITHUB_STEP_SUMMARY"
else
  echo "changed=true" >> "$GITHUB_OUTPUT"
  echo "${BRANCH} changed since ${last:0:7}."
fi
