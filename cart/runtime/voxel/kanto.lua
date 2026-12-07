-- 3D shapes for Polished's TILESET_KANTO (every Kanto city and
-- most of its routes), for Gmarc's Gen 2 Voxel Mod.  Source tiles of
-- Polished's sheet, from tools/voxel_sheet.py --blocks and the tiles'
-- collision.  Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  -- Playtest (2026-12-01): the Mart's and the Center's roof (Polished's, with
  -- the Poke Ball) starts on $62; one drawn right against a house (Vermilion's
  -- Center, Cerulean's Mart) is a building of its own (voxel/HouseScan.lua).
  -- So are the flat-roofed house ($0c) and the gym's kind of roof ($31):
  -- Saffron's north row, three of them in one run, was one 24-tile unit, and
  -- each plain house (Saffron's south row, Celadon's) was dropped as a piece
  -- of it, left as slabs.
  houseStarts = { 0x62, 0x0c, 0x31 },
  -- The flat roof's bottom edge, also drawn as the band between the two
  -- storeys of a house (Fuchsia's, Saffron's): the same house goes on
  -- under it (voxel/HouseScan.lua).
  houseBands = { 0x0a, 0x0b },
  -- 2D vs 3D audit (2026-12-01): Nugget Bridge's posts ($100 $101 over $110
  -- $111) share their cells with the water beside them.  The cells are wall
  -- collision, so post and water both stood as 16 px boxes: blue blocks
  -- along the bridge.  The water lies as water, the posts are low.
  classes = { gleaming_bridge_post = { base = "wall", height = 8 } },
  pins = {
    water = { 0x14 },
    gleaming_bridge_post = { 0x100, 0x101, 0x110, 0x111 },
    tree = { 0x1e, 0x1f, 0x2e, 0x2f },
    -- The group's roof, the blue roofs of the houses and the gym, the
    -- Center and Mart roofs.
    roof = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12, 0x1d,
      0x31, 0x32, 0x33, 0x34, 0x41, 0x42, 0x43, 0x44, 0x50, 0x51, 0x52, 0x54,
      0x74, 0x75, 0x76, 0x77, 0x78, 0x10a,
      -- The Mart's and the Center's Poke Ball roof: unpinned, only its front
      -- row was roof and the rest lay on the ground inside its walls.
      0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x72, 0x73,
      -- Playtest (2026-12-03): Oak's lab in Pallet Town, Polished's own
      -- roof and round-window front (only the lab draws them).  Unpinned,
      -- the scan found no house: the roof stood as a loose slab and each
      -- window as a block before a flat front.
      0x102, 0x103, 0x104, 0x105, 0x112, 0x113, 0x114, 0x115,
      0x122, 0x123, 0x124, 0x125,
    },
    -- Fronts, windows, GYM / POKE / MART / DEPT boards.
    wall = {
      0x05, 0x15, 0x26, 0x27, 0x36, 0x37,
      0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x30,
      0x119, 0x11a, 0x116,
      -- the burnt mansion's front left standing
      0x14b, 0x14c, 0x156, 0x157,
      -- Oak's lab's windows and door frame
      0x107, 0x108, 0x109, 0x117, 0x118, 0x136, 0x137, 0x138,
    },
    -- The round gray bollards.
    cylinder = { 0x60, 0x61, 0x70, 0x71 },
    fence = { 0x08, 0x18 },
    -- The gap in a ledge (a worn step, 16 maps): it took Gmarc's ledge and
    -- the ledge ran on over it.
    -- Playtest (2026-12-03): the burnt Pokemon Mansion on Cinnabar Island
    -- (only it draws these): its charred floor stood as a tall red pillar.
    ground = { 0x09, 0x132, 0x133, 0x134, 0x135, 0x142, 0x143, 0x144, 0x145,
      0x146, 0x147, 0x148, 0x149, 0x14a },
    sign = { 0x46, 0x47, 0x56, 0x57, 0x69, 0x6a, 0x79, 0x7a, 0x126, 0x127, 0x128 },
  },
}
