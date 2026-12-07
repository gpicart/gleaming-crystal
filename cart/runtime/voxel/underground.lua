-- 3D shapes for Polished's TILESET_UNDERGROUND, for Gmarc's Gen 2 Voxel Mod.
-- Format: compat/VoxelShapes.lua.
--
-- Fuchsia Gym's invisible walls ($48 $49, only on FUCHSIA_GYM) are drawn as
-- the floor and only collide: the mod's fallback stacked them into 16 px
-- blocks, which showed the whole maze (auto audits PR 3, suspect case
-- TILESET_UNDERGROUND:048,049).  Pinned as ground, as Polished draws them.
return {
  pins = {
    ground = { 0x48, 0x49 },
  },
}
