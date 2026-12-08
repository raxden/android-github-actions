#!/usr/bin/env bash
# Decodes the Firebase service account credentials to config/service_firebase_credentials.json.
#
# Env:
#   SERVICE_CREDENTIALS

set -euo pipefail

: "${SERVICE_CREDENTIALS?SERVICE_CREDENTIALS is required}"

umask 077
mkdir -p ./config
printf '%s' "$SERVICE_CREDENTIALS" | base64 -d > ./config/service_firebase_credentials.json
chmod 600 ./config/service_firebase_credentials.json
