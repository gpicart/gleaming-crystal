-- 3D shapes for Polished's TILESET_BATTLE_TOWER_INSIDE (the Battle Tower's
-- lobby and halls), for Gmarc's Gen 2 Voxel Mod.  His profile has no entry
-- for it, so every solid tile stood as a 16 px box stacked on the next:
-- the counters' ends rose as pillars over the walls (playtest,
-- 2026-11-18).  Source tiles of Polished's sheet, from the lobby's drawing
-- and its collision.  The healing machine is his (reuse.lua); the
-- terminals, the first-aid box and the kiosks are props
-- (runtime/voxel/props.lua).  Format: compat/VoxelShapes.lua.
return {
  pins = {
    -- The back walls behind the counters and along the hall.
    wall = { 0x02, 0x05, 0x12, 0x27, 0x4e, 0x4f, 0x6a, 0x6b, 0x6c, 0x6d, 0x6e },
    -- The two counters: their top ($06), their sides ($07 $17), their front
    -- ($14-$16).
    counter = { 0x06, 0x07, 0x14, 0x15, 0x16, 0x17 },
  },
}
