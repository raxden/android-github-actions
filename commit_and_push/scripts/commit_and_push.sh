#!/usr/bin/env bash
# Commits the given paths and pushes them to the current branch.
#
# Env:
#   PATHS
#   MESSAGE
#   WORKDIR
#   GIT_USER_NAME
#   GIT_USER_EMAIL
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${PATHS?PATHS is required}"
: "${MESSAGE?MESSAGE is required}"
: "${WORKDIR?WORKDIR is required}"
: "${GIT_USER_NAME?GIT_USER_NAME is required}"
: "${GIT_USER_EMAIL?GIT_USER_EMAIL is required}"

cd "$WORKDIR"
git config user.name "$GIT_USER_NAME"
git config user.email "$GIT_USER_EMAIL"

read -r -a paths <<< "$PATHS"
if [[ ${#paths[@]} -eq 0 ]]; then
  echo "::error::'paths' is empty."
  exit 1
fi
git add -- "${paths[@]}"

if git diff --staged --quiet; then
  echo "No changes to commit"
  echo "committed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

BRANCH=$(git rev-parse --abbrev-ref HEAD)
if [[ "$BRANCH" == "HEAD" ]]; then
  echo "::error::Detached HEAD: check out a branch before committing."
  exit 1
fi

git commit -m "$MESSAGE"
git pull --rebase --autostash origin "$BRANCH"
git push origin "HEAD:$BRANCH"
echo "committed=true" >> "$GITHUB_OUTPUT"
