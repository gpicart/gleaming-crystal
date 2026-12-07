#!/usr/bin/env bash
# The battle AI report (docs/dev/battle-ai-audit-plan.md): plays every
# trainer of the game against a stock team on each DIFFICULTY with
# tools/ai_audit.lua, then prints tools/ai_report.py's numbers.  About a
# minute per DIFFICULTY in the cloud.  Not part of tools/drivers.sh.
#
#   tools/ai_report.sh [--diff normal,hard,ultra] [--seed N] [--variant V]
#                      [--only CLASS] [--policy attack|setup|human]
#                      [--scaling off|bosses|all] [--out FILE.tsv]
#                      [--base BEFORE.tsv] [--report-only FILE.tsv]
#
# --diff      the DIFFICULTY list (default normal,hard,ultra)
# --seed      DRIVER_SEED (default 1)
# --variant   the driver's A/B switches, ";"-separated (noflee, noswagger,
#             sleep, nodown)
# --only      a pattern on the trainer class id
# --policy    the player's policy: attack (default), setup, or human (a
#             player's team, levels, items and choices; see tools/ai_audit.lua)
# --scaling   LEVEL SCALING for the run (default: the save's, Off)
# --out       where the TSV goes (default /tmp/ai_report.tsv)
# --base      a TSV from an earlier run: every number reads before -> after
# --report-only  skip the run, report FILE.tsv
#
# POLISHED_ROM and CRYSTAL_ROM as tools/cart_run.sh reads them.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIFF=normal,hard,ultra SEED=1 VARIANT="" ONLY="" POLICY=attack SCALING="" OUT=/tmp/ai_report.tsv BASE="" RUN=1
while [ $# -gt 0 ]; do
  case "$1" in
    --diff) DIFF="$2"; shift 2 ;;
    --seed) SEED="$2"; shift 2 ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --only) ONLY="$2"; shift 2 ;;
    --policy) POLICY="$2"; shift 2 ;;
    --scaling) SCALING="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --base) BASE="$2"; shift 2 ;;
    --report-only) OUT="$2"; RUN=0; shift 2 ;;
    -h|--help) sed -n 2,25p "$0"; exit 0 ;;
    *) echo "ai_report: unknown option $1" >&2; exit 2 ;;
  esac
done
if [ "$RUN" = 1 ]; then
  log="$(mktemp)"
  AUDIT_OUT="$OUT" AUDIT_DIFF="$DIFF" AUDIT_VARIANT="$VARIANT" AUDIT_ONLY="$ONLY" AUDIT_POLICY="$POLICY" AUDIT_SCALING="$SCALING" \
    DRIVER_SEED="$SEED" SHOT_DIR="${SHOT_DIR:-/tmp/ai_report}" \
    "$ROOT/tools/cart_run.sh" "$ROOT/tools/ai_audit.lua" >"$log" 2>&1 || true
  grep -E "driver\] (PASS|FAIL|ERROR|human team)" "$log" || { tail -20 "$log"; rm -f "$log"; exit 1; }
  if ! grep -q "driver\] PASS" "$log"; then rm -f "$log"; exit 1; fi
  rm -f "$log"
fi
args=("$OUT")
[ -n "$BASE" ] && args+=(--base "$BASE")
python3 "$ROOT/tools/ai_report.py" "${args[@]}"
