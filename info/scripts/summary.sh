#!/usr/bin/env bash
# Writes the workflow details table to the job summary.
#
# Env:
#   REPOSITORY
#   RUN_ID
#   ACTOR
#   EVENT_NAME
#   EVENT_ACTION
#   REF_NAME
#   BASE_REF
#   HEAD_REF
#   SHA
#   RUN_NUMBER
#   RUN_ATTEMPT
#   OS_NAME
#   ARCH_NAME
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${REPOSITORY?REPOSITORY is required}"
: "${RUN_ID?RUN_ID is required}"
: "${ACTOR?ACTOR is required}"
: "${EVENT_NAME?EVENT_NAME is required}"
: "${EVENT_ACTION?EVENT_ACTION is required}"
: "${REF_NAME?REF_NAME is required}"
: "${BASE_REF?BASE_REF is required}"
: "${HEAD_REF?HEAD_REF is required}"
: "${SHA?SHA is required}"
: "${RUN_NUMBER?RUN_NUMBER is required}"
: "${RUN_ATTEMPT?RUN_ATTEMPT is required}"
: "${OS_NAME?OS_NAME is required}"
: "${ARCH_NAME?ARCH_NAME is required}"

RUN_URL="https://github.com/${REPOSITORY}/actions/runs/${RUN_ID}"
REPO_URL="https://github.com/${REPOSITORY}"
ACTOR_URL="https://github.com/${ACTOR}"

{
  echo "## 🧭 Workflow"
  echo ""
  echo "| Item | Value |"
  echo "|---|---|"
  echo "| Event | \`${EVENT_NAME}\` |"
  echo "| Action | \`${EVENT_ACTION}\` |"
  echo "| Repository | [\`${REPOSITORY}\`](${REPO_URL}) |"
  echo "| Ref | \`${REF_NAME}\` |"
  echo "| Base ref | \`${BASE_REF}\` |"
  echo "| Head ref | \`${HEAD_REF}\` |"
  echo "| SHA | \`${SHA}\` |"
  echo "| Run | [#${RUN_NUMBER}](${RUN_URL}) (attempt \`${RUN_ATTEMPT}\`) |"
  echo "| Actor | [\`${ACTOR}\`](${ACTOR_URL}) |"
  echo "| Runner | \`${OS_NAME} / ${ARCH_NAME}\` |"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
