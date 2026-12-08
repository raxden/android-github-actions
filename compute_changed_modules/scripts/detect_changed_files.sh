#!/usr/bin/env bash
# Lists the files changed by the PR or push (no deletions, no markdown).
#
# Env:
#   EVENT_NAME
#   PR_BASE_REF
#   PR_BASE_SHA
#   PR_HEAD_SHA
#   PUSH_BEFORE
#   PUSH_FORCED
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${EVENT_NAME?EVENT_NAME is required}"
: "${PR_BASE_REF?PR_BASE_REF is required}"
: "${PR_BASE_SHA?PR_BASE_SHA is required}"
: "${PR_HEAD_SHA?PR_HEAD_SHA is required}"
: "${PUSH_BEFORE?PUSH_BEFORE is required}"
: "${PUSH_FORCED?PUSH_FORCED is required}"

# Changed files = added, copied, modified, renamed (new path); no
# deletions. Plain git; requires a full-history checkout
# (fetch-depth: 0).
zero_sha="0000000000000000000000000000000000000000"

emit() {
  local any="$1" files="$2" delim
  delim="EOF_$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
  {
    echo "any_changed=$any"
    echo "all_changed_files<<${delim}"
    printf '%s\n' "$files"
    echo "${delim}"
  } >> "$GITHUB_OUTPUT"
}

parent_sha() {
  git rev-parse --verify --quiet 'HEAD^{commit}^' 2>/dev/null || true
}

current_sha=$(git rev-parse HEAD)

if [[ -n "$PR_BASE_REF" ]]; then
  # Pull request: PR base...PR head (merge base to head).
  echo "Running on a $EVENT_NAME event..."
  previous="$PR_BASE_SHA"
  current="$PR_HEAD_SHA"
  if [[ -z "$current" ]] || ! git cat-file -e "${current}^{commit}" 2>/dev/null; then
    current="$current_sha"
  fi
  if [[ -z "$previous" ]] || ! git cat-file -e "${previous}^{commit}" 2>/dev/null; then
    echo "::error::Pull request base commit '$previous' is not in the local history. Use actions/checkout with fetch-depth: 0."
    exit 1
  fi
  range="${previous}...${current}"
else
  # Push / workflow_dispatch / others: previous remote commit..HEAD,
  # falling back to the parent commit.
  echo "Running on a ${EVENT_NAME:-push} event..."
  previous=""
  if [[ "$PUSH_FORCED" != "true" ]]; then
    previous="$PUSH_BEFORE"
  fi

  if [[ -z "$previous" || "$previous" == "$zero_sha" ]]; then
    previous=$(parent_sha)
  elif ! git cat-file -e "${previous}^{commit}" 2>/dev/null; then
    echo "::warning::Previous commit $previous is not valid. Using parent commit."
    previous=$(parent_sha)
  fi

  if [[ -z "$previous" || "$previous" == "$current_sha" ]]; then
    previous=$(parent_sha)
  fi

  if [[ -z "$previous" ]]; then
    if [[ "$(git rev-parse --is-shallow-repository)" == "true" ]]; then
      echo "::error::Unable to locate the previous commit in a shallow clone. Use actions/checkout with fetch-depth: 0."
      exit 1
    fi
    echo "Initial commit detected, no previous commit found."
    emit false ""
    exit 0
  fi

  current="$current_sha"
  range="${previous}..${current}"
fi

echo "Retrieving changes for $range"

if ! files=$(git -c core.quotepath=off diff --name-only -M \
      --ignore-submodules=all --diff-filter=ACMR "$range" --); then
  echo "::error::Unable to determine the changed files for $range."
  exit 1
fi

# Markdown files never count as a module change (docs-only diffs
# must behave like "no changes"). grep -v exits 1 when nothing is
# left, hence the || true.
files=$(printf '%s\n' "$files" | grep -v '\.md$' || true)

if [[ -n "$files" ]]; then
  emit true "$files"
else
  emit false ""
fi
