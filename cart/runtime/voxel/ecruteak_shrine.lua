-- 3D shapes for Polished's TILESET_ECRUTEAK_SHRINE (the shrine's
-- outside), for Gmarc's Gen 2 Voxel Mod.  It shares Johto traditional's
-- wooden roofs and cherry trees: source tiles from tools/voxel_suggest.py.
-- Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    tree = { 0x146, 0x147, 0x148, 0x149, 0x14a, 0x14b, 0x14c, 0x14d,
      0x156, 0x157, 0x158, 0x159, 0x15a, 0x15b, 0x15c, 0x15d },
    roof = { 0x30, 0x33, 0x40, 0x43, 0x50, 0x51, 0x53, 0x104,
      0x120, 0x121, 0x122, 0x123, 0x130, 0x131, 0x132, 0x133,
      0x140, 0x141, 0x142, 0x143, 0x150, 0x151, 0x152, 0x153 },
    wall = { 0x26, 0x105, 0x106, 0x114, 0x115, 0x116 },
    -- Playtest (2026-11-17): the shrine path's stones, flat where the path
    -- is closed (north of Ecruteak's torii) instead of a 16 px box.
    ground = { 0x195, 0x196 },
  },
}
