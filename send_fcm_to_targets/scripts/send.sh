#!/usr/bin/env bash
# Validates the inputs and sends one FCM data message per target.
#
# Env:
#   ACCESS_TOKEN
#   FIREBASE_PROJECT_ID
#   TARGETS
#   PAYLOAD
#   PRIORITY
#   TTL
#   SUMMARY_TITLE
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${ACCESS_TOKEN?ACCESS_TOKEN is required}"
: "${FIREBASE_PROJECT_ID?FIREBASE_PROJECT_ID is required}"
: "${TARGETS?TARGETS is required}"
: "${PAYLOAD?PAYLOAD is required}"
: "${PRIORITY?PRIORITY is required}"
: "${TTL?TTL is required}"
: "${SUMMARY_TITLE?SUMMARY_TITLE is required}"

if [[ -z "${ACCESS_TOKEN}" ]]; then
  echo "::error::access_token is empty (did get_fcm_access_token run and succeed?)"
  exit 1
fi
echo "::add-mask::${ACCESS_TOKEN}"

if [[ -z "${FIREBASE_PROJECT_ID}" ]]; then
  echo "::error::firebase-project-id is empty (is the Firebase project id secret/variable set?)"
  exit 1
fi

if ! jq -e 'type == "array" and length > 0 and all(.[];
      type == "object"
      and (.label | type == "string")
      and (.kind | type == "string" and IN("token", "topic", "condition"))
      and (.value | type == "string" and length > 0))' <<< "$TARGETS" > /dev/null 2>&1; then
  echo "::error::targets must be a non-empty JSON array of {label, kind (token|topic|condition), value}"
  exit 1
fi

if ! jq -e . <<< "$PAYLOAD" > /dev/null 2>&1; then
  echo "::error::payload is not valid JSON"
  exit 1
fi

if [[ -n "$TTL" && ! "$TTL" =~ ^[0-9]+(\.[0-9]{1,9})?s$ ]]; then
  echo "::error::ttl must be an FCM duration string such as 3600s (digits, optional fraction of up to 9 digits, suffix s)"
  exit 1
fi

# Mask every device token (line by line, a multi-line value is masked per line).
while IFS= read -r SECRET_LINE; do
  [[ -n "$SECRET_LINE" ]] && echo "::add-mask::${SECRET_LINE}"
done < <(jq -r '.[] | select(.kind == "token") | .value | split("\n")[]' <<< "$TARGETS")

RESPONSE_FILE="$(mktemp)"
trap 'rm -f "$RESPONSE_FILE"' EXIT

{
  echo "## ${SUMMARY_TITLE}"
  echo ""
  echo "| Target | Status |"
  echo "| --- | --- |"
} >> "$GITHUB_STEP_SUMMARY"

SENT=0
FAILED=0
while IFS= read -r ENTRY; do
  KIND="$(jq -r '.kind' <<< "$ENTRY")"
  # Single-line label for logs and the table (no workflow commands or broken cells).
  LABEL="$(jq -r '.label | gsub("[\r\n`]+"; " ")' <<< "$ENTRY")"
  CELL="${LABEL//|/\\|}"

  MESSAGE="$(jq -c -n \
    --argjson entry "$ENTRY" \
    --arg payload "$PAYLOAD" \
    --arg priority "$PRIORITY" \
    --arg ttl "$TTL" \
    '{
      message: (
        {
          data: { payload: $payload },
          android: ({ priority: $priority } + (if $ttl == "" then {} else { ttl: $ttl } end))
        } + { ($entry.kind): $entry.value }
      )
    }')"

  echo "::group::Send ${KIND}: ${LABEL}"
  HTTP_CODE="$(curl --silent --show-error --output "$RESPONSE_FILE" \
    --write-out "%{http_code}" \
    --request POST \
    --header "Authorization: Bearer ${ACCESS_TOKEN}" \
    --header "Content-Type: application/json; charset=utf-8" \
    --data "$MESSAGE" \
    "https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send")" || HTTP_CODE="curl-error"
  echo "HTTP Status: ${HTTP_CODE}"
  cat "$RESPONSE_FILE" 2>/dev/null || true
  echo ""
  echo "::endgroup::"

  if [[ "$HTTP_CODE" == "200" ]]; then
    SENT=$((SENT + 1))
    echo "| \`${CELL}\` | ✅ Sent |" >> "$GITHUB_STEP_SUMMARY"
  else
    FAILED=$((FAILED + 1))
    echo "::error::Failed to send FCM notification to ${LABEL} (HTTP ${HTTP_CODE})"
    echo "| \`${CELL}\` | ❌ HTTP ${HTTP_CODE} |" >> "$GITHUB_STEP_SUMMARY"
  fi
  : > "$RESPONSE_FILE"
done < <(jq -c '.[]' <<< "$TARGETS")

echo "sent=${SENT}" >> "$GITHUB_OUTPUT"
echo "failed=${FAILED}" >> "$GITHUB_OUTPUT"

if [[ "$FAILED" -gt 0 ]]; then
  echo "::error::${FAILED} FCM message(s) failed"
  exit 1
fi
