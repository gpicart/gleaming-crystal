#!/usr/bin/env bash
# The cart's patch chain (tools/patch_chain.lua), written and compared.
#
#   tools/patch_chain.sh                 write it and diff it with the golden
#   tools/patch_chain.sh --update        write it over the golden
#   tools/patch_chain.sh --out FILE      write it to FILE only
#   tools/patch_chain.sh --index         also write docs/dev/seams-index.md
#                                        from the cart's Patch registry
#
# The golden is tests/golden/patch_chain.txt.  Phase 38's refactor PRs
# (docs/dev/phase38-plan.md) merge only with no difference, or with
# each difference named in the PR.  A static count of the engine symbols
# the cart writes (tools/upstream_diff.py's reading) follows as a
# cross-check: a symbol written in the source and missing from the chain
# is patched later than load, or not at all on this path.
#
# Environment: POLISHED_ROM and CRYSTAL_ROM as tools/cart_run.sh;
# CART_IDENTITY (default patch-chain).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GOLDEN="$ROOT/tests/golden/patch_chain.txt"
MODE=diff OUT=""
case "${1:-}" in
  --update) MODE=update ;;
  --out) MODE=out; OUT="${2:?--out FILE}" ;;
  --index) export SEAMS_INDEX_OUT="$ROOT/docs/dev/seams-index.md" ;;
  "") ;;
  *) sed -n '2,17p' "$0"; exit 2 ;;
esac
[ -n "$OUT" ] || OUT="$(mktemp)"
CART_IDENTITY="${CART_IDENTITY:-patch-chain}" PATCH_CHAIN_OUT="$OUT" \
  SHOT_DIR="${SHOT_DIR:-/tmp/patch-chain}" \
  "$ROOT/tools/cart_run.sh" "$ROOT/tools/patch_chain.lua" > "$OUT.log" 2>&1 \
  || { tail -20 "$OUT.log"; echo "patch chain: the run failed (log $OUT.log)" >&2; exit 1; }
grep -q "^\[driver\] PASS" "$OUT.log" || { tail -20 "$OUT.log"; exit 1; }
if [ -s "$OUT.unrecorded" ]; then
  echo "patch chain: $(wc -l < "$OUT.unrecorded") engine symbols changed without Patch:"
  sed 's/^/  /' "$OUT.unrecorded"
fi
echo "patch chain: $(wc -l < "$OUT") symbols, $(grep -c ' (?)$' "$OUT" || true) guessed, $(grep -c ' (replaces)$' "$OUT" || true) replaced"

python3 -c '
import os, sys
sys.path.insert(0, os.path.join(sys.argv[1], "tools"))
import upstream_diff as u
static = {m + "." + n for (m, n), v in u.cart_symbols().items() if v["written"]}
seen = set()
for line in open(sys.argv[2]):
    sym = line.split(" = ")[0]
    seen.add(sym)
    parts = sym.split(".")
    seen.add(".".join(parts[:-2] + parts[-1:]))
late = sorted(s for s in static if s not in seen)
print("static: %d engine symbols written in the source, %d not in the chain at load" % (len(static), len(late)))
for s in late:
    print("  late or unused: " + s)
' "$ROOT" "$OUT"

case "$MODE" in
  update) cp "$OUT" "$GOLDEN"; echo "golden updated: $GOLDEN" ;;
  out) echo "written: $OUT" ;;
  diff)
    if diff -u "$GOLDEN" "$OUT"; then echo "patch chain: unchanged"
    else echo "patch chain: CHANGED (above)"; exit 1; fi ;;
esac
