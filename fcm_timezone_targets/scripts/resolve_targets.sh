#!/usr/bin/env bash
# Builds the FCM topic targets for the offsets inside the local-hour window.
#
# Env:
#   TOPIC_PREFIX
#   START_HOUR
#   END_HOUR
#   UTC_OFFSET
#   MAX_PER_CONDITION
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${TOPIC_PREFIX?TOPIC_PREFIX is required}"
: "${START_HOUR?START_HOUR is required}"
: "${END_HOUR?END_HOUR is required}"
: "${UTC_OFFSET?UTC_OFFSET is required}"
: "${MAX_PER_CONDITION?MAX_PER_CONDITION is required}"

if [[ ! "$TOPIC_PREFIX" =~ ^[A-Za-z0-9_.~%-]+$ ]]; then
  echo "::error::topic-prefix must match [A-Za-z0-9_.~%-]+"
  exit 1
fi

topic_for_offset() {
  local offset="$1"
  if (( offset > 0 )); then
    echo "${TOPIC_PREFIX}_utc_p${offset}"
  elif (( offset < 0 )); then
    echo "${TOPIC_PREFIX}_utc_m$((-offset))"
  else
    echo "${TOPIC_PREFIX}_utc_0"
  fi
}

TOPICS=()
if [[ -n "$UTC_OFFSET" ]]; then
  if [[ ! "$UTC_OFFSET" =~ ^[+-]?[0-9]{1,2}$ ]]; then
    echo "::error::utc-offset must be an integer between -12 and 14"
    exit 1
  fi
  DIGITS="${UTC_OFFSET#[+-]}"
  OFFSET=$((10#$DIGITS))
  if [[ "${UTC_OFFSET:0:1}" == "-" ]]; then
    OFFSET=$((-OFFSET))
  fi
  if (( OFFSET < -12 || OFFSET > 14 )); then
    echo "::error::utc-offset must be between -12 and 14"
    exit 1
  fi
  TOPICS+=("$(topic_for_offset "$OFFSET")")
  if (( OFFSET >= 0 )); then
    DESCRIPTION="forced offset UTC+${OFFSET}"
  else
    DESCRIPTION="forced offset UTC${OFFSET}"
  fi
else
  END_HOUR="${END_HOUR:-$START_HOUR}"
  if [[ ! "$START_HOUR" =~ ^[0-9]{1,2}$ || ! "$END_HOUR" =~ ^[0-9]{1,2}$ ]] \
    || (( 10#$START_HOUR > 23 || 10#$END_HOUR > 23 || 10#$START_HOUR > 10#$END_HOUR )); then
    echo "::error::start-hour and end-hour must be hours 0-23 with start-hour <= end-hour"
    exit 1
  fi
  START=$((10#$START_HOUR))
  END=$((10#$END_HOUR))
  UTC_HOUR=$((10#$(date -u +%H)))
  for OFFSET in $(seq -12 14); do
    LOCAL_HOUR=$(( (UTC_HOUR + OFFSET + 24) % 24 ))
    if (( LOCAL_HOUR >= START && LOCAL_HOUR <= END )); then
      TOPICS+=("$(topic_for_offset "$OFFSET")")
    fi
  done
  DESCRIPTION="scheduled run for UTC hour ${UTC_HOUR}, window ${START}-${END} local"
fi

if [[ ! "$MAX_PER_CONDITION" =~ ^[0-9]+$ ]] || (( 10#$MAX_PER_CONDITION < 2 )); then
  echo "::error::max-topics-per-condition must be an integer >= 2"
  exit 1
fi
MAX=$((10#$MAX_PER_CONDITION))

ENTRIES=()
for (( I = 0; I < ${#TOPICS[@]}; I += MAX )); do
  BATCH=("${TOPICS[@]:I:MAX}")
  if (( ${#BATCH[@]} == 1 )); then
    ENTRIES+=("$(jq -cn --arg v "${BATCH[0]}" '{label:$v,kind:"topic",value:$v}')")
  else
    COND=""
    for T in "${BATCH[@]}"; do
      COND+="${COND:+ || }'${T}' in topics"
    done
    ENTRIES+=("$(jq -cn --arg v "$COND" '{label:$v,kind:"condition",value:$v}')")
  fi
done

if (( ${#ENTRIES[@]} == 0 )); then
  echo "::error::No targets resolved"
  exit 1
fi

TARGETS="$(printf '%s\n' "${ENTRIES[@]}" | jq -cs '.')"
{
  echo "targets=$TARGETS"
  echo "count=${#ENTRIES[@]}"
  echo "description=$DESCRIPTION"
} >> "$GITHUB_OUTPUT"

echo "Plan: ${DESCRIPTION}"
echo "Targets: ${#ENTRIES[@]}"
{
  echo "FCM targets (${DESCRIPTION}):"
  echo
  jq -r '.[] | "- \(.kind): `\(.label)`"' <<< "$TARGETS"
} | tee -a "$GITHUB_STEP_SUMMARY"
