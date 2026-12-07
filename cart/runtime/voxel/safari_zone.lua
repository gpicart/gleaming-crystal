-- 3D shapes for Polished's TILESET_SAFARI_ZONE, for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from tools/voxel_sheet.py
-- --blocks.  Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    -- Tall grass (playtest 2026-11-27): Polished's tall-grass tiles his profile
    -- does not name; the mod stands the tufts up (tests/drivers/voxelgrass.lua).
    grass = { 0x06, 0x0a, 0x0b, 0x1a, 0x1b },
    -- The big trees and the round bushes.
    tree = {
      0x4c, 0x4d, 0x4e, 0x4f, 0x59, 0x5a, 0x1d, 0x1e, 0x0c, 0x0d, 0x0e, 0x0f,
      0x1c, 0x1f,
      0x2a, 0x2b, 0x3a, 0x3b,
    },
    -- 2D vs 3D audit (2026-12-01): a wood's crowns are props (voxel/props.lua);
    -- a trunk half another crown covers the other half of lies flat under them.
    ground = { 0x2c, 0x2d, 0x2e, 0x2f, 0x3c, 0x3d, 0x3e, 0x3f },
    -- The rest houses: plank roofs, brick fronts.
    roof = { 0x10, 0x11, 0x12, 0x20, 0x21, 0x22,
      -- Playtest (2026-12-03): the Fuchsia gate's back at the hub's south
      -- edge, its pink roof unpinned: the scan found no house there and its
      -- front lay flat on the ground under a brown slab.  Its door frame
      -- ($53 $54) is wall.  Only that gate uses these tiles.
      0x35, 0x36, 0x45, 0x46, 0x55, 0x56 },
    wall = { 0x30, 0x31, 0x32, 0x40, 0x41, 0x42, 0x23, 0x52, 0x51, 0x4b, 0x53, 0x54 },
    sign = { 0x15, 0x16, 0x25, 0x26 },
  },
}
