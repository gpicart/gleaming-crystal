#!/usr/bin/env python3
"""The 3D shape audit (docs/dev/voxel-shape-audit-plan.md).

Reads the tile grids cart/tests/drivers/voxelaudit.lua writes with
VOXEL_AUDIT_GRIDS=all and the cache's tileset sheets, and flags what the voxel
mod draws as a box although its 2D drawing says otherwise:

  round       a 16x16 cell drawn as a box whose drawing shows the floor in
              at least three of its corners (a boulder, a buoy, a bush)
  floorlike   a tile drawn as a box whose drawing is the floor's, pixel for
              pixel (snow, lava, an invisible wall)

    tools/voxel_shapes.py <grid dir> <cache> [--out voxel-shapes.tsv] [--check]

<cache> is the Polished cache (its assets/generated/tilesets/*.png).  Writes
one row per case: check, key (tileset:sources), tiles, maps, first place, map
list.  Reads only files; draws nothing.

With --check (scripts/test.sh --audits) it fails when a case is on neither
tools/voxel_shapes_allow.txt (reviewed as fine) nor
tools/voxel_shapes_baseline.txt (not reviewed yet), and names the listed
cases that are gone.  A list line is the check, a TAB, the key, a TAB, why.
"""
import argparse
import glob
import os
import re
import sys
from collections import defaultdict

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FLIP = 0x1000

# Corner triangles: a pixel (x, y) of a 16x16 cell is in a corner when it is
# within CORNER of that corner along both edges (x + y < CORNER for the top
# left).  6 pixels a corner.
CORNER = 3
# A corner is floor when this share of its pixels is the floor's.
CORNER_FLOOR = 4 / 6
# Round: at least this many floor corners, and a middle (the 8x8 centre)
# whose share of floor pixels is under MIDDLE_FLOOR.
ROUND_CORNERS = 3
MIDDLE_FLOOR = 0.5
# Floor-like: a box tile whose pixels are this share of a floor tile's.
FLOOR_LIKE = 0.9
# A tile is the floor when seen this often in walkable cells drawn flat.
FLOOR_SEEN = 8


def collision_table():
    """Polished's collision permissions (cart/runtime/Collision.lua): byte -> 0 land."""
    text = open(os.path.join(HERE, "..", "cart", "runtime", "Collision.lua")).read()
    body = text[text.index("Collision.TABLE = {"):]
    body = body[:body.index("}")]
    return [int(n) for n in re.findall(r"\d+", body.split("{", 1)[1])]


def read_grid(path):
    lines = open(path).read().splitlines()
    head = lines[0].split()
    map_id, tileset = head[0], head[1]
    tiles, coll, i = [], [], 1
    while i < len(lines) and lines[i] != "collision":
        row = []
        for tok in lines[i].split():
            n = int(tok[:4], 16)
            row.append((n & 0xFFF, bool(n & FLIP), tok[4:]))
        tiles.append(row)
        i += 1
    for line in lines[i + 1:]:
        if line.strip():
            coll.append([int(t, 16) for t in line.split()])
    return map_id, tileset, tiles, coll


class Sheet:
    """A tileset's source sheet: 16 tiles a row, shades as they are drawn."""

    def __init__(self, path):
        im = Image.open(path).convert("L")
        self.w, self.h = im.size
        self.px = im.load()
        self.cache = {}

    def tile(self, src, flip):
        key = (src, flip)
        if key not in self.cache:
            tx, ty = (src % 16) * 8, (src // 16) * 8
            if ty + 8 > self.h:
                self.cache[key] = None
            else:
                rows = []
                for y in range(8):
                    row = [self.px[tx + x, ty + y] for x in range(8)]
                    rows.append(row[::-1] if flip else row)
                self.cache[key] = rows
        return self.cache[key]


def cell_pixels(sheet, tiles, cx, cy):
    """The 16x16 drawing of cell (cx, cy), or None."""
    out = [[0] * 16 for _ in range(16)]
    for dy in range(2):
        for dx in range(2):
            src, flip, _ = tiles[cy * 2 + dy][cx * 2 + dx]
            t = sheet.tile(src, flip)
            if t is None:
                return None
            for y in range(8):
                for x in range(8):
                    out[dy * 8 + y][dx * 8 + x] = t[y][x]
    return out


CORNERS = [
    [(x, y) for y in range(CORNER) for x in range(CORNER) if x + y < CORNER],
]
CORNERS = [
    [(x, y) for x, y in CORNERS[0]],
    [(15 - x, y) for x, y in CORNERS[0]],
    [(x, 15 - y) for x, y in CORNERS[0]],
    [(15 - x, 15 - y) for x, y in CORNERS[0]],
]
MIDDLE = [(x, y) for y in range(4, 12) for x in range(4, 12)]


def share(a, b, points):
    return sum(1 for x, y in points if a[y][x] == b[y][x]) / len(points)


def round_score(drawing, floors):
    """(floor corners, middle floor share) against the best floor."""
    best = (0, 1.0)
    for f in floors:
        corners = sum(1 for c in CORNERS if share(drawing, f, c) >= CORNER_FLOOR)
        middle = share(drawing, f, MIDDLE)
        if (corners, -middle) > (best[0], -best[1]):
            best = (corners, middle)
    return best


def audit(grid_dir, cache):
    land = collision_table()
    sheets = {}
    cases = defaultdict(lambda: {"tiles": 0, "maps": defaultdict(int), "first": None})
    for path in sorted(glob.glob(os.path.join(grid_dir, "voxel-grid-*.txt"))):
        map_id, tileset, tiles, coll = read_grid(path)
        if tileset not in sheets:
            name = tileset.replace("TILESET_", "").lower() + ".png"
            sheet_path = os.path.join(cache, "assets", "generated", "tilesets", name)
            sheets[tileset] = Sheet(sheet_path) if os.path.exists(sheet_path) else None
        sheet = sheets[tileset]
        if sheet is None or not tiles:
            continue
        ch, cw = len(coll), len(coll[0]) if coll else 0

        def walkable(cx, cy):
            return 0 <= cy < ch and 0 <= cx < cw and land[coll[cy][cx] % 256] == 0

        def flat_cell(cx, cy):
            if not walkable(cx, cy):
                return False
            return all(tiles[cy * 2 + dy][cx * 2 + dx][2] == "." for dy in range(2) for dx in range(2))

        def drawn_flat(cx, cy):
            # A cell drawn flat, walkable or not (the sea around a buoy).
            if not (0 <= cy < ch and 0 <= cx < cw):
                return False
            return all(tiles[cy * 2 + dy][cx * 2 + dx][2] == "." for dy in range(2) for dx in range(2))

        # The floor: the tiles of walkable cells drawn flat all over, seen
        # at least FLOOR_SEEN times (a cell half grass, half tree is not).
        seen = defaultdict(int)
        for cy in range(ch):
            for cx in range(cw):
                if flat_cell(cx, cy):
                    for dy in range(2):
                        for dx in range(2):
                            src, flip, _ = tiles[cy * 2 + dy][cx * 2 + dx]
                            seen[(src, flip)] += 1
        floor_tiles = {k: n for k, n in seen.items() if n >= FLOOR_SEEN}
        common = [k for k, _ in sorted(floor_tiles.items(), key=lambda kv: -kv[1])[:6]]

        def add(check, key, x, y):
            c = cases[(check, key)]
            c["tiles"] += 1
            c["maps"][map_id] += 1
            if c["first"] is None:
                c["first"] = "%s %d,%d" % (map_id, x, y)

        for cy in range(ch):
            for cx in range(cw):
                marks = [tiles[cy * 2 + dy][cx * 2 + dx][2] for dy in range(2) for dx in range(2)]
                if not all(m == "B" for m in marks):
                    continue
                drawing = cell_pixels(sheet, tiles, cx, cy)
                if drawing is None:
                    continue
                floors = []
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if drawn_flat(nx, ny):
                        f = cell_pixels(sheet, tiles, nx, ny)
                        if f:
                            floors.append(f)
                for src, flip in common[:2]:
                    t = sheet.tile(src, flip)
                    if t:
                        floors.append([t[y % 8] + t[y % 8] for y in range(16)])
                corners, middle = round_score(drawing, floors)
                if corners >= ROUND_CORNERS and middle < MIDDLE_FLOOR:
                    srcs = sorted({tiles[cy * 2 + dy][cx * 2 + dx][0] for dy in range(2) for dx in range(2)})
                    add("round", "%s:%s" % (tileset, ",".join("%03x" % s for s in srcs)), cx * 2, cy * 2)

        floor_pix = [sheet.tile(s, f) for s, f in floor_tiles]
        floor_pix = [t for t in floor_pix if t]
        for y, row in enumerate(tiles):
            for x, (src, flip, mark) in enumerate(row):
                if mark != "B" or (src, flip) in floor_tiles:
                    if mark == "B" and (src, flip) in floor_tiles:
                        add("floorlike", "%s:%03x" % (tileset, src), x, y)
                    continue
                t = sheet.tile(src, flip)
                if not t:
                    continue
                for f in floor_pix:
                    same = sum(1 for yy in range(8) for xx in range(8) if t[yy][xx] == f[yy][xx]) / 64
                    if same >= FLOOR_LIKE:
                        add("floorlike", "%s:%03x" % (tileset, src), x, y)
                        break
    return cases


def read_list(path):
    """A list of cases (allow or baseline): {(check, key): why}."""
    cases = {}
    if not os.path.exists(path):
        return cases
    for line in open(path).read().splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) >= 3 and parts[0] in ("round", "floorlike"):
            cases[(parts[0], parts[1])] = parts[2]
    return cases


def compare(found, allow, baseline):
    """(new, open, stale allow, gone baseline): the flags on neither list, the
    flags not reviewed as fine, and the listed cases no longer flagged."""
    found = set(found)
    new = sorted(k for k in found if k not in allow and k not in baseline)
    opened = sorted(k for k in found if k not in allow)
    stale = sorted(k for k in allow if k not in found)
    gone = sorted(k for k in baseline if k not in found)
    return new, opened, stale, gone


def check(cases, allow_path, baseline_path):
    """Prints the comparison; answers the number of new cases."""
    new, opened, stale, gone = compare(cases, read_list(allow_path), read_list(baseline_path))
    print("shapes: %d cases (%d not reviewed as fine, %d of them new)" % (len(cases), len(opened), len(new)))
    for k in new:
        print("new shape: %s %s (%s)" % (k[0], k[1], cases[k]["first"]))
    if stale:
        print("%d cases of the allow list are gone: drop them from it" % len(stale))
        for k in stale:
            print("  gone: %s %s" % k)
    if gone:
        print("%d cases of the baseline are gone: drop them from it" % len(gone))
        for k in gone:
            print("  gone: %s %s" % k)
    return len(new)


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("grids")
    ap.add_argument("cache")
    ap.add_argument("--out", default=None)
    ap.add_argument("--check", action="store_true",
                    help="fail on a case on neither tools/voxel_shapes_allow.txt nor the baseline")
    ap.add_argument("--allow", default=os.path.join(HERE, "voxel_shapes_allow.txt"))
    ap.add_argument("--baseline", default=os.path.join(HERE, "voxel_shapes_baseline.txt"))
    a = ap.parse_args(argv)
    cases = audit(a.grids, a.cache)
    rows = sorted(cases.items(), key=lambda kv: (kv[0][0], -kv[1]["tiles"], kv[0][1]))
    out = open(a.out, "w") if a.out else sys.stdout
    out.write("check\tkey\ttiles\tmaps\tfirst\tmap list\n")
    for (kind, key), c in rows:
        maps = " ".join("%s=%d" % kv for kv in sorted(c["maps"].items()))
        out.write("%s\t%s\t%d\t%d\t%s\t%s\n" % (kind, key, c["tiles"], len(c["maps"]), c["first"], maps))
    if a.out:
        out.close()
        print("%s: %d cases (%d round, %d floor-like)" % (a.out, len(rows),
              sum(1 for (k, _) in cases if k == "round"), sum(1 for (k, _) in cases if k == "floorlike")))
    if a.check:
        if not cases:
            print("no grids in %s: run voxelaudit with VOXEL_AUDIT_GRIDS=all" % a.grids)
            return 1
        return 1 if check(cases, a.allow, a.baseline) else 0
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
