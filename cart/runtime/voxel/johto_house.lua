-- 3D shapes for Polished's TILESET_JOHTO_HOUSE (the player's
-- house and most Johto homes), for Gmarc's Gen 2 Voxel Mod.  Source tiles
-- of Polished's sheet, from tools/voxel_sheet.py --blocks INDOOR and the
-- tiles' collision (91 bookshelf, 92 PC, 93 radio, 97 TV).  Format:
-- compat/VoxelShapes.lua.
return {
  pins = {
    table = { 0x40, 0x41, 0x50, 0x51, 0x52 },
    stool = { 0x6a, 0x7a },
    -- The single beds of four colours too (blocks $77 $7b $7f $83, also
    -- $8e; the house's furniture, docs/dev/furniture-plan.md): the frame
    -- ($140 $141 $14e $14f) and each quilt.  Unpinned they stood as one
    -- tall box.  $3b, a corner of the pink quilt, is the dressers' own:
    -- the quilt draws it X-flipped, so the flipped one alone is the bed's
    -- (0x1000 + tile, compat/VoxelShapes.lua; playtest 2026-11-25: a tall
    -- pink column stood on the pink bed).
    bed = { 0x6c, 0x6d, 0x7c, 0x7d, 0x10c, 0x10d, 0x11c, 0x11d, 0x12c, 0x12d, 0x13c, 0x13d,
      0x140, 0x141, 0x142, 0x143, 0x144, 0x145, 0x146, 0x147, 0x148, 0x149, 0x14e, 0x14f,
      0x152, 0x153, 0x156, 0x157, 0x158, 0x159, 0x6f, 0x1000 + 0x3b },
    bookcase = { 0x24, 0x25, 0x34, 0x35, 0x44, 0x45 },
    -- The PC, the TV on its stand, the radio.
    console = { 0x48, 0x49, 0x58, 0x59, 0x70, 0x71, 0x100, 0x101, 0x76, 0x77, 0x106, 0x107 },
    -- The kitchen: the stove, the fridge's foot, the sink.  Playtest
    -- (2026-11-18): the counter's back row ($18-$1b, under the window) and
    -- the stove's top ($2a $2b) stood as boxes stacked with the wall over
    -- them, a tower three tiles tall.
    counter = { 0x16, 0x17, 0x26, 0x27, 0x36, 0x37, 0x28, 0x29, 0x38, 0x39,
      0x18, 0x19, 0x1a, 0x1b, 0x2a, 0x2b },
    -- Playtest (2026-11-18): the back wall and what hangs on it (the plain
    -- wall $02 / $12, the window $08 $09, the curtained window $03 / $13,
    -- the picture $0e $0f / $1e $1f).  Unpinned, each column of it stood
    -- as tall as everything stacked under it, so the wall rose in steps
    -- over the furniture.  Pinned, it is one even 16 px wall.  ($02 is
    -- also the middle of the tables' top: his tables claim those first.)
    -- The Pikachu, Clefairy and blue pictures ($6d-$6f, $88; the house's
    -- wall furniture, docs/dev/furniture-plan.md) hang on it the same way,
    -- and the last poster ($0c $0d / $1c $1d, playtest 2026-11-23).
    wall = { 0x02, 0x03, 0x08, 0x09, 0x0c, 0x0d, 0x0e, 0x0f, 0x12, 0x13, 0x1c, 0x1d, 0x1e, 0x1f,
      0x6b, 0x7b, 0x103, 0x105, 0x14a, 0x14b, 0x14c, 0x14d, 0x150, 0x151, 0x154, 0x155 },
    -- Dressers and cupboards.
    desk = { 0x62, 0x63, 0x72, 0x73, 0x102, 0x3a, 0x3b },
    -- Potted plants and the flower boxes.
    planter = {
      0x130, 0x131, 0x132, 0x133, 0x4c, 0x4d, 0x4e, 0x4f, 0x5e, 0x5f,
      0x135, 0x136, 0x137, 0x138, 0x12e, 0x12f, 0x116, 0x117, 0x126, 0x127,
      0x68, 0x69, 0x78, 0x79, 0x108, 0x109,
    },
  },
}
