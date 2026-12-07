#!/usr/bin/env bash
# Runs unmodified gen1recomp (.upstream/, see tools/upstream.sh) headless,
# booting Crystal with the Polished cart installed, under a frame driver.
#
#   tools/cart_run.sh <driver.lua>
#
# Environment:
#   POLISHED_ROM   polishedcrystal-3.2.3.gbc.  Copied into the cart's baseroms/,
#                  which stands in for the launcher's import panel.  Optional
#                  once a copy is there.
#   CART_IDENTITY  the LOVE identity whose save directory holds the Crystal
#                  import (crystal/) and the cart's cache (mod_cache/).
#                  Defaults to the basename of POKEPORT_TEST_CACHES, then
#                  pokeport-test-caches.
#   CRYSTAL_ROM    Crystal 1.1, imported into that identity first if it has
#                  no Crystal cache yet.
#   SHOT_DIR       where drivers write screenshots and their log
#                  (default /tmp/polished-cart).
#   CART_NO_BUILD=1  skip rebuilding the cart before the run.
#   CART_UPSTREAM  another gen1recomp checkout to run instead of .upstream/
#                  (sets GLEAMING_ANY_ENGINE=1: the cart's engine check,
#                  cart/runtime/EngineCheck.lua, then warns instead of stopping)
#                  (tools/drivers.sh gives each parallel instance its own).
#   CART_OFF=1     run without the cart (it is moved aside for the run), to
#                  check that Crystal alone is unchanged.
#   DRIVER_SPEED   logic steps per rendered frame (default 10).  The engine
#                  steps the game at 1/60 s either way, so a driver sees the
#                  same frames; only drawing is skipped, which is where a
#                  headless run spends its time (cherrygrove: 225 s at 1,
#                  28 s at 10).  U.shot waits for its capture at any speed.
#                  A driver that reads something built while drawing can set
#                  game.driverSpeed = 1 around it (and back to nil after).
#                  DRIVER_SPEED=1 runs one step per frame, as before.
#   DRIVER_SEED    the battle RNG's seed when the driver starts (default 1,
#                  "clock" for LOVE's own; see tools/driver_seed.lua).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="${CART_UPSTREAM:-$ROOT/.upstream}"
DRIVER="${1:?usage: tools/cart_run.sh <driver.lua>}"
DRIVER="$(cd "$(dirname "$DRIVER")" && pwd)/$(basename "$DRIVER")"

if [ -n "${CART_UPSTREAM:-}" ]; then export GLEAMING_ANY_ENGINE="${GLEAMING_ANY_ENGINE:-1}"; fi
[ -d "$DIR/.git" ] || { echo "no .upstream checkout: run tools/upstream.sh first" >&2; exit 2; }
if [ "${CART_NO_BUILD:-0}" != "1" ]; then "$ROOT/tools/upstream.sh" --cart >/dev/null; fi

if [ -n "${CART_IDENTITY:-}" ]; then IDENTITY="$CART_IDENTITY"
elif [ -n "${POKEPORT_TEST_CACHES:-}" ]; then IDENTITY="$(basename "$POKEPORT_TEST_CACHES")"
else IDENTITY="pokeport-test-caches"; fi
SAVE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/love/$IDENTITY"

BASEROMS="$DIR/mods/gleaming_crystal/baseroms"
if [ -n "${POLISHED_ROM:-}" ]; then
  mkdir -p "$BASEROMS"
  cp "$POLISHED_ROM" "$BASEROMS/polishedcrystal-3.2.3.gbc"
fi
[ -f "$BASEROMS/polishedcrystal-3.2.3.gbc" ] \
  || { echo "no Polished ROM in the cart: set POLISHED_ROM" >&2; exit 2; }

export SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-dummy}"
export POKEPORT_SPEED="${DRIVER_SPEED:-10}"
export POKEPORT_IDENTITY="$IDENTITY"
export SHOT_DIR="${SHOT_DIR:-/tmp/polished-cart}"
export POKEPORT_SHOT_DIR="$SHOT_DIR"
export POLISHED_CART_DIR="$ROOT/cart"
export POLISHED_CART_SAVE_DIR="$SAVE_DIR"
mkdir -p "$SHOT_DIR"

run_love() {
  # grep exits 1 when every line is filtered (the Crystal import prints
  # nothing), which pipefail would turn into a failed run.
  local rc=0
  # Without xvfb (a desktop: Windows, docs/dev/local-drivers.md) the game
  # opens a real window; DRIVER_WINDOW=off moves it off the screen.
  local xvfb=(xvfb-run -a -s "-screen 0 1280x960x24")
  command -v xvfb-run >/dev/null 2>&1 || xvfb=()
  (cd "$DIR" && "${xvfb[@]}" love . 2>&1) \
    | { grep -v -e '^ALSA lib' -e '^Could not open device' || true; } || rc=$?
  return "$rc"
}

if [ ! -f "$SAVE_DIR/crystal/rom-cache.complete" ]; then
  [ -n "${CRYSTAL_ROM:-}" ] \
    || { echo "no Crystal import in $SAVE_DIR: set CRYSTAL_ROM" >&2; exit 2; }
  POKEPORT_VERSION=crystal POKEPORT_IMPORT_ONLY=1 POKEPORT_IMPORT_ROM="$CRYSTAL_ROM" run_love
fi

if [ "${CART_OFF:-0}" = "1" ]; then
  ASIDE="$(mktemp -d)"
  mv "$DIR/mods/gleaming_crystal" "$ASIDE/"
  trap 'mv "$ASIDE/gleaming_crystal" "$DIR/mods/" && rmdir "$ASIDE"' EXIT
fi
export CART_OFF="${CART_OFF:-0}"
export DRIVER_FILE="$DRIVER" DRIVER_SEED="${DRIVER_SEED:-1}"
POKEPORT_VERSION=crystal POKEPORT_DRIVER="$ROOT/tools/driver_seed.lua" run_love
