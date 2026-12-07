#!/usr/bin/env bash
# Fails when the installed AWS CLI cannot send conditional writes
# (--if-none-match / --if-match on `s3api put-object`).
set -euo pipefail

if ! command -v aws > /dev/null 2>&1; then
  echo "::error::aws CLI not found. Use a runner with AWS CLI v2 (ubuntu-latest ships it)."
  exit 1
fi

version="$(aws --version 2>&1 | head -n 1)"
echo "Using: $version"

# The input skeleton lists every supported parameter and needs no pager/groff.
skeleton="$(AWS_PAGER='' aws s3api put-object --generate-cli-skeleton input 2>/dev/null || true)"
if [[ -z "$skeleton" ]]; then
  skeleton="$(AWS_PAGER='' aws s3api put-object help 2>/dev/null | cat || true)"
  for needle in '--if-none-match' '--if-match'; do
    if ! grep -q -- "$needle" <<< "$skeleton"; then
      echo "::error::aws CLI ($version) does not support $needle on 's3api put-object'. Upgrade to a recent AWS CLI v2."
      exit 1
    fi
  done
  exit 0
fi

for needle in IfNoneMatch IfMatch; do
  if ! grep -q "\"$needle\"" <<< "$skeleton"; then
    echo "::error::aws CLI ($version) does not support conditional writes ($needle) on 's3api put-object'. Upgrade to a recent AWS CLI v2."
    exit 1
  fi
done
