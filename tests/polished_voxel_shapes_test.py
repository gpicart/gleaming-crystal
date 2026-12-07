#!/usr/bin/env python3
"""ROM-free tests for tools/voxel_shapes.py, the 3D shape audit
(docs/dev/voxel-shape-audit-plan.md).

A made-up tileset sheet and map grid: a floor, a boulder drawn over it (round),
a crate filling its whole cell (a box is right), a tile the same as the floor
standing as a box (floor-like), and a wall face (not floor-like).
"""

import os
import sys
import tempfile
from pathlib import Path
from unittest import TestCase, main

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import voxel_shapes  # noqa: E402

FLOOR, ROCK, CRATE, WALL = 200, 60, 120, 20


def floor_px(x, y):
    return FLOOR if (x + y) % 4 else 170


def make_sheet(path):
    im = Image.new("L", (128, 16), 0)
    px = im.load()

    def tile(n, f):
        tx, ty = (n % 16) * 8, (n // 16) * 8
        for y in range(8):
            for x in range(8):
                px[tx + x, ty + y] = f(x, y)

    tile(0, floor_px)                                         # $00 the floor
    # $01-$04 a boulder: a disc over the floor, as a 2x2 cell
    for n, (ox, oy) in zip(range(1, 5), ((0, 0), (8, 0), (0, 8), (8, 8))):
        tile(n, lambda x, y, ox=ox, oy=oy:
             ROCK if (x + ox - 7.5) ** 2 + (y + oy - 7.5) ** 2 <= 49 else floor_px(x + ox, y + oy))
    for n in range(5, 9):                                     # $05-$08 a crate, edge to edge
        tile(n, lambda x, y: CRATE if 0 < x < 7 else 90)
    tile(9, floor_px)                                         # $09 the floor again
    tile(10, lambda x, y: WALL + (x % 2) * 10)               # $0a a wall face
    im.save(path)


def grid_text():
    # 8x8 tiles (4x4 cells): floor all round; the boulder at cell (1,1), the
    # crate at (2,1); the floor-like $09 and the wall $0a in the bottom rows.
    tiles = [["0000."] * 8 for _ in range(8)]
    for (x, y), n in zip(((2, 2), (3, 2), (2, 3), (3, 3)), range(1, 5)):
        tiles[y][x] = "%04xB" % n
    for (x, y), n in zip(((4, 2), (5, 2), (4, 3), (5, 3)), range(5, 9)):
        tiles[y][x] = "%04xB" % n
    tiles[6][2], tiles[6][3] = "0009B", "000aB"
    coll = [["00"] * 4 for _ in range(4)]
    coll[1][1] = coll[1][2] = coll[3][1] = "07"
    lines = ["TESTMAP TILESET_TEST 8x8 tiles"] + [" ".join(r) for r in tiles] + ["collision"]
    lines += [" ".join(r) for r in coll]
    return "\n".join(lines) + "\n"


class ShapesTest(TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        os.makedirs(os.path.join(self.dir, "assets", "generated", "tilesets"))
        make_sheet(os.path.join(self.dir, "assets", "generated", "tilesets", "test.png"))
        with open(os.path.join(self.dir, "voxel-grid-TESTMAP.txt"), "w") as f:
            f.write(grid_text())
        self.cases = voxel_shapes.audit(self.dir, self.dir)

    def test_boulder_is_round(self):
        self.assertIn(("round", "TILESET_TEST:001,002,003,004"), self.cases)

    def test_crate_is_not(self):
        self.assertNotIn(("round", "TILESET_TEST:005,006,007,008"), self.cases)

    def test_floor_drawn_as_a_box(self):
        self.assertIn(("floorlike", "TILESET_TEST:009"), self.cases)

    def test_wall_face_is_not(self):
        self.assertNotIn(("floorlike", "TILESET_TEST:00a"), self.cases)

    def test_first_place_and_count(self):
        c = self.cases[("round", "TILESET_TEST:001,002,003,004")]
        self.assertEqual(c["tiles"], 1)
        self.assertEqual(c["first"], "TESTMAP 2,2")

    def lists(self, allow, baseline):
        a, b = os.path.join(self.dir, "allow.txt"), os.path.join(self.dir, "baseline.txt")
        with open(a, "w") as f:
            f.write("# reviewed\n" + allow)
        with open(b, "w") as f:
            f.write(baseline)
        return a, b

    def test_lists_parse(self):
        a, _ = self.lists("round\tTILESET_TEST:001\tfine\nbroken line\n", "")
        self.assertEqual(voxel_shapes.read_list(a), {("round", "TILESET_TEST:001"): "fine"})
        self.assertEqual(voxel_shapes.read_list(os.path.join(self.dir, "none.txt")), {})

    def test_check_passes_with_both_listed(self):
        a, b = self.lists("round\tTILESET_TEST:001,002,003,004\ta boulder that is fine\n",
                          "floorlike\tTILESET_TEST:009\tnot reviewed\n")
        self.assertEqual(voxel_shapes.check(self.cases, a, b), 0)

    def test_check_fails_on_an_unlisted_case(self):
        a, b = self.lists("round\tTILESET_TEST:001,002,003,004\tfine\n", "")
        self.assertEqual(voxel_shapes.check(self.cases, a, b), 1)

    def test_check_keys_by_check_too(self):
        # The same key under the other check is not the reviewed case.
        a, b = self.lists("round\tTILESET_TEST:009\tfine\n"
                          "round\tTILESET_TEST:001,002,003,004\tfine\n", "")
        self.assertEqual(voxel_shapes.check(self.cases, a, b), 1)

    def test_gone_cases_are_named(self):
        allow = {("round", "TILESET_TEST:0ff"): "fixed since"}
        new, opened, stale, gone = voxel_shapes.compare(self.cases, allow, {("floorlike", "TILESET_TEST:009"): ""})
        self.assertEqual(stale, [("round", "TILESET_TEST:0ff")])
        self.assertEqual(gone, [])
        self.assertEqual(new, [("round", "TILESET_TEST:001,002,003,004")])
        self.assertEqual(len(opened), 2)

    def test_main_check_end_to_end(self):
        # The command line scripts/test.sh --audits runs, tsv and check.
        out = os.path.join(self.dir, "voxel-shapes.tsv")
        a, b = self.lists("round\tTILESET_TEST:001,002,003,004\tfine\n",
                          "floorlike\tTILESET_TEST:009\tnot reviewed\n")
        args = [self.dir, self.dir, "--out", out, "--check", "--allow", a, "--baseline", b]
        self.assertEqual(voxel_shapes.main(args), 0)
        self.assertEqual(len(open(out).read().splitlines()), 3)
        a, _ = self.lists("", "")
        self.assertEqual(voxel_shapes.main(args[:-4] + ["--allow", a, "--baseline", a]), 1)


if __name__ == "__main__":
    main()
