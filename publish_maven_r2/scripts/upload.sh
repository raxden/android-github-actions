#!/usr/bin/env bash
# Uploads the staged versions to R2, immutably.
#
# Usage: upload.sh <staging-dir> <versions-tsv>
# Order: tsv order (BOM last); within a version everything but the .pom group first, then the
# .pom signature/checksums, then the .pom itself (a version "exists" once its .pom exists).
# Every put uses If-None-Match '*'. A 412 on a non-pom file whose version has no .pom (resume
# after a partial failure) is retried without the condition; a 412 on a .pom fails.
# maven-metadata.xml* from staging is never uploaded.
# Env: GROUP_PATH, R2_BUCKET, R2_ENDPOINT, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$here/lib.sh"

staging="${1:?staging dir required}"
tsv="${2:?versions tsv required}"
staging="${staging%/}"

put_immutable() { # <key> <file> <is-pom: true|false> <pom-key>
  local key="$1" file="$2" is_pom="$3" pom_key="$4" rc=0
  r2_put "$key" "$file" "$IMMUTABLE_CACHE" --if-none-match '*' || rc=$?
  if [[ $rc -eq 0 ]]; then
    return 0
  fi
  if [[ $rc -ne "$RC_PRECONDITION" ]]; then
    return 1
  fi
  if [[ "$is_pom" == "true" ]]; then
    echo "::error::$key already exists (412): refusing to overwrite a published .pom"
    return 1
  fi
  if r2_head "$pom_key" > /dev/null; then
    echo "::error::$key already exists (412) and its version is already published (.pom present)"
    return 1
  fi
  echo "Resuming partial upload: overwriting $key (its .pom is not published yet)"
  r2_put "$key" "$file" "$IMMUTABLE_CACHE" || return 1
}

count=0
while IFS=$'\t' read -r artifact version; do
  vdir="$staging/$GROUP_PATH/$artifact/$version"
  prefix="$GROUP_PATH/$artifact/$version"
  pom_name="$artifact-$version.pom"
  pom_key="$prefix/$pom_name"

  others=()
  sidecars=()
  while IFS= read -r f; do
    name="$(basename "$f")"
    case "$name" in
      "$pom_name") ;;
      "$pom_name".*) sidecars+=("$name") ;;
      *) others+=("$name") ;;
    esac
  done < <(find "$vdir" -maxdepth 1 -type f | sort)

  echo "Uploading $artifact $version (${#others[@]} files + pom group)"
  for name in ${others[@]+"${others[@]}"}; do
    put_immutable "$prefix/$name" "$vdir/$name" false "$pom_key"
    count=$((count + 1))
  done
  for name in ${sidecars[@]+"${sidecars[@]}"}; do
    put_immutable "$prefix/$name" "$vdir/$name" false "$pom_key"
    count=$((count + 1))
  done
  put_immutable "$pom_key" "$vdir/$pom_name" true "$pom_key"
  count=$((count + 1))
done < "$tsv"

echo "Uploaded $count files"
