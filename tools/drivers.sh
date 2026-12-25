#!/usr/bin/env bash
# The cart's driver batch (cart/tests/drivers), in parallel instances and
# from saved games.
#
#   tools/drivers.sh [--fresh] [--jobs N] [--speed N] [--seed N|clock]
#                    [--no-retry] [--options on|off] [--tag NAME]
#                    [--part K/N] [driver ...]
#
# Every PR runs the whole batch (gpicart, 2026-11-08): at the default speed
# (--speed 10, see DRIVER_SPEED in tools/cart_run.sh) it takes minutes,
# not the hour it took at one step per frame.
#
# Every driver starts with the battle RNG seeded and the host clock pinned
# (--seed, default 1; see tools/driver_seed.lua for what that does and does
# not fix).  A driver
# that fails runs once more with the next seed: if that passes, its line
# reads FLAKY (a fight it wins or loses by luck) and the batch still
# passes; if not, the batch fails.  --no-retry turns that off.
#
# --options on plays every driver with the cart's own option rows on
# (DRIVER_OPTIONS in tools/driver_seed.lua) instead of Polished's defaults;
# its story saves go to their own CHECKPOINT_DIR (checkpoints-options), so
# the two kinds of run never resume from each other's saves.
#
# --part K/N runs only the K-th of N shares of the batch (the story chain
# goes with share 1), for a batch that must be split across runs that each
# have a time limit.  Run the N shares with the same --tag, one after the
# other (tools/drivers_parts.sh N does): share 1 starts results.txt, the
# others add to it, and the last one prints the whole list.  The shares are cut by the drivers' last times, so
# they take about as long as each other.
#
# Every driver's time is kept in $DRIVERS_OUT/times.txt (the last run of
# each).  The drivers are dealt to the instances longest first, each to the
# instance with the least time so far, so the lanes end together; a driver
# with no time yet counts as a minute.
#
# With no driver named, every driver runs:
#   * The story chain (cherrygrove, violet, azalea, goldenrod) runs in order
#     in one instance, each driver starting from the save the one before it
#     wrote (lib.lua's checkpoints), so the game is played from New Bark
#     once, not once per driver.
#   * The other drivers are shared out over every instance, the chain's
#     too once the chain is done (by their last times, see above).
# Left out of a plain run, and not failures: lib, walking, route, checks, kanto, profile, balance, walkdiag
# suspects_lib and heights_lib are libraries the drivers load, not drivers; newbark needs
# POKEPORT_BOOT_CINEMA=1 and an identity with no Crystal save (see its
# header); voxelsuspects reads voxelaudit's tsv (scripts/test.sh --audits).
# The other voxel* drivers are left out too while the 3D is off
# (docs/dev/voxel-off.md).  Name them to run them.
# With drivers named, only those run.  A story driver then starts from the
# last batch's save of its start (CHECKPOINT_DIR), unless --fresh, which
# plays the first of them from the beginning again (cherrygrove always
# starts from a new game).  Use --fresh when a change touches
# what came before (the saves are then stale).
#
# Each instance has its own copy of .upstream/ under .instances/<n>/ (the
# installed cart and its baseroms) and its own LOVE identity (a copy of
# the shared one, with the Crystal import and the cart's cache), so the
# runs do not overwrite each other.  The cart is built once, into
# .upstream/, and copied into each instance.
#
# Environment: POLISHED_ROM and CRYSTAL_ROM as tools/cart_run.sh.
#   DRIVERS_OUT     where the results go (default /tmp/gleaming-drivers):
#                   <tag>/results.txt, <tag>/<driver>/ (shots and log),
#                   <tag>/<driver>.out (the run's output).
#   CHECKPOINT_DIR  the story saves (default $DRIVERS_OUT/checkpoints).
#   DRIVER_TIMEOUT  seconds per driver (default 4500).
#
# Every FLAKY is also added to $DRIVERS_OUT/flaky.txt, which is kept across
# batches (date, tag, driver, the failing seed), and the batch ends with
# each of its flaky drivers' count in that file: a driver that is flaky
# batch after batch shows there, not only in the batch it last was.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FRESH=0 JOBS=4 TAG=batch RETRY=1 SEED="${DRIVER_SEED:-1}" PART=1/1
NAMED=()
while [ $# -gt 0 ]; do
  case "$1" in
    --fresh) FRESH=1 ;;
    --jobs) JOBS="$2"; shift ;;
    --tag) TAG="$2"; shift ;;
    --speed) export DRIVER_SPEED="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --no-retry) RETRY=0 ;;
    --options) export DRIVER_OPTIONS="$2"; shift ;;
    --part) PART="$2"; shift ;;
    -h|--help) sed -n '2,67p' "$0"; exit 0 ;;
    *) NAMED+=("$1") ;;
  esac
  shift
done
[ "$JOBS" -ge 1 ] || JOBS=1

STORY=(cherrygrove violet azalea goldenrod)
OUT="${DRIVERS_OUT:-/tmp/gleaming-drivers}"
TIMES="$OUT/times.txt"
FLAKY_LOG="$OUT/flaky.txt"
K="${PART%/*}" N="${PART#*/}"
[[ "$K" =~ ^[0-9]+$ && "$N" =~ ^[0-9]+$ && "$K" -ge 1 && "$K" -le "$N" ]] \
  || { echo "--part wants K/N with 1 <= K <= N, not $PART" >&2; exit 2; }
if [ "${DRIVER_OPTIONS:-off}" = on ]; then
  export CHECKPOINT_DIR="${CHECKPOINT_DIR:-$OUT/checkpoints-options}"
else
  export CHECKPOINT_DIR="${CHECKPOINT_DIR:-$OUT/checkpoints}"
fi
OUT="$OUT/$TAG"
TIMEOUT="${DRIVER_TIMEOUT:-4500}"
mkdir -p "$OUT" "$CHECKPOINT_DIR"
touch "$TIMES" "$FLAKY_LOG"
[ "$K" = 1 ] && : > "$OUT/results.txt"

if [ -n "${CART_IDENTITY:-}" ]; then BASE_ID="$CART_IDENTITY"
elif [ -n "${POKEPORT_TEST_CACHES:-}" ]; then BASE_ID="$(basename "$POKEPORT_TEST_CACHES")"
else BASE_ID="pokeport-test-caches"; fi
LOVE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/love"

"$ROOT/tools/upstream.sh" --cart >/dev/null

# Instance 0 is .upstream/ itself and the shared identity; the others are
# copies, made once and refreshed with the cart on every batch.
instance() {
  local n="$1"
  if [ "$n" = 0 ]; then
    UP="$ROOT/.upstream"; ID="$BASE_ID"
    return
  fi
  UP="$ROOT/.instances/$n/upstream"; ID="$BASE_ID-$n"
  if [ ! -d "$UP/.git" ]; then
    mkdir -p "$(dirname "$UP")"
    cp -a "$ROOT/.upstream" "$UP"
  fi
  rm -rf "$UP/mods/gleaming_crystal"
  cp -a "$ROOT/.upstream/mods/gleaming_crystal" "$UP/mods/gleaming_crystal"
  if [ ! -d "$LOVE_DIR/$ID" ] && [ -d "$LOVE_DIR/$BASE_ID" ]; then
    cp -a "$LOVE_DIR/$BASE_ID" "$LOVE_DIR/$ID"
  fi
}

# One run of driver $2 in instance $1 with seed $4, its output in $5.
attempt() {
  local d="$2" resume="$3" seed="$4" out="$5"
  CART_NO_BUILD=1 CART_UPSTREAM="$UP" CART_IDENTITY="$ID" SHOT_DIR="$OUT/$d" \
    CHAIN_RESUME="$resume" DRIVER_SEED="$seed" \
    timeout "$TIMEOUT" "$ROOT/tools/cart_run.sh" "$ROOT/cart/tests/drivers/$d.lua" \
    > "$out" 2>&1 || true
  grep -E "^\[driver\] (PASS|FAIL)|driver error" "$out" | head -2 | tr '\n' ' ' || true
}

# A driver that fails with the batch's seed runs once more with another.
# If it passes then, it is FLAKY: the run depends on the battle rolls, and
# the line says so (with both seeds) instead of hiding it.  A flaky driver
# does not fail the batch; one that fails with both seeds does.
run() {
  local n="$1" d="$2" resume="$3"
  [ -f "$ROOT/cart/tests/drivers/$d.lua" ] || { echo "$d: NO DRIVER" >> "$OUT/results.txt"; return; }
  local start=$SECONDS r r2
  r=$(attempt "$n" "$d" "$resume" "$SEED" "$OUT/$d.out")
  if [ "$RETRY" = 1 ] && ! [[ "$r" == "[driver] PASS"* ]] && [ "$SEED" != clock ]; then
    local seed2=$((SEED + 1))
    r2=$(attempt "$n" "$d" "$resume" "$seed2" "$OUT/$d.retry.out")
    if [[ "$r2" == "[driver] PASS"* ]]; then
      r="FLAKY: seed $SEED ${r:-NO RESULT}| seed $seed2 $r2"
      echo "$(date -u +%F) $TAG $d $SEED" >> "$FLAKY_LOG"
    fi
  fi
  echo "$d: ${r:-NO RESULT} ($((SECONDS - start))s)" >> "$OUT/results.txt"
  echo "$d $((SECONDS - start))" >> "$TIMES"
}

# A driver's last time in seconds (60 if it has none).
last_time() {
  awk -v d="$1" '$1 == d { t = $2 } END { print (t == "" ? 60 : t) }' "$TIMES"
}

lane() {
  local n="$1"; shift
  instance "$n"
  local resume=1
  [ "$FRESH" = 1 ] && resume=0
  # After the first driver of a lane, the next story driver's save is the
  # one just written, so it resumes even under --fresh.
  for d in "$@"; do run "$n" "$d" "$resume"; resume=1; done
}

is_story() { local d; for d in "${STORY[@]}"; do [ "$d" = "$1" ] && return 0; done; return 1; }

# The story drivers asked for, in chain order, and the rest.
CHAIN=() OTHERS=()
VOXEL_ON=0
grep -q '^Voxel.ENABLED = true' "$ROOT/cart/runtime/compat/Voxel.lua" && VOXEL_ON=1
if [ ${#NAMED[@]} -eq 0 ]; then
  CHAIN=("${STORY[@]}")
  for f in "$ROOT"/cart/tests/drivers/*.lua; do
    d="$(basename "$f" .lua)"
    # suspects_lib is a library, and voxelsuspects reads voxelaudit's tsv
    # (scripts/test.sh --audits runs the two together).
    case "$d" in lib|walking|route|checks|newbark|kanto|profile|balance|walkdiag|suspects_lib|heights_lib|voxelsuspects) continue ;; esac
    [[ "$VOXEL_ON" = 0 && "$d" == voxel* ]] && continue
    is_story "$d" || OTHERS+=("$d")
  done
else
  for d in "${STORY[@]}"; do
    for n in "${NAMED[@]}"; do [ "$n" = "$d" ] && CHAIN+=("$d"); done
  done
  for n in "${NAMED[@]}"; do is_story "$n" || OTHERS+=("$n"); done
fi

# The drivers outside the chain, longest first by their last times.
sorted_others() {
  local d
  for d in "${OTHERS[@]}"; do echo "$(last_time "$d") $d"; done | sort -k1,1nr -k2 | awk '{ print $2 }'
}
if [ ${#OTHERS[@]} -gt 0 ]; then mapfile -t OTHERS < <(sorted_others); fi

# --part: the K-th of N shares, cut longest first into the lightest share.
# The chain counts in share 1 with the time its drivers last took.
if [ "$N" -gt 1 ]; then
  declare -a load share
  for ((i = 1; i <= N; i++)); do load[i]=0; done
  for d in "${CHAIN[@]}"; do load[1]=$((load[1] + $(last_time "$d"))); done
  keep=()
  for d in "${OTHERS[@]}"; do
    best=1
    for ((i = 2; i <= N; i++)); do [ "${load[i]}" -lt "${load[best]}" ] && best=$i; done
    load[best]=$((load[best] + $(last_time "$d")))
    [ "$best" = "$K" ] && keep+=("$d")
  done
  OTHERS=("${keep[@]}")
  [ "$K" = 1 ] || CHAIN=()
  echo "part $K/$N: ${#CHAIN[@]} story drivers, ${#OTHERS[@]} others"
fi

# The chain runs in order in instance 0: a resumed driver starts from the
# save its predecessor wrote (in this batch, or the last one when the
# predecessor is not in it).  Every instance, the chain's too once its
# chain is done, takes the other drivers, dealt longest first to the lane
# with the least time so far, so the lanes end together.
declare -a laneLoad laneList
for ((i = 0; i < JOBS; i++)); do laneLoad[i]=0; laneList[i]=""; done
if [ ${#CHAIN[@]} -gt 0 ]; then
  for d in "${CHAIN[@]}"; do laneLoad[0]=$((laneLoad[0] + $(last_time "$d"))); laneList[0]="${laneList[0]} $d"; done
fi
for d in "${OTHERS[@]}"; do
  best=0
  for ((i = 1; i < JOBS; i++)); do [ "${laneLoad[i]}" -lt "${laneLoad[best]}" ] && best=$i; done
  laneLoad[best]=$((laneLoad[best] + $(last_time "$d")))
  laneList[best]="${laneList[best]} $d"
done
for ((i = 0; i < JOBS; i++)); do
  [ -n "${laneList[i]// /}" ] || continue
  read -r -a group <<< "${laneList[i]}"
  echo "lane $i: ~$((laneLoad[i] / 60)) min, ${#group[@]} drivers"
  lane "$i" "${group[@]}" &
done
wait

sort -o "$OUT/results.txt" "$OUT/results.txt"
cat "$OUT/results.txt"
# Phase 34, PR 3: the boss battles lost on the first try (route.lua's
# P.boss fights them again, as assists), by driver and boss.  On Hard this
# count is the report; on Normal it is the battles the rolls lost.
losses=""
for f in "$OUT"/*.out; do
  case "$f" in *.retry.out) continue ;; esac
  [ -f "$f" ] || continue
  d=$(basename "$f" .out)
  while IFS= read -r line; do losses="$losses$d: ${line#\[driver\] first-try loss: }"$'\n'; done \
    < <(grep "^\[driver\] first-try loss: " "$f" || true)
done
# B7 (phase 38): this batch's flaky drivers, with how often each has been
# flaky in every batch $FLAKY_LOG remembers.
while IFS= read -r d; do
  echo "flaky: $d ($(awk -v d="$d" '$3 == d' "$FLAKY_LOG" | wc -l) times in $FLAKY_LOG)"
done < <(grep -E "^[^:]+: FLAKY" "$OUT/results.txt" | cut -d: -f1)
echo "first-try losses: $(printf '%s' "$losses" | grep -c . || true)"
if [ -n "$losses" ]; then printf '%s' "$losses" | sort | sed 's/^/  /'; fi
! grep -qE ": (\[driver\] FAIL|NO RESULT|NO DRIVER|driver error)" "$OUT/results.txt"
