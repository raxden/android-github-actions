#!/usr/bin/env bash
# Decides whether the diff touches code or only non-code paths.
#
# Env:
#   NON_CODE_PATHS
#   BASE_REF
#   EVENT_NAME
#   PUSH_BEFORE
#   HEAD_SHA
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${NON_CODE_PATHS?NON_CODE_PATHS is required}"
: "${BASE_REF?BASE_REF is required}"
: "${EVENT_NAME?EVENT_NAME is required}"
: "${PUSH_BEFORE?PUSH_BEFORE is required}"
: "${HEAD_SHA?HEAD_SHA is required}"

# ------------------------------------------------------------
# 1️⃣ Resolve the diff range (empty range => unavailable)
# ------------------------------------------------------------
range=()
if [[ -n "$BASE_REF" ]]; then
  range=("$BASE_REF" HEAD)
elif [[ "$EVENT_NAME" == "pull_request" || "$EVENT_NAME" == "pull_request_target" ]]; then
  # The checkout is the merge commit: first parent = base branch.
  range=("HEAD^1" HEAD)
elif [[ "$EVENT_NAME" == "push" ]]; then
  if [[ -n "$PUSH_BEFORE" && ! "$PUSH_BEFORE" =~ ^0+$ ]] \
    && git cat-file -e "${PUSH_BEFORE}^{commit}" 2>/dev/null; then
    range=("${PUSH_BEFORE}..${HEAD_SHA}")
  fi
fi

# ------------------------------------------------------------
# 2️⃣ Changed files (a failing git diff must not abort: fail safe)
# ------------------------------------------------------------
files=""
available=false
if [[ ${#range[@]} -gt 0 ]] && files=$(git diff --name-only "${range[@]}" 2>/dev/null); then
  available=true
else
  files=""
fi

# ------------------------------------------------------------
# 3️⃣ Classify
# ------------------------------------------------------------
patterns=()
while IFS= read -r pattern || [[ -n "$pattern" ]]; do
  pattern="${pattern%$'\r'}"
  [[ -z "${pattern//[[:space:]]/}" || "$pattern" == \#* ]] && continue
  patterns+=("$pattern")
done <<< "$NON_CODE_PATHS"

code=true
if [[ "$available" == "true" && -n "$files" ]]; then
  code=false
  while IFS= read -r file; do
    matched=false
    for pattern in "${patterns[@]}"; do
      # Unquoted pattern on purpose: glob matching ('*' also matches '/').
      # shellcheck disable=SC2053
      if [[ $file == $pattern ]]; then
        matched=true
        break
      fi
    done
    if [[ "$matched" == "false" ]]; then
      code=true
    fi
  done <<< "$files"
  list="$files"
else
  list="(empty or unavailable diff)"
fi

echo "Diff range: ${range[*]:-(none)}"
echo "Changed files:"
printf '%s\n' "$list"
echo "code=$code"

# ------------------------------------------------------------
# 4️⃣ Outputs + summary
# ------------------------------------------------------------
# Heredoc-style outputs with a random delimiter: a stray newline in any
# value can never break the GITHUB_OUTPUT file command format.
write_output() {
  local name="$1" value="$2" delim
  delim="EOF_$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
  {
    echo "${name}<<${delim}"
    printf '%s\n' "$value"
    echo "${delim}"
  } >> "$GITHUB_OUTPUT"
}

write_output code "$code"
write_output files "$files"

{
  echo "## 🔎 Code changes"
  echo ""
  echo "- Code changed: \`${code}\`"
  echo "- Diff range: \`${range[*]:-n/a}\`"
  echo ""
  echo "<details><summary>Changed files</summary>"
  echo ""
  echo '```'
  printf '%s\n' "$list"
  echo '```'
  echo ""
  echo "</details>"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
