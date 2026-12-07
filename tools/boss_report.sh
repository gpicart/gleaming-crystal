#!/usr/bin/env bash
# The boss report (docs/dev/boss-sets-plan.md): every battle of the written
# boss teams (BossSets.lua) played on Hard and Ultra against tools/
# ai_audit.lua's human policy, over several seeds; then tools/boss_report.py
# prints, per battle, the AI's wins, the player's Pokemon knocked out, each
# set move's uses against its chances (the dead slots, under 3%), the moves
# that failed and the switches.  Not part of tools/drivers.sh.
#
#   tools/boss_report.sh [--waves johto_leaders,elm] [--ids FALKNER1,...]
#                        [--diff hard,ultra] [--seeds 5] [--out DIR]
#                        [--base DIR] [--page FILE.html] [--report-only DIR]
#                        [--probe FILE.lua] [--sets FILE.json]
#
# --waves   the waves whose battles are played (default: every written team)
# --ids     the trainer ids instead (any boss, written or not: a "before" run)
# --diff    the DIFFICULTY list (default hard,ultra)
# --seeds   how many seeds, 1..N (default 5)
# --out     where the TSVs go (default /tmp/boss_report): seedN.tsv, teams.tsv
#           (the teams as they reach battle) and sets.json (the written teams)
# --base    an earlier run's DIR (on the commit before): every number reads
#           before -> after, and the page shows the old team beside the new
# --page    write the review page (HTML) of the run
# --report-only  skip the run, report DIR
# --sets    the written teams' JSON of another checkout (a run's sets.json)
#           instead of this one's: a "before" run on the commit before the
#           teams were written plays the same battles at the same badges
# --probe   a Lua file of test teams (tools/boss_tactics.lua): the tactics
#           list is measured on them instead of the game's bosses
#
# The badges of each battle are its team's (`badges`, the fewest the player
# has there), not ai_audit's guess from the top level.  POLISHED_ROM and
# CRYSTAL_ROM as tools/cart_run.sh reads them.  About 15 s a seed for the
# pilot's 12 battles.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WAVES="" IDS="" DIFF=hard,ultra SEEDS=5 OUT=/tmp/boss_report BASE="" PAGE="" RUN=1 PROBE="" SETS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --waves) WAVES="$2"; shift 2 ;;
    --ids) IDS="$2"; shift 2 ;;
    --diff) DIFF="$2"; shift 2 ;;
    --seeds) SEEDS="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --base) BASE="$2"; shift 2 ;;
    --page) PAGE="$2"; shift 2 ;;
    --report-only) OUT="$2"; RUN=0; shift 2 ;;
    --probe) PROBE="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
    --sets) SETS="$2"; shift 2 ;;
    -h|--help) sed -n 2,30p "$0"; exit 0 ;;
    *) echo "boss_report: unknown option $1" >&2; exit 2 ;;
  esac
done
if [ "$RUN" = 1 ]; then
  mkdir -p "$OUT"
  if [ -n "$SETS" ]; then
    [ "$(cd "$(dirname "$SETS")" && pwd)/$(basename "$SETS")" = "$(cd "$OUT" && pwd)/sets.json" ] || cp "$SETS" "$OUT/sets.json"
  else
    (cd "$ROOT" && luajit tools/boss_sets_dump.lua "$WAVES") > "$OUT/sets.json"
  fi
  # The battles and their badges: the written teams', or --ids at the
  # badges of a written team of the same id when there is one.
  read -r ids badges < <(python3 - "$OUT/sets.json" "$IDS" <<'EOF'
import json, sys
sets = json.load(open(sys.argv[1]))
want = [x for x in sys.argv[2].split(",") if x]
by = {t["id"]: t["badges"] for t in sets}
ids = want or sorted(by)
print(",".join(ids), ",".join("%s=%d" % (i, by[i]) for i in ids if i in by))
EOF
  )
  log="$(mktemp)"
  for seed in $(seq 1 "$SEEDS"); do
    teams=""
    [ "$seed" = 1 ] && teams="$OUT/teams.tsv"
    AUDIT_OUT="$OUT/seed$seed.tsv" AUDIT_DIFF="$DIFF" AUDIT_POLICY=human AUDIT_IDS="$ids" AUDIT_BADGES="$badges" \
      AUDIT_TEAMS="$teams" AUDIT_PROBE="$PROBE" DRIVER_SEED="$seed" SHOT_DIR="${SHOT_DIR:-/tmp/boss_report_shots}" \
      CART_NO_BUILD="$([ "$seed" = 1 ] && echo 0 || echo 1)" \
      "$ROOT/tools/cart_run.sh" "$ROOT/tools/ai_audit.lua" >"$log" 2>&1 || true
    if ! grep -q "driver\] PASS" "$log"; then tail -20 "$log"; rm -f "$log"; exit 1; fi
    grep -E "driver\] (PASS|ERROR)" "$log" | sed "s/^/seed $seed: /"
  done
  rm -f "$log"
fi
args=("$OUT")
[ -n "$BASE" ] && args+=(--base "$BASE")
[ -n "$PAGE" ] && args+=(--page "$PAGE")
[ -n "$PROBE" ] && args+=(--tactics)
python3 "$ROOT/tools/boss_report.py" "${args[@]}"
