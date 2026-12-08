#!/usr/bin/env bash
# Validates the modules JSON and exports NMCP_PROJECTS for the next step.
#
# Env:
#   INPUT_MODULES
#   GITHUB_ENV (set by the runner)

set -euo pipefail

: "${INPUT_MODULES?INPUT_MODULES is required}"

modules="$INPUT_MODULES"

echo "$modules" | jq -e 'if type == "array" then . else error("modules must be a JSON array") end' > /dev/null

count=$(echo "$modules" | jq 'length')

if [[ "$count" -eq 0 ]]; then
  echo "Nothing to publish"
  echo "NMCP_PROJECTS=" >> "$GITHUB_ENV"
  exit 0
fi

nmcpProjects=$(echo "$modules" | jq -r 'join(",")')

echo "NMCP_PROJECTS=$nmcpProjects" >> "$GITHUB_ENV"

echo "Modules JSON: $modules"
echo "Gradle modules: $nmcpProjects"
