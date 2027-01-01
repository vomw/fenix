#!/usr/bin/env bash

set -euo pipefail

label=${1:?missing command label}
shift
log_file="$RUNNER_TEMP/${label}.log"

"$@" >"$log_file" 2>&1 &
command_pid=$!

while kill -0 "$command_pid" 2>/dev/null; do
  sleep 60
  if kill -0 "$command_pid" 2>/dev/null; then
    echo "$label is still running: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  fi
done

if wait "$command_pid"; then
  echo "$label completed successfully"
else
  status=$?
  echo "$label failed with exit code $status" >&2
  summary="$(grep -E 'fatal error:|error:|FAILED:|BUILD FAILED|Execution failed|gmake.*\*\*\*|make: \*\*\*|Caused by:' "$log_file" | tail -n 80 || true)"
  if [[ -n "$summary" ]]; then
    printf '%s\n' "$summary" >&2
  else
    tail -n 20 "$log_file" >&2
  fi
  exit "$status"
fi
