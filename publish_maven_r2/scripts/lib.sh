#!/usr/bin/env bash
# Shared helpers for the publish_maven_r2 / backfill_maven_r2 actions. Source it, do not run it.
# Expected environment (live mode): R2_BUCKET, R2_ENDPOINT, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY.
# Never enable `set -x` in scripts that source this file: credentials live in the environment.

GROUP_PATH="${GROUP_PATH:-com/raxdenstudios}"
GROUP_ID="${GROUP_PATH//\//.}"
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-auto}"
export AWS_REQUEST_CHECKSUM_CALCULATION="${AWS_REQUEST_CHECKSUM_CALCULATION:-when_required}"
export AWS_RESPONSE_CHECKSUM_VALIDATION="${AWS_RESPONSE_CHECKSUM_VALIDATION:-when_required}"
export AWS_PAGER=''

# Exit status of r2_put when the server answers 412 (exit codes cannot exceed 255).
RC_PRECONDITION=90
# shellcheck disable=SC2034 # used by the scripts that source this file
IMMUTABLE_CACHE='public, max-age=31536000, immutable'
# shellcheck disable=SC2034 # used by the scripts that source this file
METADATA_CACHE='public, max-age=60'

r2() {
  aws --endpoint-url "$R2_ENDPOINT" "$@"
}

content_type_for() {
  case "$1" in
    *.pom | *.xml) echo 'application/xml' ;;
    *.module) echo 'application/json' ;;
    *.asc | *.md5 | *.sha1 | *.sha256 | *.sha512) echo 'text/plain' ;;
    *.jar) echo 'application/java-archive' ;;
    *) echo 'application/octet-stream' ;;
  esac
}

is_checksum_file() {
  case "$1" in
    *.md5 | *.sha1 | *.sha256 | *.sha512) return 0 ;;
    *) return 1 ;;
  esac
}

# r2_head <key>: prints the ETag on stdout and returns 0 when the object exists,
# returns 1 when it does not, exits the shell on any other error.
r2_head() {
  local key="$1" err out
  err="$(mktemp)"
  if out="$(r2 s3api head-object --bucket "$R2_BUCKET" --key "$key" --query ETag --output text 2> "$err")"; then
    rm -f "$err"
    echo "$out"
    return 0
  fi
  if grep -qE '\(404\)|Not Found|NoSuchKey' "$err"; then
    rm -f "$err"
    return 1
  fi
  echo "::error::head-object failed for $key: $(cat "$err")"
  rm -f "$err"
  exit 1
}

# r2_put <key> <file> <cache-control> [extra put-object args...]
# Returns 0 on success, $RC_PRECONDITION on a failed precondition (HTTP 412), 1 on any other error.
r2_put() {
  local key="$1" file="$2" cache="$3" err
  shift 3
  err="$(mktemp)"
  if r2 s3api put-object --bucket "$R2_BUCKET" --key "$key" --body "$file" \
    --content-type "$(content_type_for "$file")" --cache-control "$cache" "$@" > /dev/null 2> "$err"; then
    rm -f "$err"
    return 0
  fi
  if grep -qE 'PreconditionFailed|\(412\)' "$err"; then
    rm -f "$err"
    return "$RC_PRECONDITION"
  fi
  echo "::error::put-object failed for $key: $(cat "$err")"
  rm -f "$err"
  return 1
}

# resolve_jobs: sets PARALLEL_JOBS from UPLOAD_JOBS (default 8, integer 1-32).
# Returns 1 after printing an ::error:: line when the value is not valid. Call it as `resolve_jobs || exit 1`.
resolve_jobs() {
  local jobs="${UPLOAD_JOBS:-8}"
  if [[ ! "$jobs" =~ ^[0-9]+$ ]] || ((10#$jobs < 1 || 10#$jobs > 32)); then
    echo "::error::UPLOAD_JOBS must be an integer from 1 to 32 (got '$jobs')"
    return 1
  fi
  # shellcheck disable=SC2034 # read by the scripts that source this file
  PARALLEL_JOBS=$((10#$jobs))
}

# public_status <url>: HTTP status code of a HEAD request ("000" on connection failure).
public_status() {
  curl -s -o /dev/null -I -w '%{http_code}' --retry 2 --max-time 30 "$1" || true
}

hash_file() { # <algo> <file>
  openssl dgst "-$1" -r "$2" | cut -d' ' -f1
}

# write_checksums <file>: creates <file>.md5/.sha1/.sha256/.sha512 (hex only, no newline).
write_checksums() {
  local file="$1" algo
  for algo in md5 sha1 sha256 sha512; do
    printf '%s' "$(hash_file "$algo" "$file")" > "$file.$algo"
  done
}

# render_metadata <artifact> <lastUpdated> <versions-file>  (versions already sorted ascending)
render_metadata() {
  local artifact="$1" updated="$2" versions_file="$3" latest
  latest="$(tail -n 1 "$versions_file")"
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<metadata>'
  echo "  <groupId>$GROUP_ID</groupId>"
  echo "  <artifactId>$artifact</artifactId>"
  echo '  <versioning>'
  echo "    <latest>$latest</latest>"
  echo "    <release>$latest</release>"
  echo '    <versions>'
  while IFS= read -r v; do
    [[ -z "$v" ]] || echo "      <version>$v</version>"
  done < "$versions_file"
  echo '    </versions>'
  echo "    <lastUpdated>$updated</lastUpdated>"
  echo '  </versioning>'
  echo '</metadata>'
}
