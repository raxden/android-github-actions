#!/usr/bin/env bash
# Publishes the aggregation to the Central Portal and writes the summary.
#
# Env:
#   CENTRAL_PORTAL_USERNAME
#   CENTRAL_PORTAL_PASSWORD
#   SIGNING_KEY
#   SIGNING_KEY_ID
#   SIGNING_PASSWORD
#   INPUT_MODULES
#   INPUT_GRADLE_ARGS
#   INPUT_PUBLISHING_TYPE
#   INPUT_VALIDATION_TIMEOUT
#   INPUT_PUBLISHING_TIMEOUT
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${CENTRAL_PORTAL_USERNAME?CENTRAL_PORTAL_USERNAME is required}"
: "${CENTRAL_PORTAL_PASSWORD?CENTRAL_PORTAL_PASSWORD is required}"
: "${SIGNING_KEY?SIGNING_KEY is required}"
: "${SIGNING_KEY_ID?SIGNING_KEY_ID is required}"
: "${SIGNING_PASSWORD?SIGNING_PASSWORD is required}"
: "${INPUT_MODULES?INPUT_MODULES is required}"
: "${INPUT_GRADLE_ARGS?INPUT_GRADLE_ARGS is required}"
: "${INPUT_PUBLISHING_TYPE?INPUT_PUBLISHING_TYPE is required}"
: "${INPUT_VALIDATION_TIMEOUT?INPUT_VALIDATION_TIMEOUT is required}"
: "${INPUT_PUBLISHING_TIMEOUT?INPUT_PUBLISHING_TIMEOUT is required}"

if [[ -z "${NMCP_PROJECTS:-}" ]]; then
  echo "Nothing to publish"
  exit 0
fi

gradleArgs="$INPUT_GRADLE_ARGS"
publishingType="$INPUT_PUBLISHING_TYPE"
log="$RUNNER_TEMP/publish-aggregation.log"

# Gradle waits (NMCP) until the deployment is VALIDATED (USER_MANAGED) or
# PUBLISHED (AUTOMATIC). It fails on FAILED or timeout; pipefail propagates it.
echo "::group::./gradlew publishAggregationToCentralPortal"
# shellcheck disable=SC2086
./gradlew publishAggregationToCentralPortal \
  -PnmcpProjects="$NMCP_PROJECTS" \
  -PpublishingType="$publishingType" \
  -PvalidationTimeoutMinutes="$INPUT_VALIDATION_TIMEOUT" \
  -PpublishingTimeoutMinutes="$INPUT_PUBLISHING_TIMEOUT" \
  $gradleArgs 2>&1 | tee "$log"
echo "::endgroup::"

deploymentId=$(sed -n "s/.*deployment bundle '\([^']*\)' uploaded.*/\1/p" "$log" | tail -n 1)

if [[ "$publishingType" == "AUTOMATIC" ]]; then
  finalState="PUBLISHED"
  if ! grep -q "Nmcp: deployment is published" "$log"; then
    echo "::error::Deployment ${deploymentId:-unknown} did not report PUBLISHED"
    exit 1
  fi
else
  finalState="VALIDATED"
fi

# Best-effort coordinates (group:module) and version per published module
rows=""
notice=""
while IFS= read -r module; do
  [[ -z "$module" ]] && continue
  version=$(./gradlew -q "$module:getVersion" --no-configuration-cache 2>/dev/null | tail -n 1 || true)
  group=$(./gradlew -q "$module:properties" --no-configuration-cache 2>/dev/null | sed -n 's/^group: //p' | head -n 1 || true)
  name="${module##*:}"
  coords="$module"
  if [[ -n "$group" ]]; then coords="$group:$name"; fi
  rows="${rows}| \`$coords\` | \`${version:--}\` |"$'\n'
  notice="${notice}${notice:+, }$coords ${version}"
done < <(echo "$INPUT_MODULES" | jq -r '.[]')

{
  if [[ "$finalState" == "PUBLISHED" ]]; then
    echo "## 🚀 Published to Maven Central"
  else
    echo "## ✅ Deployment validated (USER_MANAGED): release it manually from the Central Portal"
  fi
  echo ""
  echo "- Deployment id: \`${deploymentId:-unknown}\`"
  echo "- Final state: \`$finalState\`"
  echo "- Publishing type: \`$publishingType\`"
  echo ""
  echo "| Module | Version |"
  echo "|---|---|"
  printf '%s' "$rows"
  echo ""
  echo "<details><summary>Publish details</summary>"
  echo ""
  echo "- Gradle modules: \`$NMCP_PROJECTS\`"
  echo "</details>"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"

echo "::notice title=Maven publish::$finalState $notice ($publishingType, deployment ${deploymentId:-unknown})"
