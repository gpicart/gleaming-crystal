-- 3D shapes for Polished's TILESET_GATE (the route gates), for Gmarc's Gen 2
-- Voxel Mod.  Source tiles of Polished's sheet, from the tiles' collision
-- (90 counter, 91 bookshelf, 92 PC, 93 radio or machine, 95 counter, 96 shelf, 97 TV)
-- where every cell a tile sits in is that furniture, checked with
-- tools/voxel_sheet.py --blocks INDOOR.  Format: compat/VoxelShapes.lua.
return {
  -- Playtest (2026-11-30): the League gate's back wall stood as one 16 px
  -- row (only its blue band $4c was a wall) and its doors lay on the floor.
  -- Its top band, band and doors are drawn two tiles tall: a 32 px wall
  -- with the doors standing in it.  Only the League gate (and the closed
  -- link rooms) draw these tiles; the other gates keep Gmarc's 16 px walls.
  classes = { gleaming_tall_wall = { base = "wall", height = 32 } },
  pins = {
    -- (2D vs 3D audit, 2026-12-01: and the lookout floors' glass wall, $41
    -- $42 with its frames $4d, four tiles tall in the drawing: it stood as
    -- stacked boxes of uneven heights)
    gleaming_tall_wall = { 0x07, 0x4c, 0x62, 0x63, 0x72, 0x73, 0x41, 0x42, 0x4d },
    -- Playtest (2026-12-01): the blue carpet's side edge of Kanto's gates
    -- took Gmarc's counter (it matched Crystal's $18) and the carpet stood
    -- between two rails.  $18 itself is the gold bench: it keeps it.
    ground = { 0x78 },
    console = { 0x4a, 0x4b, 0x4e, 0x4f },
    counter = { 0x0e, 0x0f, 0x19, 0x20, 0x21, 0x24, 0x25, 0x30, 0x31, 0x32 },
  },
}
