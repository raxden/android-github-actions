#!/usr/bin/env bash
# Sends a repository_dispatch event to another repo and writes a step summary line.
#
# Env:
#   GH_TOKEN
#   INPUT_REPOSITORY
#   INPUT_EVENT_TYPE
#   INPUT_VERSION
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${INPUT_REPOSITORY?INPUT_REPOSITORY is required}"
: "${INPUT_EVENT_TYPE?INPUT_EVENT_TYPE is required}"
: "${INPUT_VERSION?INPUT_VERSION is required}"

repo="raxden/${INPUT_REPOSITORY}"
event_type="${INPUT_EVENT_TYPE}"
version="${INPUT_VERSION}"

gh api \
  --method POST \
  -H "Accept: application/vnd.github+json" \
  "/repos/${repo}/dispatches" \
  -f "event_type=${event_type}" \
  -F "client_payload[version]=${version}"

echo ":rocket: Triggered $event_type on $repo with version $version" >> "$GITHUB_STEP_SUMMARY"
