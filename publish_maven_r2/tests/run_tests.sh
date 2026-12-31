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
{ grep -q 'already published' "$tmp/out.txt" && grep -q 'platform-core 1.0.0' "$tmp/out.txt"; } || fail "message: $(cat "$tmp/out.txt")"
ok "already published version is rejected before uploading"

# ---- 4. metadata
"$scripts/regenerate_metadata.sh" platform-core platform-bom > /dev/null
m="$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/maven-metadata.xml"
[[ "$(sed -n 's|.*<version>\(.*\)</version>.*|\1|p' "$m" | tr '\n' ' ')" == "0.9.0 0.10.0 1.0.0 " ]] || fail "versions: $(cat "$m")"
{ grep -q '<latest>1.0.0</latest>' "$m" && grep -q '<release>1.0.0</release>' "$m"; } || fail "latest/release"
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
# shellcheck disable=SC2046 # arts.txt holds artifact names separated by spaces: split on purpose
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

# ---- 11. parallel upload: phase order with several versions and two BOMs at UPLOAD_JOBS=4
reset_bucket() { rm -rf "$FAKE_S3_DIR"; mkdir -p "$FAKE_S3_DIR"; }
log_line() { grep -n -- "$1" "$FAKE_S3_DIR/.log" | cut -d: -f1; } # line numbers of puts whose key matches (fixed string)
first_of() { log_line "$1" | head -n 1; }
last_of() { log_line "$1" | tail -n 1; }
stg4="$tmp/staging4"
mkversion "$stg4" core-a 1.0.0
mkversion "$stg4" core-b 1.0.0
mkversion "$stg4" core-b 1.1.0
mkversion "$stg4" platform-bom 3.1.0
mkversion "$stg4" extra-bom 1.0.0
reset_bucket
"$scripts/discover_and_check.sh" "$stg4" "$tmp/v7.tsv" > /dev/null
[[ "$(cut -f1 "$tmp/v7.tsv" | tr '\n' ' ')" == "core-a core-b core-b extra-bom platform-bom " ]] || fail "tsv order: $(cat "$tmp/v7.tsv")"
UPLOAD_JOBS=4 "$scripts/upload.sh" "$stg4" "$tmp/v7.tsv" > "$tmp/out.txt" 2>&1 || fail "parallel upload: $(cat "$tmp/out.txt")"
grep -q '^Uploaded 40 files$' "$tmp/out.txt" || fail "uploaded count: $(tail -n 2 "$tmp/out.txt")"
[[ "$(wc -l < "$FAKE_S3_DIR/.log" | tr -d ' ')" == 40 ]] || fail "put count"
for av in core-a/1.0.0 core-b/1.0.0 core-b/1.1.0 platform-bom/3.1.0 extra-bom/1.0.0; do
  a="${av%/*}" v="${av#*/}"
  pom_n="$(log_line "$G/$a/$v/$a-$v.pom\$" | head -n 1)"
  [[ -n "$pom_n" ]] || fail "no pom put for $av"
  [[ "$(last_of "$G/$a/$v/")" == "$pom_n" ]] || fail "pom is not the last put of $av"
done
last_nonpom=0 first_pom=999999 last_nonbom_pom=0 first_bom=999999
while IFS= read -r line; do
  n="${line%%:*}" key="${line#*:put }"
  case "$key" in
    */core-[ab]/*) isbom=false ;;
    *) isbom=true ;;
  esac
  case "$key" in *.pom) ispom=true ;; *) ispom=false ;; esac
  if [[ "$isbom" == false && "$ispom" == false && $n -gt $last_nonpom ]]; then last_nonpom=$n; fi
  if [[ "$ispom" == true && $n -lt $first_pom ]]; then first_pom=$n; fi
  if [[ "$isbom" == false && "$ispom" == true && $n -gt $last_nonbom_pom ]]; then last_nonbom_pom=$n; fi
  if [[ "$isbom" == true && $n -lt $first_bom ]]; then first_bom=$n; fi
done < <(grep -n '' "$FAKE_S3_DIR/.log")
[[ $first_pom -gt $last_nonpom ]] || fail "a .pom was put before the last non-pom file of the modules ($first_pom <= $last_nonpom)"
[[ $first_bom -gt $last_nonbom_pom ]] || fail "BOM put before the last module .pom ($first_bom <= $last_nonbom_pom)"
bom_last_nonpom="$(grep -n 'bom/' "$FAKE_S3_DIR/.log" | grep -v '\.pom$' | tail -n 1 | cut -d: -f1)"
bom_first_pom="$(grep -n 'bom/.*\.pom$' "$FAKE_S3_DIR/.log" | head -n 1 | cut -d: -f1)"
[[ "$bom_first_pom" -gt "$bom_last_nonpom" ]] || fail "a BOM .pom was put before the other BOM files"
grep -q 'maven-metadata' "$FAKE_S3_DIR/.log" && fail "maven-metadata put by upload"
(cd "$FAKE_S3_DIR/$R2_BUCKET" && find . -type f | sort) > "$tmp/bucket-jobs4.txt"
ok "parallel upload (4 jobs): every .pom last of its version, modules' .pom after all module files, BOMs after every module .pom"

# ---- 12. failure isolation: one failing file stops before any .pom or BOM put; a second run resumes
reset_bucket
FAKE_FAIL_KEY='core-b-1.1.0.module' UPLOAD_JOBS=4 "$scripts/upload.sh" "$stg4" "$tmp/v7.tsv" > "$tmp/out.txt" 2>&1 && fail "upload with a failing file should fail"
grep -q '::error::put-object failed for .*core-b-1.1.0.module' "$tmp/out.txt" || fail "worker error not in log: $(cat "$tmp/out.txt")"
grep -q '\.pom$' "$FAKE_S3_DIR/.log" && fail "a .pom was put after a failure"
grep -q 'bom/' "$FAKE_S3_DIR/.log" && fail "BOM put after a failure"
grep -q 'put .*core-a/1.0.0/core-a-1.0.0.aar$' "$FAKE_S3_DIR/.log" || fail "other files should still be uploaded in the failing phase"
UPLOAD_JOBS=4 "$scripts/upload.sh" "$stg4" "$tmp/v7.tsv" > "$tmp/out.txt" 2>&1 || fail "resume failed: $(cat "$tmp/out.txt")"
grep -q 'Resuming partial upload' "$tmp/out.txt" || fail "no resume message"
(cd "$FAKE_S3_DIR/$R2_BUCKET" && find . -type f | sort) > "$tmp/bucket-resumed.txt"
cmp -s "$tmp/bucket-jobs4.txt" "$tmp/bucket-resumed.txt" || fail "bucket after resume differs"
ok "failure isolation: no .pom or BOM put after a failed file, second run completes"

# ---- 13. UPLOAD_JOBS=1 is serial and gives the same bucket; invalid values are rejected
reset_bucket
UPLOAD_JOBS=1 "$scripts/upload.sh" "$stg4" "$tmp/v7.tsv" > /dev/null 2>&1 || fail "serial upload"
(cd "$FAKE_S3_DIR/$R2_BUCKET" && find . -type f | sort) > "$tmp/bucket-jobs1.txt"
cmp -s "$tmp/bucket-jobs4.txt" "$tmp/bucket-jobs1.txt" || fail "serial bucket differs"
for bad in 0 33 abc -1 ''; do
  rm -f "$FAKE_S3_DIR/.log"
  UPLOAD_JOBS="$bad" "$scripts/upload.sh" "$stg4" "$tmp/v7.tsv" > "$tmp/out.txt" 2>&1 && fail "UPLOAD_JOBS='$bad' should be rejected (upload)"
  if [[ -n "$bad" ]]; then
    grep -q '::error::UPLOAD_JOBS must be an integer from 1 to 32' "$tmp/out.txt" || fail "message for '$bad': $(cat "$tmp/out.txt")"
    UPLOAD_JOBS="$bad" "$scripts/regenerate_metadata.sh" core-a > /dev/null 2>&1 && fail "UPLOAD_JOBS='$bad' should be rejected (metadata)"
    UPLOAD_JOBS="$bad" "$scripts/discover_and_check.sh" "$stg4" "$tmp/v8.tsv" > /dev/null 2>&1 && fail "UPLOAD_JOBS='$bad' should be rejected (discover)"
  fi
done
[[ ! -f "$FAKE_S3_DIR/.log" ]] || fail "puts happened with invalid UPLOAD_JOBS"
ok "UPLOAD_JOBS=1 gives the same bucket; 0, 33, abc, -1 are rejected before anything is put"

# ---- 14. metadata from one listing per artifact, many artifacts in parallel
reset_bucket
for v in 1.2.0 1.10.0 1.9.0 2.0.0-rc1; do seed_bucket platform-core "$v"; done
mkdir -p "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/1.11.0"                # partial: no pom
echo x > "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/1.11.0/platform-core-1.11.0.aar"
echo x > "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/1.12.0-other.txt"       # file at version level without a dir
mkdir -p "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/1.13.0"
echo x > "$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/1.13.0/other-1.13.0.pom" # pom of another name: ignored
seed_bucket platform-core-test 9.9.9                                       # prefix of the name: must not leak
seed_bucket platform-core-test 0.0.1
for i in $(seq 1 12); do seed_bucket "many-$i" "1.0.$i"; seed_bucket "many-$i" "1.0.10"; done
many=""
for i in $(seq 1 12); do many="$many many-$i"; done
# shellcheck disable=SC2086
UPLOAD_JOBS=5 "$scripts/regenerate_metadata.sh" platform-core platform-core-test $many > "$tmp/out.txt" 2>&1 || fail "metadata: $(cat "$tmp/out.txt")"
m="$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core/maven-metadata.xml"
[[ "$(sed -n 's|.*<version>\(.*\)</version>.*|\1|p' "$m" | tr '\n' ' ')" == "1.2.0 1.9.0 1.10.0 2.0.0-rc1 " ]] || fail "platform-core versions: $(cat "$m")"
mt="$FAKE_S3_DIR/$R2_BUCKET/$G/platform-core-test/maven-metadata.xml"
[[ "$(sed -n 's|.*<version>\(.*\)</version>.*|\1|p' "$mt" | tr '\n' ' ')" == "0.0.1 9.9.9 " ]] || fail "platform-core-test versions: $(cat "$mt")"
for i in $(seq 1 12); do
  mm="$FAKE_S3_DIR/$R2_BUCKET/$G/many-$i/maven-metadata.xml"
  [[ -f "$mm" ]] || fail "many-$i metadata missing"
  grep -q "<artifactId>many-$i</artifactId>" "$mm" || fail "many-$i artifactId"
  for ext in md5 sha1 sha256 sha512; do
    [[ "$(cat "$mm.$ext")" == "$(openssl dgst "-$ext" -r "$mm" | cut -d' ' -f1)" ]] || fail "many-$i checksum $ext"
  done
done
[[ "$(grep -c 'maven-metadata.xml updated for' "$tmp/out.txt")" == 14 ]] || fail "log lines: $(cat "$tmp/out.txt")"
# an artifact without versions: warning, nothing written, run still succeeds; a failing list fails the run
"$scripts/regenerate_metadata.sh" nothing-here > "$tmp/out.txt" 2>&1 || fail "no versions should not fail"
grep -q '::warning::No published versions found for nothing-here' "$tmp/out.txt" || fail "warning missing"
assert_no_file "$G/nothing-here/maven-metadata.xml"
ok "metadata: single listing, partial/foreign poms ignored, sort -V, prefix-named artifact does not leak, 14 artifacts in parallel"

# ---- 15. parallel immutability check names exactly the published version
reset_bucket
seed_bucket core-b 1.1.0
UPLOAD_JOBS=4 "$scripts/discover_and_check.sh" "$stg4" "$tmp/v9.tsv" > "$tmp/out.txt" 2>&1 && fail "published version should be rejected"
grep -q '  - core-b 1.1.0$' "$tmp/out.txt" || fail "published version not named: $(cat "$tmp/out.txt")"
[[ "$(grep -c '^  - ' "$tmp/out.txt")" == 1 ]] || fail "other versions named: $(cat "$tmp/out.txt")"
seed_bucket core-a 1.0.0
UPLOAD_JOBS=4 "$scripts/discover_and_check.sh" "$stg4" "$tmp/v9.tsv" > "$tmp/out.txt" 2>&1 && fail "two published versions should be rejected"
[[ "$(grep '^  - ' "$tmp/out.txt" | tr '\n' '|')" == "  - core-a 1.0.0|  - core-b 1.1.0|" ]] || fail "published list/order: $(cat "$tmp/out.txt")"
# dry-run: an unexpected HTTP code in any worker fails the script
PUBLIC_URL="http://127.0.0.1:1" DRY_RUN=true UPLOAD_JOBS=4 "$scripts/discover_and_check.sh" "$stg4" "$tmp/v9.tsv" > "$tmp/out.txt" 2>&1 && fail "unexpected HTTP code should fail"
grep -q '::error::Unexpected HTTP 000' "$tmp/out.txt" || fail "http error: $(cat "$tmp/out.txt")"
ok "parallel immutability check: exact published versions named, unexpected dry-run code fails"

# ---- 16. staging check: wiring of the step, then the script itself
action="$here/../action.yml"
step="$(awk '/^    - name: /{ on = ($0 == "    - name: Check the staging repo") } on' "$action")"
grep -qF "if: steps.prepare.outputs.skip != 'true' && inputs.staging-check != ''" <<< "$step" || fail "step must not run with skip=true or an empty input: $step"
# shellcheck disable=SC2016 # the literal text of action.yml
grep -qF 'run: bash "$GITHUB_ACTION_PATH/scripts/check_staging.sh"' <<< "$step" || fail "step must run check_staging.sh: $step"
order="$(sed -n 's/^    - name: //p' "$action" | grep -xE 'Build signed staging repo|Check the staging repo|Discover versions and check immutability|Upload to R2' | tr '\n' '|')"
[[ "$order" == "Build signed staging repo|Check the staging repo|Discover versions and check immutability|Upload to R2|" ]] || fail "step order: $order"
# nothing to publish: validate_inputs sets the skip=true that the condition reads
INPUT_MODULES='[]' INPUT_BOM_MODULE=:bom INPUT_DRY_RUN=true INPUT_BUCKET='' INPUT_ACCOUNT_ID='' INPUT_ACCESS_KEY_ID='' \
  INPUT_SECRET_ACCESS_KEY='' GITHUB_OUTPUT="$tmp/output" "$scripts/validate_inputs.sh" > /dev/null
grep -qx 'skip=true' "$tmp/output" || fail "empty modules must set skip=true"

mkdir -p "$tmp/ws/ci scripts"
cat > "$tmp/ws/ci scripts/pass.sh" << 'CHECK'
echo "checked $STAGING_DIR $MODULES"
CHECK
echo 'exit 3' > "$tmp/ws/ci scripts/fail.sh"
run_check() { # <script> : from the fake workspace, output in out.txt
  (cd "$tmp/ws" && STAGING_CHECK="$1" STAGING_DIR=build/staging-repo MODULES='[":a"]' bash "$scripts/check_staging.sh") > "$tmp/out.txt" 2>&1
}
run_check 'ci scripts/pass.sh' || fail "passing check: $(cat "$tmp/out.txt")"
grep -qxF 'checked build/staging-repo [":a"]' "$tmp/out.txt" || fail "check env: $(cat "$tmp/out.txt")"
run_check 'ci scripts/fail.sh' && fail "failing check should fail"
grep -q '::error::Staging check failed: ci scripts/fail.sh' "$tmp/out.txt" || fail "failure message: $(cat "$tmp/out.txt")"
run_check 'ci scripts/missing.sh' && fail "missing script should fail"
grep -q '::error::staging-check script not found: ci scripts/missing.sh' "$tmp/out.txt" || fail "missing message: $(cat "$tmp/out.txt")"
run_check 'ci scripts' && fail "a directory should fail"
run_check '' && fail "empty STAGING_CHECK should fail in the script (the step condition handles the empty input)"
ok "staging check: runs between build and upload only when set and not skipped; pass, fail and missing script"

# ---- 17. KMP check: wiring of the step, then the script itself
step="$(awk '/^    - name: /{ on = ($0 == "    - name: Check the iOS artifacts of KMP modules") } on' "$action")"
grep -qxF "      if: steps.prepare.outputs.skip != 'true'" <<< "$step" || fail "step must run always but with skip=true, dry-run included: $step"
# shellcheck disable=SC2016 # the literal text of action.yml
grep -qF 'run: bash "$GITHUB_ACTION_PATH/scripts/check_kmp.sh"' <<< "$step" || fail "step must run check_kmp.sh: $step"
order="$(sed -n 's/^    - name: //p' "$action" | grep -xE 'Build signed staging repo|Check the iOS artifacts of KMP modules|Discover versions and check immutability|Upload to R2' | tr '\n' '|')"
[[ "$order" == "Build signed staging repo|Check the iOS artifacts of KMP modules|Discover versions and check immutability|Upload to R2|" ]] || fail "step order: $order"

kmp="$tmp/kmp"
good="$tmp/kmp-good"
mkdir -p "$kmp/platform/core/src/commonMain" "$kmp/platform/ui/src/main" "$kmp/bom"
# A complete KMP publication of platform-core 1.2.0
root="$good/$G/platform-core/1.2.0"
mkdir -p "$root"
variants='[]'
for pair in iosarm64:ios_arm64 iossimulatorarm64:ios_simulator_arm64; do
  name="platform-core-${pair%%:*}"
  mkdir -p "$good/$G/$name/1.2.0"
  for ext in pom module klib; do echo x > "$good/$G/$name/1.2.0/$name-1.2.0.$ext"; done
  variants="$(jq -c --arg n "$name" --arg t "${pair##*:}" '. + [{attributes: {"org.jetbrains.kotlin.native.target": $t, "org.gradle.usage": "kotlin-api"}, "available-at": {module: $n, version: "1.2.0"}}]' <<< "$variants")"
done
jq -n --argjson v "$variants" '{variants: $v}' > "$root/platform-core-1.2.0.module"

reset_staging() { rm -rf "$kmp/build"; mkdir -p "$kmp/build"; cp -R "$good" "$kmp/build/staging-repo"; }
run_kmp() { # <prefix> <staging-check> <modules> : from the fake workspace, output in out.txt
  (cd "$kmp" && ARTIFACT_PREFIX="$1" STAGING_CHECK="$2" MODULES="$3" STAGING_DIR=build/staging-repo bash "$scripts/check_kmp.sh") > "$tmp/out.txt" 2>&1
}
all='[":platform:core",":platform:ui",":bom"]'

reset_staging
run_kmp platform- '' "$all" || fail "complete artifacts: $(cat "$tmp/out.txt")"
grep -qx 'KMP modules with complete iOS artifacts: 1' "$tmp/out.txt" || fail "count: $(cat "$tmp/out.txt")"
run_kmp platform- own.sh "$all" || fail "prefix with staging-check: $(cat "$tmp/out.txt")"
grep -qx 'KMP modules with complete iOS artifacts: 1' "$tmp/out.txt" || fail "count with staging-check: $(cat "$tmp/out.txt")"
ok "kmp check: complete artifacts pass"

reset_staging
rm -r "$kmp/build/staging-repo/$G/platform-core-iosarm64"
run_kmp platform- '' "$all" && fail "missing iosarm64 should fail"
for ext in pom module klib; do
  grep -qF "missing platform-core-iosarm64-1.2.0.$ext" "$tmp/out.txt" || fail "iosarm64 $ext: $(cat "$tmp/out.txt")"
done
run_kmp platform- own.sh "$all" && fail "a prefix must check even with staging-check"
ok "kmp check: missing iosarm64 fails"

reset_staging
rm "$kmp/build/staging-repo/$G/platform-core-iossimulatorarm64/1.2.0/platform-core-iossimulatorarm64-1.2.0.klib"
run_kmp platform- '' "$all" && fail "missing klib should fail"
grep -qF 'missing platform-core-iossimulatorarm64-1.2.0.klib' "$tmp/out.txt" || fail "klib: $(cat "$tmp/out.txt")"
ok "kmp check: missing iossimulatorarm64 klib fails"

reset_staging
jq '.variants |= map(select(.attributes["org.jetbrains.kotlin.native.target"] != "ios_arm64"))' \
  "$good/$G/platform-core/1.2.0/platform-core-1.2.0.module" > "$kmp/build/staging-repo/$G/platform-core/1.2.0/platform-core-1.2.0.module"
run_kmp platform- '' "$all" && fail "unlisted variant should fail"
grep -qF 'does not list the ios_arm64 variant of platform-core-iosarm64' "$tmp/out.txt" || fail "variant: $(cat "$tmp/out.txt")"
ok "kmp check: variant not listed in the root .module fails"

reset_staging
run_kmp '' '' "$all" && fail "empty prefix with a KMP module should fail"
grep -qF '::error:::platform:core is a Kotlin Multiplatform module: set the artifact-prefix input' "$tmp/out.txt" || fail "prefix message: $(cat "$tmp/out.txt")"
grep -q 'complete iOS artifacts' "$tmp/out.txt" && fail "must not report success"
run_kmp commons- '' "$all" && fail "wrong prefix should fail"
ok "kmp check: empty or wrong prefix with a KMP module fails"

run_kmp '' '' '[":platform:ui",":bom"]' || fail "no KMP module, no prefix: $(cat "$tmp/out.txt")"
grep -qx 'KMP modules with complete iOS artifacts: 0' "$tmp/out.txt" || fail "zero count: $(cat "$tmp/out.txt")"
run_kmp platform- '' '[":platform:ui",":bom"]' || fail "no KMP module with prefix: $(cat "$tmp/out.txt")"
ok "kmp check: no KMP module passes without a prefix"

rm -rf "$kmp/build"   # even with nothing complete staged, the old caller's script decides
run_kmp '' .github/scripts/check_kmp_publication.sh "$all" || fail "old caller must not fail: $(cat "$tmp/out.txt")"
grep -q 'left to staging-check' "$tmp/out.txt" || fail "compat message: $(cat "$tmp/out.txt")"
ok "kmp check: staging-check without prefix leaves the check to the caller (backward compatible)"

echo "All $pass test groups passed"
