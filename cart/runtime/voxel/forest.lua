-- 3D shapes for Polished's TILESET_FOREST (Ilex, Viridian
-- Forest, the Yellow Forest, the Murky Swamp), for Gmarc's Gen 2 Voxel Mod.
-- Source tiles of Polished's sheet, from tools/voxel_sheet.py --blocks.
-- Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    -- Tall grass (playtest 2026-11-27): Polished's tall-grass tiles his profile
    -- does not name; the mod stands the tufts up (tests/drivers/voxelgrass.lua).
    grass = { 0x01, 0x10, 0x11 },
    -- The small trees, the big canopies and the orange-leaved tree.
    tree = {
      0x05, 0x06, 0x15, 0x16,
      0x50, 0x51, 0x52, 0x53, 0x60, 0x61, 0x62, 0x63, 0x70, 0x71, 0x72, 0x73,
      0x5c, 0x5d, 0x5e, 0x5f, 0x7c, 0x7d, 0x100, 0x101, 0x102, 0x103, 0x114,
      0x58, 0x59, 0x68, 0x69, 0x6a, 0x78, 0x79, 0x7a, 0x108, 0x109, 0x10a, 0x10b,
      0x118, 0x119, 0x11c, 0x11d, 0x11e, 0x11f, 0x128, 0x129, 0x12c, 0x12d,
    },
    sign = { 0x20, 0x21, 0x30, 0x31 },
  },
}
