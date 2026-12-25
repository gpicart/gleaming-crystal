#!/usr/bin/env bash
# Rewrites the cart's tables of ROM addresses for a version of Polished
# Crystal, all from labels:
#
#   cart/runtime/Addresses.lua        RAM and routines (tools/rom_addresses.py)
#   cart/runtime/RomPlaces.lua        texts, scripts, movements and engine
#                                     flags the cart names (tools/rom_places.lua)
#   cart/runtime/ui/SpeakerNames.lua  who says each text (tools/speaker_table.lua)
#
#   tools/rom_tables.sh <sym> <cache> [manifest]
#
# <sym> is the version's polishedcrystal-*.sym and <cache> the cart's cache of
# that same ROM (mod_cache/gleaming_crystal/polished-vNN).  <manifest>
# defaults to the only tools/rom_manifest_polishedcrystal_*.json.  A label the
# version no longer has is reported and stops the run: look for its new name
# in Polished's source and change it in the table and where the cart uses it.
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 2 ] || { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
sym="$1" cache="$2"
manifest="${3:-$(ls tools/rom_manifest_polishedcrystal_*.json)}"
LUA="${LUA:-luajit}"
python3 tools/rom_addresses.py --symbols "$sym"
"$LUA" tools/rom_places.lua "$sym" "$cache" "$manifest"
POKEPORT_POLISHED_CACHE="$cache" "$LUA" tools/speaker_table.lua "$sym"
