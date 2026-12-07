-- 3D shapes for Polished's TILESET_INDIGO_PLATEAU (the plateau,
-- Lucky Island and the cliffs round them), for Gmarc's Gen 2 Voxel Mod.
-- The sheet keeps Kanto's layout: Kanto's pins, plus the gray gate posts,
-- the stone walls and the statues.  Format: compat/VoxelShapes.lua.
return {
  -- gpicart 2026-11-10: the 16 px of a single block made the trees and the
  -- roofs look squat.  A tree stands two blocks, a roof one over its walls
  -- (a taller wall repeats its art upward: walls keep the 16 px).
  settings = { heights = { tree = 32, roof = 32 } },
  -- Same sheet as Kanto's where a building is drawn over the seam with a
  -- Kanto map (Route 12's gate: its roof on Route 12 North, its front on
  -- Route 12 South): voxel/HouseScan.lua's split pass joins the two halves.
  sharesSheet = "TILESET_KANTO",
  -- Playtest (2026-11-30): Route 23's badge-check walls (four rows of brick
  -- top over four of front, the pillars' shafts) were squashed into a
  -- 16 px box.  The front is drawn 32 px tall: the walls and pillars stand
  -- 32 px, as high as the guardian statues at their gates.
  classes = {
    gleaming_tall_wall = { base = "wall", height = 32 },
    gleaming_tall_cylinder = { base = "cylinder", height = 32 },
  },
  pins = {
    tree = { 0x1e, 0x1f, 0x2e, 0x2f },
    roof = {
      0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x1d,
      0x31, 0x32, 0x33, 0x34, 0x41, 0x42, 0x43, 0x44, 0x50, 0x51, 0x52, 0x54,
    },
    wall = { 0x05, 0x15, 0x26, 0x27, 0x36, 0x37 },
    -- Playtest (2026-12-01): Polished draws its waves here (Uraga Channel,
    -- Route 16's shore), where Kanto's sheet had roof tiles: as roof the
    -- sea stood as 32 px walls.
    -- ($14: 2D vs 3D audit round 2, 2026-12-01: the plain water inside the
    -- wall cells under Cycling Road's bridge mouths stood as blue boxes)
    water = { 0x10, 0x11, 0x12, 0x14 },
    gleaming_tall_wall = {
      0x102, 0x103, 0x112, 0x113, 0x122, 0x132, 0x142,
      0x109, 0x119, 0x129, 0x139,
    },
    cylinder = { 0x60, 0x61, 0x70, 0x71 },
    gleaming_tall_cylinder = { 0x127, 0x128, 0x137, 0x138 },
    fence = { 0x08, 0x18 },
    sign = { 0x46, 0x47, 0x56, 0x57 },
    prop = { 0x10e, 0x10f, 0x11e, 0x11f, 0x12e, 0x12f, 0x13e, 0x13f },
  },
}
