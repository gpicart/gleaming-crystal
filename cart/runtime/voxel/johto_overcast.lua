-- 3D shapes for Polished's TILESET_JOHTO_OVERCAST (Azalea's
-- side, Route 33, the Ruins' outside, the Rugged Road...), for Gmarc's
-- Gen 2 Voxel Mod.  The sheet keeps Johto traditional's layout for most
-- tiles: source tiles from tools/voxel_suggest.py, checked with
-- tools/voxel_sheet.py --blocks.  Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    -- Tall grass (playtest 2026-11-27): Polished's tall-grass tiles his profile
    -- does not name; the mod stands the tufts up (tests/drivers/voxelgrass.lua).
    grass = { 0x180, 0x181, 0x182, 0x183 },
    tree = { 0x1e, 0x1f, 0x2e, 0x2f, 0x3e, 0x3f, 0x4c, 0x4d, 0x5c, 0x5d, 0x6e, 0x6f, 0x7c, 0x7d,
      0x100, 0x101, 0x110, 0x111 },
    roof = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12,
      0x30, 0x33, 0x40, 0x43, 0x50, 0x51, 0x53, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68,
      0x72, 0x73, 0x74, 0x75, 0x76, 0x77, 0x104,
      -- the Charcoal Kiln's chimney (playtest 2026-12-07): unpinned, it cut
      -- the house's roof run and the scan made a house and a tower of it
      0x18c,
      -- the flat inside of a gatehouse roof: split across a map seam, no
      -- model claims it and it stayed at the ground inside its edges
      0x07, 0x17,
    },
    wall = { 0x05, 0x15, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x34, 0x36, 0x37,
      0x105, 0x114, 0x115, 0x116 },
    fence = { 0x08, 0x09, 0x18 },
    sign = { 0x46, 0x47, 0x56, 0x57 },
  },
}
