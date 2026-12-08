#!/usr/bin/env bash
# Validates the publish inputs and builds the Gradle task list (non-BOM modules first).
#
# Env:
#   INPUT_MODULES
#   INPUT_BOM_MODULE
#   INPUT_DRY_RUN
#   INPUT_BUCKET
#   INPUT_ACCOUNT_ID
#   INPUT_ACCESS_KEY_ID
#   INPUT_SECRET_ACCESS_KEY
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${INPUT_MODULES?INPUT_MODULES is required}"
: "${INPUT_BOM_MODULE?INPUT_BOM_MODULE is required}"
: "${INPUT_DRY_RUN?INPUT_DRY_RUN is required}"
: "${INPUT_BUCKET?INPUT_BUCKET is required}"
: "${INPUT_ACCOUNT_ID?INPUT_ACCOUNT_ID is required}"
: "${INPUT_ACCESS_KEY_ID?INPUT_ACCESS_KEY_ID is required}"
: "${INPUT_SECRET_ACCESS_KEY?INPUT_SECRET_ACCESS_KEY is required}"

echo "$INPUT_MODULES" | jq -e 'if type == "array" and all(type == "string") then . else error("modules must be a JSON array of strings") end' > /dev/null \
  || { echo "::error::modules must be a JSON array of Gradle paths"; exit 1; }

if [[ "$INPUT_DRY_RUN" != "true" && "$INPUT_DRY_RUN" != "false" ]]; then
  echo "::error::dry-run must be 'true' or 'false'"
  exit 1
fi

if [[ "$(echo "$INPUT_MODULES" | jq 'length')" -eq 0 ]]; then
  echo "Nothing to publish"
  echo "skip=true" >> "$GITHUB_OUTPUT"
  exit 0
fi
echo "skip=false" >> "$GITHUB_OUTPUT"

if [[ "$INPUT_DRY_RUN" == "false" ]]; then
  missing=""
  [[ -n "$INPUT_BUCKET" ]] || missing="$missing bucket"
  [[ -n "$INPUT_ACCOUNT_ID" ]] || missing="$missing account-id"
  [[ -n "$INPUT_ACCESS_KEY_ID" ]] || missing="$missing access-key-id"
  [[ -n "$INPUT_SECRET_ACCESS_KEY" ]] || missing="$missing secret-access-key"
  if [[ -n "$missing" ]]; then
    echo "::error::Missing required inputs (only optional with dry-run):$missing"
    exit 1
  fi
  if [[ ! "$INPUT_ACCOUNT_ID" =~ ^[A-Za-z0-9]+$ ]]; then
    echo "::error::account-id must be alphanumeric"
    exit 1
  fi
  if [[ ! "$INPUT_BUCKET" =~ ^[a-z0-9][a-z0-9.-]*$ ]]; then
    echo "::error::bucket is not a valid bucket name"
    exit 1
  fi
fi

# Non-BOM modules first, BOM last
tasks=$(echo "$INPUT_MODULES" | jq -r --arg bom "$INPUT_BOM_MODULE" \
  '([.[] | select(. != $bom)] + [.[] | select(. == $bom)]) | map(. + ":publishAllPublicationsToStagingRepository") | join(" ")')
echo "tasks=$tasks" >> "$GITHUB_OUTPUT"
echo "Gradle tasks: $tasks"
