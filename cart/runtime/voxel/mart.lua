-- 3D shapes for Polished's TILESET_MART (the Marts), for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from the tiles' collision
-- (90 counter, 91 bookshelf, 92 PC, 93 radio or machine, 95 counter, 96 shelf, 97 TV)
-- where every cell a tile sits in is that furniture, checked with
-- tools/voxel_sheet.py --blocks INDOOR.  Format: compat/VoxelShapes.lua.
return {
  classes = {
    -- The building's front below the rooftop's railing, sunk well below it.
    gleaming_roof_drop = { base = "void", height = -48, art = "flat" },
    -- The estate agent's desk's top arm, drawn (Tilesets.DESK_ARM): a box
    -- as high as Gmarc's mart_counter, so it meets the bar's corner.
    gleaming_desk_arm = { base = "wall", height = 7, art = "flat" },
  },
  pins = {
    counter = { 0x0d, 0x17, 0x19, 0x1b, 0x20, 0x21, 0x2b, 0x2e, 0x2f, 0x30, 0x31, 0x3b, 0x3f, 0x47 },
    -- Playtest (2026-11-17): Goldenrod's rooftop, whose tiles no other
    -- map draws.  Every one of them stood as a 16 px box: the building's
    -- front below the railing rose in steps, the planters and the railed
    -- pit in the middle were blocks.  The railings and the side parapets
    -- are fences, the pit's floor flat, and the front below the edge drops
    -- away (props.lua has the planters).
    fence = { 0x061, 0x062, 0x070, 0x072, 0x07b, 0x07c, 0x10b, 0x10c, 0x100, 0x101, 0x102 },
    ground = { 0x06d, 0x06e, 0x07e },
    gleaming_roof_drop = { 0x112, 0x114, 0x133 },
    bookcase = { 0x1f, 0x26, 0x27, 0x36, 0x37, 0x43, 0x44, 0x53, 0x54, 0x55, 0x58, 0x59, 0x5a, 0x5b, 0x5c, 0x5d, 0x5e, 0x5f },
  },
}
