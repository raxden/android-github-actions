#!/usr/bin/env bash
# Copies every <group>/<artifact>/<version>/ from a Maven repo (HTML directory listings) to R2.
#
# Env: SOURCE_URL, GROUP_PATH, PUBLIC_URL, DRY_RUN, R2_BUCKET, R2_ENDPOINT, AWS_* credentials,
#      SUMMARY_FILE (optional: markdown summary is appended there),
#      ARTIFACTS_FILE (optional: list of artifacts copied is written there).
# Per file: skip when already in the bucket, download, verify against the source .sha1,
# put with If-None-Match '*' (precondition failed = already there -> skipped). Per version the .pom goes last
# and is not uploaded when another file of that version failed. maven-metadata.xml* is skipped
# (regenerated afterwards by regenerate_metadata.sh). Exits 1 when any file failed.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../publish_maven_r2/scripts/lib.sh
source "$here/../../publish_maven_r2/scripts/lib.sh"

SOURCE_URL="${SOURCE_URL%/}"
DRY_RUN="${DRY_RUN:-false}"
PUBLIC_URL="${PUBLIC_URL%/}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

artifacts_n=0
versions_n=0
uploaded=0
skipped=0
failed=0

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

# bucket listing of the whole group, once (live mode)
existing="$work/existing.txt"
if [[ "$DRY_RUN" != "true" ]]; then
  existing_raw="$(r2 s3api list-objects-v2 --bucket "$R2_BUCKET" --prefix "$GROUP_PATH/" \
    --query 'Contents[].Key' --output text)"
  if [[ "$existing_raw" == "None" ]]; then
    : > "$existing"
  else
    tr '\t' '\n' <<< "$existing_raw" > "$existing"
  fi
fi

already_there() { # <key>
  if [[ "$DRY_RUN" == "true" ]]; then
    [[ "$(public_status "$PUBLIC_URL/$1")" == "200" ]]
  else
    grep -qxF -- "$1" "$existing"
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
  tmp="$work/dl/$name"
  mkdir -p "$work/dl"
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

: > "${ARTIFACTS_FILE:-$work/artifacts.txt}"
artifacts_file="${ARTIFACTS_FILE:-$work/artifacts.txt}"

while IFS= read -r a_href; do
  [[ "$a_href" == */ ]] || continue
  artifact="${a_href%/}"
  artifacts_n=$((artifacts_n + 1))
  echo "$artifact" >> "$artifacts_file"
  echo "::group::$artifact"
  while IFS= read -r v_href; do
    [[ "$v_href" == */ ]] || continue
    version="${v_href%/}"
    versions_n=$((versions_n + 1))
    pom_name="$artifact-$version.pom"
    others=()
    sidecars=()
    has_pom=false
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
  done < <(list_entries "$SOURCE_URL/$GROUP_PATH/$artifact/")
  echo "::endgroup::"
done < <(list_entries "$SOURCE_URL/$GROUP_PATH/")

if [[ "$DRY_RUN" == "true" ]]; then
  label_uploaded="would upload"
else
  label_uploaded="uploaded"
fi
echo "Artifacts: $artifacts_n, versions: $versions_n, files $label_uploaded: $uploaded, skipped: $skipped, failed: $failed"

if [[ -n "${SUMMARY_FILE:-}" ]]; then
  {
    echo "## Backfill $SOURCE_URL -> R2$([[ "$DRY_RUN" == "true" ]] && echo ' (dry-run)')"
    echo ""
    echo "| Artifacts | Versions | Files $label_uploaded | Skipped (already there) | Failed |"
    echo "|---|---|---|---|---|"
    echo "| $artifacts_n | $versions_n | $uploaded | $skipped | $failed |"
    echo ""
  } >> "$SUMMARY_FILE"
fi

if [[ "$failed" -gt 0 ]]; then
  echo "::error::$failed file(s) failed to copy"
  exit 1
fi
