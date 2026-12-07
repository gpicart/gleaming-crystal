-- 3D shapes for Polished's TILESET_QUIET_CAVE (Quiet Cave, Fire Island), for
-- Gmarc's Gen 2 Voxel Mod.  Format: compat/VoxelShapes.lua.
--
-- Fire Island's lava ($2c, its bubbles $3c $3d, its rim $11; only drawn on
-- FIRE_ISLAND) is wall collision, and the mod's fallback stood it up as tall
-- red slabs (3D suspects review 2026-11-19, cases 606 and 737).  It is a
-- flat pool the player cannot cross: pinned as ground.
return {
  pins = {
    ground = { 0x11, 0x2c, 0x3c, 0x3d },
  },
}
