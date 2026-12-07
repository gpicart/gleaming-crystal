#!/usr/bin/env python3
"""Close-up cards for the 3D shape audit (docs/dev/voxel-shape-audit-plan.md).

One card per row of tools/voxel_shapes.py's voxel-shapes.tsv: the flagged
drawing as Polished draws it (its tiles from the cache's sheet, enlarged, with
two tiles of the map around it) beside a 3D close-up of its first place, taken
by cart/tests/drivers/voxelexteriors.lua with VOXEL_SHOTS (shot-cNNN.png, NNN
the row's number from 1).  Eight cards a sheet.

    tools/voxel_cards.py <voxel-shapes.tsv> <grid dir> <cache> <shot dir> <out dir>
    tools/voxel_cards.py --shots <voxel-shapes.tsv> [<grid dir>]   # the VOXEL_SHOTS string
"""
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_shapes  # noqa: E402

AROUND = 2          # tiles of the map around the drawing
SCALE = 8           # the 2D crop's enlargement
CARD_W, CARD_H = 640, 300
PER_SHEET = 8


def rows_of(tsv):
    lines = open(tsv).read().splitlines()[1:]
    return [line.split("\t") for line in lines if line.strip()]


def first_place(row):
    map_id, xy = row[4].split()
    x, y = (int(v) for v in xy.split(","))
    return map_id, x, y


def stand(grid_dir, map_id, cx, cy):
    """The cell the player stands on, facing up: two below the drawing, else the
    nearest walkable cell below it that is not a door, stairs or the like
    (collision $70 and up), so that the warp does not lead out of the map."""
    path = os.path.join(grid_dir, "voxel-grid-%s.txt" % map_id)
    if not os.path.exists(path):
        return cx, cy + 2
    _, _, _, coll = voxel_shapes.read_grid(path)
    land = voxel_shapes.collision_table()
    for dy in (2, 3, 1, 4):
        y = cy + dy
        if 0 <= y < len(coll) and 0 <= cx < len(coll[0]):
            c = coll[y][cx]
            if land[c % 256] == 0 and c < 0x70:
                return cx, y
    return cx, min(cy + 2, max(len(coll) - 1, 0))


def shots(tsv, grid_dir=None):
    """VOXEL_SHOTS: the player below the drawing (see stand), facing up, at zoom 0."""
    out = []
    for i, row in enumerate(rows_of(tsv), 1):
        map_id, x, y = first_place(row)
        sx, sy = stand(grid_dir, map_id, x // 2, y // 2) if grid_dir else (x // 2, y // 2 + 2)
        out.append("c%03d %s %d %d up 0" % (i, map_id, sx, sy))
    return ";".join(out)


def crop_2d(grid_dir, cache, row):
    map_id, x, y = first_place(row)
    _, tileset, tiles, _ = voxel_shapes.read_grid(os.path.join(grid_dir, "voxel-grid-%s.txt" % map_id))
    name = tileset.replace("TILESET_", "").lower() + ".png"
    sheet = voxel_shapes.Sheet(os.path.join(cache, "assets", "generated", "tilesets", name))
    size = 2 if row[0] == "round" else 1
    x0, y0 = x - AROUND, y - AROUND
    n = size + 2 * AROUND
    im = Image.new("L", (n * 8, n * 8), 0)
    px = im.load()
    for ty in range(n):
        for tx in range(n):
            gx, gy = x0 + tx, y0 + ty
            if 0 <= gy < len(tiles) and 0 <= gx < len(tiles[0]):
                src, flip, _ = tiles[gy][gx]
                t = sheet.tile(src, flip)
                if t:
                    for yy in range(8):
                        for xx in range(8):
                            px[tx * 8 + xx, ty * 8 + yy] = t[yy][xx]
    im = im.convert("RGB").resize((n * 8 * SCALE // 2, n * 8 * SCALE // 2), Image.NEAREST)
    d = ImageDraw.Draw(im)
    s = SCALE // 2
    d.rectangle([AROUND * 8 * s, AROUND * 8 * s, (AROUND + size) * 8 * s - 1, (AROUND + size) * 8 * s - 1],
                outline=(255, 0, 0), width=2)
    return im


def card(grid_dir, cache, shot_dir, i, row):
    c = Image.new("RGB", (CARD_W, CARD_H), "white")
    d = ImageDraw.Draw(c)
    left = crop_2d(grid_dir, cache, row)
    left.thumbnail((CARD_W // 2 - 10, CARD_H - 30))
    c.paste(left, (4, 26))
    shot = os.path.join(shot_dir, "shot-c%03d.png" % i)
    if os.path.exists(shot):
        right = Image.open(shot).convert("RGB")
        right.thumbnail((CARD_W // 2 - 10, CARD_H - 30))
        c.paste(right, (CARD_W // 2 + 4, 26))
    else:
        d.text((CARD_W // 2 + 10, 120), "no 3D shot", fill="red")
    d.text((4, 4), "#%d %s %s  %s tiles on %s maps, first %s" % (i, row[0], row[1], row[2], row[3], row[4]),
           fill="black")
    return c


def main(argv):
    if argv[:1] == ["--shots"]:
        print(shots(argv[1], argv[2] if len(argv) > 2 else None))
        return
    tsv, grid_dir, cache, shot_dir, out = argv
    os.makedirs(out, exist_ok=True)
    rows = rows_of(tsv)
    for start in range(0, len(rows), PER_SHEET):
        sheet = Image.new("RGB", (CARD_W * 2, CARD_H * (PER_SHEET // 2)), (60, 60, 60))
        for j, row in enumerate(rows[start:start + PER_SHEET]):
            sheet.paste(card(grid_dir, cache, shot_dir, start + j + 1, row),
                        ((j % 2) * CARD_W, (j // 2) * CARD_H))
        path = os.path.join(out, "cards-%02d.png" % (start // PER_SHEET + 1))
        sheet.save(path)
    print("%s: %d cards, %d sheets" % (out, len(rows), (len(rows) + PER_SHEET - 1) // PER_SHEET))


if __name__ == "__main__":
    main(sys.argv[1:])
