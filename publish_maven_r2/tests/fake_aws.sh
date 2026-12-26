#!/usr/bin/env bash
# Minimal local stand-in for `aws s3api` used by run_tests.sh. Objects live in $FAKE_S3_DIR/<bucket>/<key>,
# their headers in $FAKE_S3_DIR/.meta/<bucket>/<key>. Supports head-object, put-object (conditional
# writes), list-objects-v2 (prefix, delimiter, --query CommonPrefixes[].Prefix as text, and
# --query Contents[].Key with --output json: a JSON array of keys, or null when nothing matches, like the
# real CLI after it merged the pages). The put log is appended with one small write, safe for parallel puts.
set -euo pipefail

[[ "${1:-}" == "--version" ]] && { echo "aws-cli/fake"; exit 0; }
[[ "${1:-}" == "--endpoint-url" ]] && shift 2
[[ "${1:-}" == "s3api" ]] || { echo "fake aws: unsupported: $*" >&2; exit 1; }
cmd="$2"
shift 2

output="text" bucket="" key="" body="" prefix="" delim="" query="" inm="" im="" cc="" ct=""
# shellcheck disable=SC2034 # --query is parsed but the fake ignores it
while [[ $# -gt 0 ]]; do
  case "$1" in
    --bucket) bucket="$2" ;;
    --key) key="$2" ;;
    --body) body="$2" ;;
    --prefix) prefix="$2" ;;
    --delimiter) delim="$2" ;;
    --query) query="$2" ;;
    --if-none-match) inm="$2" ;;
    --if-match) im="$2" ;;
    --cache-control) cc="$2" ;;
    --content-type) ct="$2" ;;
    --output) output="$2" ;;
    --generate-cli-skeleton) echo '{"IfMatch":"","IfNoneMatch":""}'; exit 0 ;;
    *) echo "fake aws: unknown arg $1" >&2; exit 1 ;;
  esac
  shift 2
done

root="$FAKE_S3_DIR/$bucket"
mkdir -p "$root" "$FAKE_S3_DIR/.meta/$bucket"
etag_of() { printf '"%s"' "$(openssl dgst -md5 -r "$1" | cut -d' ' -f1)"; }

case "$cmd" in
  head-object)
    if [[ -f "$root/$key" ]]; then
      etag_of "$root/$key"
      echo
    else
      echo "An error occurred (404) when calling the HeadObject operation: Not Found" >&2
      exit 254
    fi
    ;;
  put-object)
    if [[ "${FAKE_FAIL_KEY:-}" != "" && "$key" == *"$FAKE_FAIL_KEY" ]]; then
      echo "An error occurred (InternalError) when calling the PutObject operation: boom" >&2
      exit 254
    fi
    if [[ -n "$inm" && -f "$root/$key" ]] || { [[ -n "$im" ]] && { [[ ! -f "$root/$key" ]] || [[ "$(etag_of "$root/$key")" != "$im" ]]; }; }; then
      echo "An error occurred (PreconditionFailed) when calling the PutObject operation: At least one of the pre-conditions you specified did not hold" >&2
      exit 254
    fi
    mkdir -p "$(dirname "$root/$key")" "$(dirname "$FAKE_S3_DIR/.meta/$bucket/$key")"
    cp "$body" "$root/$key"
    printf 'cache-control=%s\ncontent-type=%s\n' "$cc" "$ct" > "$FAKE_S3_DIR/.meta/$bucket/$key"
    echo "put $key" >> "$FAKE_S3_DIR/.log"
    ;;
  list-objects-v2)
    if [[ "$delim" == "/" ]]; then
      out=""
      if [[ -d "$root/$prefix" ]]; then
        for d in "$root/$prefix"*/; do
          [[ -d "$d" ]] && out="${out}${out:+$'\t'}$prefix$(basename "$d")/"
        done
      fi
      echo "${out:-None}"
    else
      keys="$(cd "$root" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | awk -v p="$prefix" 'index($0, p) == 1' || true)"
      if [[ "$output" == "json" ]]; then
        if [[ -z "$keys" ]]; then
          echo null
        else
          printf '%s\n' "$keys" | jq -R . | jq -s .
        fi
      else
        out="$(printf '%s' "$keys" | tr '\n' '\t')"
        echo "${out:-None}"
      fi
    fi
    ;;
  *) echo "fake aws: unsupported command $cmd" >&2; exit 1 ;;
esac
