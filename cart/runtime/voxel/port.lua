-- 3D shapes for Polished's TILESET_PORT (Olivine and Vermilion ports), for
-- Gmarc's Gen 2 Voxel Mod.  Source tiles of Polished's sheet, from
-- tools/voxel_sheet.py --blocks.  Format: compat/VoxelShapes.lua.
--
-- Playtest (2026-11-18): the mod's fallback stacks every solid tile into a
-- 16 px block.  The buoys lining the piers (a prop now, props.lua) stood
-- as walls of water-coloured blocks either side of the dock, and the dock's
-- far planks (solid where the ship berths) stood a block over the near ones.
return {
  pins = {
    -- The dock's grey planks: ground, walkable or not.
    ground = { 0x0a, 0x0b },
  },
}
