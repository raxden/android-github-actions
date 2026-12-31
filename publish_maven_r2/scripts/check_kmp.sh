#!/usr/bin/env bash
# Fails when a Kotlin Multiplatform module was staged without its iOS artifacts.
# A host that cannot build iOS publishes the root module without them, with only a
# warning, and a published version never changes.
#
# A module is KMP when it has src/commonMain. Its artifact id is <ARTIFACT_PREFIX><module name>.
#
# Env:
#   MODULES          JSON array of the published Gradle module paths
#   STAGING_DIR      staging Maven repo (default: build/staging-repo)
#   ARTIFACT_PREFIX  artifact id prefix, for example "platform-". Required with a KMP module,
#                    unless STAGING_CHECK is set
#   STAGING_CHECK    the caller's staging-check script. When it is set and ARTIFACT_PREFIX is
#                    empty, that script does the check and this one does nothing

set -euo pipefail

: "${MODULES:?MODULES is required}"
STAGING_DIR="${STAGING_DIR:-build/staging-repo}"
ARTIFACT_PREFIX="${ARTIFACT_PREFIX:-}"
STAGING_CHECK="${STAGING_CHECK:-}"
group_dir="$STAGING_DIR/com/raxdenstudios"
# <artifact suffix>:<Kotlin native target>
ios_targets="iosarm64:ios_arm64 iossimulatorarm64:ios_simulator_arm64"

# Callers from before the artifact-prefix input check their KMP modules themselves.
if [[ -z "$ARTIFACT_PREFIX" && -n "$STAGING_CHECK" ]]; then
  echo "artifact-prefix is empty: the KMP check is left to staging-check ($STAGING_CHECK)"
  exit 0
fi

modules="$(jq -r 'if type == "array" then .[] else error("not an array") end' <<< "$MODULES")" || {
  echo "::error::MODULES must be a JSON array of Gradle paths"
  exit 1
}

failed=0

fail() {
  echo "::error::$1"
  failed=1
}

check_module() {
  local module="$1" artifact root version root_module entry suffix target name extension
  artifact="$ARTIFACT_PREFIX${module##*:}"
  root="$group_dir/$artifact"

  # The staging repo is built from scratch, so it holds exactly one version of each artifact.
  local versions=("$root"/*/)
  if [[ ${#versions[@]} -ne 1 || ! -d "${versions[0]}" ]]; then
    fail "$module: expected one staged version in $root (is artifact-prefix right?)"
    return
  fi
  version="$(basename "${versions[0]}")"

  root_module="$root/$version/$artifact-$version.module"
  if [[ ! -s "$root_module" ]]; then
    fail "$module: missing $root_module"
    return
  fi

  for entry in $ios_targets; do
    suffix="${entry%%:*}"
    target="${entry##*:}"
    name="$artifact-$suffix"

    for extension in pom module klib; do
      if [[ ! -s "$group_dir/$name/$version/$name-$version.$extension" ]]; then
        fail "$module: missing $name-$version.$extension"
      fi
    done

    if ! jq -e --arg target "$target" --arg name "$name" --arg version "$version" '
        any(.variants[];
          .attributes["org.jetbrains.kotlin.native.target"] == $target
          and .attributes["org.gradle.usage"] == "kotlin-api"
          and .["available-at"].module == $name
          and .["available-at"].version == $version)' "$root_module" > /dev/null; then
      fail "$module: $artifact-$version.module does not list the $target variant of $name"
    fi
  done
}

checked=0
while IFS= read -r module; do
  [[ -n "$module" ]] || continue
  dir="${module#:}"
  [[ -d "${dir//://}/src/commonMain" ]] || continue
  if [[ -z "$ARTIFACT_PREFIX" ]]; then
    fail "$module is a Kotlin Multiplatform module: set the artifact-prefix input (for example 'platform-') so its iOS artifacts can be checked"
    continue
  fi
  check_module "$module"
  checked=$((checked + 1))
done <<< "$modules"

if [[ $failed -ne 0 ]]; then
  echo "::error::KMP publication check failed. Nothing was uploaded"
  exit 1
fi
echo "KMP modules with complete iOS artifacts: $checked"
