#!/usr/bin/env python3
"""Contact sheets of the 3D suspects' pictures (docs/dev/auto-audits-plan.md, PR 3).

    python3 tools/voxel_sheets.py SHOT_DIR [--per 12] [--out DIR]

Reads SHOT_DIR/voxel-suspects-shots.tsv (cart/tests/drivers/voxelsuspects.lua)
and lays each case out as its 2D and 3D shots side by side, the case's
number, map and reasons under them, `per` cases to a sheet:
sheet-01.png, sheet-02.png...  The 2D shot is the reference: what Polished
draws.  Pillow only.
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw

THUMB = (320, 240)
LABEL = 28
COLS = 2


def cases(shot_dir):
    path = os.path.join(shot_dir, "voxel-suspects-shots.tsv")
    seen = set()
    with open(path, encoding="utf-8") as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 5 or parts[0] in seen:
                continue
            seen.add(parts[0])
            yield {"case": parts[0], "key": parts[1], "map": parts[2], "tile": parts[3], "reasons": parts[4]}


def tile(shot_dir, row):
    cell = Image.new("RGB", (THUMB[0] * 2 + 8, THUMB[1] + LABEL), "white")
    for i, kind in enumerate(("2d", "3d")):
        path = os.path.join(shot_dir, "case-%s-%s.png" % (row["case"], kind))
        if os.path.exists(path):
            img = Image.open(path).convert("RGB")
            img.thumbnail(THUMB)
            cell.paste(img, (i * (THUMB[0] + 8), 0))
    draw = ImageDraw.Draw(cell)
    draw.text((4, THUMB[1] + 2), "#%s %s %s" % (row["case"], row["map"], row["tile"]), fill="black")
    draw.text((4, THUMB[1] + 14), row["reasons"][:90], fill="black")
    return cell


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("shot_dir")
    ap.add_argument("--per", type=int, default=12)
    ap.add_argument("--out")
    args = ap.parse_args()
    out = args.out or args.shot_dir
    rows = list(cases(args.shot_dir))
    if not rows:
        sys.exit("no cases in %s" % args.shot_dir)
    w, h = THUMB[0] * 2 + 8, THUMB[1] + LABEL
    for n in range(0, len(rows), args.per):
        chunk = rows[n:n + args.per]
        lines = (len(chunk) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * (w + 12), lines * (h + 12)), (60, 60, 60))
        for i, row in enumerate(chunk):
            sheet.paste(tile(args.shot_dir, row), ((i % COLS) * (w + 12), (i // COLS) * (h + 12)))
        name = os.path.join(out, "sheet-%02d.png" % (n // args.per + 1))
        sheet.save(name)
        print(name)


if __name__ == "__main__":
    main()
