-- 3D shapes for Polished's TILESET_HOTEL (Celadon's and Shamouti's hotels),
-- for Gmarc's Gen 2 Voxel Mod.  His profile has no entry for it.  Playtest
-- (2026-11-18): the reception desk (its arms $60 $6a, its top $61 $16, its
-- front $70 $71) was taken for a room's inner wall and drawn as a thin grey
-- frame with white posts at its ends: pinned as a counter.  The palms and
-- tables are props (runtime/voxel/props.lua).  Format: compat/VoxelShapes.lua.
--
-- The rooms' bed ($4a $4b / $5a $5b / $6a $6b / $6c $6d, Celadon's and
-- Shamouti's) stood as a tall grey box: pinned as a bed (gpicart
-- 2026-11-20).  Its $6a is the desk's arm too and keeps the counter.
-- Their back wall ($05 / $15, the window $40 / $50) rose in steps over
-- the furniture, three boxes tall: one even wall.  The writing desk
-- ($46-$48 / $56-$58) a table, the shelf ($68 $41 $69 $72 $73) a bookcase.
return {
  pins = {
    counter = { 0x16, 0x60, 0x61, 0x6a, 0x70, 0x71 },
    bed = { 0x4a, 0x4b, 0x5a, 0x5b, 0x6b, 0x6c, 0x6d },
    -- (2D vs 3D audit round 3, 2026-12-01: the corridors' room-number
    -- plate $06 $07 stood as a box over the wall; the doors beside it are
    -- props, they lay flat as holes in the wall)
    wall = { 0x05, 0x15, 0x40, 0x50, 0x06, 0x07 },
    table = { 0x46, 0x47, 0x48, 0x56, 0x57, 0x58 },
    bookcase = { 0x68, 0x41, 0x69, 0x72, 0x73 },
  },
}
