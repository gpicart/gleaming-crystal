-- 3D shapes for Polished's TILESET_SHAMOUTI_ISLAND (Shamouti and
-- the Orange Islands' maps on it), for Gmarc's Gen 2 Voxel Mod.  Source
-- tiles of Polished's sheet, from tools/voxel_sheet.py --blocks.  Format:
-- compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    -- Tall grass (playtest 2026-11-27): Polished's tall-grass tiles his profile
    -- does not name; the mod stands the tufts up (tests/drivers/voxelgrass.lua).
    grass = { 0x32, 0x33, 0x42, 0x43 },
    tree = {
      0x1e, 0x1f, 0x2e, 0x5e, 0x5f, 0x10e, 0x11d, 0x11e, 0x11f, 0x13e,
      0x1c, 0x1d, 0x2c, 0x2d,
      0x10c, 0x10d, 0x10f, 0x11c,
    },
    -- 2D vs 3D audit (2026-12-01): the big tree's crowns are props
    -- (voxel/props.lua); its trunk's tiles lie flat under them where a
    -- crown of the next row covers the other half.
    -- (and the small round tree's trunk rows, $3e $4e)
    -- (round 2 of the full-game audit, 2026-12-01: plain grass $01 $02 $05
    -- $06 inside the wall cells beside the Shrine Ruins' wall stood as a
    -- green slab)
    ground = { 0x12c, 0x12d, 0x12e, 0x12f, 0x13c, 0x13d, 0x13f, 0x3e, 0x4e, 0x01, 0x02, 0x05, 0x06 },
    -- The group's roof, the blue tiled roofs, the Center's roof, the
    -- wooden roof of the big house.
    roof = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12,
      0x100, 0x101, 0x110, 0x111, 0x120, 0x121, 0x130, 0x131,
      0x148, 0x149, 0x14a, 0x14b, 0x14c, 0x14d,
      0x128, 0x129, 0x138, 0x139, 0x140, 0x141, 0x142, 0x143, 0x53,
    },
    -- Brick and plaster fronts, the POKE board.  Not $27: it is the brick
    -- pavement (Warm Beach's plaza, Shamouti Coast, the shrine roofs, the
    -- island gym fields), walkable everywhere it is drawn; pinned as a wall it
    -- stood a block high under the player (auto audits PR 3).  Left to the
    -- mod's fallback, it is drawn by its collision.
    wall = {
      0x07, 0x26, 0x36, 0x37, 0x62, 0x63, 0x66, 0x67, 0x68, 0x76, 0x77, 0x78,
      0x22, 0x23, 0x30, 0x10b, 0x11b, 0x12b, 0x13b, 0x59,
    },
    -- The stone urns.
    cylinder = { 0x6b, 0x6c, 0x7b, 0x7c },
  },
}
