#!/usr/bin/env python3
"""Writes cart/runtime/voxel/reuse.lua: which of Polished's source tiles
draw the same as the Crystal tiles Gmarc's Gen 2 Voxel Mod builds its
authored models from (phase 23, PR 6).

The models are the mod's and stay in the mod: at run time the cart reads
them from the installed mod (profileExtensions:current().buildings), puts
its own tile numbers in them through this table, and registers them for
its own tilesets (compat/Voxel.lua).  What this tool writes is numbers
only: for each Polished tileset, for each Crystal tileset paired with it,
Crystal tile -> Polished source tile, for the Crystal tiles the mod's
models of that tileset use.  A model needs every one of its tiles to be
there, so the tool keeps only the tiles of models that map in full.

A Crystal tile maps to a Polished one when the two draw the same pixels
(shades, before palettes).  The map group's roof (tiles $0a-$12, loaded per
town by LoadMapGroupRoof in both games) maps slot to slot.  A tile that
Polished retouched maps to its nearest one when at most NEAR pixels differ
and no other tile is as near.

    tools/voxel_reuse.py <crystal cache> <polished cache> [<mod checkout>]

<crystal cache> is the engine's Crystal cache (the folder with
assets/generated/tilesets/johto.png), <polished cache> the cart's
(mod_cache/gleaming_crystal/polished-vNN), <mod checkout> the pinned Release zip
unpacked where tools/voxel_mod.sh keeps it (.voxel-mod/mod by default).
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "cart/runtime/voxel/reuse.lua")
OUT_INHERIT = os.path.join(ROOT, "cart/runtime/voxel/inherit.lua")
NEAR = 8
ROOF = range(0x0a, 0x13)

# Crystal's tileset -> Polished's tilesets that carry its art.
PAIRS = {
    "TILESET_JOHTO": ["TILESET_JOHTO_TRADITIONAL", "TILESET_JOHTO_OVERCAST", "TILESET_BATTLE_TOWER_OUTSIDE"],
    "TILESET_JOHTO_MODERN": ["TILESET_JOHTO_MODERN"],
    "TILESET_KANTO": ["TILESET_KANTO"],
    "TILESET_FOREST": ["TILESET_FOREST"],
    "TILESET_PARK": ["TILESET_PARK"],
    "TILESET_GATE": ["TILESET_GATE"],
    "TILESET_MART": ["TILESET_MART"],
    "TILESET_POKECENTER": ["TILESET_POKECENTER"],
    "TILESET_HOUSE": ["TILESET_JOHTO_HOUSE", "TILESET_KANTO_HOUSE"],
    # Playtest (2026-11-16): Polished draws the bedroom with the house tileset.
    "TILESET_PLAYERS_ROOM": ["TILESET_JOHTO_HOUSE"],
    "TILESET_TRADITIONAL_HOUSE": ["TILESET_TRADITIONAL_HOUSE"],
    "TILESET_LAB": ["TILESET_LAB"],
    "TILESET_RADIO_TOWER": ["TILESET_RADIO_TOWER"],
    "TILESET_RUINS_OF_ALPH": ["TILESET_RUINS_OF_ALPH", "TILESET_ALPH_WORD_ROOM"],
    "TILESET_TOWER": ["TILESET_SPROUT_TOWER"],
    "TILESET_LIGHTHOUSE": ["TILESET_LIGHTHOUSE"],
    "TILESET_TRAIN_STATION": ["TILESET_MAGNET_TRAIN"],
    "TILESET_UNDERGROUND": ["TILESET_UNDERGROUND"],
    "TILESET_ICE_PATH": ["TILESET_ICE_PATH"],
    "TILESET_CHAMPIONS_ROOM": ["TILESET_CHAMPIONS_ROOM"],
    "TILESET_FACILITY": ["TILESET_FACILITY"],
    "TILESET_GAME_CORNER": ["TILESET_GAME_CORNER"],
    "TILESET_MANSION": ["TILESET_CELADON_MANSION"],
    "TILESET_PORT": ["TILESET_PORT"],
}
# Models of his left off a Polished tileset: (Crystal tileset, Polished
# tileset) -> his tiles; a model with any of them is not reused there.
# Playtest (2026-12-07): his Tin Tower stairwell (tower_stairs_down, $0e
# $0f $1e $1f) stood as a black pit under Polished's art; the cart draws
# the flight itself (compat/VoxelTowerStairs.lua).
NOT_REUSED = {
    ("TILESET_TOWER", "TILESET_SPROUT_TOWER"): {0x0e, 0x0f, 0x1e, 0x1f},
}
# Phase 29: Gmarc's round trees on the Polished tilesets whose tree art he
# never drew.  Polished redrew Kanto's tree, so no pixel test matches it,
# but it stands on the same 2 x 2 cells as Crystal's: his model keeps its
# shape and takes Polished's pixels.  Polished tileset -> Crystal tileset,
# { Crystal tile = Polished source tile }.
TREES = {
    "TILESET_KANTO": ("TILESET_KANTO", {64: 0x1e, 65: 0x1f, 80: 0x2e, 81: 0x2f}),
    "TILESET_INDIGO_PLATEAU": ("TILESET_KANTO", {64: 0x1e, 65: 0x1f, 80: 0x2e, 81: 0x2f}),
    "TILESET_SAFARI_ZONE": ("TILESET_KANTO", {64: 0x2a, 65: 0x2b, 80: 0x3a, 81: 0x3b}),
    "TILESET_FOREST": ("TILESET_KANTO", {64: 0x05, 65: 0x06, 80: 0x15, 81: 0x16}),
}
# Playtest (2026-11-16): the bedroom's PC, radio and TV, which Polished
# retouched (no pixel test matches them) but drew on the same cells as
# Crystal's: his models keep their shape and take Polished's pixels.
TREES["TILESET_JOHTO_HOUSE"] = ("TILESET_PLAYERS_ROOM", {
    0x0b: 0x066, 0x0c: 0x067, 0x1b: 0x076, 0x1c: 0x077, 0x2b: 0x106, 0x2c: 0x107,  # the PC
    0x42: 0x064, 0x43: 0x065, 0x52: 0x074, 0x53: 0x075,  # the radio
    0x3b: 0x060, 0x3c: 0x061, 0x4b: 0x070, 0x4c: 0x071, 0x5b: 0x100, 0x5c: 0x101,  # the TV
})
# Phase 32, PR 11: the trees phase 29 left as boxes, each one of his models
# put on a second drawing of a tileset that already reuses it, under an id
# of its own.  Polished tileset -> [(Crystal tileset, model id, id suffix,
# { Crystal tile = Polished source tile })].
#   Viridian Forest: its big round tree ($54-$57 / $64-$67 / $74-$77 /
#   $104-$107, Ilex's is $50...), the same tree with its top hidden under
#   the one above ($6c-$6f / $10c $65 $66 $10d: the rows of half canopies),
#   and the small tree ($07 $08 / $17 $18).
#   Shamouti: the tree is drawn with mirrored tiles (the right half is the
#   left one X-flipped, written MIRRORED + tile: compat/VoxelShapes.lua);
#   the single crown ($1e), the crown over a row of trees ($1f) and the
#   trunks ($3e / $4e): left as 32 px boxes, the trunks hid the rows behind.
MIRRORED = 0x1000
# His Route 29/46 gate in Crystal's tiles -> Polished's drawing of it (the
# same in both Johto tilesets): Route 29's rows, then Route 46's roof rows.
GATE_29_46 = {0x1a: 0x26, 0x07: 0x05, 0x1c: MIRRORED + 0x26, 0x26: 0x15, 0x37: 0x44, 0x38: 0x45,
              0x01: 0x36, 0x02: 0x37, 0x39: 0x54, 0x3a: 0x55, 0x16: MIRRORED + 0x36,
              0x31: 0x30, 0x36: 0x07, 0x34: 0x33, 0x41: 0x40, 0x48: 0x17, 0x44: 0x43,
              0x51: 0x50, 0x52: 0x51, 0x54: 0x53}
# Playtest (2026-11-16): a Hidden Grotto's entrance ($6e $6f) is a hole
# drawn over the trunks of two trees in a row, so neither matched his tree
# and the pair stood as one dark box: his tree, with its trunk's right half
# (left tree) or left half (right tree) the hole's.
JOHTO_TREE = {0x1e: 0x1e, 0x1f: 0x1f, 0x2e: 0x2e, 0x2f: 0x2f, 0x3e: 0x3e, 0x3f: 0x3f}
GROTTO_TREES = [
    ("TILESET_JOHTO", "johto_tree", "_grotto_left", {**JOHTO_TREE, 0x3f: 0x6e}),
    ("TILESET_JOHTO", "johto_tree", "_grotto_right", {**JOHTO_TREE, 0x3e: 0x6f}),
]
# Polished's forest trees in 2x2 pieces (see EXTRA_TREES' TILESET_FOREST):
# a whole tree's four, and the two canopy pieces of the dense woods.  Ilex
# Forest (Murky Swamp, the tree grotto) and Viridian Forest draw the same
# pieces in two sets of tiles.
ILEX_PIECES = {"TL": (0x50, 0x51, 0x60, 0x61), "TR": (0x52, 0x53, 0x62, 0x63), "BL": (0x70, 0x71, 0x100, 0x101),
               "BR": (0x72, 0x73, 0x102, 0x103), "X": (0x5c, 0x5d, 0x7c, 0x61), "Y": (0x5e, 0x5f, 0x62, 0x7d)}
VIRIDIAN_PIECES = {"TL": (0x54, 0x55, 0x64, 0x65), "TR": (0x56, 0x57, 0x66, 0x67), "BL": (0x74, 0x75, 0x104, 0x105),
                   "BR": (0x76, 0x77, 0x106, 0x107), "X": (0x6c, 0x6d, 0x10c, 0x65), "Y": (0x6e, 0x6f, 0x66, 0x10d)}
# Playtest (2026-11-19): the Yellow Forest's yellow trees, the same pieces
# in a third set of tiles; they stood as boxes.
YELLOW_PIECES = {"TL": (0x58, 0x59, 0x68, 0x69), "TR": (0x5a, 0x5b, 0x6a, 0x6b), "BL": (0x78, 0x79, 0x108, 0x109),
                 "BR": (0x7a, 0x7b, 0x10a, 0x10b), "X": (0x11c, 0x11d, 0x12c, 0x69), "Y": (0x11e, 0x11f, 0x6a, 0x12d)}
# The 4x4 mixes the maps use, a block each (top left, top right, bottom
# left, bottom right).  His models claim in list order, each scanning the
# map from the top left, so the canopy alone comes last: any mix with a
# piece of a tree only matches on its own block, while the canopy also
# matches half a block over and, claimed first, left rings of pieces around
# it as boxes.
FOREST_MIXES = [
    ("TL", "TR", "BL", "BR"), ("X", "TR", "Y", "BR"), ("TL", "Y", "BL", "X"), ("TL", "TR", "Y", "X"),
    ("X", "Y", "BL", "BR"), ("TL", "TR", "BL", "X"), ("X", "TR", "BL", "BR"), ("TL", "TR", "Y", "BR"),
    ("TL", "Y", "Y", "X"), ("TL", "Y", "BL", "BR"), ("X", "Y", "Y", "BR"), ("X", "TR", "Y", "X"),
    ("X", "Y", "BL", "X"), ("TL", "Y", "Y", "BR"), ("Y", "X", "BR", "BL"), ("X", "Y", "Y", "X")]


def forest_grids(pieces):
    grids = []
    for mix in FOREST_MIXES:
        tl, tr, bl, br = (pieces[k] for k in mix)
        grids.append([[tl[0], tl[1], tr[0], tr[1]], [tl[2], tl[3], tr[2], tr[3]],
                      [bl[0], bl[1], br[0], br[1]], [bl[2], bl[3], br[2], br[3]]])
    return grids


FOREST_GRIDS = forest_grids(ILEX_PIECES)
VIRIDIAN_GRIDS = forest_grids(VIRIDIAN_PIECES)
YELLOW_GRIDS = forest_grids(YELLOW_PIECES)
# The Pokemon Centers' healing machine (his model, by position: `grid` is
# Polished's drawing of it, `floor` the source tile his model stands on).
def HEALING_MACHINE(floor, grid):
    return ("TILESET_POKECENTER", "center_healing_machine", "_polished", {0x11: floor}, grid)


# Ilex Forest's gatehouse, as Polished draws it: the plank roof ($0a-$2c,
# five rows and the eave), the brick front ($3a $3b, the right edge
# mirrored) with three pairs of windows ($09) and, on the north one, the
# door ($22 $23 / $32 $33) over the foot row ($4a $4b).
def FOREST_GATE(door):
    def wall(mid):
        return [0x3a] + mid + [MIRRORED + 0x3a]
    plain = [0x3b] * 10
    rows = [[0x0a] + [0x0b] * 10 + [0x0c]] + [[0x1a] + [0x1b] * 10 + [0x1c]] * 4
    rows += [[0x2a] + [0x2b] * 10 + [0x2c], wall(plain),
             wall([0x09, 0x09, 0x3b, 0x3b, 0x09, 0x09, 0x3b, 0x3b, 0x09, 0x09]), wall(plain), wall(plain)]
    if door:
        rows += [wall([0x3b, 0x22, 0x23] + [0x3b] * 7), [0x4a, 0x4b, 0x32, 0x33] + [0x4b] * 7 + [MIRRORED + 0x4a]]
    else:
        rows += [wall(plain), [0x4a] + [0x4b] * 10 + [MIRRORED + 0x4a]]
    return rows


# The fruit trees ($4c $4d / $5c $5d): his fruit tree.  Playtest
# (2026-11-16): Route 33's (the overcast tileset) stood as a box.
FRUIT_TREE = ("TILESET_JOHTO", "johto_fruit_tree", "_polished", {0x13: 0x4c, 0x15: 0x4d, 0x45: 0x5c, 0x1d: 0x5d})
EXTRA_TREES = {
    "TILESET_FOREST": [
        ("TILESET_FOREST", "forest_tree", "_viridian",
         {0x0c: 0x54, 0x0d: 0x55, 0x0e: 0x56, 0x0f: 0x57, 0x1c: 0x64, 0x1d: 0x65, 0x1e: 0x66, 0x1f: 0x67,
          0x2c: 0x74, 0x2d: 0x75, 0x2e: 0x76, 0x2f: 0x77, 0x3c: 0x104, 0x3d: 0x105, 0x3e: 0x106, 0x3f: 0x107}),
        ("TILESET_FOREST", "forest_tree", "_viridian_row",
         {0x0c: 0x6c, 0x0d: 0x6d, 0x0e: 0x6e, 0x0f: 0x6f, 0x1c: 0x10c, 0x1d: 0x65, 0x1e: 0x66, 0x1f: 0x10d,
          0x2c: 0x74, 0x2d: 0x75, 0x2e: 0x76, 0x2f: 0x77, 0x3c: 0x104, 0x3d: 0x105, 0x3e: 0x106, 0x3f: 0x107}),
        ("TILESET_KANTO", "kanto_tree", "_viridian_small", {64: 0x07, 65: 0x08, 80: 0x17, 81: 0x18}),
        # Playtest (2026-11-16): Ilex Forest's trees stood as flat boxes.
        # Polished redrew the forest (Murky Swamp and the tree grotto too) in
        # 2x2 pieces: a whole tree is $50 $51 / $60 $61, $52 $53 / $62 $63,
        # $70 $71 / $100 $101, $72 $73 / $102 $103, and the dense woods
        # overlap them with canopy pieces ($5c $5d / $7c $61, $5e $5f /
        # $62 $7d).  Each 4x4 mix of them the maps use takes his tree by
        # position (FOREST_GRIDS, most used first).
    ] + [("TILESET_FOREST", "forest_tree", "_ilex%d" % (n + 1), {}, grid)
         for n, grid in enumerate(FOREST_GRIDS)] + [
        # Playtest (2026-11-17 audit): Viridian Forest's woods the same way
        # (its whole tree and one mix are the rows above).
    ] + [("TILESET_FOREST", "forest_tree", "_viridian_mix%d" % (n + 1), {}, grid)
         for n, grid in enumerate(VIRIDIAN_GRIDS) if n not in (0, 4)] + [
        # The Yellow Forest's woods (YELLOW_PIECES).
    ] + [("TILESET_FOREST", "forest_tree", "_yellow%d" % (n + 1), {}, grid)
         for n, grid in enumerate(YELLOW_GRIDS)] + [
        # Playtest (2026-11-18): Ilex Forest's Moss Rock ($3e $3f / $4e
        # $4f, Leafeon's) stood as a tall box with the rock drawn twice up
        # its faces: his cave rock, with Polished's pixels.
        ("TILESET_CAVE", "cave_boulder", "_moss", {0x0c: 0x3e, 0x0d: 0x3f, 0x1c: 0x4e, 0x1d: 0x4f}),
        # Playtest (2026-11-18): Ilex Forest's two gatehouses stood as a
        # flat brick box under a flat plank slab.  Polished redrew Crystal's
        # gate (planks for the roof, bricks for the walls), on the same
        # 12 x 12 tiles: his two forest gates by position.
        ("TILESET_FOREST", "forest_gate_north", "_polished", {}, FOREST_GATE(door=True)),
        ("TILESET_FOREST", "forest_gate_south", "_polished", {}, FOREST_GATE(door=False)),
    ],
    # Playtest (2026-11-16): the pines whose lower half a roof or a porch
    # hides (New Bark, behind the stairs beside Elm's lab) stood as dark
    # boxes: the top half ($1e $1f / $2e $2f) left over once his whole
    # pines have claimed theirs takes his small tree.
    # (the grotto's trees first: his small tree "_cut" below would claim
    # their tops)
    "TILESET_JOHTO_TRADITIONAL": GROTTO_TREES + [
        ("TILESET_JOHTO", "johto_small_tree", "_cut", {0x1e: 0x1e, 0x1f: 0x1f, 0x3e: 0x2e, 0x3f: 0x2f}),
        # The mailboxes ($12a $12a / $13a $13b) stood as gray boxes: his
        # signboard's plate on its post, with the mailbox's pixels.
        ("TILESET_JOHTO", "johto_sign", "_mailbox", {0x4e: 0x12a, 0x4f: MIRRORED + 0x12a, 0x5e: 0x13a, 0x5f: 0x13b}),
        # The Route 29/46 gate (Route 29's half, his model of the whole
        # gate with Route 46's rows over it): it stood as a flat-roofed box.
        ("TILESET_JOHTO", "johto_route_29_46_gate_south", "_polished", GATE_29_46),
        FRUIT_TREE,
    ],
    # Playtest (2026-11-16): the starter table in Elm's lab (and the other
    # long lab tables) is his work table, drawn with its left end mirrored
    # for the right one ($05 $06 .. ~$05 / $15 $16 .. ~$15 / $25 $26 .. $27).
    "TILESET_LAB": [
        ("TILESET_LAB", "lab_worktable", "_polished",
         {0x05: 0x05, 0x06: 0x06, 0x07: MIRRORED + 0x05, 0x15: 0x15, 0x16: 0x16, 0x17: MIRRORED + 0x15,
          0x25: 0x25, 0x26: 0x26, 0x27: 0x27}),
    ],
    # Playtest (2026-11-16): the Centers' waiting seats ($4a $4b / $5a $5b).
    # His healing machine is drawn the same, but Polished mirrors the half
    # of its row 3 his repeats ($3d $3d), so it goes by position; his wall
    # notice is the missions board's picture ($100-$103).
    "TILESET_POKECENTER": [
        HEALING_MACHINE(0x01, [[0x04, 0x05, 0x06, MIRRORED + 0x04], [0x14, 0x15, MIRRORED + 0x15, MIRRORED + 0x14],
                               [0x24, 0x25, MIRRORED + 0x25, MIRRORED + 0x24], [0x34, 0x35, MIRRORED + 0x35, MIRRORED + 0x34]]),
        ("TILESET_POKECENTER", "center_wall_notice", "_polished",
         {0x22: 0x100, 0x23: 0x101, 0x32: 0x102, 0x33: 0x103}),
        ("TILESET_POKECENTER", "center_seat", "_polished", {0x48: 0x4a, 0x49: 0x4b, 0x58: 0x5a, 0x59: 0x5b}),
    ],
    # Playtest (2026-11-18): the same machine, pixel for pixel, behind the
    # counters of Goldenrod's Pokemon Center (it stood as a flat front),
    # the Battle Tower's and the Battle Factory's lobbies (boxes): his
    # machine by position on each, the floor under it each one's own.
    "TILESET_POKECOM_CENTER": [
        HEALING_MACHINE(0x01, [[0x2c, 0x2d, 0x2e, MIRRORED + 0x2c], [0x3c, 0x3d, MIRRORED + 0x3d, MIRRORED + 0x3c],
                               [0x4c, 0x4d, MIRRORED + 0x4d, MIRRORED + 0x4c], [0x5c, 0x5d, MIRRORED + 0x5d, MIRRORED + 0x5c]]),
    ],
    "TILESET_BATTLE_TOWER_INSIDE": [
        HEALING_MACHINE(0x01, [[0x20, 0x21, 0x0f, MIRRORED + 0x20], [0x30, 0x31, MIRRORED + 0x31, MIRRORED + 0x30],
                               [0x40, 0x41, MIRRORED + 0x41, MIRRORED + 0x40], [0x50, 0x51, MIRRORED + 0x51, MIRRORED + 0x50]]),
    ],
    "TILESET_BATTLE_FACTORY": [
        HEALING_MACHINE(0x07, [[0x10, 0x11, 0x12, MIRRORED + 0x10], [0x20, 0x21, MIRRORED + 0x21, MIRRORED + 0x20],
                               [0x30, 0x31, MIRRORED + 0x31, MIRRORED + 0x30], [0x40, 0x41, MIRRORED + 0x41, MIRRORED + 0x40]]),
    ],
    # Playtest (2026-11-16): the caves' rock ($0e $0f / $1e $1f, in the
    # blocks where Crystal has $0c $0d / $1c $1d) stood as square boxes with
    # the drawing on their faces: his cave rock, with Polished's pixels.
    "TILESET_CAVE": [
        ("TILESET_CAVE", "cave_boulder", "_polished", {0x0c: 0x0e, 0x0d: 0x0f, 0x1c: 0x1e, 0x1d: 0x1f}),
    ],
    # Playtest (2026-11-18): the Ruins of Alph's Pokemon statues ($16 $17 /
    # $26 $27 / $18 $19 / $28 $29) stood as two boxes, one on the other, the
    # head's picture on top like a book on a table.  Polished redrew the
    # head (another Pokemon), so they missed his statue: his statue, with
    # Polished's pixels.
    "TILESET_RUINS_OF_ALPH": [
        ("TILESET_RUINS_OF_ALPH", "ruins_statue", "_polished",
         {0x0e: 0x16, 0x0f: 0x17, 0x1e: 0x26, 0x1f: 0x27, 0x2e: 0x18, 0x2f: 0x19, 0x3e: 0x28, 0x3f: 0x29}),
    ],
    "TILESET_JOHTO_OVERCAST": GROTTO_TREES + [FRUIT_TREE],
    "TILESET_JOHTO_MODERN": GROTTO_TREES + [FRUIT_TREE],
}
def GYM_STATUE(grid):
    return ("TILESET_RUINS_OF_ALPH", "ruins_statue", "_gym", {}, grid)


# Playtest (2026-11-18): rows that go BEFORE the tileset's own rows: a
# bigger model of his whose top rows a smaller one of his would claim first.
# The low table of Ecruteak's (and Violet's) houses is the cart's own prop
# (runtime/voxel/props.lua): his low table squeezed its front edge.  The
# radio on the shelf ($0a $0b / $1a $1b, redrawn) stood as a
# box: his radio.  Kurt's workbench (one more row than his) the same way.
EARLY = {
    # Playtest (2026-11-18): Polished's gym statue (a Pokemon on a round
    # pedestal, the same drawing in five tilesets) stood as a tall box with
    # the drawing on its faces ("these columns look bad"): his Ruins of
    # Alph statue, the same head over a pedestal, with Polished's pixels.
    "TILESET_SPROUT_TOWER": [GYM_STATUE([[0x22, 0x23], [0x32, 0x33], [0x12, 0x13], [0x36, 0x37]])],
    "TILESET_MAGNET_TRAIN": [GYM_STATUE([[0x44, 0x45], [0x54, 0x55], [0x46, 0x47], [0x56, 0x57]])],
    "TILESET_PORT": [GYM_STATUE([[0x0e, 0x0f], [0x1e, 0x1f], [0x2e, 0x2f], [0x3e, 0x3f]])],
    "TILESET_GAME_CORNER": [GYM_STATUE([[0x2e, 0x2f], [0x3e, 0x3f], [0x4e, 0x4f], [0x5e, 0x5f]])],
    "TILESET_UNDERGROUND": [GYM_STATUE([[0x08, 0x09], [0x18, 0x19], [0x40, 0x41], [0x42, 0x43]])],
    "TILESET_TRADITIONAL_HOUSE": [
        ("TILESET_TRADITIONAL_HOUSE", "traditional_radio", "_polished", {}, [[0x0a, 0x0b], [0x1a, 0x1b]]),
        ("TILESET_TRADITIONAL_HOUSE", "traditional_workbench", "_polished", {},
         [[0x23, 0x22, 0x22, 0x22, 0x22, 0x22, 0x22, 0x24], [0x33, 0x32, 0x32, 0x0c, 0x0d, 0x32, 0x2a, 0x34],
          [0x33, 0x32, 0x32, 0x32, 0x32, 0x1c, 0x1d, 0x34], [0x33, 0x05, 0x51, 0x51, 0x51, 0x51, 0x51, 0x26]]),
        ("TILESET_TRADITIONAL_HOUSE", "traditional_workbench_side", "_polished", {},
         [[0x33, 0x34], [0x33, 0x34], [0x33, 0x34], [0x25, 0x26]]),
    ],
}
# Playtest (2026-11-18): the houses' table with a bowl on it ($30 $31 $02
# ~$30 in its second row; the player's house, Elm's, the Moomoo farmhouse,
# nine Johto homes) and every Kanto table (its top is $7e, its right leg
# ~$50) did not match his tables tile for tile: they stood as one tall block
# that hid whoever sat behind them.  His medium table, by position.  The
# radio on its cabinet against the back wall ($64 $65 / $74 $75 / $104
# ~$104, both tilesets) stood as a tower four tiles tall with the wall over
# it: his house radio, the same three rows.
M = MIRRORED
HOUSE_TABLE_TOP = [0x20, 0x21, 0x21, M + 0x20]
HOUSE_TABLE_FOOT = [[0x40, 0x41, 0x41, M + 0x40]]
HOUSE_RADIO = ("TILESET_HOUSE", "common_house_radio", "_polished", {}, [[0x64, 0x65], [0x74, 0x75], [0x104, M + 0x104]])
EARLY["TILESET_JOHTO_HOUSE"] = [
    ("TILESET_PLAYERS_HOUSE", "house_medium_table", "_bowl", {},
     [HOUSE_TABLE_TOP, [0x30, 0x31, 0x02, M + 0x30]] + HOUSE_TABLE_FOOT + [[0x50, 0x51, 0x51, 0x52]]),
    HOUSE_RADIO,
]
EARLY["TILESET_KANTO_HOUSE"] = [
    ("TILESET_PLAYERS_HOUSE", "house_medium_table", "_kanto", {},
     [HOUSE_TABLE_TOP, [0x30, 0x7e, 0x7e, M + 0x30]] + HOUSE_TABLE_FOOT + [[0x50, 0x51, 0x51, M + 0x50]]),
    ("TILESET_PLAYERS_HOUSE", "house_medium_table", "_kanto_bowl", {},
     [HOUSE_TABLE_TOP, [0x30, 0x31, 0x7e, M + 0x30]] + HOUSE_TABLE_FOOT + [[0x50, 0x51, 0x51, M + 0x50]]),
    HOUSE_RADIO,
]
# Playtest (2026-11-18): the top of Olivine's lighthouse (Jasmine nursing
# Amphy).  Polished redrew the table with the medicine on it (the right
# column mirrored, a new front edge and legs) and the bed beside the stairs
# (a new foot and legs): neither matched his lighthouse table and bed tile
# for tile, so the table stood as a tall blue box with its drawing on the
# faces and the bed as a box too.  His two models, by position.
EARLY["TILESET_LIGHTHOUSE"] = [
    ("TILESET_LIGHTHOUSE", "lighthouse_table", "_polished", {},
     [[0x09, 0x0a, 0x0a, 0x0c], [0x19, 0x1a, 0x2c, M + 0x19], [0x19, 0x40, 0x41, M + 0x19],
      [0x19, 0x50, 0x51, M + 0x19], [0x14, 0x62, 0x62, 0x1c], [0x0b, 0x60, 0x61, 0x0b]]),
    ("TILESET_LIGHTHOUSE", "lighthouse_bed", "_polished", {},
     [[0x46, 0x47], [0x56, M + 0x56], [0x63, M + 0x63], [0x0d, 0x0f]]),
] + [
    # Playtest (2026-12-01, the S.S. Aqua): Polished draws the ship on the
    # lighthouse's tileset, and only the table above matched one of his
    # ship models.  The other tables (the plain one, the long ones with
    # two plates, the low one against the wall, the captain's desk) stood
    # up as tall blue boxes.  His ship models, by position: Polished splits his blank top ($2c)
    # into the top's own $2c and the front edge $62, and the desks'
    # drawers are $3b $3c.
    ("TILESET_LIGHTHOUSE", model, "_polished", {}, grid) for model, grid in (
        ("ship_dining_table",
         [[0x09, 0x0a, 0x0a, 0x0c], [0x19, 0x1a, 0x2c, M + 0x19], [0x14, 0x62, 0x62, 0x1c],
          [0x0b, 0x60, 0x61, 0x0b]]),
        ("ship_medium_table",
         [[0x09, 0x0a, 0x0a, 0x0c], [0x19, 0x1a, 0x2c, M + 0x19], [0x19, 0x40, 0x41, M + 0x19],
          [0x19, 0x50, 0x51, M + 0x19], [0x19, 0x2c, 0x1a, M + 0x19], [0x19, 0x2c, 0x2c, M + 0x19],
          [0x14, 0x62, 0x62, 0x1c], [0x0b, 0x60, 0x61, 0x0b]]),
        ("ship_mess_table",
         [[0x09, 0x0a, 0x0a, 0x0c], [0x19, 0x1a, 0x2c, M + 0x19], [0x19, 0x40, 0x41, M + 0x19],
          [0x19, 0x50, 0x51, M + 0x19], [0x19, 0x2c, 0x1a, M + 0x19], [0x19, 0x2c, 0x2c, M + 0x19],
          [0x19, 0x40, 0x41, M + 0x19], [0x19, 0x50, 0x51, M + 0x19], [0x14, 0x62, 0x62, 0x1c],
          [0x0b, 0x60, 0x61, 0x0b]]),
        ("ship_small_table",
         [[0x09, 0x0a, 0x0a, 0x0c], [0x14, 0x1a, 0x62, 0x1c], [0x3b, 0x3c, 0x3b, 0x3c]]),
        ("ship_writing_table",
         [[0x09, 0x0a, 0x0a, 0x0a, 0x0a, 0x0c], [0x19, 0x2c, 0x44, 0x45, 0x2c, M + 0x19],
          [0x14, 0x62, 0x62, 0x62, 0x62, 0x1c], [0x3b, 0x3c, 0x0b, 0x0b, 0x3b, 0x3c]]),
    )
]
# Playtest (2026-11-18): the Johto gatehouses stood as a flat roof slab over
# a flat front (Goldenrod's north gate, the Violet, Ecruteak, Route 31-39
# gates...).  Two drawings, in the three Johto tilesets, with the wall as
# $05 or $27:
#   the north-south gate (a door in the front): his Route 29/46 gate, which
#   is the front's four rows with the roof composited over them (topRows),
#   whether the roof is on the same map or on the next one;
#   the east-west gate (no door, a window each side): his two halves of
#   Crystal's east-west gate, each four tiles wide with its roof, so a gate
#   cut by a map seam (Violet / Route 36, Azalea / Route 34) is whole too.
# His Route 29/46 gate is tied to Route 29 (`map`): these rows are not
# (`anyMap`, ANY_MAP).  Each is put only on the tileset records whose maps
# draw all its tiles (`drawn`, DRAWN_ONLY): his gates are big models, and
# one copy per record and palette added 1.7 GB at boot.
def GATE_NS(wall):
    return {**GATE_29_46, 0x07: wall}


def GATE_EW(wall):
    return {0x31: 0x30, 0x32: 0x07, 0x34: 0x33, 0x41: 0x40, 0x46: 0x17, 0x44: 0x43, 0x51: 0x50, 0x52: 0x51,
            0x54: 0x53, 0x1a: 0x26, 0x1b: wall, 0x26: 0x15, 0x1c: MIRRORED + 0x26, 0x01: 0x36, 0x02: 0x37,
            0x16: MIRRORED + 0x36}


def GATES(walls):
    rows = []
    for wall in walls:
        rows += [("TILESET_JOHTO", "johto_route_29_46_gate_south", "_gate%02x" % wall, GATE_NS(wall)),
                 ("TILESET_JOHTO_MODERN", "modern_east_gate", "_gate%02x" % wall, GATE_EW(wall)),
                 ("TILESET_JOHTO_MODERN", "modern_west_gate", "_gate%02x" % wall, GATE_EW(wall))]
    return rows


# The Pokemon League gates (Routes 26 and 28) put the same front under a
# roof of Polished's own ($187-$18f, edged like a 3 x 3 box): his gate under
# that roof (`topGrid`: the drawing above the front, Polished's sources, in
# place of his model's topRows).
LEAGUE_ROOF = [[0x18d] + [0x18e] * 6 + [0x18f], [0x18a] + [0x18b] * 6 + [0x18c],
               [0x18a] + [0x18b] * 6 + [0x18c], [0x187] + [0x188] * 6 + [0x189]]
TOP_GRID = {"_league": LEAGUE_ROOF}
ANY_MAP = {("johto_route_29_46_gate_south", "_gate05"), ("johto_route_29_46_gate_south", "_gate27"),
           ("johto_route_29_46_gate_south", "_league")}
DRAWN_ONLY = {"_gate05", "_gate27", "_league"}
for _ts in ("TILESET_JOHTO_TRADITIONAL", "TILESET_JOHTO_MODERN", "TILESET_JOHTO_OVERCAST"):
    EARLY.setdefault(_ts, []).extend(GATES((0x27, 0x05)))
EARLY["TILESET_JOHTO_TRADITIONAL"].append(("TILESET_JOHTO", "johto_route_29_46_gate_south", "_league", GATE_NS(0x27)))
# Playtest (2026-11-16): the houses' tables ($20 $21 $21 ~$20 / $30 $02 $02
# ~$30 / $40 $41 $41 ~$40 / $50 $51 $51 $52, the right column mirrored) stood
# as boxes: his tables of the player's house, as long as Polished draws them.
HOUSE_TABLE = {0x23: 0x20, 0x22: 0x21, 0x24: MIRRORED + 0x20, 0x25: 0x30, 0x15: 0x02, 0x35: MIRRORED + 0x30,
               0x33: 0x40, 0x32: 0x41, 0x34: MIRRORED + 0x40, 0x1c: 0x50, 0x40: 0x51, 0x1d: 0x52}
for _house in ("TILESET_JOHTO_HOUSE", "TILESET_KANTO_HOUSE"):
    EXTRA_TREES.setdefault(_house, []).extend([
        ("TILESET_PLAYERS_HOUSE", "house_short_table", "_polished", HOUSE_TABLE),
        ("TILESET_PLAYERS_HOUSE", "house_medium_table", "_polished", HOUSE_TABLE),
        ("TILESET_PLAYERS_HOUSE", "house_dining_table", "_polished", HOUSE_TABLE),
        # the stool beside them ($6a ~$6a / $7a ~$7a): his stool, Polished's cushion
        ("TILESET_PLAYERS_HOUSE", "house_stool", "_polished",
         {0x02: 0x6a, 0x03: MIRRORED + 0x6a, 0x12: 0x7a, 0x13: MIRRORED + 0x7a}),
    ])
# Playtest (2026-11-16, tools/voxel audit): Gmarc's per-tile classes too, not
# only his models.  A Polished tile that draws the same as a Crystal tile he
# pinned (a ledge's lip, a cliff, the grass, a counter...) takes his class,
# read from the installed mod at run time like the models (VoxelShapes.inherited).
# Polished tileset -> Crystal tilesets, first one first: a Polished tile takes
# the class of the first one that draws it.  Settings tied to tiles (the
# ledges' terrain_edges, the cliffs' mountain, when_above/when_below,
# prop_ground) come from the first one only.
INHERIT = {
    "TILESET_JOHTO_TRADITIONAL": ["TILESET_JOHTO"],
    "TILESET_JOHTO_OVERCAST": ["TILESET_JOHTO"],
    "TILESET_BATTLE_TOWER_OUTSIDE": ["TILESET_JOHTO_MODERN", "TILESET_JOHTO"],
    "TILESET_ECRUTEAK_SHRINE": ["TILESET_JOHTO"],
    "TILESET_SHAMOUTI_ISLAND": ["TILESET_JOHTO"],
    "TILESET_JOHTO_MODERN": ["TILESET_JOHTO_MODERN", "TILESET_JOHTO"],
    "TILESET_VALENCIA_ISLAND": ["TILESET_JOHTO_MODERN"],
    "TILESET_KANTO": ["TILESET_KANTO"],
    "TILESET_INDIGO_PLATEAU": ["TILESET_KANTO"],
    "TILESET_SAFARI_ZONE": ["TILESET_KANTO"],
    "TILESET_FOREST": ["TILESET_FOREST"],
    "TILESET_PARK": ["TILESET_PARK"],
    "TILESET_GATE": ["TILESET_GATE"],
    "TILESET_MART": ["TILESET_MART"],
    "TILESET_HOME_DECOR_STORE": ["TILESET_MART", "TILESET_PLAYERS_ROOM"],
    "TILESET_POKECENTER": ["TILESET_POKECENTER"],
    "TILESET_JOHTO_HOUSE": ["TILESET_PLAYERS_ROOM", "TILESET_PLAYERS_HOUSE", "TILESET_HOUSE"],
    "TILESET_KANTO_HOUSE": ["TILESET_HOUSE", "TILESET_PLAYERS_HOUSE", "TILESET_PLAYERS_ROOM"],
    "TILESET_TRADITIONAL_HOUSE": ["TILESET_TRADITIONAL_HOUSE"],
    "TILESET_LAB": ["TILESET_LAB"],
    "TILESET_RADIO_TOWER": ["TILESET_RADIO_TOWER"],
    "TILESET_RUINS_OF_ALPH": ["TILESET_RUINS_OF_ALPH"],
    "TILESET_ALPH_WORD_ROOM": ["TILESET_RUINS_OF_ALPH"],
    "TILESET_SPROUT_TOWER": ["TILESET_TOWER"],
    "TILESET_LIGHTHOUSE": ["TILESET_LIGHTHOUSE"],
    "TILESET_MAGNET_TRAIN": ["TILESET_TRAIN_STATION"],
    "TILESET_UNDERGROUND": ["TILESET_UNDERGROUND"],
    "TILESET_ICE_PATH": ["TILESET_ICE_PATH"],
    "TILESET_CAVE": ["TILESET_CAVE"],
    "TILESET_CHAMPIONS_ROOM": ["TILESET_CHAMPIONS_ROOM"],
    "TILESET_GYM": ["TILESET_ELITE_FOUR_ROOM"],
    "TILESET_FACILITY": ["TILESET_FACILITY"],
    "TILESET_GAME_CORNER": ["TILESET_GAME_CORNER"],
    "TILESET_CELADON_MANSION": ["TILESET_MANSION"],
    "TILESET_PORT": ["TILESET_PORT"],
}
# The entry fields whose tiles are not class pins: they are read, not pinned.
NOT_PINS = {"heights", "art", "when_above", "when_below", "terrain_edges", "mountain", "border_blocks",
            "prop_ground", "prop_bg", "planter_spray", "bookcase_relief", "bookcase_backfill",
            "figures", "mounted"}
# Most shaped tiles a tileset may have (Tilesets.MAX_SHAPED): inherited
# tiles are dropped first when a tileset would pass it.
MAX_SHAPED = 256

# Crystal's tilesets whose $0a-$12 are the town's roof.
ROOFED = {"TILESET_JOHTO", "TILESET_JOHTO_MODERN", "TILESET_KANTO"}

DUMP = r'''
-- His Release zip keeps the big rows in data/voxel_edits.csv and reads them
-- through the mod handle passed as `...`; a plain file read stands in for it.
local dir = arg[1]:match("^(.*)/data/[^/]*$") or "."
local prof = assert(loadfile(arg[1]))({ mod = { read = function(_, path)
  local f = io.open(dir .. "/" .. path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end } })
local parts = {}
for ts, list in pairs(prof.buildings or {}) do
  local a = {}
  for _, t in ipairs(list) do
    local ids = {}
    for _, grid in ipairs({ t.tiles or {}, t.topRows or {} }) do
      for _, row in ipairs(grid) do for _, id in ipairs(row) do ids[#ids + 1] = tostring(id) end end
    end
    a[#a + 1] = "[" .. table.concat(ids, ",") .. "]"
  end
  parts[#parts + 1] = string.format("%q:[%s]", ts, table.concat(a, ","))
end
io.write("{" .. table.concat(parts, ",") .. "}")
'''


PINS = r'''
-- His Release zip keeps the big rows in data/voxel_edits.csv and reads them
-- through the mod handle passed as `...`; a plain file read stands in for it.
local dir = arg[1]:match("^(.*)/data/[^/]*$") or "."
local prof = assert(loadfile(arg[1]))({ mod = { read = function(_, path)
  local f = io.open(dir .. "/" .. path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end } })
local skip = {}
for w in (arg[2] or ""):gmatch("[%w_]+") do skip[w] = true end
local parts = {}
for ts, e in pairs(prof.tilesets or {}) do
  local ids, seen = {}, {}
  local function add(t) if type(t) == "number" and not seen[t] then seen[t] = true; ids[#ids + 1] = tostring(t) end end
  for k, v in pairs(e) do
    if type(v) == "table" and not skip[k] then for _, t in ipairs(v) do add(t) end end
  end
  local te = e.terrain_edges
  if te then
    for _, name in ipairs({ "tiles", "ledgeTiles", "capTiles" }) do for _, t in ipairs(te[name] or {}) do add(t) end end
    add(te.topTile)
  end
  if e.mountain then add(e.mountain.sideTile); add(e.mountain.topTile) end
  for _, f in ipairs({ "when_above", "when_below" }) do
    for t, rules in pairs(e[f] or {}) do
      add(t)
      for _, r in ipairs(rules) do for _, n in ipairs(r.above or r.below or {}) do add(n) end end
    end
  end
  for t, g in pairs(e.prop_ground or {}) do add(t); add(g) end
  parts[#parts + 1] = string.format("%q:[%s]", ts, table.concat(ids, ","))
end
io.write("{" .. table.concat(parts, ",") .. "}")
'''



def lua_entry(head, items, width=120):
    """One entry of a generated table: `head` and its `items` on one line
    when they fit in `width` (the lint's line length), else one line of
    items after another under it."""
    one = "%s %s } }," % (head, ", ".join(items))
    if len(one) <= width:
        return [one]
    lines, line = [head], "     "
    for item in items:
        if len(line) + len(item) + 2 > width:
            lines.append(line.rstrip())
            line = "     "
        line += " " + item + ","
    lines.append(line.rstrip())
    lines.append("    } },")
    return lines

def pinned(mod_dir):
    """Crystal tileset -> the tiles his tileset entry names (classes and the
    tile-keyed settings)."""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(PINS)
    try:
        out = subprocess.run(["luajit", f.name, os.path.join(mod_dir, "data/voxel_heights.lua"),
                              " ".join(sorted(NOT_PINS))],
                             capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(f.name)
    return {k: set(v) for k, v in json.loads(out).items()}


def shaped_count(p_id, out):
    """How many source tiles of `p_id` the cart's shape file and models already shape."""
    script = r'''
package.path = arg[1] .. "/?.lua;" .. package.path
local VS = dofile(arg[1] .. "/cart/runtime/compat/VoxelShapes.lua")
local loader = function(name)
  local file = name:match("([%w_]+)$")
  if file == "inherit" then return {} end
  return dofile(arg[1] .. "/cart/runtime/voxel/" .. file .. ".lua")
end
local n = 0
for _ in pairs(VS.sourcesFor(arg[2], loader) or {}) do n = n + 1 end
io.write(n)
'''
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(script)
    try:
        return int(subprocess.run(["luajit", f.name, ROOT, p_id], capture_output=True, text=True, check=True).stdout)
    finally:
        os.unlink(f.name)


def models(mod_dir):
    """Crystal tileset -> list of models, each the list of its tile numbers."""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(DUMP)
    try:
        out = subprocess.run(["luajit", f.name, os.path.join(mod_dir, "data/voxel_heights.lua")],
                             capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(f.name)
    return json.loads(out)


def tiles(path):
    im = Image.open(path).convert("L")
    w = im.width // 8
    return [im.crop(((i % w) * 8, (i // w) * 8, (i % w) * 8 + 8, (i // w) * 8 + 8)).tobytes()
            for i in range(w * (im.height // 8))]


def sheet(cache, tileset_id):
    return os.path.join(cache, "assets/generated/tilesets",
                        tileset_id.lower().replace("tileset_", "", 1) + ".png")


def mapper(crystal, polished, roofed):
    exact = {}
    for i, b in enumerate(polished):
        exact.setdefault(b, i)

    def one(cid):
        if roofed and cid in ROOF:
            return cid
        if cid >= len(crystal):
            return None
        b = crystal[cid]
        if b in exact:
            # the same slot when it draws the same, else the first that does
            return cid if cid < len(polished) and polished[cid] == b else exact[b]
        best, tie, at = None, False, None
        for i, p in enumerate(polished):
            d = sum(1 for x, y in zip(b, p) if x != y)
            if best is None or d < best:
                best, tie, at = d, False, i
            elif d == best:
                tie = True
        if best is not None and best <= NEAR and not tie:
            return at
        return None
    return one


POSITIONS = r'''
-- Where Gmarc's models stand on Crystal's maps, what Polished draws at the
-- same place of the same map (maps of the same size in both games).
local cm, ct = dofile(arg[1] .. "/maps.lua"), dofile(arg[1] .. "/tilesets.lua")
local pm, pt = dofile(arg[2] .. "/maps.lua"), dofile(arg[2] .. "/tilesets.lua")
local dir = arg[3]:match("^(.*)/data/[^/]*$") or "."
local prof = assert(loadfile(arg[3]))({ mod = { read = function(_, path)
  local f = io.open(dir .. "/" .. path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end } })
local M = 0x1000
local function grid(def, ts, polished)
  local W = def.width
  return function(tx, ty)
    local b = def.blocks[math.floor(ty / 4) * W + math.floor(tx / 4) + 1]
    local bl = b and ts.blocks[b + 1]
    if not bl then return nil end
    local i = (ty % 4) * 4 + (tx % 4) + 1
    if not polished then return bl[i] end
    local a = (ts.attributes[b + 1] or {})[i] or 0
    return bl[i] + (math.floor(a / 8) % 2 == 1 and 256 or 0) + (math.floor(a / 32) % 2 == 1 and M or 0)
  end
end
local found, list = {}, {}
local ids = {}
for id in pairs(cm) do if pm[id] then ids[#ids + 1] = id end end
table.sort(ids)
for _, id in ipairs(ids) do
  local cd, pd = cm[id], pm[id]
  if type(cd) == "table" and type(pd) == "table" and cd.blocks and pd.blocks and ct[cd.tileset] and pt[pd.tileset]
      and cd.width == pd.width and cd.height == pd.height then
    local cg, pg = grid(cd, ct[cd.tileset], false), grid(pd, pt[pd.tileset], true)
    for _, model in ipairs(prof.buildings[cd.tileset] or {}) do
      local rows = model.tiles
      if type(rows) == "table" and rows[1] and not model.topRows then
        local h, w = #rows, #rows[1]
        for ty = 0, cd.height * 4 - h do for tx = 0, cd.width * 4 - w do
          local hit = true
          for r = 1, h do
            for c = 1, w do if cg(tx + c - 1, ty + r - 1) ~= rows[r][c] then hit = false break end end
            if not hit then break end
          end
          if hit then
            local g, key = {}, { pd.tileset, cd.tileset, model.id }
            for r = 1, h do
              g[r] = {}
              for c = 1, w do g[r][c] = pg(tx + c - 1, ty + r - 1) or -1; key[#key + 1] = tostring(g[r][c]) end
            end
            key = table.concat(key, ",")
            local e = found[key]
            if not e then
              e = { pts = pd.tileset, cts = cd.tileset, model = model.id, crystal = rows, polished = g,
                ground = model.groundTile, hits = 0, first = id .. " " .. tx .. "," .. ty }
              found[key] = e
              list[#list + 1] = e
            end
            e.hits = e.hits + 1
          end
        end end
      end
    end
  end
end
local function arr(g)
  local o = {}
  for _, r in ipairs(g) do o[#o + 1] = "[" .. table.concat(r, ",") .. "]" end
  return "[" .. table.concat(o, ",") .. "]"
end
local parts = {}
for _, e in ipairs(list) do
  parts[#parts + 1] = string.format('{"pts":%q,"cts":%q,"model":%q,"crystal":%s,"polished":%s,"ground":%s,"hits":%d,"first":%q}',
    e.pts, e.cts, e.model, arr(e.crystal), arr(e.polished), e.ground and tostring(e.ground) or "null", e.hits, e.first)
end
io.write("[" .. table.concat(parts, ",") .. "]")
'''
# Playtest (2026-11-16, gpicart): the positional pass keeps a redrawn model
# (not pixel-exact) only at this likeness; these drawings Polished gave a
# door his models have no opening for stay the cart's.
POSITION_LIKENESS = 0.9
POSITION_SKIP = {("TILESET_KANTO", "kanto_building_17"), ("TILESET_KANTO", "kanto_pewter_museum")}


def positions(crystal_cache, polished_cache, mod_dir):
    """Where his models stand on Crystal's maps, what Polished draws there."""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(POSITIONS)
    try:
        out = subprocess.run(["luajit", f.name, os.path.join(crystal_cache, "data/generated"),
                              os.path.join(polished_cache, "data/generated"),
                              os.path.join(mod_dir, "data/voxel_heights.lua")],
                             capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(f.name)
    return json.loads(out)


def flipped(tile):
    return b"".join(tile[r * 8:(r + 1) * 8][::-1] for r in range(8))


def positional(out, report, crystal_cache, polished_cache, mod_dir):
    """Playtest (2026-11-16, gpicart): the same place on the same map.  A model
    of his that Polished draws there mirrored, renumbered or redrawn (the
    likeness above) is reused by position (a `grid` row), unless a row
    already gives it."""
    sheets = {}

    def tile(cache, ts, i):
        key = (cache, ts)
        if key not in sheets:
            path = sheet(cache, ts)
            sheets[key] = tiles(path) if os.path.exists(path) else []
        t = sheets[key]
        return t[i] if 0 <= i < len(t) else None

    def covered(p_id, c_id, model, crystal, polished):
        for row in out.get(p_id, []):
            if row[0] != c_id or (len(row) > 2 and row[2] not in (None, model)):
                continue
            grid = row[4] if len(row) > 4 else None
            if all((grid[r][c] if grid else row[1].get(cid)) == polished[r][c]
                   for r, line in enumerate(crystal) for c, cid in enumerate(line)):
                return True
        return False

    count = {}
    for e in sorted(positions(crystal_cache, polished_cache, mod_dir),
                    key=lambda e: (e["pts"], e["model"], -e["hits"], json.dumps(e["polished"]))):
        p_id, c_id, crystal, polished = e["pts"], e["cts"], e["crystal"], e["polished"]
        if any(t < 0 for line in polished for t in line) or covered(p_id, c_id, e["model"], crystal, polished):
            continue
        same = total = exact = 0
        for line_c, line_p in zip(crystal, polished):
            for cid, pid in zip(line_c, line_p):
                a = tile(crystal_cache, c_id, cid)
                b = tile(polished_cache, p_id, pid % MIRRORED)
                if a is None or b is None:
                    same = -1
                    break
                if pid >= MIRRORED:
                    b = flipped(b)
                eq = sum(1 for x, y in zip(a, b) if x == y)
                same, total, exact = same + eq, total + 64, exact + (eq == 64)
            if same < 0:
                break
        if same < 0 or total == 0:
            continue
        cells = total // 64
        if exact < cells and (same / total < POSITION_LIKENESS or (p_id, e["model"]) in POSITION_SKIP):
            continue
        n = count[(p_id, e["model"])] = count.get((p_id, e["model"]), 0) + 1
        auto = next((row[1] for row in out.get(p_id, []) if row[0] == c_id and len(row) == 2), {})
        ground = {e["ground"]: auto[e["ground"]]} if e["ground"] is not None and e["ground"] in auto else {}
        out.setdefault(p_id, []).append((c_id, ground, e["model"], "_pos%d" % n, polished))
        report.append("%-28s -> %-30s %s_pos%d by position (%s, %d%%, %d times)" % (
            c_id, p_id, e["model"], n, e["first"], round(100 * same / total), e["hits"]))


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    crystal_cache, polished_cache = sys.argv[1], sys.argv[2]
    mod_dir = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, ".voxel-mod", "mod")
    all_models = models(mod_dir)
    out = {}
    report = []
    for c_id, p_ids in sorted(PAIRS.items()):
        c_models = all_models.get(c_id, [])
        if not c_models or not os.path.exists(sheet(crystal_cache, c_id)):
            continue
        crystal = tiles(sheet(crystal_cache, c_id))
        for p_id in p_ids:
            if not os.path.exists(sheet(polished_cache, p_id)):
                continue
            one = mapper(crystal, tiles(sheet(polished_cache, p_id)), c_id in ROOFED)
            table, full = {}, 0
            left_off = NOT_REUSED.get((c_id, p_id), set())
            for ids in c_models:
                if left_off & set(ids):
                    continue
                got = {cid: one(cid) for cid in set(ids)}
                if all(v is not None for v in got.values()):
                    full += 1
                    table.update(got)
            if table:
                out.setdefault(p_id, []).append((c_id, table))
            report.append("%-28s -> %-30s %3d of %3d models, %3d tiles" % (c_id, p_id, full, len(c_models), len(table)))
    for key, (c_id, forced) in sorted(TREES.items()):
        p_id = key.rstrip("+")
        rows = out.setdefault(p_id, [])
        for row in rows:
            if row[0] == c_id:
                row[1].update(forced)
                break
        else:
            rows.append((c_id, dict(forced)))
        report.append("%-28s -> %-30s the tree or the bedroom, by hand" % (c_id, p_id))
    for p_id, extras in sorted(EXTRA_TREES.items()):
        for c_id, only, suffix, forced, *grid in extras:
            out.setdefault(p_id, []).append((c_id, dict(forced), only, suffix) + tuple(grid))
            report.append("%-28s -> %-30s %s%s, by hand" % (c_id, p_id, only, suffix))
    for p_id, extras in sorted(EARLY.items()):
        rows = [(c_id, dict(forced), only, suffix) + tuple(grid) for c_id, only, suffix, forced, *grid in extras]
        out[p_id] = rows + out.get(p_id, [])
        for c_id, only, suffix, *_ in extras:
            report.append("%-28s -> %-30s %s%s, by hand, first" % (c_id, p_id, only, suffix))
    positional(out, report, crystal_cache, polished_cache, mod_dir)
    lines = [
        "-- Generated by tools/voxel_reuse.py; do not edit by hand.",
        "-- Polished tileset -> { { from = Crystal tileset, tiles = { [Crystal tile] = Polished",
        "-- source tile } } }: the tiles of Gmarc's authored models (read from the installed mod",
        "-- at run time, never copied here) that Polished draws the same (phase 23, PR 6).",
        "return {",
    ]
    for p_id in sorted(out):
        lines.append("  %s = {" % p_id)
        for row in out[p_id]:
            c_id, table = row[0], row[1]
            pairs = ["[0x%02x] = 0x%04x" % (k, table[k]) if table[k] >= MIRRORED else "[0x%02x] = 0x%03x" % (k, table[k])
                     for k in sorted(table)]
            extra = ""
            if len(row) > 2:
                extra = " only = \"%s\", suffix = \"%s\"," % (row[2], row[3])
                if (row[2], row[3]) in ANY_MAP:
                    extra += " anyMap = true,"
                if row[3] in DRAWN_ONLY:
                    extra += " drawn = true,"
            if len(row) > 4:
                # the grid's rows on lines of their own (the lint's length)
                lines.append("    { from = \"%s\",%s grid = {" % (c_id, extra))
                for r in row[4]:
                    cells = ["0x%04x" % t if t >= MIRRORED else "0x%03x" % t for t in r]
                    one = "      { %s }," % ", ".join(cells)
                    if len(one) <= 120:
                        lines.append(one)
                        continue
                    lines.append("      {")
                    line = "       "
                    for cell in cells:
                        if len(line) + len(cell) + 2 > 120:
                            lines.append(line.rstrip())
                            line = "       "
                        line += " " + cell + ","
                    lines.append(line.rstrip())
                    lines.append("      },")
                lines.extend(lua_entry("      }, tiles = {", pairs))
                continue
            head = "    { from = \"%s\",%s tiles = {" % (c_id, extra)
            if len(head) > 116:
                # a long head (the gates' flags) on a line of its own
                lines.append("    { from = \"%s\",%s" % (c_id, extra))
                if row[3] in TOP_GRID:
                    lines.append("      topGrid = {")
                    for r in TOP_GRID[row[3]]:
                        lines.append("        { %s }," % ", ".join("0x%03x" % t for t in r))
                    lines.append("      },")
                head = "      tiles = {"
            lines.extend(lua_entry(head, pairs))
        lines.append("  },")
    lines.append("}")
    with open(OUT, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(report))
    print("wrote", OUT)
    inherit(crystal_cache, polished_cache, mod_dir)


USED = r'''
local t = dofile(arg[1])
local parts = {}
for _, rec in pairs(t) do
  if type(rec) == "table" and rec.base and rec.sources then
    local ids = {}
    for _, s in ipairs(rec.sources) do ids[#ids + 1] = tostring(s) end
    parts[#parts + 1] = string.format("[%q,[%s]]", rec.base, table.concat(ids, ","))
  end
end
io.write("[" .. table.concat(parts, ",") .. "]")
'''


def used_sources(polished_cache):
    """Polished tileset -> the source tiles its blocks draw (the converted records)."""
    path = os.path.join(polished_cache, "data/generated/cart_tilesets.lua")
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write(USED)
    try:
        out = subprocess.run(["luajit", f.name, path], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(f.name)
    used = {}
    for base, ids in json.loads(out):
        used.setdefault(base, set()).update(ids)
    return used


def inherit(crystal_cache, polished_cache, mod_dir):
    """Writes cart/runtime/voxel/inherit.lua: Polished tileset -> { { from =
    Crystal tileset, tiles = { [Polished source tile] = Crystal tile } } }, for
    the Polished tiles that draw the same as a tile Gmarc's entry for that
    Crystal tileset names."""
    named = pinned(mod_dir)
    used = used_sources(polished_cache)
    out, report = {}, []
    for p_id, c_ids in sorted(INHERIT.items()):
        if not os.path.exists(sheet(polished_cache, p_id)):
            continue
        polished = tiles(sheet(polished_cache, p_id))
        drawn = used.get(p_id, set(range(len(polished))))
        taken = {}
        rows = []
        for c_id in c_ids:
            if c_id not in named or not os.path.exists(sheet(crystal_cache, c_id)):
                continue
            crystal = tiles(sheet(crystal_cache, c_id))
            wanted = sorted(t for t in named[c_id] if t < len(crystal))
            exact = {}
            for cid in wanted:
                exact.setdefault(crystal[cid], cid)
            table = {}
            for pid in sorted(drawn):
                if pid in taken or pid >= len(polished):
                    continue
                if c_id in ROOFED and pid in ROOF:
                    continue
                b = polished[pid]
                cid = exact.get(b)
                if cid is None:
                    best, tie, at = None, False, None
                    for c in wanted:
                        d = sum(1 for x, y in zip(b, crystal[c]) if x != y)
                        if best is None or d < best:
                            best, tie, at = d, False, c
                        elif d == best:
                            tie = True
                    if best is not None and best <= NEAR and not tie:
                        cid = at
                if cid is not None:
                    table[pid] = cid
                    taken[pid] = True
            if table:
                rows.append((c_id, table))
        if not rows:
            continue
        # The conversion numbers every shaped tile under 256: inherited ones
        # past that are left out, the highest source tiles first.
        have = shaped_count(p_id, out)
        room = MAX_SHAPED - have
        extra = sorted(pid for _, table in rows for pid in table)
        dropped = 0
        if len(extra) > room:
            drop = set(extra[room:]) if room > 0 else set(extra)
            for _, table in rows:
                for pid in list(table):
                    if pid in drop:
                        del table[pid]
                        dropped += 1
        out[p_id] = [r for r in rows if r[1]]
        for c_id, table in rows:
            report.append("%-28s <- %-26s %3d tiles%s" % (p_id, c_id, len(table),
                          (", %d left out (%d shaped already)" % (dropped, have)) if dropped and c_id == rows[0][0] else ""))
    lines = [
        "-- Generated by tools/voxel_reuse.py; do not edit by hand.",
        "-- Polished tileset -> { { from = Crystal tileset, tiles = { [Polished source tile] =",
        "-- Crystal tile } } }: Polished's tiles that draw the same as a tile Gmarc's profile entry",
        "-- for that Crystal tileset names.  They take his class and his tile-keyed settings,",
        "-- read from the installed mod at run time, never copied here (compat/VoxelShapes.lua).",
        "return {",
    ]
    for p_id in sorted(out):
        lines.append("  %s = {" % p_id)
        for c_id, table in out[p_id]:
            pairs = ["[0x%03x] = 0x%02x" % (k, table[k]) for k in sorted(table)]
            lines.extend(lua_entry("    { from = \"%s\", tiles = {" % c_id, pairs))
        lines.append("  },")
    lines.append("}")
    with open(OUT_INHERIT, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(report))
    print("wrote", OUT_INHERIT)


if __name__ == "__main__":
    main()
