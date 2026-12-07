-- 3D shapes for Polished's TILESET_LAB (Elm's lab, the Pokemon
-- labs), for Gmarc's Gen 2 Voxel Mod.  Source tiles of Polished's sheet,
-- from tools/voxel_sheet.py --blocks INDOOR and the tiles' collision.
-- Format: compat/VoxelShapes.lua.  Crystal's lab shapes sat on the wrong
-- tiles here (the shelves lay flat): these are the cart's own.
return {
  pins = {
    bookcase = { 0x03, 0x04, 0x13, 0x35, 0x36 },
    -- The long brown tables.
    table = { 0x05, 0x06, 0x15, 0x16 },
    -- The machines along the walls and the PC.
    -- Playtest (2026-12-03): Oak's lab's two posters on the back wall (only
    -- that lab draws them) were pinned with the machines: each stood as a
    -- box on the floor instead of hanging on the wall.
    wall = { 0x08, 0x09, 0x18, 0x19 },
    console = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x1a, 0x1b, 0x1c, 0x1d,
      0x42, 0x43, 0x44, 0x45, 0x52, 0x53, 0x54,
      0x70, 0x71, 0x72, 0x73, 0x100, 0x101, 0x102, 0x103,
      0x10c, 0x10d, 0x10e, 0x10f,
    },
    can = { 0x0e, 0x0f, 0x1e, 0x1f },
  },
}
