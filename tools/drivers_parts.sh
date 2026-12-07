#!/usr/bin/env bash
# The driver batch in N shares, one after the other, into one results.txt
# (tools/drivers.sh --part): for a batch that must fit time-limited runs.
#
#   tools/drivers_parts.sh N [drivers.sh options ...]
#
# Each share is its own drivers.sh run with the same --tag; the last one
# prints the whole list and its exit status is the batch's.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
N="${1:?usage: tools/drivers_parts.sh N [drivers.sh options ...]}"; shift
status=0
for ((k = 1; k <= N; k++)); do
  "$ROOT/tools/drivers.sh" --part "$k/$N" "$@" || status=$?
done
exit "$status"
