#!/usr/bin/env bash
# Resolves the PR title and number (event, API or commit message) and a suggested bump
# (leading [Major]/[Feature] type or the words major/minor; otherwise patch).
#
# Env:
#   GH_TOKEN
#   PR_EVENT_TITLE
#   PR_EVENT_NUMBER
#   COMMIT_MESSAGE
#   GITHUB_EVENT_NAME (set by the runner)
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_REPOSITORY (set by the runner)
#   GITHUB_SHA (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${PR_EVENT_TITLE?PR_EVENT_TITLE is required}"
: "${PR_EVENT_NUMBER?PR_EVENT_NUMBER is required}"
: "${COMMIT_MESSAGE?COMMIT_MESSAGE is required}"

title=""
number=""
source=""

echo "Event: $GITHUB_EVENT_NAME"

# ------------------------------------------------------------
# 1️⃣ pull_request event
# ------------------------------------------------------------
if [[ "$GITHUB_EVENT_NAME" == "pull_request" || "$GITHUB_EVENT_NAME" == "pull_request_target" ]]; then
  title="${PR_EVENT_TITLE}"
  number="$PR_EVENT_NUMBER"
  source="pr_event"
fi

# ------------------------------------------------------------
# 2️⃣ push → intentar localizar PR vía API
# ------------------------------------------------------------
if [[ -z "$title" ]]; then
  echo "Trying to resolve PR via API…"

  sha="${GITHUB_SHA}"
  repo="${GITHUB_REPOSITORY}"

  response="$(curl -sS \
    -H "Authorization: Bearer ${GH_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "Accept: application/vnd.github.groot-preview+json" \
    "https://api.github.com/repos/${repo}/commits/${sha}/pulls" || true)"

  if command -v jq >/dev/null 2>&1; then
    # Check if response is an array and has elements
    if echo "$response" | jq -e 'type == "array" and length > 0' >/dev/null 2>&1; then
      title="$(echo "$response" | jq -r '.[0].title // empty')"
      number="$(echo "$response" | jq -r '.[0].number // empty')"
    fi
  fi

  if [[ -n "$title" ]]; then
    source="api"
  fi
fi

# ------------------------------------------------------------
# 3️⃣ fallback → commit message
# ------------------------------------------------------------
if [[ -z "$title" ]]; then
  echo "Falling back to commit message"
  # Only the subject (first line): the body is multi-line and must never
  # reach the single-line title output.
  title="${COMMIT_MESSAGE%%$'\n'*}"
  source="commit"
fi

# Whatever the source, the title is a single line (no CR / LF).
title="$(printf '%s' "$title" | tr '\r\n' '  ' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"

# ------------------------------------------------------------
# 4️⃣ Detectar tipo de bump
# ------------------------------------------------------------
t="$(echo "$title" | tr '[:upper:]' '[:lower:]')"

# First match wins: a leading [Major] or the word major -> major; a leading
# [Feature] or the word minor -> minor; anything else -> patch.
bump="patch"
if [[ "$t" == "[major]"* ]] || grep -Eq '(^|[^a-z])major([^a-z]|$)' <<< "$t"; then
  bump="major"
elif [[ "$t" == "[feature]"* ]] || grep -Eq '(^|[^a-z])minor([^a-z]|$)' <<< "$t"; then
  bump="minor"
fi

echo "Resolved source: $source"
echo "Resolved title: $title"
echo "Resolved number: $number"
echo "Resolved bump: $bump"

# Heredoc-style outputs with a random delimiter: a stray newline in any
# value can never break the GITHUB_OUTPUT file command format.
write_output() {
  local name="$1" value="$2" delim
  delim="EOF_$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
  {
    echo "${name}<<${delim}"
    printf '%s\n' "$value"
    echo "${delim}"
  } >> "$GITHUB_OUTPUT"
}

write_output title "$title"
write_output number "$number"
write_output source "$source"
write_output bump "$bump"
