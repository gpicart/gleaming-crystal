#!/usr/bin/env bash
# Assembles the Gleaming Crystal cart into <mods dir>/gleaming_crystal:
#   * the cart's own files (manifest.json, main.lua, runtime/);
#   * an as-is copy of src/polished/, the extractor, as polished/;
#   * the ROM manifest converted to a Lua table, polished/manifest.lua, so the
#     cart needs no JSON reader at run time.
# Nothing from a ROM goes in.  The ROM is imported by the launcher into the
# mod's baseroms/, which this script keeps if it is already there.
#
# --dev adds the debug menu, cart/debug/, as debug/ (docs/dev/debug-menu.md).
# Without it the folder is not there at all, and cart/main.lua's last row
# finds nothing to load: the release (tools/release.sh) is built that way.
#
#   cart/build.sh [--dev] <mods dir>        e.g. .upstream/mods (tools/upstream.sh)
set -euo pipefail
DEV=0
if [ "${1:-}" = "--dev" ]; then DEV=1; shift; fi
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
LUA=${LUA:-luajit}
OUT="${1:?usage: cart/build.sh [--dev] <mods dir>}/gleaming_crystal"

mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
# Everything but an imported ROM is rebuilt from scratch.
find "$OUT" -mindepth 1 -maxdepth 1 ! -name baseroms -exec rm -rf {} +
cp "$HERE/manifest.json" "$HERE/main.lua" "$OUT/"
cp -R "$HERE/runtime" "$OUT/runtime"
if [ "$DEV" = 1 ]; then cp -R "$HERE/debug" "$OUT/debug"; fi
cp -R "$ROOT/src/polished" "$OUT/polished"
# The converter uses the engine's JSON reader and Lua writer: ENGINE is the
# gen1recomp checkout, by default the one that holds the mods dir, else
# .upstream/.
ENGINE="${ENGINE:-$(cd "$OUT/../.." && pwd)}"
[ -f "$ENGINE/src/link/Json.lua" ] || ENGINE="$ROOT/.upstream"
[ -f "$ENGINE/src/link/Json.lua" ] \
  || { echo "no gen1recomp checkout found: set ENGINE=<gen1recomp>" >&2; exit 2; }
(cd "$ROOT" && LUA_PATH="./?.lua;$ENGINE/?.lua;$ENGINE/?/init.lua;;" \
  "$LUA" cart/manifest_to_lua.lua tools/rom_manifest_polishedcrystal_3_3_0.json "$OUT/polished/manifest.lua")
if [ "$DEV" = 1 ]; then echo "built $OUT (dev: with the debug menu)"; else echo "built $OUT"; fi
