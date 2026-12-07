-- 3D shapes for Polished's TILESET_POKECOM_CENTER (Goldenrod's Pokemon
-- Center), for Gmarc's Gen 2 Voxel Mod.  His profile has no entry for this
-- tileset (Crystal's PokeCom Center has none either), so every solid tile
-- stood as a 16 px box: the back wall's windows tiled over the boxes' tops
-- and the counters as tall as the walls (playtest, 2026-11-17).  Source
-- tiles of Polished's sheet, from the map's drawing and its collision.  The
-- machines are props (runtime/voxel/props.lua).
-- Format: compat/VoxelShapes.lua.
return {
  pins = {
    -- The back walls: the windows ($03 $32 $46 $47 $13 $66 $67), the
    -- dark stripe under them ($10), the wall sign and the poster.
    -- The office upstairs draws its windows three rows tall (the middle
    -- row $56 $57).  ($11 under its stripe is the floor's shadow
    -- downstairs: not a wall.)
    wall = { 0x03, 0x10, 0x13, 0x32, 0x46, 0x47, 0x66, 0x67, 0x0a, 0x0b, 0x1a, 0x08, 0x09, 0x18, 0x19,
      0x56, 0x57 },
    -- The counters: the left one with the nurse ($23-$34), the trade
    -- corner's U ($25 arms, $102-$124 its inner bar, $132-$137 its feet),
    -- the bench along the back wall ($24 $34 $35) and the terminal's foot
    -- at the left counter's end ($120 $121 $130 $131).
    counter = {
      0x23, 0x24, 0x25, 0x30, 0x31, 0x33, 0x34, 0x35, 0x64, 0x65, 0x74, 0x75,
      0x102, 0x103, 0x104, 0x112, 0x113, 0x114, 0x122, 0x123, 0x124,
      0x120, 0x121, 0x130, 0x131, 0x132, 0x133, 0x134, 0x135, 0x136, 0x137,
      -- the office's partitions: the lower one's rounded left end
      0x59,
    },
    -- The trade corner's phone and the switch on the wall.
    console = { 0x62, 0x63, 0x72, 0x73, 0x4b, 0x5b },
    -- The potted palms along the bottom wall.
    planter = { 0x06, 0x07, 0x16, 0x17, 0x26, 0x27, 0x36, 0x37 },
  },
}
