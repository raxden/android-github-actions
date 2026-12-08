#!/usr/bin/env bash
# Deletes the build directories of the workspace, keeping one included-build path.
#
# Env:
#   KEEP

set -euo pipefail

: "${KEEP?KEEP is required}"

keep="${KEEP#./}"
keep="${keep%/}"
args=()
if [[ -n "$keep" ]]; then
  args=(-not -path "./$keep" -not -path "./$keep/*")
fi

echo "Before:"
df -h /
find . -type d -name build -not -path '*/node_modules/*' -not -path './.git/*' \
  -not -path './.gradle/*' ${args[@]+"${args[@]}"} \
  -prune -exec rm -rf {} +
echo "After:"
df -h /
