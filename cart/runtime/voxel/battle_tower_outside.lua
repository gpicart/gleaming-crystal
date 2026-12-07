-- 3D shapes for Polished's TILESET_BATTLE_TOWER_OUTSIDE, for
-- Gmarc's Gen 2 Voxel Mod.  Source tiles from tools/voxel_suggest.py (the
-- tiles it shares with Johto traditional).  Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  pins = {
    tree = { 0x1e, 0x1f, 0x2e, 0x2f, 0x3e, 0x3f },
    wall = { 0x15, 0x26, 0x27, 0x36, 0x37 },
    fence = { 0x08, 0x18 },
    sign = { 0x46, 0x47, 0x56, 0x57 },
  },
}
