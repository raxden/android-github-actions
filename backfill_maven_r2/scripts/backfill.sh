#!/usr/bin/env bash
# Copies every <group>/<artifact>/<version>/ from a Maven repo (HTML directory listings) to R2, in parallel.
#
# Env: SOURCE_URL, GROUP_PATH, PUBLIC_URL, DRY_RUN, R2_BUCKET, R2_ENDPOINT, AWS_* credentials,
#      BACKFILL_JOBS (parallel versions, default 16),
#      SUMMARY_FILE (optional: markdown summary is appended there),
#      ARTIFACTS_FILE (optional: list of artifacts copied is written there).
# Phase 1 (sequential): crawl artifacts and versions into a work list of "artifact version" pairs.
# Phase 2 (parallel, xargs -P BACKFILL_JOBS): one worker per version. A version whose .pom is already in the
# bucket is complete (the .pom is uploaded last, only when every other file worked) and is skipped without
# listing its files. Otherwise, per file: skip when already in the bucket, download, verify against the
# source .sha1, put with If-None-Match '*' (precondition failed = already there -> skipped). Per version the
# .pom goes last and is not uploaded when another file of that version failed. maven-metadata.xml* is skipped
# (regenerated afterwards by regenerate_metadata.sh). Each worker writes its counters to its own file; they
# are aggregated at the end. Exits 1 when any file failed.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../publish_maven_r2/scripts/lib.sh
source "$here/../../publish_maven_r2/scripts/lib.sh"

SOURCE_URL="${SOURCE_URL%/}"
DRY_RUN="${DRY_RUN:-false}"
PUBLIC_URL="${PUBLIC_URL%/}"

# list_entries <url>: relative hrefs of an HTML directory listing (one per line)
list_entries() {
  curl -fsSL --retry 3 --max-time 60 "$1" \
    | grep -oE 'href="[^"]+"' \
    | sed -e 's/^href="//' -e 's/"$//' \
    | grep -vE '^(\.\./?|/|\?|#|[a-zA-Z]+:)' || true
}

fetch() { # <url> <dest>
  curl -fsSL --retry 3 --max-time 300 -o "$2" "$1"
}

# Worker-local counters (each worker is its own process).
uploaded=0
skipped=0
failed=0

already_there() { # <key>
  if [[ "$DRY_RUN" == "true" ]]; then
    [[ "$(public_status "$PUBLIC_URL/$1")" == "200" ]]
  else
    grep -qxF -- "$1" "$BACKFILL_WORK/existing.txt"
  fi
}

# copy_file <artifact> <version> <name>: 0 ok/skipped, 1 failed
copy_file() {
  local artifact="$1" version="$2" name="$3" key tmp expected actual rc=0
  key="$GROUP_PATH/$artifact/$version/$name"
  if already_there "$key"; then
    skipped=$((skipped + 1))
    return 0
  fi
  if [[ "$DRY_RUN" == "true" ]]; then
    uploaded=$((uploaded + 1))
    return 0
  fi
  tmp="$BACKFILL_WORK/dl/$WORKER_ID/$name"
  mkdir -p "$BACKFILL_WORK/dl/$WORKER_ID"
  if ! fetch "$SOURCE_URL/$key" "$tmp"; then
    echo "::error::Download failed: $key"
    failed=$((failed + 1))
    return 1
  fi
  if ! is_checksum_file "$name"; then
    if ! expected="$(curl -fsSL --retry 3 --max-time 60 "$SOURCE_URL/$key.sha1" | tr -d ' \r\n' | cut -c1-40)" || [[ -z "$expected" ]]; then
      echo "::error::No source .sha1 to verify $key"
      failed=$((failed + 1))
      rm -f "$tmp"
      return 1
    fi
    actual="$(hash_file sha1 "$tmp")"
    if [[ "$actual" != "$expected" ]]; then
      echo "::error::sha1 mismatch for $key (source $expected, downloaded $actual)"
      failed=$((failed + 1))
      rm -f "$tmp"
      return 1
    fi
  fi
  r2_put "$key" "$tmp" "$IMMUTABLE_CACHE" --if-none-match '*' || rc=$?
  rm -f "$tmp"
  case "$rc" in
    0) uploaded=$((uploaded + 1)) ;;
    "$RC_PRECONDITION") skipped=$((skipped + 1)) ;;
    *)
      failed=$((failed + 1))
      return 1
      ;;
  esac
}

# worker <index> <artifact> <version>: copies one version, writes "<complete> <uploaded> <skipped> <failed>"
# to $BACKFILL_WORK/results/<index>. Always returns 0 so one bad version never stops the others.
worker() {
  local artifact="$2" version="$3" pom_name f_href name version_failed status complete=0 has_pom=false
  local others=() sidecars=()
  WORKER_ID="$1"
  pom_name="$artifact-$version.pom"

  if already_there "$GROUP_PATH/$artifact/$version/$pom_name"; then
    complete=1
    status="complete"
  else
    while IFS= read -r f_href; do
      [[ "$f_href" == */ ]] && continue
      name="$f_href"
      case "$name" in
        maven-metadata.xml*) ;;
        "$pom_name") has_pom=true ;;
        "$pom_name".*) sidecars+=("$name") ;;
        *) others+=("$name") ;;
      esac
    done < <(list_entries "$SOURCE_URL/$GROUP_PATH/$artifact/$version/")

    version_failed=false
    for name in ${others[@]+"${others[@]}"} ${sidecars[@]+"${sidecars[@]}"}; do
      copy_file "$artifact" "$version" "$name" || version_failed=true
    done
    if [[ "$has_pom" != "true" ]]; then
      echo "::warning::$artifact $version has no .pom at the source"
    elif [[ "$version_failed" == "true" ]]; then
      echo "::error::$artifact $version: other files failed, .pom not uploaded"
    else
      copy_file "$artifact" "$version" "$pom_name" || true
    fi
    status="done"
  fi
  echo "$artifact $version: $status (uploaded $uploaded, skipped $skipped, failed $failed)"
  echo "$complete $uploaded $skipped $failed" > "$BACKFILL_WORK/results/$1.tmp"
  mv "$BACKFILL_WORK/results/$1.tmp" "$BACKFILL_WORK/results/$1"
  rm -rf "$BACKFILL_WORK/dl/$1"
  return 0
}

if [[ "${1:-}" == "--worker" ]]; then
  shift
  worker "$@" || true
  exit 0
fi

JOBS="${BACKFILL_JOBS:-16}"
if [[ ! "$JOBS" =~ ^[1-9][0-9]*$ ]]; then
  echo "::error::BACKFILL_JOBS must be a positive integer (got '$JOBS')"
  exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/results"
export BACKFILL_WORK="$work"
export SOURCE_URL GROUP_PATH PUBLIC_URL DRY_RUN

# bucket listing of the whole group, once (live mode)
if [[ "$DRY_RUN" != "true" ]]; then
  existing_raw="$(r2 s3api list-objects-v2 --bucket "$R2_BUCKET" --prefix "$GROUP_PATH/" \
    --query 'Contents[].Key' --output text)"
  if [[ "$existing_raw" == "None" ]]; then
    : > "$work/existing.txt"
  else
    tr '\t' '\n' <<< "$existing_raw" > "$work/existing.txt"
  fi
fi

# ---- Phase 1: crawl
artifacts_file="${ARTIFACTS_FILE:-$work/artifacts.txt}"
: > "$artifacts_file"
worklist="$work/worklist.txt"
: > "$worklist"
artifacts_n=0
versions_n=0
while IFS= read -r a_href; do
  [[ "$a_href" == */ ]] || continue
  artifact="${a_href%/}"
  artifacts_n=$((artifacts_n + 1))
  echo "$artifact" >> "$artifacts_file"
  while IFS= read -r v_href; do
    [[ "$v_href" == */ ]] || continue
    versions_n=$((versions_n + 1))
    echo "$versions_n $artifact ${v_href%/}" >> "$worklist"
  done < <(list_entries "$SOURCE_URL/$GROUP_PATH/$artifact/")
done < <(list_entries "$SOURCE_URL/$GROUP_PATH/")
echo "Crawled $artifacts_n artifacts, $versions_n versions; copying with $JOBS parallel jobs"

# ---- Phase 2: parallel copy (workers re-run this script in --worker mode)
if [[ -s "$worklist" ]]; then
  xargs -P "$JOBS" -n 3 bash "$here/$(basename "${BASH_SOURCE[0]}")" --worker < "$worklist" || true
fi

# ---- Aggregate
complete_n=0
uploaded=0
skipped=0
failed=0
while read -r idx artifact version; do
  if [[ -f "$work/results/$idx" ]]; then
    read -r c u s f < "$work/results/$idx"
    complete_n=$((complete_n + c))
    uploaded=$((uploaded + u))
    skipped=$((skipped + s))
    failed=$((failed + f))
  else
    echo "::error::Worker for $artifact $version did not finish"
    failed=$((failed + 1))
  fi
done < "$worklist"

if [[ "$DRY_RUN" == "true" ]]; then
  label_uploaded="would upload"
else
  label_uploaded="uploaded"
fi
echo "Artifacts: $artifacts_n, versions: $versions_n, versions already complete: $complete_n, files $label_uploaded: $uploaded, skipped: $skipped, failed: $failed"

if [[ -n "${SUMMARY_FILE:-}" ]]; then
  {
    echo "## Backfill $SOURCE_URL -> R2$([[ "$DRY_RUN" == "true" ]] && echo ' (dry-run)')"
    echo ""
    echo "| Artifacts | Versions | Versions already complete | Files $label_uploaded | Skipped (already there) | Failed |"
    echo "|---|---|---|---|---|---|"
    echo "| $artifacts_n | $versions_n | $complete_n | $uploaded | $skipped | $failed |"
    echo ""
  } >> "$SUMMARY_FILE"
fi

if [[ "$failed" -gt 0 ]]; then
  echo "::error::$failed file(s) failed to copy"
  exit 1
fi
