#!/usr/bin/env bash
# Sends one ready FCM message through the HTTP v1 API.
#
# Env:
#   ACCESS_TOKEN
#   FIREBASE_PROJECT_ID
#   MESSAGE

set -euo pipefail

: "${ACCESS_TOKEN?ACCESS_TOKEN is required}"
: "${FIREBASE_PROJECT_ID?FIREBASE_PROJECT_ID is required}"
: "${MESSAGE?MESSAGE is required}"

if [[ -z "${ACCESS_TOKEN}" ]]; then
  echo "::error::access_token is empty (did get_fcm_access_token run and succeed?)"
  exit 1
fi

if [[ -z "${FIREBASE_PROJECT_ID}" ]]; then
  echo "::error::firebase_project_id is empty (is the Firebase project id secret/variable set?)"
  exit 1
fi

RESPONSE="$(curl --silent --show-error --write-out "\n%{http_code}" \
  --request POST \
  --header "Authorization: Bearer ${ACCESS_TOKEN}" \
  --header "Content-Type: application/json; charset=utf-8" \
  --data "$MESSAGE" \
  "https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send")"

HTTP_CODE="$(echo "$RESPONSE" | tail -n 1)"
BODY="$(echo "$RESPONSE" | sed '$d')"

echo "HTTP Status: $HTTP_CODE"
echo "Response: $BODY"

if [[ "$HTTP_CODE" != "200" ]]; then
  echo "::error::Failed to send FCM notification"
  exit 1
fi

echo "Notification sent successfully"
