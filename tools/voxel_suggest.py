#!/usr/bin/env python3
"""Suggests 3D shape pins for a Polished tileset from the ones already
written (phase 23, cart/runtime/voxel/): a tile of the new sheet whose
pixels are those of a pinned tile in another sheet gets that tile's class,
when every cell it sits in is blocked (a walkable tile is never pinned
from a guess).  The output is a starting point to correct by eye with
tools/voxel_sheet.py --blocks, not a shape file to commit as it is.

    tools/voxel_suggest.py <cache dir> <TILESET_ID>

<cache dir> is the cart's cache (mod_cache/gleaming_crystal/polished-vNN).
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

DUMP = r'''
local dir, id = arg[1], arg[2]
local ts = dofile(dir .. "/tilesets.lua")[id]
local out = {}
for b, block in ipairs(ts.blocks) do
  local attrs = ts.attributes[b] or {}
  local coll = ts.collision[b] or {}
  for i = 1, 16 do
    local t = block[i] + ((math.floor((attrs[i] or 0) / 8) % 2 == 1) and 256 or 0)
    local x, y = (i - 1) % 4, math.floor((i - 1) / 4)
    local c = coll[math.floor(y / 2) * 2 + math.floor(x / 2) + 1] or 0
    out[#out + 1] = string.format('"%d":%d', t, c)
  end
end
io.write("[" .. table.concat((function() local o = {} for _, s in ipairs(out) do o[#o + 1] = "{" .. s .. "}" end return o end)(), ",") .. "]")
'''

PINS = r'''
local shape = dofile(arg[1])
local parts = {}
for class, tiles in pairs(shape.pins or {}) do
  for _, n in ipairs(tiles) do parts[#parts + 1] = string.format('"%d":%q', n, class) end
end
io.write("{" .. table.concat(parts, ",") .. "}")
'''

FILES = r'''
local f = dofile(arg[1] .. "/cart/runtime/compat/VoxelShapes.lua")
local parts = {}
for id, file in pairs(f.FILES) do parts[#parts + 1] = string.format("%q:%q", id, file) end
io.write("{" .. table.concat(parts, ",") .. "}")
'''

WALKABLE = {0x00, 0x01, 0x18, 0x14, 0x24, 0x27, 0x29, 0x70, 0x71, 0x72, 0x76, 0x7a, 0x7b, 0x7e,
            0xa0, 0xa1, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xb0, 0xb1, 0xb2, 0xb3}


def lua(code, *args):
    """Runs a small luajit program (arg[1].. are `args`) that prints JSON."""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(code)
    try:
        return json.loads(subprocess.run(["luajit", f.name] + list(args), capture_output=True,
                                         text=True, check=True).stdout)
    finally:
        os.unlink(f.name)


def tiles(path):
    im = Image.open(path).convert("L")
    w = im.width // 8
    return {i: im.crop(((i % w) * 8, (i // w) * 8, (i % w) * 8 + 8, (i // w) * 8 + 8)).tobytes()
            for i in range(w * (im.height // 8))}


def sheet_of(cache, tileset_id):
    return os.path.join(cache, "assets/generated/tilesets",
                        tileset_id.lower().replace("tileset_", "", 1) + ".png")


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    cache, target = sys.argv[1], sys.argv[2]
    known = {}
    files = lua(FILES, ROOT)
    for ts, name in files.items():
        if ts == target:
            continue
        pins = lua(PINS, os.path.join(ROOT, "cart/runtime/voxel", name + ".lua"))
        pix = tiles(sheet_of(cache, ts))
        for tile, cls in pins.items():
            data = pix.get(int(tile))
            if data and len(set(data)) > 1:
                known.setdefault(data, set()).add(cls)
    colls = {}
    for row in lua(DUMP, os.path.join(cache, "data/generated"), target):
        for t, c in row.items():
            colls.setdefault(int(t), set()).add(c)
    pix = tiles(sheet_of(cache, target))
    out = {}
    for tile, data in pix.items():
        classes = known.get(data)
        if not classes or len(classes) != 1 or tile not in colls:
            continue
        if colls[tile] & set(WALKABLE):
            continue
        out.setdefault(next(iter(classes)), []).append(tile)
    print("-- suggested for %s from %d written tilesets" % (target, len(files)))
    print("pins = {")
    for cls in sorted(out):
        print("  %s = { %s }," % (cls, ", ".join("0x%02x" % t for t in sorted(out[cls]))))
    print("}")


if __name__ == "__main__":
    main()
