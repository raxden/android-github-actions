#!/usr/bin/env bash
# Fake `gh` for offline tests. Records each call's args in $FAKE_GH_LOG (one line per call).
# Fails the first $FAKE_GH_FAILS calls with "gh: <message> (HTTP $FAKE_GH_STATUS)"
# (or with a plain network error when FAKE_GH_STATUS is empty), then succeeds.
set -euo pipefail
echo "$*" >> "$FAKE_GH_LOG"
calls=$(wc -l < "$FAKE_GH_LOG" | tr -d ' ')
if [[ "$calls" -le "${FAKE_GH_FAILS:-0}" ]]; then
  if [[ -n "${FAKE_GH_STATUS:-}" ]]; then
    echo "gh: ${FAKE_GH_MESSAGE:-Error} (HTTP ${FAKE_GH_STATUS})" >&2
  else
    echo 'error connecting to api.github.com' >&2
  fi
  exit 1
fi
exit 0
