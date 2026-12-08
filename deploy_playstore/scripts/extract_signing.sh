#!/usr/bin/env bash
# Decodes the signing archive and extracts it to ./config.
#
# Env:
#   SIGNING_FILES

set -euo pipefail

: "${SIGNING_FILES?SIGNING_FILES is required}"

umask 077
mkdir -p ./config
printf '%s' "$SIGNING_FILES" | base64 -d > ./config/signing.tar.gz
tar xf ./config/signing.tar.gz --directory ./config
rm -f ./config/signing.tar.gz
