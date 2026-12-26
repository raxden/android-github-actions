#!/usr/bin/env bash
# Sends a repository_dispatch event to another repo and writes a step summary line.
# Transient failures (network error, HTTP 5xx, 429, 403 rate limit) are retried with a
# growing sleep. Permanent failures (401, 404, 422, other 4xx) fail at once.
#
# Env:
#   GH_TOKEN
#   INPUT_REPOSITORY                  bare repo name; the owner is always raxden
#   INPUT_EVENT_TYPE                  e.g. update-commons-bom
#   INPUT_VERSION                     MAJOR.MINOR.PATCH
#   DISPATCH_MAX_ATTEMPTS             optional, default 4 (whole number >= 1)
#   DISPATCH_RETRY_SLEEP_SECONDS      optional, default 5 (attempt N sleeps N x this value)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${INPUT_REPOSITORY?INPUT_REPOSITORY is required}"
: "${INPUT_EVENT_TYPE?INPUT_EVENT_TYPE is required}"
: "${INPUT_VERSION?INPUT_VERSION is required}"

repo_name="${INPUT_REPOSITORY}"
event_type="${INPUT_EVENT_TYPE}"
version="${INPUT_VERSION}"
max_attempts="${DISPATCH_MAX_ATTEMPTS:-4}"
sleep_base="${DISPATCH_RETRY_SLEEP_SECONDS:-5}"

if [[ ! "$repo_name" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "::error::Invalid repository name (expected letters, digits, '.', '_' or '-')"
  exit 1
fi
if [[ ! "$event_type" =~ ^[a-z0-9-]+$ ]]; then
  echo "::error::Invalid event type (expected lowercase letters, digits or '-')"
  exit 1
fi
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::Invalid version (expected MAJOR.MINOR.PATCH)"
  exit 1
fi
if [[ ! "$max_attempts" =~ ^[1-9][0-9]{0,2}$ ]]; then
  echo "::error::DISPATCH_MAX_ATTEMPTS must be a whole number between 1 and 999"
  exit 1
fi
if [[ ! "$sleep_base" =~ ^[0-9]{1,4}$ ]]; then
  echo "::error::DISPATCH_RETRY_SLEEP_SECONDS must be a whole number between 0 and 9999"
  exit 1
fi

repo="raxden/${repo_name}"

# Prints "permanent" or "transient" for the gh error text. The HTTP status is read
# from the "(HTTP nnn)" text gh puts in its error message. No status found
# (network error, DNS, timeout) means transient.
classify() {
  local text="$1" status=""
  if [[ "$text" =~ HTTP\ ([0-9]{3}) ]]; then
    status="${BASH_REMATCH[1]}"
  fi
  case "$status" in
    '' | 429 | 5??) echo transient ;;
    403)
      if [[ "$text" == *[Rr]ate\ limit* ]]; then echo transient; else echo permanent; fi
      ;;
    *) echo permanent ;;
  esac
}

status_of() {
  local text="$1"
  if [[ "$text" =~ HTTP\ ([0-9]{3}) ]]; then
    echo "HTTP ${BASH_REMATCH[1]}"
  else
    echo "no HTTP status (network error?)"
  fi
}

attempt=1
while true; do
  # -f keeps the version a JSON string ("-F" would convert numbers, true, false and null).
  if output=$(gh api \
    --method POST \
    -H "Accept: application/vnd.github+json" \
    "/repos/${repo}/dispatches" \
    -f "event_type=${event_type}" \
    -f "client_payload[version]=${version}" 2>&1); then
    break
  fi

  status="$(status_of "$output")"
  if [[ "$(classify "$output")" == permanent ]]; then
    echo "::error::Dispatch to ${repo} failed with a permanent error (${status}); not retrying. Check the token, the repository name and the payload."
    echo "$output"
    exit 1
  fi
  echo "::warning::Dispatch to ${repo} failed (attempt ${attempt}/${max_attempts}, ${status})"
  if [[ "$attempt" -ge "$max_attempts" ]]; then
    echo "::error::Dispatch to ${repo} failed after ${max_attempts} attempts (last: ${status})"
    echo "$output"
    exit 1
  fi
  sleep $((attempt * sleep_base))
  attempt=$((attempt + 1))
done

echo ":rocket: Triggered $event_type on $repo with version $version" >> "$GITHUB_STEP_SUMMARY"
