#!/usr/bin/env bash
# Bumps the version file of each module and commits one by one.
#
# Env:
#   INPUT_VERSION
#   INPUT_MODULES
#   INPUT_CREATE_TAG
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

# shellcheck disable=SC2016,SC2018,SC2019
set -euo pipefail

: "${INPUT_VERSION?INPUT_VERSION is required}"
: "${INPUT_MODULES?INPUT_MODULES is required}"
: "${INPUT_CREATE_TAG?INPUT_CREATE_TAG is required}"

case "$INPUT_VERSION" in
  patch|minor|major) ;;
  *) echo "version must be patch|minor|major"; exit 1 ;;
esac
task="increase$(tr 'a-z' 'A-Z' <<< "$INPUT_VERSION" | cut -c1)$(cut -c2- <<< "$INPUT_VERSION")Version"

# Resolve the version file of a module exactly as the android-versioning
# plugin does: `versioning { filePath = ... }` of the module build file, default
# ./version.properties relative to the module dir; "$rootDir/..." is the repo root.
# Prints the path, or returns 1 when it cannot be resolved safely (Gradle fallback).
resolve_version_file() {
  local module="$1" dir bf line value file
  dir="${module#:}"; dir="${dir//://}"; dir="${dir:-.}"
  [[ -d "$dir" ]] || return 1
  bf=""
  [[ -f "$dir/build.gradle.kts" ]] && bf="$dir/build.gradle.kts"
  [[ -z "$bf" && -f "$dir/build.gradle" ]] && bf="$dir/build.gradle"
  line=""
  [[ -n "$bf" ]] && line=$(grep -E '^[[:space:]]*filePath[[:space:]]*=' "$bf" | head -n 1 || true)
  if [[ -z "$line" ]]; then
    file="$dir/version.properties"
  else
    value=$(sed -E 's/^[[:space:]]*filePath[[:space:]]*=[[:space:]]*"([^"]*)".*$/\1/' <<< "$line")
    [[ "$value" != "$line" ]] || return 1
    case "$value" in
      '$rootDir/'*) file="./${value#'$rootDir/'}" ;;
      '${rootDir}/'*) file="./${value#'${rootDir}/'}" ;;
      *'$'*|/*|'') return 1 ;;
      *) file="$dir/$value" ;;
    esac
  fi
  [[ -f "$file" ]] || return 1
  printf '%s\n' "$file"
}

# Read KEY from a properties file (0 when absent). Fails when not a number.
prop() {
  local v
  v=$(sed -n "s/^$2=//p" "$1" | tr -d '[:space:]' | tail -n 1)
  v="${v:-0}"
  [[ "$v" =~ ^[0-9]+$ ]] || return 1
  echo "$v"
}

# Same semantics as the Gradle tasks: patch -> PATCH+1, DEV=0;
# minor -> MINOR+1, PATCH=0, DEV=0; major -> MAJOR+1, MINOR=0, PATCH=0, DEV=0.
# Rewrites the 4 keys in place and refreshes the leading date comment.
bump_file() {
  local f="$1" type="$2" major minor patch tmp
  major=$(prop "$f" MAJOR) && minor=$(prop "$f" MINOR) && patch=$(prop "$f" PATCH) || return 1
  prop "$f" DEV > /dev/null || return 1
  major=$((10#$major)); minor=$((10#$minor)); patch=$((10#$patch))
  case "$type" in
    patch) patch=$((patch + 1)) ;;
    minor) minor=$((minor + 1)); patch=0 ;;
    major) major=$((major + 1)); minor=0; patch=0 ;;
  esac
  tmp=$(mktemp)
  {
    # java.util.Properties.store header: Date.toString() in the runner timezone (UTC)
    echo "#$(date -u '+%a %b %d %H:%M:%S UTC %Y')"
    grep -vE '^(#|MAJOR=|MINOR=|PATCH=|DEV=)' "$f" || true
    printf 'MAJOR=%s\nDEV=0\nMINOR=%s\nPATCH=%s\n' "$major" "$minor" "$patch"
  } > "$tmp"
  cat "$tmp" > "$f"
  rm -f "$tmp"
}

rm -f "$RUNNER_TEMP/bump_tags.tsv"
committed=false
bump_type="$INPUT_VERSION"
versions_json="[]"
new_version=""
modules_json="$INPUT_MODULES"

if [[ -z "$modules_json" || "$modules_json" == "[]" ]]; then
  echo "No modules received"
else

  mapfile -t modules < <(echo "$modules_json" | jq -r '.[]')

  for module in "${modules[@]}"; do

    echo "::group::Bump $module"

    version_file=""
    if version_file=$(resolve_version_file "$module") \
      && from="$(prop "$version_file" MAJOR).$(prop "$version_file" MINOR).$(prop "$version_file" PATCH)" \
      && bump_file "$version_file" "$bump_type"; then
      version="$(prop "$version_file" MAJOR).$(prop "$version_file" MINOR).$(prop "$version_file" PATCH)"
    else
      version_file=""
      echo "::warning::Could not bump $module from its version file; falling back to Gradle (needs the setup action)"
      from=$(./gradlew -q "$module:getVersion" | tail -n 1)
      ./gradlew "$module:$task" --no-configuration-cache
      version=$(./gradlew -q "$module:getVersion" | tail -n 1)
    fi

    if git diff --quiet; then
      echo "No changes detected for $module"
      echo "::endgroup::"
      continue
    fi

    if [[ -n "$version_file" ]]; then
      git add -- "$version_file"
    else
      git add .
    fi
    git commit -m "Bump $module version to $version [skip ci]"

    # Tags are created in the push step, after the final rebase, so they
    # always point at the commit that actually lands on the branch.
    if [[ "$INPUT_CREATE_TAG" == "true" ]]; then
      if [[ ! "$version" =~ ^[0-9A-Za-z._-]+$ ]]; then
        echo "::error::Unexpected version string for tag: $version"
        exit 1
      fi
      printf '%s\t%s\n' "$version" "Bump $module version to $version [skip ci]" >> "$RUNNER_TEMP/bump_tags.tsv"
    fi

    committed=true

    versions_json=$(jq -c --arg m "$module" --arg f "$from" --arg t "$version" \
      '. + [{module: $m, from: $f, to: $t}]' <<< "$versions_json")
    new_version="$version"

    echo "::endgroup::"
    echo "::notice title=Version bump::$module $from → $version ($bump_type)"

  done

fi

if [[ "$versions_json" != "[]" ]]; then
  {
    echo "## 🔖 Version bump"
    echo ""
    echo "| Module | From | To | Bump type |"
    echo "|---|---|---|---|"
    jq -r --arg type "$bump_type" '.[] | "| `\(.module)` | `\(.from)` | `\(.to)` | \($type) |"' <<< "$versions_json"
    echo ""
  } >> "$GITHUB_STEP_SUMMARY"
fi

{
  echo "committed=$committed"
  echo "versions=$versions_json"
  echo "new-version=$new_version"
} >> "$GITHUB_OUTPUT"
