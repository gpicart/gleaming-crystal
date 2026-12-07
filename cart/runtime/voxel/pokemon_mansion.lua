-- 3D shapes for Polished's TILESET_POKEMON_MANSION (the Pokemon Mansion,
-- Cinnabar Lab), for Gmarc's Gen 2 Voxel Mod.  Source tiles of Polished's
-- sheet.  Format: compat/VoxelShapes.lua.
--
-- Playtest (2026-12-03): with no shape file the mod's fallback stood every
-- blocked tile as a 16 px box.  The mansion's partitions (their top $07
-- $08 $09 $0a $0b over the face $0c) are drawn as tall walls seen from
-- above and lay as a low kerb; the statues on their pedestals ($10 over
-- $20) as flat tiles.  The walls stand 32 px, the statues 24 px.
return {
  classes = {
    gleaming_tall_wall = { base = "wall", height = 32 },
    gleaming_statue = { base = "wall", height = 24 },
  },
  pins = {
    gleaming_tall_wall = { 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c },
    gleaming_statue = { 0x10, 0x20 },
  },
}
