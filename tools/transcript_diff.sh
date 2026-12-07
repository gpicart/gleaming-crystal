#!/usr/bin/env bash
# Compares a driver batch's transcripts with golden ones (phase 38, PR 1:
# the second net of docs/dev/phase38-plan.md).
#
#   tools/transcript_diff.sh --take RUN_DIR OUT_DIR   keep RUN_DIR's transcripts
#   tools/transcript_diff.sh GOLDEN_DIR RUN_DIR [-v]  compare a run with them
#
# RUN_DIR is a tools/drivers.sh result directory ($DRIVERS_OUT/<tag>, with a
# <driver>.out per driver).  A transcript is the run's `[driver]` and
# `[polished]` lines with what changes between two identical runs taken
# out: timings ("4.99 s", "(6 ms)"), the LOVE identity in paths, and the
# cache's import and conversion lines, which only the first driver of each
# lane prints.  The `[polished]` lines are compared sorted (see normalize).  GOLDEN_DIR holds
# one <driver>.txt per driver (what --take writes).
#
# Prints one line per driver (same, DIFF with the number of lines that
# differ, missing) and a total; -v prints the diffs too.  Exits 1 when any
# driver differs.  tests/golden/transcript_unstable.txt lists the drivers
# that do not repeat between two runs of the same tree with the same seed:
# they are reported, judged by pass or fail only, and do not fail the
# comparison.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UNSTABLE="$ROOT/tests/golden/transcript_unstable.txt"

normalize() {
  local lines
  lines="$(grep -aE '^\[(driver|polished)\] ' "$1" \
    | grep -avE '^\[polished\] (imported:|converted [0-9]+ tileset|cache ready:|cache present)' \
    | grep -avE '^\[driver\] checks: roundtrip' \
    | sed -E 's/[0-9]+(\.[0-9]+)? ?(s|ms|min)\b/<t>/g; s#/love/[^/ ]+/#/love/<identity>/#g' || true)"
  # The driver's lines in their order; the cart's load lines sorted, since
  # some modules log while walking a table with `pairs`, whose order is not
  # the same in two processes.
  printf '%s\n' "$lines" | grep -a '^\[driver\] ' || true
  printf '%s\n' "$lines" | grep -a '^\[polished\] ' | LC_ALL=C sort || true
}

if [ "${1:-}" = "--take" ]; then
  RUN="${2:?RUN_DIR}" OUT="${3:?OUT_DIR}"
  mkdir -p "$OUT"
  n=0
  for f in "$RUN"/*.out; do
    d="$(basename "$f" .out)"
    case "$d" in *.retry*) continue ;; esac
    normalize "$f" > "$OUT/$d.txt"; n=$((n + 1))
  done
  echo "took $n transcripts into $OUT"
  exit 0
fi

GOLD="${1:?GOLDEN_DIR}" RUN="${2:?RUN_DIR}" VERBOSE="${3:-}"
declare -A unstable=()
if [ -f "$UNSTABLE" ]; then
  while read -r d _; do [ -n "$d" ] && [ "${d:0:1}" != "#" ] && unstable[$d]=1; done < "$UNSTABLE"
fi
same=0 diffs=0 missing=0 loose=0
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
for g in "$GOLD"/*.txt; do
  d="$(basename "$g" .txt)"
  if [ ! -f "$RUN/$d.out" ]; then
    echo "missing  $d"; missing=$((missing + 1)); continue
  fi
  normalize "$RUN/$d.out" > "$tmp"
  if cmp -s "$g" "$tmp"; then
    same=$((same + 1)); continue
  fi
  n="$(diff "$g" "$tmp" | grep -c '^[<>]' || true)"
  if [ -n "${unstable[$d]:-}" ]; then
    echo "unstable $d ($n lines differ; judged by pass or fail)"; loose=$((loose + 1))
  else
    echo "DIFF     $d ($n lines differ)"; diffs=$((diffs + 1))
  fi
  [ "$VERBOSE" = "-v" ] && diff "$g" "$tmp" | head -40 | sed 's/^/    /'
done
echo "transcripts: $same same, $diffs differ, $loose unstable, $missing missing"
[ "$diffs" -eq 0 ] && [ "$missing" -eq 0 ]
