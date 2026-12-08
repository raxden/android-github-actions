#!/usr/bin/env bash
# Creates (or reuses) the next MAJOR.MINOR.PATCH tag for the current commit.
#
# Env:
#   TITLE
#   PR_NUMBER
#   TAG_USER_NAME
#   TAG_USER_EMAIL
#   DRY_RUN
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_REF_NAME (set by the runner)
#   GITHUB_SHA (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${TITLE?TITLE is required}"
: "${PR_NUMBER?PR_NUMBER is required}"
: "${TAG_USER_NAME?TAG_USER_NAME is required}"
: "${TAG_USER_EMAIL?TAG_USER_EMAIL is required}"
: "${DRY_RUN?DRY_RUN is required}"

echo "Title: $TITLE"
type=""
if [[ "$TITLE" =~ ^[[:space:]]*\[([^]]+)\] ]]; then
  type=$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]')
fi
# shellcheck disable=SC2209
case "$type" in
  major) BUMP=major ;;
  feature) BUMP=minor ;;
  *) BUMP=patch ;;
esac
echo "Type: ${type:-<none>} -> bump: $BUMP"

msg="$TITLE"
if [[ -n "$PR_NUMBER" && "$TITLE" != *"#${PR_NUMBER}"* ]]; then
  msg="$TITLE (#${PR_NUMBER})"
fi

re='^[0-9]+\.[0-9]+\.[0-9]+$'
sha="${GITHUB_SHA}"

write_output() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }

# Tag already on this commit (re-run, or a concurrent run of the same commit): reuse it.
reuse_existing() {
  local existing
  existing=$(git tag --points-at "$sha" | grep -E "$re" | sort -V | tail -n 1 || true)
  if [[ -n "$existing" ]]; then
    echo "Commit already tagged $existing: reusing it."
    write_output version "$existing"
    write_output reused true
    write_output previous ""
    write_output bump ""
    write_output skipped false
    echo "Reused tag \`$existing\`." >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
}

reuse_existing

for attempt in 1 2 3 4 5; do
  git fetch --force --tags origin

  reuse_existing

  latest=$(git tag --list | grep -E "$re" | sort -V | tail -n 1 || true)
  if [[ -z "$latest" ]]; then
    echo "::error title=No base tag::No MAJOR.MINOR.PATCH tag exists; create the baseline tag first."
    exit 1
  fi

  # Order guard: never give a higher version to an older commit. The commit of the highest
  # tag must be an ancestor of the one being tagged; otherwise a newer commit is already
  # tagged (its run won the race) and this commit is covered by that tag.
  latest_commit=$(git rev-list -n 1 "$latest")
  rc=0
  git merge-base --is-ancestor "$latest_commit" "$sha" || rc=$?
  if [[ "$rc" -eq 1 ]]; then
    # Not a descendant: either a newer commit of the branch is already tagged (skip), or the
    # highest tag sits on a commit outside the branch (hotfix/PR branch): skipping would then
    # silently drop every later merge, so fail loudly instead.
    if ! git fetch --quiet origin "refs/heads/${GITHUB_REF_NAME}"; then
      echo "::error title=Branch fetch failed::Could not fetch refs/heads/${GITHUB_REF_NAME} to check where $latest lives."
      exit 1
    fi
    tip=$(git rev-parse FETCH_HEAD)
    on_branch=0
    git merge-base --is-ancestor "$latest_commit" "$tip" || on_branch=$?
    if [[ "$on_branch" -eq 1 ]]; then
      echo "::error title=Highest tag off branch::Tag $latest (${latest_commit:0:7}) is not on ${GITHUB_REF_NAME}. Delete or move that tag; no tag is created meanwhile."
      exit 1
    elif [[ "$on_branch" -ne 0 ]]; then
      echo "::error title=Ancestry check failed::git merge-base --is-ancestor exited $on_branch."
      exit 1
    fi
    echo "::warning title=Tag skipped::${sha:0:7} is not a descendant of $latest (${latest_commit:0:7}): a newer commit is already tagged, so no tag is created to keep versions in commit order."
    write_output version ""
    write_output reused false
    write_output previous "$latest"
    write_output bump ""
    write_output skipped true
    echo "Skipped: \`${sha:0:7}\` is older than the commit of \`$latest\`; no tag created." >> "$GITHUB_STEP_SUMMARY"
    exit 0
  elif [[ "$rc" -ne 0 ]]; then
    echo "::error title=Ancestry check failed::git merge-base --is-ancestor exited $rc (shallow clone? the job needs fetch-depth: 0)."
    exit 1
  fi

  IFS=. read -r major minor patch <<< "$latest"
  major=$((10#$major)); minor=$((10#$minor)); patch=$((10#$patch))
  case "$BUMP" in
    major) major=$((major + 1)); minor=0; patch=0 ;;
    minor) minor=$((minor + 1)); patch=0 ;;
    patch) patch=$((patch + 1)) ;;
  esac
  new="${major}.${minor}.${patch}"
  echo "Attempt $attempt: $latest -> $new"

  if [[ "$DRY_RUN" == "true" ]]; then
    echo "Dry run: would create tag $new (bump: $BUMP, previous $latest)."
    write_output version "$new"
    write_output reused false
    write_output previous "$latest"
    write_output bump "$BUMP"
    write_output skipped false
    echo "Dry run: next tag would be \`$new\` (bump: $BUMP, previous \`$latest\`)." >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi

  git -c user.name="$TAG_USER_NAME" -c user.email="$TAG_USER_EMAIL" \
    tag -a "$new" -m "$msg" "$sha"
  # Plain push of a new tag: rejected when the name already exists on the remote.
  if git push origin "refs/tags/$new"; then
    write_output version "$new"
    write_output reused false
    write_output previous "$latest"
    write_output bump "$BUMP"
    write_output skipped false
    echo "Created tag \`$new\` (bump: $BUMP, previous \`$latest\`) on \`${sha:0:7}\`." >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi

  echo "Push of $new rejected (tag taken by a concurrent run?); retrying."
  git tag -d "$new" || true
  sleep $((attempt * 3))
done

echo "::error title=Tag failed::Could not push a new tag after 5 attempts."
exit 1
