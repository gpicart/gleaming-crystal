#!/usr/bin/env python3
"""Prints a Polished tileset sheet large, with every tile's source number on
it, for writing the cart's 3D shape files (phase 23, cart/runtime/voxel/).

    tools/voxel_sheet.py <sheet.png> <out.png> [--shape cart/runtime/voxel/x.lua]
                         [--used <cart tilesets .lua> <TILESET_ID>]
    tools/voxel_sheet.py <sheet.png> <out.png> --blocks <cache data/generated> <TILESET_ID>
                         [<environment>] [--shape ...]

<sheet.png> is the extractor's 128-wide VRAM sheet in the cart's cache
(assets/generated/tilesets/<name>.png): source tile n is at column n % 16,
row n // 16, bank 1 from row 16 (tile 0x100).  With --shape, each pinned
tile gets a coloured frame and its class's initials.  With --used, tiles no
block of that tileset draws are dimmed (the converted table,
data/generated/cart_tilesets.lua in the cart's cache).  With --blocks, the
tileset's blocks instead, in the day colours of <environment> (TOWN by
default, INDOOR for houses), each 8x8 tile labelled with its source number:
the way to tell a tree from a roof.  Pages of 64 blocks: <out>-<page>.png.
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

SCALE = 4
LABEL = 12

COLOURS = [(230, 25, 75), (60, 180, 75), (0, 130, 200), (245, 130, 48), (145, 30, 180),
           (70, 240, 240), (240, 50, 230), (210, 245, 60), (0, 128, 128), (170, 110, 40),
           (128, 0, 0), (0, 0, 128), (128, 128, 0)]


def lua_json(expr_file, code):
    """Runs a small luajit program (arg[1] = expr_file) that prints JSON."""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(code)
    try:
        out = subprocess.run(["luajit", f.name, expr_file], capture_output=True, text=True, check=True)
    finally:
        os.unlink(f.name)
    return json.loads(out.stdout)


DUMP_PINS = r'''
local shape = dofile(arg[1])
local parts = {}
for class, tiles in pairs(shape.pins or {}) do
  local t = {}
  for _, n in ipairs(tiles) do t[#t + 1] = tostring(n) end
  parts[#parts + 1] = string.format("%q:[%s]", class, table.concat(t, ","))
end
io.write("{" .. table.concat(parts, ",") .. "}")
'''

DUMP_USED = r'''
local all = dofile(arg[1])
local def = assert(all[os.getenv("TS")], "no such tileset")
local seen, t = {}, {}
for _, s in ipairs(def.sources or {}) do if not seen[s] then seen[s] = true; t[#t + 1] = tostring(s) end end
if #t == 0 then
  -- an older conversion without `sources`: nothing to dim
  io.write("null") return
end
io.write("[" .. table.concat(t, ",") .. "]")
'''


def render_blocks(sheet, out, cache_dir, tileset, env, pins):
    here = os.path.dirname(os.path.abspath(__file__))
    raw = subprocess.run(["luajit", os.path.join(here, "voxel_blocks.lua"), cache_dir, tileset, env],
                         capture_output=True, text=True, check=True).stdout
    data = json.loads(raw)
    src = Image.open(sheet).convert("L")
    per_row = src.width // 8
    pals = data["palettes"]
    class_of = {t: c for c, tiles in pins.items() for t in tiles}
    font = ImageFont.load_default()
    S, PER, PAGE = 4, 8, 64
    bw = 32 * S + 6
    bh = 32 * S + 16
    blocks = data["blocks"]
    for page in range((len(blocks) + PAGE - 1) // PAGE):
        chunk = blocks[page * PAGE:(page + 1) * PAGE]
        rows = (len(chunk) + PER - 1) // PER
        img = Image.new("RGB", (PER * bw, rows * bh), (30, 30, 30))
        draw = ImageDraw.Draw(img)
        for k, block in enumerate(chunk):
            b = page * PAGE + k
            attrs = data["attributes"][b] if b < len(data["attributes"]) else []
            bx, by = (k % PER) * bw, (k // PER) * bh
            draw.text((bx + 2, by + 1), "block %02x" % b, fill=(255, 255, 120), font=font)
            for i in range(16):
                t = block[i] if i < len(block) else 0
                a = attrs[i] if i < len(attrs) else 0
                index = t + (256 if a & 0x08 else 0)
                pal = pals[(a & 7)]
                tile = src.crop(((index % per_row) * 8, (index // per_row) * 8,
                                 (index % per_row) * 8 + 8, (index // per_row) * 8 + 8))
                if a & 0x20: tile = tile.transpose(Image.FLIP_LEFT_RIGHT)
                if a & 0x40: tile = tile.transpose(Image.FLIP_TOP_BOTTOM)
                rgb = Image.new("RGB", (8, 8))
                px = tile.load(); out_px = rgb.load()
                for yy in range(8):
                    for xx in range(8):
                        shade = min(3, (255 - px[xx, yy]) * 4 // 256)
                        out_px[xx, yy] = tuple(pal[shade])
                rgb = rgb.resize((8 * S, 8 * S), Image.NEAREST)
                x, y = bx + (i % 4) * 8 * S, by + 14 + (i // 4) * 8 * S
                img.paste(rgb, (x, y))
                cls = class_of.get(index)
                col = COLOURS[sorted(pins).index(cls) % len(COLOURS)] if cls else None
                if col:
                    draw.rectangle((x, y, x + 8 * S - 1, y + 8 * S - 1), outline=col, width=2)
                draw.rectangle((x, y, x + 18, y + 9), fill=(0, 0, 0))
                draw.text((x + 1, y - 1), "%x" % index, fill=col or (255, 255, 255), font=font)
        name = "%s-%d.png" % (out[:-4] if out.endswith(".png") else out, page)
        img.save(name)
        print("wrote", name)


def main():
    args = sys.argv[1:]
    if len(args) < 2:
        print(__doc__)
        sys.exit(2)
    sheet, out = args[0], args[1]
    pins, used = {}, None
    if "--shape" in args:
        pins = lua_json(args[args.index("--shape") + 1], DUMP_PINS)
    if "--used" in args:
        i = args.index("--used")
        os.environ["TS"] = args[i + 2]
        used = lua_json(args[i + 1], DUMP_USED)
        used = set(used) if used is not None else None
    if "--blocks" in args:
        i = args.index("--blocks")
        env = args[i + 3] if len(args) > i + 3 and not args[i + 3].startswith("--") else "TOWN"
        render_blocks(sheet, out, args[i + 1], args[i + 2], env, pins)
        return
    src = Image.open(sheet).convert("RGB")
    cols, rows = src.width // 8, src.height // 8
    cell = 8 * SCALE + LABEL
    img = Image.new("RGB", (cols * cell, rows * cell), (40, 40, 40))
    draw = ImageDraw.Draw(img)
    font = ImageFont.load_default()
    classes = sorted(pins)
    colour_of = {c: COLOURS[i % len(COLOURS)] for i, c in enumerate(classes)}
    class_of = {t: c for c, tiles in pins.items() for t in tiles}
    for n in range(cols * rows):
        x, y = (n % cols) * cell, (n // cols) * cell
        tile = src.crop(((n % cols) * 8, (n // cols) * 8, (n % cols) * 8 + 8, (n // cols) * 8 + 8))
        tile = tile.resize((8 * SCALE, 8 * SCALE), Image.NEAREST)
        if used is not None and n not in used:
            tile = Image.blend(tile, Image.new("RGB", tile.size, (40, 40, 40)), 0.75)
        img.paste(tile, (x, y + LABEL))
        label = "%03x" % n
        cls = class_of.get(n)
        if cls:
            col = colour_of[cls]
            draw.rectangle((x, y + LABEL, x + 8 * SCALE - 1, y + LABEL + 8 * SCALE - 1), outline=col, width=2)
            label += " " + "".join(w[0] for w in cls.replace("gleaming_", "g_").split("_"))[:3]
            draw.text((x + 1, y), label, fill=col, font=font)
        else:
            draw.text((x + 1, y), label, fill=(200, 200, 200), font=font)
    if classes:
        legend = Image.new("RGB", (img.width, 14 * len(classes) + 4), (20, 20, 20))
        ld = ImageDraw.Draw(legend)
        for i, c in enumerate(classes):
            ld.text((4, 2 + 14 * i), "%s (%d)" % (c, len(pins[c])), fill=colour_of[c], font=font)
        full = Image.new("RGB", (img.width, img.height + legend.height))
        full.paste(img, (0, 0))
        full.paste(legend, (0, img.height))
        img = full
    img.save(out)
    print("wrote %s (%d tiles, %d pinned)" % (out, cols * rows, len(class_of)))


if __name__ == "__main__":
    main()
