-- 3D shapes for Polished's TILESET_ICE_PATH (Ice Path, Seafoam Islands,
-- Ice Island), for Gmarc's Gen 2 Voxel Mod.  Format: compat/VoxelShapes.lua.
--
-- The dotted snow ($3d) is drawn as the floor, also where it is wall
-- collision around Ice Island's ledges: the mod's fallback raised it there
-- as a slab under the player's feet (3D shape audit, gpicart 2026-11-20).
-- Pinned as ground.
return {
  pins = {
    ground = { 0x3d, 0x01 },
    -- 2D vs 3D audit round 3 (2026-12-01): the side strips of the walls
    -- that run north-south ($4a $4b, $4e $4f).  Unpinned, the mod read a
    -- long run of them as a volume and stood it up to 48 px: Seafoam's
    -- east rooms had dark slabs three blocks tall among 16 px walls.
    wall = { 0x4a, 0x4b, 0x4e, 0x4f },
  },
}
