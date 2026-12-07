# Walks single steps in the player's own ROM, headless in PyBoy (pip install
# pyboy), to check a cell the cart's walk calls shut (phase 33, PR 1:
# docs/dev/phase33.md, "The four walks").  For each case the player is
# put on a map's cell from a new game's save, the event flags named are set,
# and one step is pressed; the line says where the player ended up.
#
#   python3 tools/rom/walk_cells.py polishedcrystal-3.2.3.gbc polishedcrystal-3.2.3.sym CASES
#
# CASES is a file of lines "GROUP MAP X Y DIR [+FLAG ...] [# note]" (the
# group and map numbers walkdiag.lua prints in its header; DIR up, down,
# left or right; +FLAG an event flag number to set first).  A line
# "expect moved|stayed|warped" after a case checks it; the script exits 1 on
# a mismatch.  The ROM and the .sym stay outside the repository.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mgba"))
from pyboy_emu import PyBoyEmu

DELTA = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}


def new_game(e, cache):
    """A new game standing in the bedroom (mash A, START now and then)."""
    if os.path.exists(cache):
        e.load(cache)
        return
    for i in range(900):
        e.press("START" if i % 70 == 69 else "A", 4, 6)
    for _ in range(60):
        e.press("B", 4, 6)
    e.save(cache)


def where(e):
    return e.u8("wMapGroup"), e.u8("wMapNumber"), e.u8("wXCoord"), e.u8("wYCoord")


def warp(e, group, number, x, y):
    e.write("wMapGroup", [group, number, y, x])
    e.write("wDefaultSpawnpoint", [0xFF])
    e.write("hMapEntryMethod", [0xF1])
    e.write("wMapStatus", [1])
    e.frames(120)


def set_flag(e, n):
    bank, a = e.addr("wEventFlags", n // 8)
    e._set(bank, a, e._get(bank, a) | (1 << (n % 8)))


FACING = {"down": 0, "up": 4, "left": 8, "right": 12}  # wPlayerDirection's bits 2-3


def step(e, d):
    # A tap facing another way only turns the player; facing this way it
    # already steps.
    if e.u8("wPlayerDirection") & 0x0C != FACING[d]:
        e.hold(d.upper(), 3)
        e.hold("", 12)
    e.hold(d.upper(), 8)   # one step (a step takes 16 frames)
    e.hold("", 40)


def main():
    rom, sym, cases = sys.argv[1:4]
    e = PyBoyEmu(rom, sym)
    cache = os.path.join(os.environ.get("WORK", "/tmp"), "walk_cells_newgame.state")
    new_game(e, cache)
    if "wMapNumber" not in e.sym:
        e.sym["wMapNumber"] = (e.sym["wMapGroup"][0], e.sym["wMapGroup"][1] + 1)
    bad, last = 0, None
    for line in open(cases):
        text = line.split("#", 1)[0].split()
        if not text:
            continue
        if text[0] == "expect":
            got = last[1]
            ok = got == text[1]
            bad += 0 if ok else 1
            print("  expect %s: %s" % (text[1], "ok" if ok else "MISMATCH (%s)" % got))
            continue
        group, number, x, y = (int(v) for v in text[:4])
        d = text[4]
        e.load(cache)
        e.frames(10)
        for f in text[5:]:
            if f.startswith("+"):
                set_flag(e, int(f[1:]))
        warp(e, group, number, x, y)
        before = where(e)
        step(e, d)
        after = where(e)
        dx, dy = DELTA[d]
        if after[:2] != before[:2]:
            what = "warped"
        elif after[2:] == before[2:]:
            what = "stayed"
        else:
            what = "moved"
        last = (after, what)
        note = line.split("#", 1)[1].strip() if "#" in line else ""
        print("%d:%d (%d,%d) %s -> %d:%d (%d,%d) %s  %s" % (before + (d,) + after + (what, note)))
        if before[:2] != (group, number) or before[2:] != (x, y):
            print("  (the warp put the player at %d:%d (%d,%d))" % before)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
