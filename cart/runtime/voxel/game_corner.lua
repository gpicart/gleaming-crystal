-- 3D shapes for Polished's TILESET_GAME_CORNER, for Gmarc's Gen 2 Voxel
-- Mod.  Playtest (2026-11-17): the staircase down in Celadon's Game
-- Corner ($120-$123, drawn as the Marts' flight down) stood as a flat
-- tile; it is pinned to his stairwell going down east, as he pins the
-- Marts' one.  Playtest (2026-11-18): the cafes' bar ($26 its end at the
-- wall, $36 its arm) stood as a wall up to the ceiling: pinned as a
-- counter (its corner and front were drawn as one already).  The tables
-- are props (runtime/voxel/props.lua).  Format: compat/VoxelShapes.lua.
return {
  -- 2D vs 3D audit round 3 (2026-12-01): the banks of slot machines are
  -- drawn from above, long columns of the same tiles; unpinned, the mod read
  -- each bank as one volume and stood it over 48 px, a wall of machines
  -- three times the height of the people playing them.  One block high.
  classes = { gleaming_slot_bank = { base = "wall", height = 16 } },
  pins = {
    gleaming_slot_bank = { 0x3c, 0x3d, 0x4c, 0x4d, 0x5c, 0x5d, 0x6c, 0x6d, 0x6e, 0x6f },
    stair_down_e = { 0x120, 0x121, 0x122, 0x123 },
    counter = { 0x26, 0x36 },
  },
}
