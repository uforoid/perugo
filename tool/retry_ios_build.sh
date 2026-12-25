#!/usr/bin/env bash
# Retry the iOS workflow until a macOS runner actually picks the job up.
#
# Background: GitHub's hosted macOS pool has been short of machines since
# November 2026 (actions/runner-images#15291). Jobs that never get a runner are
# cancelled ~15 minutes after queueing, with zero steps executed. Nothing in our
# workflow can add capacity, so the only lever is to re-dispatch — gently.
#
# Polling notes (learned the hard way): `gh run watch` hits the API every 3 s and
# burns the quota into a 403 secondary rate limit; and an empty conclusion means
# "could not read it", NOT "the build failed". So: one call every ${POLL}s, and an
# unreadable answer is retried instead of ending the loop.
set -u
cd /root/perudo || exit 1
BRANCH="${1:-ci/intel-macos-runner}"
MAX_ATTEMPTS="${2:-8}"
POLL="${3:-60}"

# One API call: "status|conclusion|steps"
state() {
  gh run view "$1" --json status,conclusion,jobs \
     --jq '"\(.status)|\(.conclusion // "-")|\([.jobs[0].steps[]?] | length)"' 2>/dev/null
}

ATTEMPT=0
while [ "$ATTEMPT" -lt "$MAX_ATTEMPTS" ]; do
  ATTEMPT=$((ATTEMPT + 1))
  echo "=== attempt $ATTEMPT/$MAX_ATTEMPTS on $BRANCH"
  if ! gh workflow run ios-build.yml --ref "$BRANCH" >/dev/null 2>&1; then
    echo "dispatch refused (rate limit?) — waiting 5 min"
    sleep 300
    continue
  fi
  sleep 20
  RUN=$(gh run list --workflow=ios-build.yml --branch "$BRANCH" --limit 1 \
        --json databaseId --jq '.[0].databaseId' 2>/dev/null)
  if [ -z "${RUN:-}" ]; then
    echo "could not read the new run id — waiting 5 min"
    sleep 300
    continue
  fi
  echo "watching run $RUN (polling every ${POLL}s)"

  STATUS=""; CONCLUSION="-"; STEPS="?"
  while true; do
    sleep "$POLL"
    S=$(state "$RUN")
    if [ -z "$S" ]; then
      echo "  (API unreadable — probably rate limited; still waiting)"
      sleep 120
      continue
    fi
    STATUS="${S%%|*}"
    REST="${S#*|}"
    CONCLUSION="${REST%%|*}"
    STEPS="${REST##*|}"
    echo "  $(date -u +%H:%M:%SZ) status=$STATUS conclusion=$CONCLUSION steps=$STEPS"
    [ "$STATUS" = "completed" ] && break
  done

  if [ "$CONCLUSION" = "success" ]; then
    echo "SUCCESS run=$RUN"
    exit 0
  fi
  if [ "${STEPS:-0}" != "0" ]; then
    echo "REAL FAILURE in run $RUN ($STEPS steps executed) — not retrying blindly"
    gh run view "$RUN" --log-failed 2>&1 | tail -40
    exit 2
  fi
  echo "no runner was ever assigned (0 steps) — dispatching again"
  sleep 60
done
echo "GAVE UP after $ATTEMPT attempts: GitHub had no macOS runner"
exit 3
