-- 3D shapes for Polished's TILESET_SNOWTOP_MOUNTAIN, for Gmarc's Gen 2 Voxel
-- Mod.  Format: compat/VoxelShapes.lua.
--
-- The plain snow ($61 $63 $64) stands on wall collision along the south of
-- SNOWTOP_MOUNTAIN_OUTSIDE, where Polished walls the player off with the
-- snow drawn flat: the mod's fallback stacked it into rows of tall slabs,
-- the player walking in a trench (3D suspects review 2026-11-19, cases 888
-- and 890).  Pinned as ground; the brown cliff edges keep their wall.
--
-- The same at the top of the map and down its east side: the snow there
-- ($00 $01 $0a, and the plateau along the north edge, $134 $145-$147) is
-- wall collision drawn as the floor, and stood as tall slabs around the
-- town (3D shape audit, gpicart 2026-11-19).  The dotted fence lines
-- across it ($135 $13a-$13e $144 $15b) lie flat with it, as they do on the
-- snow below; its rocks keep their boxes.
--
-- The forest east of the path, below the summit's diagonal edge
-- ($13f-$143, wall collision drawn as tree tops) stood as one tall green
-- block beside the player, and the view's tree rows ($06 $16) where they
-- reach past the view's edge stood as another: flat with the plateau
-- (gpicart 2026-11-20).
return {
  pins = {
    ground = { 0x00, 0x01, 0x0a, 0x61, 0x63, 0x64, 0x134, 0x145, 0x146, 0x147,
      0x135, 0x13a, 0x13b, 0x13c, 0x13d, 0x13e, 0x144, 0x15b,
      0x13f, 0x140, 0x141, 0x142, 0x143, 0x06, 0x16 },
  },
}
