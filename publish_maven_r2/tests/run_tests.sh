#!/usr/bin/env bash
# Offline tests for the R2 publishing scripts: fake `aws` + local HTTP server, no credentials, no network.
# Usage: publish_maven_r2/tests/run_tests.sh   (needs bash, curl, openssl, python3)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
scripts="$here/../scripts"
backfill="$here/../../backfill_maven_r2/scripts/backfill.sh"
tmp="$(mktemp -d)"
server_pid=""
cleanup() {
  [[ -z "$server_pid" ]] || kill "$server_pid" 2> /dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

mkdir -p "$tmp/bin"
ln -s "$here/fake_aws.sh" "$tmp/bin/aws"
export PATH="$tmp/bin:$PATH"
export FAKE_S3_DIR="$tmp/s3"
export R2_BUCKET=test-bucket R2_ENDPOINT=http://fake AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=y
G=com/raxdenstudios
pass=0
fail() { echo "FAIL: $*"; exit 1; }
ok() { pass=$((pass + 1)); echo "ok - $*"; }
assert_file() { [[ -f "$FAKE_S3_DIR/$R2_BUCKET/$1" ]] || fail "missing object $1"; }
assert_no_file() { [[ ! -f "$FAKE_S3_DIR/$R2_BUCKET/$1" ]] || fail "unexpected object $1"; }

mkversion() { # <root> <artifact> <version> [ext...]
  local root="$1" a="$2" v="$3" d f
  shift 3
  d="$root/$G/$a/$v"
  mkdir -p "$d"
  for f in "$a-$v.pom" "$a-$v.pom.asc" "$a-$v.pom.md5" "$a-$v.pom.sha1" "$a-$v.module" "$a-$v.aar" "$a-$v.aar.asc" "$a-$v.aar.sha1"; do
    echo "content $f" > "$d/$f"
  done
}
seed_bucket() { # <artifact> <version> : a published version in the fake bucket
  mkdir -p "$FAKE_S3_DIR/$R2_BUCKET/$G/$1/$2"
  echo pom > "$FAKE_S3_DIR/$R2_BUCKET/$G/$1/$2/$1-$2.pom"
}

# ---- fixtures
stg="$tmp/staging"
mkversion "$stg" platform-bom 3.1.0
mkversion "$stg" platform-core 1.0.0
echo "<metadata/>" > "$stg/$G/platform-core/maven-metadata.xml"
seed_bucket platform-core 0.9.0
seed_bucket platform-core 0.10.0
mkdir -p "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/0.11.0"   # partial: no pom -> must be ignored
echo x > "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/0.11.0/platform-core-0.11.0.aar"

# ---- 1. discovery: BOM last, immutability ok
"$scripts/discover_and_check.sh" "$stg" "$tmp/v.tsv" > /dev/null
[[ "$(cut -f1 "$tmp/v.tsv" | tr '\n' ' ')" == "platform-core platform-bom " ]] || fail "order: $(cat "$tmp/v.tsv")"
ok "discovery orders BOM last"

# ---- 2. upload
"$scripts/upload.sh" "$stg" "$tmp/v.tsv" > /dev/null
assert_file "$G/platform-core/1.0.0/platform-core-1.0.0.pom"
assert_file "$G/platform-bom/3.1.0/platform-bom-3.1.0.aar.asc"
assert_no_file "$G/platform-core/maven-metadata.xml"
grep -q 'cache-control=public, max-age=31536000, immutable' "$FAKE_S3_DIR/.meta/$R2_BUCKET/$G/platform-core/1.0.0/platform-core-1.0.0.aar" || fail "cache-control"
grep -q 'content-type=application/xml' "$FAKE_S3_DIR/.meta/$R2_BUCKET/$G/platform-core/1.0.0/platform-core-1.0.0.pom" || fail "content-type pom"
grep -q 'content-type=application/json' "$FAKE_S3_DIR/.meta/$R2_BUCKET/$G/platform-core/1.0.0/platform-core-1.0.0.module" || fail "content-type module"
last_core="$(grep -n 'platform-core/1.0.0' "$FAKE_S3_DIR/.log" | tail -n 1)"
[[ "$last_core" == *"platform-core-1.0.0.pom" ]] || fail "pom not last: $last_core"
first_bom="$(grep -n 'platform-bom' "$FAKE_S3_DIR/.log" | head -n 1 | cut -d: -f1)"
last_core_n="$(grep -n 'platform-core/1.0.0' "$FAKE_S3_DIR/.log" | tail -n 1 | cut -d: -f1)"
[[ "$first_bom" -gt "$last_core_n" ]] || fail "BOM not uploaded after modules"
ok "upload: headers, pom last, BOM last, staging metadata not uploaded"

# ---- 3. immutability
if "$scripts/discover_and_check.sh" "$stg" "$tmp/v2.tsv" > "$tmp/out.txt" 2>&1; then fail "republish should fail"; fi
grep -q 'already published' "$tmp/out.txt" && grep -q 'platform-core 1.0.0' "$tmp/out.txt" || fail "message: $(cat "$tmp/out.txt")"
ok "already published version is rejected before uploading"

# ---- 4. metadata
"$scripts/regenerate_metadata.sh" platform-core platform-bom > /dev/null
m="$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/maven-metadata.xml"
[[ "$(sed -n 's|.*<version>\(.*\)</version>.*|\1|p' "$m" | tr '\n' ' ')" == "0.9.0 0.10.0 1.0.0 " ]] || fail "versions: $(cat "$m")"
grep -q '<latest>1.0.0</latest>' "$m" && grep -q '<release>1.0.0</release>' "$m" || fail "latest/release"
grep -qE '<lastUpdated>[0-9]{14}</lastUpdated>' "$m" || fail "lastUpdated"
grep -q '<groupId>com.raxdenstudios</groupId>' "$m" || fail "groupId"
for ext in md5 sha1 sha256 sha512; do
  assert_file "$G/platform-core/maven-metadata.xml.$ext"
  [[ "$(cat "$m.$ext")" == "$(openssl dgst "-$ext" -r "$m" | cut -d' ' -f1)" ]] || fail "checksum $ext"
done
grep -q 'cache-control=public, max-age=60' "$FAKE_S3_DIR/.meta/$R2_BUCKET/$G/platform-core/maven-metadata.xml" || fail "metadata cache-control"
"$scripts/regenerate_metadata.sh" platform-core > /dev/null   # second run: If-Match path
ok "metadata: sort -V order, latest/release, checksums, cache-control, If-Match rewrite"

# ---- 5. resume after partial failure
mkversion "$stg" platform-core 1.1.0
printf 'platform-core\t1.1.0\n' > "$tmp/v3.tsv"
FAKE_FAIL_KEY='platform-core-1.1.0.module' "$scripts/upload.sh" "$stg" "$tmp/v3.tsv" > /dev/null 2>&1 && fail "upload should fail"
assert_no_file "$G/platform-core/1.1.0/platform-core-1.1.0.pom"
"$scripts/upload.sh" "$stg" "$tmp/v3.tsv" > "$tmp/out.txt" 2>&1 || fail "resume failed: $(cat "$tmp/out.txt")"
grep -q 'Resuming partial upload' "$tmp/out.txt" || fail "no resume message"
assert_file "$G/platform-core/1.1.0/platform-core-1.1.0.pom"
# a complete version must never be overwritten, a .pom 412 fails
if "$scripts/upload.sh" "$stg" "$tmp/v3.tsv" > /dev/null 2>&1; then fail "re-upload of published version should fail"; fi
ok "partial upload resumes; published version is never overwritten"

# ---- 6. stray files
cp -R "$stg" "$tmp/stg2"
echo x > "$tmp/stg2/org-other.txt"
if "$scripts/discover_and_check.sh" "$tmp/stg2" "$tmp/v4.tsv" > /dev/null 2>&1; then fail "stray file should fail"; fi
ok "files outside com/raxdenstudios/ are rejected"

# ---- 7. dry-run against a local "public" server
mkdir -p "$tmp/www"
cp -R "$FAKE_S3_DIR/$R2_BUCKET/com" "$tmp/www/"
port=18765
(cd "$tmp/www" && exec python3 -m http.server "$port" --bind 127.0.0.1 > /dev/null 2>&1) &
server_pid=$!
sleep 1
export PUBLIC_URL="http://127.0.0.1:$port"
mkversion "$tmp/stg3" platform-core 2.0.0
if DRY_RUN=true "$scripts/discover_and_check.sh" "$stg" "$tmp/v5.tsv" > /dev/null 2>&1; then fail "dry-run should detect published"; fi
DRY_RUN=true "$scripts/discover_and_check.sh" "$tmp/stg3" "$tmp/v6.tsv" > /dev/null
DRY_RUN=true STAGING_DIR="$tmp/stg3" METADATA_OUT_DIR="$tmp/mout" env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u R2_BUCKET \
  DRY_RUN=true STAGING_DIR="$tmp/stg3" METADATA_OUT_DIR="$tmp/mout" PUBLIC_URL="$PUBLIC_URL" "$scripts/regenerate_metadata.sh" platform-core > /dev/null
[[ "$(sed -n 's|.*<version>\(.*\)</version>.*|\1|p' "$tmp/mout/$G/platform-core/maven-metadata.xml" | tr '\n' ' ')" == "0.9.0 0.10.0 1.0.0 2.0.0 " ]] || fail "dry metadata: $(cat "$tmp/mout/$G/platform-core/maven-metadata.xml")"
"$scripts/verify_public.sh" "$tmp/v.tsv" > /dev/null
ok "dry-run: detects published, prints metadata merged with public versions, verify_public works"

# ---- 8. backfill (source = local http server with sha1 files)
src="$tmp/src"
for v in 1.0.0 1.1.0; do
  mkversion "$src" platform-core "$v"
  for f in "$src/$G/platform-core/$v"/*; do
    case "$f" in *.md5 | *.sha1) continue ;; esac
    printf '%s' "$(openssl dgst -sha1 -r "$f" | cut -d' ' -f1)" > "$f.sha1"
  done
done
echo "<metadata/>" > "$src/$G/platform-core/maven-metadata.xml"
rm -rf "$FAKE_S3_DIR"; mkdir -p "$FAKE_S3_DIR"
port2=18766
(cd "$src" && exec python3 -m http.server "$port2" --bind 127.0.0.1 > /dev/null 2>&1) &
src_pid=$!
trap 'kill $src_pid 2>/dev/null || true; cleanup' EXIT
sleep 1
export SOURCE_URL="http://127.0.0.1:$port2"
SUMMARY_FILE="$tmp/summary.md" ARTIFACTS_FILE="$tmp/arts.txt" "$backfill" > "$tmp/out1.txt" 2>&1 || fail "backfill: $(cat "$tmp/out1.txt")"
assert_file "$G/platform-core/1.1.0/platform-core-1.1.0.pom"
assert_no_file "$G/platform-core/maven-metadata.xml"
grep -q 'failed: 0' "$tmp/out1.txt" || fail "backfill counts: $(tail -3 "$tmp/out1.txt")"
SUMMARY_FILE="$tmp/summary.md" ARTIFACTS_FILE="$tmp/arts.txt" "$backfill" > "$tmp/out2.txt" 2>&1 || fail "backfill 2nd"
grep -qE 'versions already complete: 2, files uploaded: 0, skipped: 0, failed: 0' "$tmp/out2.txt" || fail "not idempotent: $(tail -3 "$tmp/out2.txt")"
"$scripts/regenerate_metadata.sh" $(cat "$tmp/arts.txt") > /dev/null
assert_file "$G/platform-core/maven-metadata.xml.sha256"
# corrupt sha1 at the source -> fails, pom not uploaded
mkversion "$src" platform-core 1.2.0
echo deadbeef > "$src/$G/platform-core/1.2.0/platform-core-1.2.0.aar.sha1"
printf '%s' "$(openssl dgst -sha1 -r "$src/$G/platform-core/1.2.0/platform-core-1.2.0.pom" | cut -d' ' -f1)" > "$src/$G/platform-core/1.2.0/platform-core-1.2.0.pom.sha1"
if SUMMARY_FILE="$tmp/summary.md" ARTIFACTS_FILE="$tmp/arts.txt" "$backfill" > "$tmp/out3.txt" 2>&1; then fail "corrupt sha1 should fail"; fi
assert_no_file "$G/platform-core/1.2.0/platform-core-1.2.0.pom"
ok "backfill: copies, idempotent second run, sha1 mismatch fails and withholds the pom"

# ---- 9. backfill in parallel: many versions, counters aggregated, complete-version shortcut, pom last
for a in par-a par-b; do
  for i in 1 2 3 4 5 6; do
    mkversion "$src" "$a" "1.0.$i"
    for f in "$src/$G/$a/1.0.$i"/*; do
      case "$f" in *.md5 | *.sha1) continue ;; esac
      printf '%s' "$(openssl dgst -sha1 -r "$f" | cut -d' ' -f1)" > "$f.sha1"
    done
  done
done
rm -rf "$FAKE_S3_DIR"; mkdir -p "$FAKE_S3_DIR"
seed_bucket par-a 1.0.1   # complete version (pom present): must be skipped without touching its files
BACKFILL_JOBS=4 SUMMARY_FILE="$tmp/summary2.md" ARTIFACTS_FILE="$tmp/arts2.txt" "$backfill" > "$tmp/out4.txt" 2>&1 && fail "platform-core 1.2.0 is corrupt: run must exit 1"
# 15 versions (platform-core 1.0.0, 1.1.0, 1.2.0 + 12 par-*): 1.2.0 has a corrupt .aar.sha1 -> fails
grep -qE 'Artifacts: 3, versions: 15, versions already complete: 1, ' "$tmp/out4.txt" || fail "parallel counts: $(grep Artifacts "$tmp/out4.txt")"
[[ "$(sort "$tmp/arts2.txt" | tr '\n' ' ')" == "par-a par-b platform-core " ]] || fail "artifacts file: $(cat "$tmp/arts2.txt")"
for a in par-a par-b; do
  for i in 1 2 3 4 5 6; do assert_file "$G/$a/1.0.$i/$a-1.0.$i.pom"; done
done
assert_no_file "$G/par-a/1.0.1/par-a-1.0.1.aar"
assert_file "$G/par-a/1.0.2/par-a-1.0.2.aar"
for a in par-a par-b; do
  for i in 2 3 4 5 6; do
    last="$(grep "/$a/1.0.$i/" "$FAKE_S3_DIR/.log" | tail -n 1)"
    [[ "$last" == *"$a-1.0.$i.pom" ]] || fail "pom not last for $a 1.0.$i: $last"
  done
done
assert_no_file "$G/platform-core/1.2.0/platform-core-1.2.0.pom"
grep -q 'Versions already complete' "$tmp/summary2.md" || fail "summary column"
BACKFILL_JOBS=4 ARTIFACTS_FILE="$tmp/arts2.txt" "$backfill" > "$tmp/out5.txt" 2>&1 && fail "failing version should still fail the run"
grep -qE 'versions already complete: 14, files uploaded: 0, skipped: 3, failed: 4' "$tmp/out5.txt" || fail "second parallel run: $(grep Artifacts "$tmp/out5.txt")"
ok "backfill parallel: aggregated counters, complete-version shortcut, pom last, failed version withheld, second run uploads 0"

# ---- 10. backfill dry-run in parallel (public HEAD checks, no credentials)
rm -rf "$tmp/www2"; mkdir -p "$tmp/www2"
cp -R "$FAKE_S3_DIR/$R2_BUCKET/com" "$tmp/www2/"
port3=18767
(cd "$tmp/www2" && exec python3 -m http.server "$port3" --bind 127.0.0.1 > /dev/null 2>&1) &
www2_pid=$!
trap 'kill $www2_pid $src_pid 2>/dev/null || true; cleanup' EXIT
sleep 1
env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u R2_BUCKET DRY_RUN=true BACKFILL_JOBS=3 PUBLIC_URL="http://127.0.0.1:$port3" \
  ARTIFACTS_FILE="$tmp/arts3.txt" "$backfill" > "$tmp/out6.txt" 2>&1 || fail "dry-run backfill: $(cat "$tmp/out6.txt")"
grep -qE 'versions already complete: 14, files would upload: 5, skipped: 3, failed: 0' "$tmp/out6.txt" || fail "dry-run counts: $(grep Artifacts "$tmp/out6.txt")"
BACKFILL_JOBS=0 "$backfill" > /dev/null 2>&1 && fail "BACKFILL_JOBS=0 should be rejected"
ok "backfill dry-run: parallel public HEAD checks, jobs validated"

echo "All $pass test groups passed"
