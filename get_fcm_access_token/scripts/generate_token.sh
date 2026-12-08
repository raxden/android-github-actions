#!/usr/bin/env bash
# Checks the credentials, installs the Python packages and generates the FCM access token.
#
# Env:
#   SERVICE_FIREBASE_CREDENTIALS

set -euo pipefail

: "${SERVICE_FIREBASE_CREDENTIALS?SERVICE_FIREBASE_CREDENTIALS is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${SERVICE_FIREBASE_CREDENTIALS}" ]]; then
  echo "::error::service_credentials is empty (is the SERVICE_FIREBASE_CREDENTIALS secret set?)"
  exit 1
fi

pip install -q --break-system-packages pyjwt cryptography requests

python3 "$here/fetch_token.py"
