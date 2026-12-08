#!/usr/bin/env bash
# Pushes the bump commits and tags atomically, retrying after a rebase.
#
# Env:
#   GIT_BRANCH
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${GIT_BRANCH?GIT_BRANCH is required}"

tags_file="$RUNNER_TEMP/bump_tags.tsv"
max_attempts=5

for attempt in $(seq 1 "$max_attempts"); do
  git pull --rebase origin "$GIT_BRANCH"

  refs=()
  if [[ -s "$tags_file" ]]; then
    while IFS=$'\t' read -r tag subject; do
      if git ls-remote --exit-code --tags origin "refs/tags/${tag}" > /dev/null 2>&1; then
        echo "::error::Tag ${tag} already exists on origin; refusing to move it. Fix the module version so it does not collide."
        exit 1
      fi
      sha=$(git log -n 1 --format=%H --fixed-strings --grep="$subject" HEAD)
      if [[ -z "$sha" ]]; then
        echo "::error::Bump commit not found for tag ${tag}"
        exit 1
      fi
      git tag -f "$tag" "$sha"
      refs+=("refs/tags/${tag}")
    done < "$tags_file"
  fi

  if git push --atomic origin "HEAD:refs/heads/${GIT_BRANCH}" "${refs[@]}"; then
    exit 0
  fi

  echo "::warning::Push rejected (attempt ${attempt}/${max_attempts}); retrying after rebase"
  sleep $((attempt * 3))
done

echo "::error::Could not push after ${max_attempts} attempts"
exit 1
