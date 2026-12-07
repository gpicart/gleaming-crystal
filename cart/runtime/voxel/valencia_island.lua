-- 3D shapes for Polished's TILESET_VALENCIA_ISLAND (Valencia Island, Route 49), for Gmarc's Gen 2
-- Voxel Mod.  Format: compat/VoxelShapes.lua.
--
-- Tall grass (playtest 2026-11-27): his profile does not name this sheet's
-- tall-grass tiles, so the mod drew the grass flat.  Pinned as grass, the
-- mod stands the tufts up (tests/drivers/voxelgrass.lua).
--
-- Playtest (2026-12-03): the island's buildings (Prof. Ivy's house and
-- lab, the gym, the two houses) and Route 49's house by the port stood as
-- the mod's fallback boxes: low flat roofs over squat walls, the roof's
-- rows cut in steps.  Nothing here named a roof or a wall, so the cart's
-- house scan (voxel/HouseScan.lua) found no house and its facade check had
-- no wall to count.  Pinned, each is a house of the cart's (a gable over
-- its walls, compat/VoxelHouses.lua).
return {
  pins = {
    grass = { 0x01 },
    -- The red tiled roof ($10 $11 / $20 $21 / $30 $31 / $40 $41) and Route
    -- 49's flat-topped roof ($23-$25 / $33-$35 / $43-$45).
    roof = { 0x10, 0x11, 0x20, 0x21, 0x30, 0x31, 0x40, 0x41, 0x23, 0x24, 0x25, 0x33, 0x34, 0x35, 0x43, 0x44, 0x45 },
    -- The plaster fronts ($3c, $4a at the foot), their corner posts ($32
    -- $42), the windows ($26) and Route 49's pink brick ($05, drawn
    -- nowhere else on the sheet's maps).
    wall = { 0x32, 0x3c, 0x42, 0x4a, 0x26, 0x05 },
  },
}
