#!/usr/bin/env bash
# Reports whether the PR title carries a skip token and writes skip to GITHUB_OUTPUT.
#
# Env:
#   PR_TITLE
#   GITHUB_EVENT_NAME (set by the runner)
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${PR_TITLE?PR_TITLE is required}"

skip="false"
if [[ "$GITHUB_EVENT_NAME" == "pull_request" || "$GITHUB_EVENT_NAME" == "pull_request_target" ]]; then
  title="$(printf '%s' "$PR_TITLE" | tr '[:upper:]' '[:lower:]')"
  for token in '[skip ci]' '[ci skip]' '[no ci]' '[skip actions]' '[actions skip]'; do
    if [[ "$title" == *"$token"* ]]; then
      skip="true"
      break
    fi
  done
fi

echo "Skip token in PR title: $skip"
echo "skip=$skip" >> "$GITHUB_OUTPUT"
