-- 3D shapes for Polished's TILESET_GYM (the gyms, the Elite Four's rooms
-- and the cart's gym battlefields), for Gmarc's Gen 2 Voxel Mod.  Format:
-- compat/VoxelShapes.lua.
--
-- The pools' water ($0e, its sparkles $5a $5c $5d: Will's room, Rudy's and
-- Luana's battlefields) took two of Gmarc's Elite Four room classes: the
-- plain water his void, the sparkles his ice pool, so the sparkles stood
-- as rows of blue blocks over sunken water (gpicart 2026-11-20).  All four
-- are water.
return {
  pins = {
    water = { 0x0e, 0x5a, 0x5c, 0x5d },
  },
}
