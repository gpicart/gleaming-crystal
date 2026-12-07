-- 3D shapes for Polished's TILESET_CELADON_MANSION, for Gmarc's Gen 2
-- Voxel Mod.  Playtest (2026-11-17): the two staircases down on the roof
-- ($10 $25 / $34 $35, drawn as the Marts' flight down) stood as flat tiles;
-- they are pinned to his stairwell going down east, as he pins the Marts'
-- one.  Format: compat/VoxelShapes.lua.
--
-- Playtest (2026-12-01, the roof): nothing else of the roof was pinned and
-- every drawn tile stood as a 16 px box.  The building's own front below
-- the roof's edge ($70-$72 bricks, $5d windows) rose in eight steps like a
-- staircase, and the sky around the roof ($02) as blue walls: both lie
-- flat.  The railing ($42 $43 $69 over $52 $53 $54, and the back one $44
-- $45 over $55) is a low parapet.  The penthouse is a building of
-- voxel/big.lua.
--
-- 2D vs 3D audit (2026-12-01): Silph Co.'s floors use this tileset, and the
-- black around their rooms is the same tile $10 as the roof's stairs: the
-- void stood as a grid of black stairwells all round the room.  Their maps
-- take no border block.
return {
  settings = { border_blocks = { SILPH_CO_1F = false, SILPH_CO_2F = false, SILPH_CO_3F = false } },
  classes = { gleaming_parapet = { base = "wall", height = 8 } },
  pins = {
    ground = { 0x02, 0x5d, 0x70, 0x71, 0x72 },
    gleaming_parapet = { 0x42, 0x43, 0x44, 0x45, 0x52, 0x53, 0x54, 0x55, 0x69 },
    stair_down_e = { 0x10, 0x25, 0x34, 0x35 },
    -- Playtest (2026-12-02): 1F's back door.  Its cell is a warp, walked
    -- into, so the mod laid its tiles flat as ground; pinned, the cart's
    -- door (props.lua, mansion_back_door) stands in the wall.
    wall = { 0x21, 0x31 },
  },
}
