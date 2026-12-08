#!/usr/bin/env bash
# Selects the modules to report from the input override or the changed files.
#
# Env:
#   INPUT_MODULES
#   ALL_MODULES
#   ANY_CHANGED
#   CHANGED_FILES
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${INPUT_MODULES?INPUT_MODULES is required}"
: "${ALL_MODULES?ALL_MODULES is required}"
: "${ANY_CHANGED?ANY_CHANGED is required}"
: "${CHANGED_FILES?CHANGED_FILES is required}"

if [[ -n "$INPUT_MODULES" ]]; then
  if [[ "$INPUT_MODULES" == "all" ]]; then
    modules="$ALL_MODULES"
  else
    modules="$INPUT_MODULES"
    echo "$modules" | jq empty
  fi
else
  if [[ "$ANY_CHANGED" != "true" ]]; then
    modules="[]"
  else
    module_list=()
    while IFS= read -r module; do
      module_list+=("$module")
    done < <(echo "$ALL_MODULES" | jq -r '.[]')

    modules=$(printf '%s\n' "$CHANGED_FILES" | while IFS= read -r file; do
      [[ -z "$file" ]] && continue
      for module in "${module_list[@]}"; do
        path="${module#:}"
        path="${path//://}"

        if [[ "$file" == "$path/"* ]]; then
          echo "$module"
        fi
      done
    done | sort -u | jq -R . | jq -s -c .)
  fi
fi

hasModules=$(echo "$modules" | jq 'length > 0')

echo "Modules JSON: $modules"
echo "value=$modules" >> "$GITHUB_OUTPUT"
echo "hasModules=$hasModules" >> "$GITHUB_OUTPUT"
