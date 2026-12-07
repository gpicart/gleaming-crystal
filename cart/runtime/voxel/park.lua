-- 3D shapes for Polished's TILESET_PARK (the National Park), for
-- Gmarc's Gen 2 Voxel Mod.  Source tiles of Polished's sheet, from
-- tools/voxel_sheet.py --blocks.  Format: compat/VoxelShapes.lua.
return {
  classes = {
    gleaming_rail = { base = "fence", height = 8, art = "upright" },
  },
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    -- Tall grass (playtest 2026-11-27): Polished's tall-grass tiles his profile
    -- does not name; the mod stands the tufts up (tests/drivers/voxelgrass.lua).
    grass = { 0x06, 0x15, 0x16, 0x42, 0x52 },
    -- The big park trees.
    tree = {
      0x0c, 0x0d, 0x0e, 0x0f, 0x1c, 0x1d, 0x1e, 0x1f, 0x4f, 0x5a, 0x5b, 0x56,
    },
    -- 2D vs 3D audit (2026-12-01): a wood's crowns are props (voxel/props.lua);
    -- a trunk half another crown covers the other half of lies flat under them.
    ground = { 0x2c, 0x2d, 0x2e, 0x2f, 0x3c, 0x3d, 0x3e, 0x3f },
    -- The gate house: its pink roof and its walls.
    roof = { 0x10, 0x11, 0x12, 0x20, 0x21, 0x22, 0x30, 0x31, 0x32 },
    wall = { 0x05, 0x40, 0x50, 0x51 },
    -- The brown railings round the lawns and the flower beds' borders.
    gleaming_rail = {
      0x41, 0x0b, 0x1b, 0x2b, 0x23, 0x24, 0x33, 0x34, 0x25, 0x26, 0x35, 0x36,
      0x37, 0x38, 0x39, 0x47, 0x49, 0x57, 0x58, 0x59,
    },
    sign = { 0x45, 0x46, 0x55 },
  },
}
