#!/usr/bin/env bash
# Reads the version and versionCode of a Gradle module from its version file (Gradle as fallback).
#
# Env:
#   MODULE
#   GITHUB_OUTPUT (set by the runner)

# shellcheck disable=SC2016
set -euo pipefail

: "${MODULE?MODULE is required}"

module="$MODULE"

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

version=""
version_code=""
if file=$(resolve_version_file "$module") \
  && major=$(prop "$file" MAJOR) && minor=$(prop "$file" MINOR) \
  && patch=$(prop "$file" PATCH) && dev=$(prop "$file" DEV); then
  # versionName = MAJOR.MINOR.PATCH (DEV only affects the versionCode)
  version="$((10#$major)).$((10#$minor)).$((10#$patch))"
  version_code=$(( 10#$major * 1000000 + 10#$minor * 10000 + 10#$patch * 100 + 10#$dev ))
else
  echo "::warning::Could not read the version file of $module; falling back to Gradle (needs the setup action)"
  version=$(./gradlew -q "${module}:getVersion" | tail -n 1)
  if [[ "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    dev=0
    if [[ -f version.properties ]]; then
      dev=$(sed -n 's/^DEV=//p' version.properties | tr -d '[:space:]' | head -n 1)
      dev="${dev:-0}"
    fi
    version_code=$(( 10#${BASH_REMATCH[1]} * 1000000 + 10#${BASH_REMATCH[2]} * 10000 + 10#${BASH_REMATCH[3]} * 100 + 10#$dev ))
  fi
fi

if [[ -z "$version" ]]; then
  echo "Error: Could not get version for module $module"
  exit 1
fi

echo "Module $module version: $version (code: ${version_code:-n/a})"
echo "version=$version" >> "$GITHUB_OUTPUT"
echo "version-code=$version_code" >> "$GITHUB_OUTPUT"
