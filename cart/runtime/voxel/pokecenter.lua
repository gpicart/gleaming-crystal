-- 3D shapes for Polished's TILESET_POKECENTER (every Pokemon Center), for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from the tiles' collision
-- (90 counter, 91 bookshelf, 92 PC, 93 radio or machine, 95 counter, 96 shelf, 97 TV)
-- where every cell a tile sits in is that furniture, checked with
-- tools/voxel_sheet.py --blocks INDOOR.  Format: compat/VoxelShapes.lua.
return {
  pins = {
    -- Playtest (2026-11-18): the red-cross box beside the healing machine
    -- ($18 $19 over $28 $29) stood as a pillar taller than the back wall.
    console = { 0x18, 0x19, 0x28, 0x29, 0x50, 0x51, 0x52, 0x53, 0x73, 0x74, 0x75, 0x79, 0x7a, 0x7b, 0x110 },
    -- Same playtest: the counter's left arm, which runs up to the back wall
    -- left of the machine (Johto $60 top, $72 side, $64 inner corner;
    -- Kanto $66, $78, $6a), and the $60/$66 cap behind the terminal stood
    -- as wall boxes.
    counter = { 0x40, 0x41, 0x60, 0x61, 0x62, 0x63, 0x64, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x72, 0x78,
                0x100, 0x101, 0x102, 0x103 },
    bookcase = { 0x26, 0x27, 0x36, 0x48, 0x49 },
    -- The potted plants.
    planter = { 0x1a, 0x1b, 0x2a, 0x2b, 0x3a, 0x3b },
  },
}
