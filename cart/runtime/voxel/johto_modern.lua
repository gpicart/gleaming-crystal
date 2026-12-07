-- 3D shapes for Polished's TILESET_JOHTO_MODERN (Goldenrod,
-- Olivine, Route 34, 38-40...), for Gmarc's Gen 2 Voxel Mod.  Source tiles
-- of Polished's sheet, from tools/voxel_suggest.py (the tiles it shares
-- with Johto traditional) and tools/voxel_sheet.py --blocks.  Format:
-- compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  -- Playtest (2026-12-01): the sea rocks lining Olivine's south pier and
  -- the coasts, low rocks rather than 16 px blocks of water-backed art.
  classes = { gleaming_sea_rock = { base = "wall", height = 8 } },
  pins = {
    -- Playtest (2026-12-01): Olivine's south pier to Route 35 Coast, its
    -- planks and the posts along its edges, flat (they stood as walls of
    -- water up to 48 px; compat/VoxelHighTiles.lua).
    -- (and $1b in palette 4, the middle of Stormy Beach's puddles: in the
    -- roof palette it is the inside of the big flat roofs below; 2D vs 3D
    -- audit round 2, 2026-12-01)
    ground = { 0x12f, 0x13f, 0x187, 0x188, 0x189, 0x18a, 0x10000 * 5 + 0x1b },
    gleaming_sea_rock = { 0x70, 0x71 },
    tree = { 0x1e, 0x1f, 0x2e, 0x2f, 0x3e, 0x3f, 0x6e, 0x6f },
    -- The group's roof, the Center and Mart roofs, the red and blue roofs,
    -- the flat cyan and pink roofs of the city blocks.
    roof = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12,
      0x74, 0x75, 0x76, 0x77,
      0x30, 0x33, 0x40, 0x43, 0x50, 0x51, 0x53, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x72, 0x73,
      0x12a, 0x12b, 0x12c, 0x13a, 0x13c, 0x14a, 0x14b, 0x14c,
      0x12d, 0x12e, 0x13d, 0x13e, 0x14d, 0x14e,
      -- the inside of the big flat roofs (it was left at the ground: the
      -- roofs stood as trays)
      0x1b,
      -- the flat inside of a gatehouse roof: split across a map seam, no
      -- model claims it and it stayed at the ground inside its edges
      0x07, 0x17,
    },
    -- Brick fronts, windows, the boards, the department store's
    -- and the Radio Tower's fronts, the blue PCC building.
    wall = {
      0x05, 0x15, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x34, 0x37,
      
      0x154, 0x155, 0x156, 0x157, 0x158, 0x159, 0x164, 0x165, 0x166, 0x167, 0x168, 0x169, 0x16a, 0x179,
      0x180, 0x181, 0x182, 0x183, 0x184, 0x185, 0x186,
      0x126, 0x127, 0x128, 0x129, 0x136, 0x137, 0x139, 0x146, 0x147, 0x148, 0x149,
      0x138, 0x13b, 0x10a, 0x10b, 0x10c, 0x11a, 0x11b, 0x117, 0x107,
    },
    fence = { 0x08, 0x09, 0x18 },
    sign = { 0x46, 0x47, 0x56, 0x57 },
    -- The street lamps.
    post = { 0x109, 0x119, 0x11d, 0x11e, 0x14f },
  },
}
