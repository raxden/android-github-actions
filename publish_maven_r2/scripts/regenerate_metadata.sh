#!/usr/bin/env bash
# Regenerates <group>/<artifact>/maven-metadata.xml (+ .md5/.sha1/.sha256/.sha512) from the bucket.
#
# Usage: regenerate_metadata.sh <artifact>...
#
# Live mode (default): versions = common prefixes of <group>/<artifact>/ whose
#   <artifact>-<version>.pom exists, sorted with `sort -V`; written with an optimistic lock
#   (If-Match <etag>, or If-None-Match '*' when new), retried up to 3 times on a 412.
#   Needs R2_BUCKET, R2_ENDPOINT, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY.
# Dry-run (DRY_RUN=true): no credentials. Versions = those published at PUBLIC_URL (its
#   maven-metadata.xml, when reachable) + those found in STAGING_DIR; files go to
#   METADATA_OUT_DIR (default: a temp dir) and the XML is printed.
#
# Optional: GROUP_PATH (default com/raxdenstudios).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$here/lib.sh"

if [[ $# -eq 0 ]]; then
  echo "usage: $0 <artifact>..." >&2
  exit 2
fi

DRY_RUN="${DRY_RUN:-false}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

live_versions() { # <artifact> -> sorted versions on stdout
  local artifact="$1" prefix="$GROUP_PATH/$1/" prefixes p v
  prefixes="$(r2 s3api list-objects-v2 --bucket "$R2_BUCKET" --prefix "$prefix" --delimiter / \
    --query 'CommonPrefixes[].Prefix' --output text)"
  [[ "$prefixes" == "None" ]] && return 0
  for p in $prefixes; do
    v="${p#"$prefix"}"
    v="${v%/}"
    if r2_head "$prefix$v/$artifact-$v.pom" > /dev/null; then
      echo "$v"
    fi
  done | sort -V
}

dry_versions() { # <artifact> -> sorted versions on stdout
  local artifact="$1" d
  {
    if [[ -n "${PUBLIC_URL:-}" ]]; then
      curl -sf --max-time 30 "$PUBLIC_URL/$GROUP_PATH/$artifact/maven-metadata.xml" 2> /dev/null \
        | sed -n 's|.*<version>\(.*\)</version>.*|\1|p' || true
    fi
    if [[ -n "${STAGING_DIR:-}" && -d "$STAGING_DIR/$GROUP_PATH/$artifact" ]]; then
      for d in "$STAGING_DIR/$GROUP_PATH/$artifact"/*/; do
        [[ -f "${d}$artifact-$(basename "$d").pom" ]] && basename "$d"
      done
    fi
  } | sort -uV
}

upload_metadata() { # <artifact> <dir> -> 0 ok, 412 conflict
  local artifact="$1" dir="$2" key etag rc=0 ext
  key="$GROUP_PATH/$artifact/maven-metadata.xml"
  if etag="$(r2_head "$key")"; then
    r2_put "$key" "$dir/maven-metadata.xml" "$METADATA_CACHE" --if-match "$etag" || rc=$?
  else
    r2_put "$key" "$dir/maven-metadata.xml" "$METADATA_CACHE" --if-none-match '*' || rc=$?
  fi
  [[ $rc -eq 0 ]] || return "$rc"
  for ext in md5 sha1 sha256 sha512; do
    r2_put "$key.$ext" "$dir/maven-metadata.xml.$ext" "$METADATA_CACHE" || return 1
  done
}

for artifact in "$@"; do
  attempt=1
  while :; do
    dir="$work/$artifact"
    mkdir -p "$dir"
    if [[ "$DRY_RUN" == "true" ]]; then
      dry_versions "$artifact" > "$dir/versions.txt"
    else
      live_versions "$artifact" > "$dir/versions.txt"
    fi
    if [[ ! -s "$dir/versions.txt" ]]; then
      echo "::warning::No published versions found for $artifact; metadata not written"
      break
    fi
    render_metadata "$artifact" "$(date -u +%Y%m%d%H%M%S)" "$dir/versions.txt" > "$dir/maven-metadata.xml"
    write_checksums "$dir/maven-metadata.xml"

    if [[ "$DRY_RUN" == "true" ]]; then
      out="${METADATA_OUT_DIR:-$work/out}/$GROUP_PATH/$artifact"
      mkdir -p "$out"
      cp "$dir"/maven-metadata.xml* "$out/"
      echo "::group::[dry-run] $GROUP_PATH/$artifact/maven-metadata.xml"
      cat "$dir/maven-metadata.xml"
      echo "::endgroup::"
      break
    fi

    rc=0
    upload_metadata "$artifact" "$dir" || rc=$?
    if [[ $rc -eq 0 ]]; then
      echo "maven-metadata.xml updated for $artifact ($(wc -l < "$dir/versions.txt" | tr -d ' ') versions)"
      break
    fi
    if [[ $rc -eq "$RC_PRECONDITION" && $attempt -lt 3 ]]; then
      echo "maven-metadata.xml for $artifact changed concurrently, retrying ($attempt/3)"
      attempt=$((attempt + 1))
      continue
    fi
    echo "::error::Could not update maven-metadata.xml for $artifact (exit $rc)"
    exit 1
  done
done
