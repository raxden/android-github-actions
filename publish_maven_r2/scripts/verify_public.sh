#!/usr/bin/env bash
# Verifies that every version in the tsv is served by the public domain (HEAD on its .pom).
# Usage: verify_public.sh <versions-tsv>   Env: PUBLIC_URL, GROUP_PATH
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$here/lib.sh"

tsv="${1:?versions tsv required}"
failed=0
while IFS=$'\t' read -r artifact version; do
  url="$PUBLIC_URL/$GROUP_PATH/$artifact/$version/$artifact-$version.pom"
  ok=false
  for _ in 1 2 3 4 5; do
    if curl -sfI --max-time 30 "$url" > /dev/null; then
      ok=true
      break
    fi
    sleep 3
  done
  if [[ "$ok" == "true" ]]; then
    echo "OK $url"
  else
    echo "::error::Not reachable after publishing: $url"
    failed=1
  fi
done < "$tsv"
exit "$failed"
