-- 3D shapes for Polished's TILESET_CAVE, for Gmarc's Gen 2 Voxel Mod.
-- Format: compat/VoxelShapes.lua.
--
-- Cinnabar Volcano's lava ($2c, its bubbles $3c $3d, its rim $11; the same
-- drawings as TILESET_QUIET_CAVE's) is wall collision, and the mod's
-- fallback stood it up as striped orange ridges (2D vs 3D audit,
-- 2026-12-01).  It is a flat pool the player cannot cross: pinned as ground.
--
-- Navel Rock's roof paints its sky with the lava's tile ($2c in another
-- palette) and a sun on it ($00 $42 $43 $143 $144 $150, only drawn there):
-- the sky stood 16 px round the summit and the sun as broken blocks.  Flat
-- too; the summit's own sides stay.
return {
  pins = {
    ground = { 0x11, 0x2c, 0x3c, 0x3d, 0x00, 0x42, 0x43, 0x143, 0x144, 0x150 },
  },
}
