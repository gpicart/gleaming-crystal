-- Town pieces the cart draws itself, over Polished's own tiles.
--
-- Playtest (2026-12-02, "the fountain doesn't look right and isn't
-- animated"): Cerulean's and Celadon's fountain.  Polished draws it in
-- grey on 3 by 2 tiles ($6b-$6d over $7b-$7d of TILESET_KANTO) with no
-- water and no animation, and in 3D it stood as two flat
-- discs, one over the other.  The cart draws a round basin of water with
-- an upper bowl on a pedestal and a jet, on the same six tiles, and moves
-- its water: four frames, the engine's 0-7 tile timer showing frame
-- timer % 4 (Tilesets.lua writes them as the tiles' animation strips, which
-- the 3D atlas plays too).  voxel/props.lua's `kanto_fountain` stands it
-- up in 3D.
--
-- A tile keeps the Game Boy Color's rule: four shades of one palette
-- ("0" the lightest to "3" the darkest).  In the water's palette
-- (attribute 3, 0-based), so the stone is its white and pale blue, as the
-- garden pen's fountain (HouseArt.FOUNTAIN).
--
-- Pure.
local TownArt = {}

TownArt.KANTO_FOUNTAIN_PALETTE = 3
-- The tiles it is drawn over, source sheet indexes (bank * 256 + tile), by
-- row and column of the drawing.
TownArt.KANTO_FOUNTAIN_TILES = { { 0x6b, 0x6c, 0x6d }, { 0x7b, 0x7c, 0x7d } }
-- 24 by 16, one drawing per frame.
TownArt.KANTO_FOUNTAIN = {
  {
    "000000000010100000000000",
    "000000000001100000000000",
    "000000003331113300000000",
    "000000330001100033000000",
    "000003021222122210300000",
    "000033000000000000330000",
    "003300333333333333003300",
    "030022223111111322220030",
    "300211122230032221222003",
    "300221122230032222222003",
    "300022112231132211220003",
    "033000000000000000000330",
    "033333333333333333333330",
    "031112111121121111211130",
    "003112111121121111211300",
    "000333333333333333333000",
  },
  {
    "000000000001101000000000",
    "000000000101000000000000",
    "000000003331133300000000",
    "000000330001100033000000",
    "000003012221222120300000",
    "000033000000000000330000",
    "003300333333333333003300",
    "030022123111111321220030",
    "300211222230032222112003",
    "300222121130032221222003",
    "300022112231132222220003",
    "033000000000000000000330",
    "033333333333333333333330",
    "031112111121121111211130",
    "003112111121121111211300",
    "000333333333333333333000",
  },
  {
    "000000000001100000000000",
    "000000000001110000000000",
    "000000003310133300000000",
    "000000330001100033000000",
    "000003022212221220300000",
    "000033000000000000330000",
    "003300333333333333003300",
    "030022223111111322220030",
    "300222122230032221112003",
    "300222221130031121122003",
    "300022222231132222220003",
    "033000000000000000000330",
    "033333333333333333333330",
    "031112111121121111211130",
    "003112111121121111211300",
    "000333333333333333333000",
  },
  {
    "000000000101000000000000",
    "000000000001100000000000",
    "000000003331131300000000",
    "000000330001100033000000",
    "000003022122212220300000",
    "000033000000000000330000",
    "003300333333333333003300",
    "030022123111111321220030",
    "300222222230032222222003",
    "300221122230031121122003",
    "300022222231132211220003",
    "033000000000000000000330",
    "033333333333333333333330",
    "031112111121121111211130",
    "003112111121121111211300",
    "000333333333333333333000",
  },
}

-- The frame the engine's tile timer `t` (0-7) shows: 1-based.
function TownArt.frame(t)
  return t % #TownArt.KANTO_FOUNTAIN + 1
end

return TownArt
