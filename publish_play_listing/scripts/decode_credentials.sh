#!/usr/bin/env bash
# Decodes the Play service account credentials to config/service_play_credentials.json.
#
# Env:
#   SERVICE_CREDENTIALS

set -euo pipefail

: "${SERVICE_CREDENTIALS?SERVICE_CREDENTIALS is required}"

umask 077
mkdir -p ./config
printf '%s' "$SERVICE_CREDENTIALS" | base64 -d > ./config/service_play_credentials.json
chmod 600 ./config/service_play_credentials.json
