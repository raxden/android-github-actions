#!/usr/bin/env bash
# Lists the Gradle modules of settings.gradle.kts as a JSON array.
#
# Env:
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

modules=$(grep -E '^[[:space:]]*include\(":' settings.gradle.kts \
  | sed -E 's|^[[:space:]]*include\("([^"]+)"\).*|\1|' \
  | jq -R . \
  | jq -s -c .)

echo "modules=$modules" >> "$GITHUB_OUTPUT"
