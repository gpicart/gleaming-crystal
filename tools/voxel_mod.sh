#!/usr/bin/env bash
# Installs Gmarc's Gen 2 Voxel Mod into a gen1recomp checkout's mods/ folder,
# from the same Release zip the cartridge pins (docs/dev/full-cart-plan.md), so
# the drivers run on the bytes the launcher gives a player.  The mod is someone
# else's (gmarcmods/gmarcs_gen2_voxel_mod): it is downloaded here, never
# committed, never bundled with the cart.
#
#   tools/voxel_mod.sh              into .upstream/mods/
#   tools/voxel_mod.sh <mods dir>   into another checkout's mods/ (drivers.sh)
#   tools/voxel_mod.sh --remove [<mods dir>]   take it out again
#
# The values below are the ONE place the pin lives: cart/export_g1rcart.lua
# reads them for the cartridge's pin, and tests/polished_cart_g1rcart_test.lua
# checks the two agree (and that compat/Voxel.lua's TESTED says the same).
# Moving to a newer Voxel Mod is: change the four values, run the voxel
# drivers, release (docs/dev/publishing.md).
#
# The zip is cached in .voxel-mod/ (ignored by git) and checked against
# VOXEL_SHA256 before anything is unpacked; .voxel-mod/mod/ holds it unpacked
# for tools/voxel_reuse.py.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VOXEL_ID="gmarcs_gen2_voxel_mod"
VOXEL_REPO="gmarcmods/gmarcs_gen2_voxel_mod"
VOXEL_VERSION="1.0.19"
# The commit the v1.0.19 tag names: a record of what the Release was built
# from, for reading his source; the zip's hash is what is enforced.
VOXEL_COMMIT="03cab657a3a332caca82805709337f60c899fb6c"
VOXEL_SHA256="abc7a65dd63ff3422857431c85ef38b76618796392937d1e6f70818ca9e80bab"
VOXEL_ZIP="$VOXEL_ID-$VOXEL_VERSION.zip"
VOXEL_URL="${VOXEL_URL:-https://github.com/$VOXEL_REPO/releases/download/v$VOXEL_VERSION/$VOXEL_ZIP}"
CACHE="$ROOT/.voxel-mod"

remove=0
if [ "${1:-}" = "--remove" ]; then remove=1; shift; fi
MODS="${1:-$ROOT/.upstream/mods}"
[ -d "$MODS" ] || { echo "no mods folder at $MODS: run tools/upstream.sh first" >&2; exit 2; }
TARGET="$MODS/$VOXEL_ID"

if [ "$remove" = 1 ]; then
  rm -rf "$TARGET"
  echo "removed $TARGET"
  exit 0
fi

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# An older checkout kept a git clone here; the zip cache replaces it.
if [ -d "$CACHE/.git" ]; then rm -rf "$CACHE"; fi
mkdir -p "$CACHE"
ZIP="$CACHE/$VOXEL_ZIP"
if [ ! -f "$ZIP" ] || [ "$(sha256 "$ZIP")" != "$VOXEL_SHA256" ]; then
  curl -fsSL --retry 3 -o "$ZIP.part" "$VOXEL_URL"
  mv "$ZIP.part" "$ZIP"
fi
got="$(sha256 "$ZIP")"
if [ "$got" != "$VOXEL_SHA256" ]; then
  rm -f "$ZIP"
  echo "error: $VOXEL_ZIP has sha256 $got, pinned $VOXEL_SHA256" >&2
  exit 1
fi

# Unpacked once per zip: .voxel-mod/mod/ is what tools/voxel_reuse.py reads.
if [ "$(cat "$CACHE/mod.sha256" 2>/dev/null || true)" != "$VOXEL_SHA256" ]; then
  rm -rf "$CACHE/mod"
  mkdir -p "$CACHE/mod"
  if command -v unzip >/dev/null 2>&1; then unzip -q "$ZIP" -d "$CACHE/mod"
  else python3 -I -m zipfile -e "$ZIP" "$CACHE/mod"; fi
  echo "$VOXEL_SHA256" > "$CACHE/mod.sha256"
fi

rm -rf "$TARGET"
mkdir -p "$TARGET"
cp -R "$CACHE/mod/." "$TARGET/"
version="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$TARGET/manifest.json" | head -1)"
if [ "$version" != "$VOXEL_VERSION" ]; then
  echo "error: the zip's manifest says $version, pinned $VOXEL_VERSION" >&2
  exit 1
fi
echo "installed $VOXEL_ID $version (Release zip, sha256 ${VOXEL_SHA256:0:12}) in $TARGET"
