-- 3D shapes for Polished's TILESET_TRADITIONAL_HOUSE (Ecruteak's and Mahogany's wooden houses), for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from the tiles' collision
-- (90 counter, 91 bookshelf, 92 PC, 93 radio or machine, 95 counter, 96 shelf, 97 TV)
-- where every cell a tile sits in is that furniture, checked with
-- tools/voxel_sheet.py --blocks INDOOR.  Format: compat/VoxelShapes.lua.
return {
  pins = {
    console = { 0x5c, 0x5d, 0x5e, 0x5f },
    bookcase = { 0x21, 0x27, 0x28, 0x31, 0x37, 0x38 },
  },
}
