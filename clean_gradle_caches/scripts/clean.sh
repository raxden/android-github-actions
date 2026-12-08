#!/usr/bin/env bash
# Selects the superseded Gradle caches with select.py and deletes them (or lists them in a dry run).
#
# Env:
#   GH_TOKEN
#   GH_REPO
#   EVENT_NAME
#   DRY_RUN
#   CUTOFF
#   CACHE_REF
#   EXTRA_PREFIXES
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${GH_TOKEN?GH_TOKEN is required}"
: "${GH_REPO?GH_REPO is required}"
: "${EVENT_NAME?EVENT_NAME is required}"
: "${DRY_RUN?DRY_RUN is required}"
: "${CUTOFF?CUTOFF is required}"
: "${CACHE_REF?CACHE_REF is required}"
: "${EXTRA_PREFIXES?EXTRA_PREFIXES is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Any failure up to here (listing, parsing, selection) aborts the job with nothing deleted.
gh cache list --ref "$CACHE_REF" -L 1000 \
  --json id,key,ref,sizeInBytes,createdAt > "$work/caches.json"
python3 -I "$here/select.py" "$work/caches.json" "$CUTOFF" "$work/plan.tsv" "$CACHE_REF" "$EXTRA_PREFIXES" \
  | tee "$work/select.log"

deleted=0
failed=0
freed=0
{
  echo "### Clean Gradle caches on ${CACHE_REF} (dry run: ${DRY_RUN}, event: ${EVENT_NAME})"
  echo
  echo '```'
  cat "$work/select.log"
} >> "$GITHUB_STEP_SUMMARY"

while IFS=$'\t' read -r id size reason key; do
  [[ -n "$id" ]] || continue
  if [[ "$DRY_RUN" == "true" ]]; then
    line="would delete id=${id} size=${size}B reason=${reason} key=${key}"
  elif gh cache delete "$id"; then
    line="deleted id=${id} size=${size}B reason=${reason} key=${key}"
    deleted=$((deleted + 1))
    freed=$((freed + size))
  else
    line="FAILED id=${id} size=${size}B reason=${reason} key=${key}"
    failed=$((failed + 1))
  fi
  echo "$line" | tee -a "$GITHUB_STEP_SUMMARY"
done < "$work/plan.tsv"

{
  echo '```'
  echo
  echo "Deleted: ${deleted} ($((freed / 1048576)) MiB). Failed: ${failed}."
} >> "$GITHUB_STEP_SUMMARY"
echo "Deleted: ${deleted} ($((freed / 1048576)) MiB). Failed: ${failed}."
{
  echo "deleted=${deleted}"
  echo "failed=${failed}"
  echo "freed-mib=$((freed / 1048576))"
} >> "$GITHUB_OUTPUT"
[[ "$failed" -eq 0 ]]
