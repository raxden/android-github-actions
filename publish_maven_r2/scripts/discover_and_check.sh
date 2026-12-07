#!/usr/bin/env bash
# Discovers <group>/<artifact>/<version>/ dirs in the staging repo and enforces immutability:
# fails (before anything is uploaded) when any version already has its .pom published.
#
# Usage: discover_and_check.sh <staging-dir> <out-tsv>
#   <out-tsv>: "artifact<TAB>version" lines, non-BOM artifacts first, BOM artifacts last.
# Env: GROUP_PATH (default com/raxdenstudios), DRY_RUN, PUBLIC_URL (dry-run: HEAD on the public
#   domain), R2_BUCKET/R2_ENDPOINT + AWS_* credentials (live: head-object).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$here/lib.sh"

staging="${1:?staging dir required}"
out="${2:?output tsv required}"
DRY_RUN="${DRY_RUN:-false}"

if [[ ! -d "$staging" ]]; then
  echo "::error::Staging dir '$staging' does not exist: nothing was published by Gradle"
  exit 1
fi
staging="${staging%/}"

stray="$(find "$staging" -type f ! -path "$staging/$GROUP_PATH/*" | head -n 5)"
if [[ -n "$stray" ]]; then
  echo "::error::Staging contains files outside $GROUP_PATH/ (refusing to upload):"
  echo "$stray"
  exit 1
fi

if [[ ! -d "$staging/$GROUP_PATH" ]]; then
  echo "::error::Staging has no $GROUP_PATH/ directory"
  exit 1
fi

# Layout check: <artifact>/<version>/<file>; only maven-metadata* may sit at artifact level.
badlayout="$(find "$staging/$GROUP_PATH" -type f ! -name 'maven-metadata.xml*' | awk -F/ -v base="$(echo "$staging/$GROUP_PATH" | awk -F/ '{print NF}')" 'NF != base + 3' | head -n 5)"
if [[ -n "$badlayout" ]]; then
  echo "::error::Unexpected staging layout (expected $GROUP_PATH/<artifact>/<version>/<file>):"
  echo "$badlayout"
  exit 1
fi

nonbom="$(mktemp)"
bom="$(mktemp)"
trap 'rm -f "$nonbom" "$bom"' EXIT
while IFS= read -r vdir; do
  version="$(basename "$vdir")"
  artifact="$(basename "$(dirname "$vdir")")"
  if [[ ! -f "$vdir/$artifact-$version.pom" ]]; then
    echo "::error::$artifact $version has no $artifact-$version.pom in staging"
    exit 1
  fi
  case "$artifact" in
    bom | *-bom) printf '%s\t%s\n' "$artifact" "$version" >> "$bom" ;;
    *) printf '%s\t%s\n' "$artifact" "$version" >> "$nonbom" ;;
  esac
done < <(find "$staging/$GROUP_PATH" -mindepth 2 -maxdepth 2 -type d | sort)

cat "$nonbom" "$bom" > "$out"
if [[ ! -s "$out" ]]; then
  echo "::error::No artifact versions found in staging '$staging'"
  exit 1
fi

published=""
while IFS=$'\t' read -r artifact version; do
  pom="$GROUP_PATH/$artifact/$version/$artifact-$version.pom"
  if [[ "$DRY_RUN" == "true" ]]; then
    code="$(public_status "$PUBLIC_URL/$pom")"
    case "$code" in
      200) published="${published}  - $artifact $version"$'\n' ;;
      404) ;;
      *)
        echo "::error::Unexpected HTTP $code checking $PUBLIC_URL/$pom"
        exit 1
        ;;
    esac
  else
    if r2_head "$pom" > /dev/null; then
      published="${published}  - $artifact $version"$'\n'
    fi
  fi
done < "$out"

if [[ -n "$published" ]]; then
  echo "::error::Version already published (Maven artifacts are immutable). Bump the version or publish a different one:"
  printf '%s' "$published"
  exit 1
fi

echo "Versions to publish:"
sed 's/\t/ /' "$out"
