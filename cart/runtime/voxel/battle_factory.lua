-- 3D shapes for Polished's TILESET_BATTLE_FACTORY (the Battle Factory's
-- lobby, hall and battle room), for Gmarc's Gen 2 Voxel Mod.  His profile
-- has no entry for it, so every solid tile stood as a 16 px box stacked on
-- the next: the counters' corners rose as pillars (playtest, 2026-11-18).
-- Source tiles of Polished's sheet, from the lobby's drawing and its
-- collision.  The healing machine is his (reuse.lua); the terminal and the
-- first-aid box are props (runtime/voxel/props.lua).
-- Format: compat/VoxelShapes.lua.
return {
  pins = {
    -- The walls: the back walls with their vents and doors, the pillars
    -- beside the hall ($39) and the hall's walls.
    wall = {
      0x02, 0x03, 0x04, 0x05, 0x0b, 0x0c, 0x0d, 0x13, 0x14, 0x15, 0x1b, 0x1c, 0x1d,
      0x23, 0x24, 0x25, 0x26, 0x34, 0x35, 0x39,
    },
    -- The two counters and the hall's two desks: their top ($37 $36 $4c
    -- $4d), sides ($38 $48 $49) and front ($46 $47 $22 $2d).
    counter = { 0x22, 0x2d, 0x36, 0x37, 0x38, 0x46, 0x47, 0x48, 0x49, 0x4c, 0x4d },
  },
}
