#!/usr/bin/env bash
# luacheck over the repository (.luacheckrc), held under a ceiling that only
# moves down (phase 38, PR 1; the audit's C8).
#
#   tools/lint.sh             count each warning code, fail if one is over
#                             its ceiling in tests/golden/lint_ceiling.txt
#   tools/lint.sh --update    write today's counts as the ceiling (refused
#                             when a count went up)
#   tools/lint.sh --list CODE print the warnings of one code (W631, W561, ...)
#
# The ceiling started at the counts of a6bbe45 with today's settings (line
# length 120, cyclomatic complexity 25).  A PR that removes warnings lowers
# the ceiling with --update in the same PR, so the count cannot creep back.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CEILING="$ROOT/tests/golden/lint_ceiling.txt"
cd "$ROOT"
command -v luacheck >/dev/null || { echo "luacheck is not installed (apt: lua-check)" >&2; exit 2; }

raw="$(luacheck . --formatter plain --codes -q 2>/dev/null || true)"
if [ "${1:-}" = "--list" ]; then
  printf '%s\n' "$raw" | grep -F "(${2:?--list CODE})" || true
  exit 0
fi
counts="$(printf '%s\n' "$raw" | grep -oE '\((W|E)[0-9]+\)' | tr -d '()' | sort | uniq -c \
  | awk '{ print $2, $1 }' || true)"
if printf '%s\n' "$raw" | grep -q '(E[0-9]*)'; then
  printf '%s\n' "$raw" | grep '(E[0-9]*)' >&2
  echo "lint: syntax errors (above)" >&2; exit 1
fi

over=0 under=0
declare -A cap=()
if [ -f "$CEILING" ]; then
  while read -r code n; do
    [ -n "$code" ] && [ "${code:0:1}" != "#" ] && cap[$code]=$n
  done < "$CEILING"
fi
while read -r code n; do
  [ -n "$code" ] || continue
  c="${cap[$code]:-0}"
  if [ "$n" -gt "$c" ]; then
    echo "lint: $code $n, over its ceiling $c"; over=1
    printf '%s\n' "$raw" | grep -F "($code)" | head -20 | sed 's/^/  /' || true
  elif [ "$n" -lt "$c" ]; then under=1
  fi
done <<< "$counts"
total="$(printf '%s\n' "$counts" | awk '{ s += $2 } END { print s + 0 }')"
ceil="$(for c in "${!cap[@]}"; do echo "${cap[$c]}"; done | awk '{ s += $1 } END { print s + 0 }')"

if [ "${1:-}" = "--update" ]; then
  [ "$over" = 0 ] || [ ! -f "$CEILING" ] || { echo "lint: not updating, a count went up" >&2; exit 1; }
  { echo "# luacheck warnings by code: the ceiling tools/lint.sh holds (only down)."
    printf '%s\n' "$counts"; } > "$CEILING"
  echo "lint: ceiling written, $total warnings"
  exit 0
fi
echo "lint: $total warnings, ceiling $ceil"
[ "$under" = 1 ] && [ "$over" = 0 ] && echo "lint: below the ceiling: lower it with tools/lint.sh --update"
[ "$over" = 0 ]
