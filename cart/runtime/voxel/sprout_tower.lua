-- 3D shapes for Polished's TILESET_SPROUT_TOWER, for Gmarc's Gen 2 Voxel
-- Mod.  Format: compat/VoxelShapes.lua.
--
-- 2D vs 3D audit (2026-12-01): the Bell Tower's roof (TIN_TOWER_ROOF) draws
-- the sky round its tiles with $01 and the roof's slanted edge against it
-- with $120-$124, only there.  They are wall collision, and the mod's
-- fallback stood the sky up as blue slabs behind the roof.  Flat.
return {
  pins = {
    ground = { 0x01, 0x120, 0x121, 0x122, 0x123, 0x124 },
  },
}
