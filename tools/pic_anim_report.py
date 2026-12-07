#!/usr/bin/env python3
"""Compares the cart's pic animation sheets against Polished's own strips.

Classic pic loop plan, PR 1 (docs/dev/classic-pic-loop-plan.md).  The
extractor (src/polished/Pokemon.lua) rebuilds every frame of every front pic
from the ROM: the base pic's tiles, the Frames blob's bitmask and tile ids.
Polished's source keeps the same frames drawn out, one under the other, in
gfx/pokemon/<dir>/front.png.  This walks both, frame by frame, and prints
every pic whose frame count or pixels differ.  It runs by hand; nothing of
Polished's art is committed.

    tools/pic_anim_report.py <cache>/assets/generated/battle/anim <polishedcrystal>/gfx/pokemon

The first is a Polished cache's sheet folder (the cart's
mod_cache/gleaming_crystal/polished-vNN); the second a checkout of
Rangi42/polishedcrystal at v3.2.3.  The sheets are RGBA with the outer white
cleared (ImageWriter.matteColor0); the strips are 2-bit grey.  Colours are
compared as a mapping that must stay the same over the whole pic: each sheet
colour (cleared white counts as white) stands for one strip shade.

Exit status: 0 when every pic matches, 1 otherwise.  Needs Pillow.
"""
import os
import sys

from PIL import Image

# The cart names a pic after the form's constant (src/polished/Pokemon.lua
# picName); a few of Polished's folders are named otherwise.
ALIASES = {
    "arbok": "arbok_johto",
    "dudunsparce": "dudunsparce_two_segment",
    "magikarp_two_tone": "magikarp_twotone",
    "pichu_spiky_eared": "pichu_spiky",
    "pikachu_red": "pikachu_pika",
    "pikachu_yellow": "pikachu_chuchu",
    "unown": "unown_a",
}


def strip_dir(root, name):
    for cand in (ALIASES.get(name), name, name + "_plain", name.rstrip("_")):
        if cand and os.path.isfile(os.path.join(root, cand, "front.png")):
            return os.path.join(root, cand, "front.png")
    return None


def sheet_key(pixel):
    r, g, b, a = pixel
    return "clear" if a == 0 else (r, g, b)


def compare(sheet_path, strip_path):
    """Returns (problem or None, frames compared)."""
    sheet = Image.open(sheet_path).convert("RGBA")
    strip = Image.open(strip_path).convert("L")
    size = sheet.width
    if strip.width != size:
        return "size %d, strip %d" % (size, strip.width), 0
    ours, theirs = sheet.height // size, strip.height // size
    if ours != theirs:
        return "%d frames, strip has %d" % (ours, theirs), 0
    sp, tp = sheet.load(), strip.load()
    mapping = {}
    bad_frames = []
    for frame in range(ours):
        bad = 0
        for y in range(size):
            for x in range(size):
                key = sheet_key(sp[x, frame * size + y])
                shade = tp[x, frame * size + y]
                want = mapping.setdefault(key, shade)
                if want != shade:
                    bad += 1
        if bad:
            bad_frames.append("frame %d: %d px" % (frame, bad))
    if bad_frames:
        return ", ".join(bad_frames), ours
    return None, ours


def main(argv):
    if len(argv) != 3:
        print(__doc__.strip().splitlines()[0])
        print("usage: %s <sheet folder> <polishedcrystal gfx/pokemon>" % argv[0])
        return 2
    sheets, strips = argv[1], argv[2]
    names = sorted(f[:-4] for f in os.listdir(sheets) if f.endswith(".png"))
    problems, frames, missing = [], 0, []
    for name in names:
        strip = strip_dir(strips, name)
        if not strip:
            missing.append(name)
            continue
        problem, count = compare(os.path.join(sheets, name + ".png"), strip)
        frames += count
        if problem:
            problems.append("%s: %s" % (name, problem))
    print("%d sheets, %d frames compared, %d differ, %d with no strip"
          % (len(names), frames, len(problems), len(missing)))
    for line in problems:
        print("  differs: " + line)
    for name in missing:
        print("  no strip: " + name)
    return 0 if not problems and not missing else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
