#!/usr/bin/env bash
# Builds the mod's Release files from the committed tree, the same way every
# time:
#   <out>/gleaming_crystal-<version>.zip   the mod folder at the zip's root
#   <out>/gleaming_crystal-<version>.zip.sha256
#   <out>/gleaming_crystal-<version>-dev.zip   (--dev) the same mod with the
#                                          debug menu (cart/build.sh --dev,
#                                          docs/dev/debug-menu.md), for testing
#                                          by hand; never a Release asset
#   <out>/gleaming_crystal.g1rcart         the launcher's cartridge
#   <out>/cart-gleaming_crystal.zip        (--github) the cartridge as a Lua-free
#                                          cart bundle (cart.json and label.png), for
#                                          the mod index's cart listing
#   <out>/index-listing/                   (--github) the two mod index entries, mods/ and
#                                          carts/, from docs/dev/index-listing/
#                                          and this release's values
#
#   tools/release.sh [--dev] [--github <owner/name>] [<out dir>]     (default: dist/)
#
# The version is read from cart/manifest.json.  The zip is built from HEAD
# (git archive), not from the working tree, so uncommitted changes never get
# in, and it is byte-for-byte reproducible: sorted entries, the commit's time
# on every file, fixed permissions.  The zip is named <id>-<version>.zip, the
# name the launcher looks for first in a Release (ModUpdate.pickZipAsset).
#
# The cartridge pins the mod `local` unless --github names the public
# repository the Release is on; then it pins that repository, the version and
# the zip's sha256, and the launcher can download and check it.
#
# Nothing is tagged, uploaded or published: that is done by hand
# (docs/dev/releasing.md).  It needs .upstream/ at the pinned
# commit (tools/upstream.sh), luajit and python3.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GITHUB=""
DEV=0
if [ "${1:-}" = "--dev" ]; then DEV=1; shift; fi
if [ "${1:-}" = "--github" ]; then
  GITHUB="${2:?usage: tools/release.sh [--dev] [--github <owner/name>] [<out dir>]}"
  shift 2
fi
OUT="${1:-$ROOT/dist}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

cd "$ROOT"
if [ -n "$(git status --porcelain -- cart src tools)" ]; then
  echo "warning: cart/, src/ or tools/ have uncommitted changes; the zip is built from HEAD without them" >&2
fi
pinned="$(sed -n 's/^UPSTREAM_COMMIT="\([0-9a-f]*\)"$/\1/p' tools/upstream.sh)"
head="$(git -C .upstream rev-parse HEAD 2>/dev/null || true)"
if [ -z "$head" ] || [ "$head" != "$pinned" ]; then
  echo "error: .upstream is not at the pinned commit $pinned: run tools/upstream.sh" >&2
  exit 1
fi

VERSION="$(sed -n 's/^ *"version": *"\([^"]*\)".*/\1/p' cart/manifest.json | head -1)"
ID=gleaming_crystal
ZIP="$OUT/$ID-$VERSION.zip"
COMMIT="$(git rev-parse HEAD)"
STAMP="$(git log -1 --format=%ct HEAD)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
# core.autocrlf off for this one command: on Windows a clone usually has it
# on, and git archive then writes CRLF text files, which changes the zip's
# content (found at 1.0.2: main.lua 1533 bytes longer).
git -c core.autocrlf=false archive --format=tar HEAD cart src tools LICENSE.md | tar -x -C "$WORK"
# The zip of a built mod folder: sorted entries, the commit's time, fixed
# permissions.  $1 the mods dir, $2 the zip.
zip_mod() {
python3 -I - "$1" "$ID" "$2" "$STAMP" <<'PY'
import os, sys, time, zipfile
base, top, out, stamp = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
when = time.gmtime(max(stamp, 315532800))[:6]   # zip dates start in 1980
paths = []
for d, dirs, files in os.walk(os.path.join(base, top)):
    dirs.sort()
    rel = os.path.relpath(d, base).replace(os.sep, "/")
    paths.append((rel + "/", None))
    for f in sorted(files):
        paths.append((rel + "/" + f, os.path.join(d, f)))
paths.sort()
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name, src in paths:
        info = zipfile.ZipInfo(name, when)
        info.create_system = 3
        if src is None:
            info.external_attr = (0o40755 << 16) | 0x10
            z.writestr(info, b"")
        else:
            info.external_attr = 0o100644 << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(src, "rb") as fh:
                z.writestr(info, fh.read())
PY
}

mkdir -p "$WORK/mods"
ENGINE="$ROOT/.upstream" "$WORK/cart/build.sh" "$WORK/mods" >/dev/null
cp "$WORK/LICENSE.md" "$WORK/mods/$ID/LICENSE.md"
# The release has no debug menu: by absence (docs/dev/debug-menu.md).
if [ -e "$WORK/mods/$ID/debug" ]; then
  echo "error: the release tree holds debug/" >&2
  exit 1
fi
zip_mod "$WORK/mods" "$ZIP"

DEVZIP=""
if [ "$DEV" = 1 ]; then
  DEVZIP="$OUT/$ID-$VERSION-dev.zip"
  mkdir -p "$WORK/devmods"
  ENGINE="$ROOT/.upstream" "$WORK/cart/build.sh" --dev "$WORK/devmods" >/dev/null
  cp "$WORK/LICENSE.md" "$WORK/devmods/$ID/LICENSE.md"
  zip_mod "$WORK/devmods" "$DEVZIP"
fi

SHA="$(sha256sum "$ZIP" | cut -d' ' -f1)"
echo "$SHA  $(basename "$ZIP")" > "$ZIP.sha256"

mkdir -p "$WORK/bundle"
if [ -n "$GITHUB" ]; then
  (cd .upstream && luajit "$WORK/cart/export_g1rcart.lua" "$OUT/$ID.g1rcart" --github "$GITHUB" "$SHA" \
    --cart-json "$WORK/bundle/cart.json")
else
  (cd .upstream && luajit "$WORK/cart/export_g1rcart.lua" "$OUT/$ID.g1rcart" --cart-json "$WORK/bundle/cart.json")
fi

# The cart bundle and the index entries name the published Release, so they
# are written only with --github (a local pin is no download).
BUNDLE=""
if [ -n "$GITHUB" ]; then
# The cart bundle: cart.json and the label art it names (cart/label.png) at
# the zip's root, and nothing else.  The mod index's CI opens the zip a cart listing points at and fails
# on any .lua, and the mod's own zip is in the same Release, so the listing
# names this one with downloadURL (docs/dev/index-listing/).  The name does
# not start with the mod's id, so no tool that picks "<id>*.zip" takes it for
# the mod.  The engine's cartkit checks it as the index would, offline.
BUNDLE="$OUT/cart-$ID.zip"
cp "$WORK/cart/label.png" "$WORK/bundle/label.png"
python3 .upstream/tools/cartkit.py --quiet validate "$WORK/bundle" --strict >/dev/null
python3 -I - "$WORK/bundle" "$BUNDLE" "$STAMP" <<'PY'
import os, sys, time, zipfile
src, out, stamp = sys.argv[1], sys.argv[2], int(sys.argv[3])
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name in ("cart.json", "label.png"):
        info = zipfile.ZipInfo(name, time.gmtime(max(stamp, 315532800))[:6])
        info.create_system = 3
        info.external_attr = 0o100644 << 16
        info.compress_type = zipfile.ZIP_DEFLATED
        with open(os.path.join(src, name), "rb") as fh:
            z.writestr(info, fh.read())
PY

# The mod index's two entries (docs/dev/index-listing/README.md): the fixed
# fields and descriptions from the templates, the rest from this release's
# manifest and cart.json, so the cart entry pins the zip just built.
python3 -I - "$ROOT/docs/dev/index-listing" "$ROOT/cart/manifest.json" "$WORK/bundle/cart.json" \
  "$OUT/index-listing" <<'PY'
import json, os, shutil, sys
tpl, manifest, cart, out = sys.argv[1:5]
man = json.load(open(manifest, encoding="utf-8"))
crt = json.load(open(cart, encoding="utf-8"))
def write(kind, meta):
    folder = os.path.join(out, kind + "s", f"{meta['author']}@{meta['id']}")
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, "meta.json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    shutil.copyfile(os.path.join(tpl, kind, "description.md"), os.path.join(folder, "description.md"))
mod = json.load(open(os.path.join(tpl, "mod", "meta.json"), encoding="utf-8"))
mod.update(version=man["version"], api=man["api"], game_version=man["game_version"],
           profile=man["profile"], permissions=man["permissions"])
write("mod", mod)
c = json.load(open(os.path.join(tpl, "cart", "meta.json"), encoding="utf-8"))
for key in ("id", "title", "summary", "version", "base", "seal", "shell", "mods", "load_order"):
    c[key] = crt[key]
c["game_version"] = crt["engine"]
write("cart", c)
PY
fi

echo "release $VERSION from $COMMIT"
echo "  $ZIP"
echo "  sha256 $SHA"
if [ -n "$DEVZIP" ]; then echo "  $DEVZIP (dev: with the debug menu; not for the Release)"; fi
echo "  $OUT/$ID.g1rcart"
if [ -n "$BUNDLE" ]; then
  echo "  $BUNDLE"
  echo "  $OUT/index-listing/ (the mod index's entries; sent by hand, docs/dev/releasing.md)"
fi
