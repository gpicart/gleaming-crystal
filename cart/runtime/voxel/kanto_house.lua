-- 3D shapes for Polished's TILESET_KANTO_HOUSE (Kanto's homes), for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from the tiles' collision
-- (90 counter, 91 bookshelf, 92 PC, 93 radio or machine, 95 counter, 96 shelf, 97 TV)
-- where every cell a tile sits in is that furniture, checked with
-- tools/voxel_sheet.py --blocks INDOOR.  Format: compat/VoxelShapes.lua.
return {
  pins = {
    -- Playtest (2026-11-18): the kitchen counter with the sink ($18-$1b,
    -- $28-$2b, $38-$3b) stood as boxes stacked with the wall over them.
    -- Playtest (2026-11-30): the fridge too ($16 $17 / $26 $27 /
    -- $36 $37): unpinned it was a run the mod stacked into a box ahead of
    -- the cart's prop (props.lua, kanto_fridge), which draws it.
    -- ($0e $0f / $1e $1f, pinned here before, is the picture on the back
    -- wall, not a counter: it is wall now.)
    counter = { 0x18, 0x19, 0x1a, 0x1b, 0x28, 0x29, 0x2a, 0x2b, 0x38, 0x39, 0x3a, 0x3b, 0x136, 0x137,
      0x16, 0x17, 0x26, 0x27, 0x36, 0x37,
      -- Playtest (2026-12-02): the TV's top, the open shelf, the
      -- sideboards, the chief's cabinets, the planters (props.lua draws
      -- them; unpinned, the mod stacked them first).
      0x60, 0x61, 0x62, 0x63, 0x72, 0x73, 0x102, 0x103, 0x43, 0x44, 0x53, 0x54, 0x47, 0x48, 0x57, 0x58,
      0x4a, 0x4b, 0x5a, 0x5b, 0x0d, 0x1d, 0x14e, 0x14f, 0x68, 0x69, 0x105 },
    -- Playtest (2026-11-18): the back wall and what hangs on it (the plain
    -- wall $02 / $12, the windows $08 $09 and $0c / $1c, the picture): one
    -- even 16 px wall instead of columns as tall as what stood under them.
    wall = { 0x02, 0x08, 0x09, 0x0c, 0x0e, 0x0f, 0x12, 0x1c, 0x1e, 0x1f },
    bookcase = { 0x34, 0x35, 0x6f },
    console = { 0x45, 0x46, 0x49, 0x55, 0x56, 0x59, 0x70, 0x71, 0x76, 0x77, 0x100, 0x101, 0x106, 0x107, 0x144, 0x145, 0x153, 0x154 },
  },
}
