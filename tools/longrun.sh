#!/usr/bin/env bash
# The long run (phase 31): the story drivers in order on one save, from a
# new game on, each a process of its own that resumes the save the segment
# before it left.  It runs at each phase's close and on demand, never in a
# PR's battery (tools/drivers.sh does not run it).
#
#   tools/longrun.sh [--fresh] [--from SEG] [--to SEG] [--half johto|kanto|extras]
#                    [--speed N] [--seed N] [--no-retry] [--tag NAME] [--fair]
#   tools/longrun.sh --profile NAME [--seed N] [--tag NAME]
#   tools/longrun.sh --pack [--tag NAME]
#
# --fresh       start from a new game (cherrygrove), whatever --from says;
#               with --half kanto or extras, the whole game
# --from SEG    start at SEG, from the save the last run left for it
#               (<SEG>-start.save in the run's CHECKPOINT_DIR)
# --to SEG      stop after SEG
# --profile P   (phase 32) a new game to Azalea's badge (cherrygrove, violet,
#               azalea) with one set of options: nuzlocke, randomizer,
#               hard, casual or anystarter (cart/tests/drivers/profile.lua).
#               Its own saves (checkpoints-P) and tag (profile-P); at the
#               end, each rule of the profile must have been seen
#               ("profile-seen:" lines), or the run fails.
# --half H      johto: cherrygrove to the Hall of Fame; kanto: from the Hall
#               of Fame to Red; extras (phase 32): from Red on through the
#               Orange Islands, the facilities, the house and the cup
# --pack        (phase 32) no run: a zip of the saves the last runs left at
#               the start of every segment, with a table (segment, badges,
#               party, money, map, what comes next) and where a save goes on
#               a PC, in $DRIVERS_OUT/longrun/<tag>/longrun-saves.zip
# --fair        (phase 32, on demand) after each story segment passes, each
#               of its bosses is tried once more from the segment's save with
#               the party as it stands (no level raises from the boss before
#               it on: cart/tests/drivers/balance.lua); the try saves nothing
#               and its win or loss goes in balance.md's last column
#
# Each segment runs its driver with DRIVER_CHAIN=1 (lib.lua's chain mode:
# L.start loads <segment>-start and asserts the state the driver's
# stand-ins would set; L.pass saves <next>-start), CHAIN_RESUME=1 (the four
# drivers that were already a chain), DRIVER_EXTRAS=on and
# DRIVER_ANNOUNCE=on (gpicart's rivals and Lyra's calls on, every other option
# at its default).  A segment that fails runs once more with the next seed
# from the same save; FLAKY if that passes.  The run stops at the first
# segment that fails twice: the next one has no save to start from.
#
# It runs in an instance of its own (.instances/longrun/, LOVE identity
# <base>-longrun) with its own saves ($DRIVERS_OUT/longrun/checkpoints), so
# it can run beside the battery and the two never read each other's saves.
#
# Output: $DRIVERS_OUT/longrun/<tag>/ with each segment's .out and shots,
# results.txt, and ledger.md: per segment its time, its stand-ins and
# assists (counted from the driver's "stand-in:" and "assist:" lines), its
# free checks and the game's state at its end; balance.md (phase 32): per
# boss, its top level, the level the run's real experience would give a
# party of six, and the lead's level after the assists ("balance:" lines).
#
# Environment: POLISHED_ROM and CRYSTAL_ROM as tools/cart_run.sh.
#   DRIVERS_OUT     default /tmp/gleaming-drivers
#   DRIVER_TIMEOUT  seconds per segment (default 4500)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# The segments, in story order.  The first half ends in the Hall of Fame
# (league).  The Kanto half follows the story drivers of phase 13: Cerulean
# before Saffron (the power comes back before the Magnet Train), and the
# League's rematch before Oak and Red (Oak battles only after it).
JOHTO=(cherrygrove violet azalea goldenrod ecruteak morty olivine cianwood jasmine house
  mahogany hideout radiotower icepath blackthorn victoryroad league)
KANTO=(vermilion cerulean saffron lavender celadon fuchsia cinnabar pallet rematch silver)
# The extras (phase 32): after Red, on the same save.
EXTRAS=(shamouti orangegyms rogue hall arcade tower factory cup finale prizes heist)
# Segments whose driver plays in chain mode (all of them since phase 31's
# Kanto PR).  The run stops before the first one not listed here.
READY=("${JOHTO[@]}" "${KANTO[@]}" "${EXTRAS[@]}")

FRESH=0 FROM="" TO="" HALF="" TAG=run RETRY=1 SEED="${DRIVER_SEED:-1}" PROFILE="" FAIR=0 PACK=0
while [ $# -gt 0 ]; do
  case "$1" in
    --fresh) FRESH=1 ;;
    --fair) FAIR=1 ;;
    --pack) PACK=1 ;;
    --from) FROM="$2"; shift ;;
    --to) TO="$2"; shift ;;
    --half) HALF="$2"; shift ;;
    --speed) export DRIVER_SPEED="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --no-retry) RETRY=0 ;;
    --tag) TAG="$2"; shift ;;
    --profile) PROFILE="$2"; shift ;;
    -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

ALL=("${JOHTO[@]}" "${KANTO[@]}" "${EXTRAS[@]}")
if [ -n "$PROFILE" ]; then
  case "$PROFILE" in nuzlocke|randomizer|hard|casual|anystarter) ;;
    *) echo "--profile is nuzlocke, randomizer, hard, casual or anystarter, not $PROFILE" >&2; exit 2 ;;
  esac
  ALL=(cherrygrove violet azalea) HALF="" FROM=cherrygrove TO=azalea FRESH=1
  [ "$TAG" = run ] && TAG="profile-$PROFILE"
  export DRIVER_PROFILE="$PROFILE"
fi
case "$HALF" in
  "") ;;
  johto) FROM="${FROM:-${JOHTO[0]}}"; TO="${TO:-${JOHTO[-1]}}" ;;
  kanto)
    [ ${#KANTO[@]} -gt 0 ] || { echo "the Kanto half has no segments yet" >&2; exit 2; }
    FROM="${FROM:-${KANTO[0]}}"; TO="${TO:-${KANTO[-1]}}" ;;
  extras) FROM="${FROM:-${EXTRAS[0]}}"; TO="${TO:-${EXTRAS[-1]}}" ;;
  *) echo "--half is johto, kanto or extras, not $HALF" >&2; exit 2 ;;
esac
FROM="${FROM:-${ALL[0]}}" TO="${TO:-${ALL[-1]}}"
[ "$FRESH" = 1 ] && FROM="${ALL[0]}"

index_of() {
  local i
  for i in "${!ALL[@]}"; do [ "${ALL[$i]}" = "$1" ] && { echo "$i"; return; }; done
  echo "no segment $1 (the order: ${ALL[*]})" >&2; exit 2
}
is_ready() { local s; for s in "${READY[@]}"; do [ "$s" = "$1" ] && return 0; done; return 1; }
A=$(index_of "$FROM") B=$(index_of "$TO")
[ "$A" -le "$B" ] || { echo "--from $FROM comes after --to $TO" >&2; exit 2; }

BASE="${DRIVERS_OUT:-/tmp/gleaming-drivers}/longrun"
OUT="$BASE/$TAG"
export CHECKPOINT_DIR="$BASE/checkpoints${PROFILE:+-$PROFILE}"
TIMEOUT="${DRIVER_TIMEOUT:-4500}"
mkdir -p "$OUT" "$CHECKPOINT_DIR"
: > "$OUT/results.txt"

if [ -n "${CART_IDENTITY:-}" ]; then BASE_ID="$CART_IDENTITY"
elif [ -n "${POKEPORT_TEST_CACHES:-}" ]; then BASE_ID="$(basename "$POKEPORT_TEST_CACHES")"
else BASE_ID="pokeport-test-caches"; fi
LOVE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/love"

# --pack: the saves, a table and a note, zipped; no run.
if [ "$PACK" = 1 ]; then
  STAGE="$OUT/pack" ZIP="$OUT/longrun-saves.zip"
  rm -rf "$STAGE" "$ZIP"; mkdir -p "$STAGE/saves"
  n=0
  {
    echo "# The long run's saves"
    echo
    echo "Each save is the game as the long run left it at the start of a segment"
    echo "(made by tools/longrun.sh on $(date -u +%Y-%m-%d)). The party is the run's own,"
    echo "with the levels its assists gave it: the drivers raise the lead before a boss,"
    echo "so the levels are higher than a player's would be (a Machamp near L90 before the"
    echo "League). Badges are Johto + Kanto."
    echo
    echo "| # | Save | Segment that comes next | Badges | Party | Money | Map |"
    echo "| --- | --- | --- | --- | --- | --- | --- |"
  } > "$STAGE/README.md"
  for seg in "${ALL[@]}"; do
    f="$CHECKPOINT_DIR/$seg-start.save"
    [ -f "$f" ] || continue
    n=$((n + 1))
    name=$(printf "%02d-%s.lua" "$n" "$seg")
    cp "$f" "$STAGE/saves/$name"
    what=$(grep -h "^$seg: \[driver\] PASS" "$BASE"/*/results.txt 2>/dev/null | tail -1 \
      | sed -E "s/^$seg: \[driver\] PASS (chain: )?//; s/ \([0-9]+s\)$//" || true)
    row=$(cd "$ROOT" && "${LUA:-luajit}" tools/save_row.lua "$f" 2>/dev/null || echo "?	?	?	?")
    IFS=$'\t' read -r badges party money map <<< "$row"
    echo "| $n | $name | $seg: ${what:-(no passing run recorded)} | $badges | $party | $money | $map |" >> "$STAGE/README.md"
  done
  cat >> "$STAGE/README.md" <<'NOTE'

## Where a save goes (Windows)

1. Close the game.
2. Open the game's save folder: `%APPDATA%\pokemon-love2d\saves\cart_gleaming_crystal_2\`
   (with `love.exe` instead of the packaged game: `%APPDATA%\LOVE\pokemon-love2d\...`).
   The slots are `slot1.lua`, `slot2.lua` and so on.
3. Copy the slot you want to replace somewhere safe (it is your own game).
4. Copy one of these saves over it with the slot's name (for example
   `07-morty.lua` renamed to `slot1.lua`), and delete that slot's `.bak` next
   to it, so the old one does not come back.
5. Start the game and continue from that slot.

The saves are the same text format the game writes. They were made headless
by the drivers; they were not tried on Windows before this zip was made.
NOTE
  (cd "$STAGE" && zip -qr "$ZIP" README.md saves)
  echo "packed $n saves: $ZIP"
  exit 0
fi

"$ROOT/tools/upstream.sh" --cart >/dev/null
UP="$ROOT/.instances/longrun${PROFILE:+-$PROFILE}/upstream" ID="$BASE_ID-longrun${PROFILE:+-$PROFILE}"
if [ ! -d "$UP/.git" ]; then
  mkdir -p "$(dirname "$UP")"
  cp -a "$ROOT/.upstream" "$UP"
fi
rm -rf "$UP/mods/gleaming_crystal"
cp -a "$ROOT/.upstream/mods/gleaming_crystal" "$UP/mods/gleaming_crystal"
if [ ! -d "$LOVE_DIR/$ID" ] && [ -d "$LOVE_DIR/$BASE_ID" ]; then
  cp -a "$LOVE_DIR/$BASE_ID" "$LOVE_DIR/$ID"
fi

# One run of segment $1 (next segment $2) with seed $3 into $4 (with $5,
# --fair's try of the segment's $5-th boss).  The first segment,
# cherrygrove, always starts from a new game; every other one from its save.
attempt() {
  CART_NO_BUILD=1 CART_UPSTREAM="$UP" CART_IDENTITY="$ID" SHOT_DIR="$OUT/$1" \
    DRIVER_CHAIN=1 CHAIN_RESUME=1 CHAIN_NEXT="$2" DRIVER_SEED="$3" DRIVER_FAIR="${5:-}" \
    DRIVER_EXTRAS=on DRIVER_ANNOUNCE=on \
    timeout "$TIMEOUT" "$ROOT/tools/cart_run.sh" "$ROOT/cart/tests/drivers/$1.lua" \
    > "$4" 2>&1 || true
  grep -E "^\[driver\] (PASS|FAIL)|driver error" "$4" | head -1 || true
}

# The ledger's row for a segment from its output.
ledger_row() {
  local seg="$1" out="$2" secs="$3" result="$4"
  local stands assists checks state
  stands=$(grep -c "^\[driver\] stand-in:" "$out" || true)
  assists=$(grep -c "^\[driver\] assist:" "$out" || true)
  checks=$(grep -m1 "^\[driver\] checks:" "$out" | sed 's/^\[driver\] checks: //' || true)
  state=$(grep "^\[driver\] state:" "$out" | tail -1 | sed 's/^\[driver\] state: //' || true)
  echo "| $seg | $result | ${secs}s | $stands | $assists | ${checks:--} | ${state:--} |"
}

# The balance table's rows for a segment: one a "balance:" line, with
# --fair's verdict for that boss when there is one.
balance_rows() {
  local seg="$1" out="$2" k=0 line who top natural party fair
  while IFS= read -r line; do
    k=$((k + 1))
    who=$(sed -E 's/^\[driver\] balance: (.*) top=.*/\1/' <<< "$line")
    top=$(sed -E 's/.* top=([0-9]+).*/\1/' <<< "$line")
    natural=$(sed -E 's/.* natural=([0-9]+).*/\1/' <<< "$line")
    party=$(sed -E 's/.* party=([0-9]+).*/\1/' <<< "$line")
    fair=-
    if [ -f "$OUT/$seg.fair$k.out" ]; then
      fair=$(grep -m1 "^\[driver\] fair: $k " "$OUT/$seg.fair$k.out" | sed -E "s/^\[driver\] fair: $k //" || true)
      [ -n "$fair" ] || fair="no verdict: $(grep -m1 -E '^\[driver\] FAIL|driver error' "$OUT/$seg.fair$k.out" | cut -c1-80 || true)"
    fi
    echo "| $seg | $who | $top | $natural | $party | $fair |"
  done < <(grep "^\[driver\] balance: .* top=" "$out" || true)
}

: > "$OUT/balance.rows"
{
  echo "# Long run: $FROM to $TO ($(date -u +%Y-%m-%dT%H:%MZ))"
  echo
  echo "| Segment | Result | Time | Stand-ins | Assists | Free checks | State at the end |"
  echo "| --- | --- | --- | --- | --- | --- | --- |"
} > "$OUT/ledger.md"

STATUS=0 TOTAL_START=$SECONDS
for ((i = A; i <= B; i++)); do
  seg="${ALL[$i]}" next="${ALL[$((i + 1))]:-}"
  if ! is_ready "$seg"; then
    echo "$seg: NOT READY (no chain mode yet); the run stops here" | tee -a "$OUT/results.txt"
    break
  fi
  if [ "$i" -gt 0 ] && [ ! -f "$CHECKPOINT_DIR/$seg-start.save" ]; then
    echo "$seg: NO SAVE ($CHECKPOINT_DIR/$seg-start.save): run the segments before it" | tee -a "$OUT/results.txt"
    STATUS=1; break
  fi
  start=$SECONDS
  r=$(attempt "$seg" "$next" "$SEED" "$OUT/$seg.out")
  out="$OUT/$seg.out"
  if [ "$RETRY" = 1 ] && ! [[ "$r" == "[driver] PASS"* ]]; then
    r2=$(attempt "$seg" "$next" "$((SEED + 1))" "$OUT/$seg.retry.out")
    if [[ "$r2" == "[driver] PASS"* ]]; then
      r="FLAKY: seed $SEED ${r:-NO RESULT}| seed $((SEED + 1)) $r2"
      out="$OUT/$seg.retry.out"
    fi
  fi
  secs=$((SECONDS - start))
  echo "$seg: ${r:-NO RESULT} (${secs}s)" | tee -a "$OUT/results.txt"
  short=PASS
  [[ "$r" == FLAKY* ]] && short=FLAKY
  [[ "$r" == "[driver] PASS"* || "$r" == FLAKY* ]] || short=FAIL
  ledger_row "$seg" "$out" "$secs" "$short" >> "$OUT/ledger.md"
  if [ "$short" = FAIL ]; then STATUS=1; break; fi
  # --fair: each boss of a story segment tried once as the party stands.
  if [ "$FAIR" = 1 ] && [ "$i" -lt $((${#JOHTO[@]} + ${#KANTO[@]})) ]; then
    bosses=$(grep -c "^\[driver\] balance: .* top=" "$out" || true)
    for ((k = 1; k <= bosses; k++)); do
      f=$(attempt "$seg" "$next" "$SEED" "$OUT/$seg.fair$k.out" "$k")
      echo "  fair $k: $(grep -m1 "^\[driver\] fair: $k " "$OUT/$seg.fair$k.out" | cut -c1-120 || echo "${f:-no verdict}")"
    done
  fi
  balance_rows "$seg" "$out" >> "$OUT/balance.rows"
done
{
  echo "# Balance: $FROM to $TO"
  echo
  echo "Top: the boss's highest level. Natural: the level a party of six would have from the"
  echo "experience the run's real battles gave (a floor: the run fights only the trainers on"
  echo "its path). Party: the lead's level after the assists. Fair (--fair): the boss tried once"
  echo "with the party as it stands, by a driver that is a poor player (a loss is weak evidence)."
  echo
  echo "| Segment | Boss | Top | Natural | Party | Fair |"
  echo "| --- | --- | --- | --- | --- | --- |"
  cat "$OUT/balance.rows"
} > "$OUT/balance.md"
{
  echo
  echo "Total: $(((SECONDS - TOTAL_START) / 60)) min $(((SECONDS - TOTAL_START) % 60)) s."
} >> "$OUT/ledger.md"
# A profile's rules: each seen at least once over its segments.
# A segment the profile's rules make the driver lose (Hard's Falkner with
# the party held at the cap) stops the profile there, written down as a
# finding about the tests; the profile passes when every rule was seen
# before the stop and no "profile-broken:" line was written.
if [ -n "$PROFILE" ]; then
  STOPPED=$(grep -m1 -E ": (FAIL|NO RESULT)|FAIL" "$OUT/results.txt" || true)
  STATUS=0
  case "$PROFILE" in
    nuzlocke) NEED="nuzlocke-fainted nuzlocke-refused" ;;
    randomizer) NEED="randomizer-wild" ;;
    hard) NEED="hard-trainers hard-cap" ;;
    casual) NEED="casual-pay" ;;
    anystarter) NEED="anystarter" ;;
  esac
  {
    echo
    echo "Profile $PROFILE:"
    for rule in $NEED; do
      line=$(cat "$OUT"/*.out 2>/dev/null | grep -m1 "^\[driver\] profile-seen: $rule " || true)
      if [ -n "$line" ]; then echo "- $rule: seen, ${line#*profile-seen: }"
      else echo "- $rule: NOT SEEN"; STATUS=1; fi
    done
    echo "- wild species met: $(cat "$OUT"/*.out 2>/dev/null | grep -c '^\[driver\] profile-wild:' || true)"
    broken=$(cat "$OUT"/*.out 2>/dev/null | grep -m1 '^\[driver\] profile-broken:' || true)
    if [ -n "$broken" ]; then echo "- BROKEN: ${broken#*profile-broken: }"; STATUS=1; fi
    if [ -n "$STOPPED" ]; then echo "- stopped: $STOPPED"; fi
  } >> "$OUT/ledger.md"
  grep -h "^\[driver\] profile-wild:" "$OUT"/*.out 2>/dev/null | sed 's/^\[driver\] profile-wild: //' > "$OUT/wild.txt" || true
fi
cat "$OUT/ledger.md"
exit "$STATUS"
