#!/usr/bin/env bash
# Uploads the staged versions to R2, immutably and in parallel.
#
# Usage: upload.sh <staging-dir> <versions-tsv>
# Four phases. A phase starts only when the one before had no failure; a failed phase ends the run:
#   1. every file of the non-BOM versions except the .pom (artifacts, then .pom.* signature/checksums)
#   2. the .pom of every non-BOM version
#   3. every file of the BOM versions (artifact named bom or *-bom) except the .pom
#   4. the .pom of the BOM versions
# So a .pom (a version "exists" once its .pom exists) is never put before the other files of its
# version, and nothing of the BOM is put before every non-BOM .pom.
# Every put uses If-None-Match '*'. A 412 on a non-pom file whose version has no .pom (resume
# after a partial failure) is retried without the condition; a 412 on a .pom fails.
# maven-metadata.xml* from staging is never uploaded.
# Env: GROUP_PATH, R2_BUCKET, R2_ENDPOINT, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY,
#      UPLOAD_JOBS (parallel puts, integer 1-32, default 8; 1 = serial).
# Each put runs in its own worker process (this script called with --worker, through xargs -P).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$here/lib.sh"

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

# Worker: one put. Records a line in $UPLOAD_OK_FILE when it worked (tiny appends are atomic).
if [[ "${1:-}" == "--worker" ]]; then
  shift
  put_immutable "$@" || exit 1
  echo ok >> "$UPLOAD_OK_FILE"
  exit 0
fi

staging="${1:?staging dir required}"
tsv="${2:?versions tsv required}"
staging="${staging%/}"
resolve_jobs || exit 1

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export UPLOAD_OK_FILE="$work/ok.log"
: > "$UPLOAD_OK_FILE"
# Work lists: NUL-separated "key file is-pom pom-key" groups of four, one list per phase.
p1="$work/p1" p2="$work/p2" p3="$work/p3" p4="$work/p4"
: > "$p1"
: > "$p2"
: > "$p3"
: > "$p4"

while IFS=$'\t' read -r artifact version; do
  vdir="$staging/$GROUP_PATH/$artifact/$version"
  prefix="$GROUP_PATH/$artifact/$version"
  pom_name="$artifact-$version.pom"
  pom_key="$prefix/$pom_name"
  case "$artifact" in
    bom | *-bom) files="$p3" poms="$p4" ;;
    *) files="$p1" poms="$p2" ;;
  esac

  n=0
  while IFS= read -r f; do
    name="$(basename "$f")"
    if [[ "$name" == "$pom_name" ]]; then
      continue
    fi
    printf '%s\0%s\0%s\0%s\0' "$prefix/$name" "$vdir/$name" false "$pom_key" >> "$files"
    n=$((n + 1))
  done < <(find "$vdir" -maxdepth 1 -type f | sort)
  printf '%s\0%s\0%s\0%s\0' "$pom_key" "$vdir/$pom_name" true "$pom_key" >> "$poms"
  echo "Staged $artifact $version ($n files + pom)"
done < "$tsv"

run_phase() { # <number> <label> <list-file>
  local number="$1" label="$2" list="$3" rc=0
  if [[ ! -s "$list" ]]; then
    return 0
  fi
  echo "Phase $number/4: $label ($PARALLEL_JOBS parallel jobs)"
  xargs -0 -n 4 -P "$PARALLEL_JOBS" bash "$here/$(basename "${BASH_SOURCE[0]}")" --worker < "$list" || rc=$?
  if [[ $rc -ne 0 ]]; then
    echo "::error::Upload failed in phase $number/4 ($label); later phases were not run. Run it again to resume"
    echo "Uploaded $(wc -l < "$UPLOAD_OK_FILE" | tr -d ' ') files before the failure"
    exit 1
  fi
}

run_phase 1 "files of the modules" "$p1"
run_phase 2 ".pom of the modules" "$p2"
run_phase 3 "files of the BOM" "$p3"
run_phase 4 ".pom of the BOM" "$p4"

echo "Uploaded $(wc -l < "$UPLOAD_OK_FILE" | tr -d ' ') files"
