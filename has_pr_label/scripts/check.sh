#!/usr/bin/env bash
# Looks up the PR of the current commit and reports whether it has a label; fails open to false.
#
# Env:
#   GH_TOKEN
#   REPO
#   SHA
#   LABEL
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${REPO?REPO is required}"
: "${SHA?SHA is required}"
: "${LABEL?LABEL is required}"

found=false
number=""

# First PR of the commit: its number on the first line, then one label per line.
if ! response=$(gh api "repos/${REPO}/commits/${SHA}/pulls" \
  --jq '.[0] | select(. != null) | .number, (.labels[].name)'); then
  echo "::warning::Could not read the PRs of ${SHA:0:7}; reporting the '${LABEL}' label as not found."
  response=""
fi

number=$(sed -n '1p' <<< "$response")

if [[ -z "$number" ]]; then
  echo "No PR found for ${SHA:0:7} (direct push)"
else
  labels=$(sed '1d' <<< "$response")
  if grep -qxF -- "$LABEL" <<< "$labels"; then
    found=true
    echo "PR #${number} has the '${LABEL}' label"
  else
    echo "PR #${number} has no '${LABEL}' label"
  fi
fi

echo "found=${found}" >> "$GITHUB_OUTPUT"
echo "pr-number=${number}" >> "$GITHUB_OUTPUT"
