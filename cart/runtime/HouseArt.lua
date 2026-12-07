-- The house's pieces the cart draws itself (docs/dev/house-life-plan.md,
-- PR 6): the trophy case and the champion's photo, in the look gpicart
-- approved on the mock (2026-11-26).  Tilesets.lua builds their tiles into
-- TILESET_JOHTO_HOUSE ($c4-$c6) with these pixels.
--
-- A tile keeps the Game Boy Color's rule: four shades of one palette
-- ("0" the lightest to "3" the darkest).  The room's palettes, 0-based:
-- 0 grey, 1 red, 2 green, 3 blue, 4 yellow, 5 brown (the walls and the
-- floor).
--
--   CASE   16 by 32: a glass case of four shelves, its dark frame and white
--          glass the same in every palette, so each shelf (a tile row) has
--          its own: gold cups, a Poke Ball, silver cups, crystal cups.
--   FOUNTAIN  32 by 32, the garden pen's PEN III fountain (gpicart
--          2026-11-27, outdoors: Tilesets.lua draws it over the yard's
--          blocks): a round stone basin drawn as the Game Boy draws things,
--          its top an ellipse and its front face under it, the upper bowl
--          and its jet in the middle, on a square of paving.  In the water's
--          palette (attribute 3: the outdoor tilesets' fourth, 0-based as
--          above), so the stone is its white and pale blue.
--   PHOTO  32 by 16 on the wall's row: a gold frame round the team's
--          silhouettes, all in the wall's brown; "." keeps the wall.
--
-- Pure.
local HouseArt = {}

HouseArt.PALETTE = { grey = 0, red = 1, green = 2, blue = 3, yellow = 4, brown = 5 }

HouseArt.CASE = {
  "3333333333333333",
  "3222222222222223",
  "3300000000000033",
  "3301010001110033",
  "3301110000100033",
  "3300100000100033",
  "3301110001110033",
  "3333333333333333",
  "3300000000000033",
  "3300222000110033",
  "3302222201211033",
  "3300000001110033",
  "3300333000100033",
  "3300000001110033",
  "3333333333333333",
  "3300000000000033",
  "3300000000000033",
  "3301010001110033",
  "3301110001210033",
  "3300100001110033",
  "3301110000100033",
  "3300000001110033",
  "3333333333333333",
  "3300000000000033",
  "3300000000000033",
  "3301210000110033",
  "3300100001221033",
  "3300100000110033",
  "3301110000100033",
  "3333333333333333",
  "3311111111111133",
  "3333333333333333",
}
-- The palette of each tile row of the case, top to bottom.
HouseArt.CASE_PALETTES = { "yellow", "red", "grey", "blue" }

HouseArt.PHOTO = {
  "................................",
  "22222222222222222222222222222222",
  "21111111111111111111111111111112",
  "21000000000000000000000000000012",
  "21003000300000000003300003030012",
  "21003303300003330033330003330012",
  "21003333300033333003300003330012",
  "21000333000003330033330033333012",
  "21003333300033333033330333333012",
  "21003303300333333303300333330012",
  "21003000300330003303030003000312",
  "21111111111111111111111111111112",
  "22222222222222222222222222222222",
  "................................",
  "................................",
  "................................",
}
HouseArt.PHOTO_PALETTE = "brown"

-- Their shapes in 3D: "model", the cart's props (voxel/props.lua, by the
-- tiles' names "case:<row>:<col>", "photo:<row>:<col>"): the photo on the
-- wall's front only, as the other pictures; the case a glass box standing
-- on its front cell, as tall as it is drawn (gpicart, 2026-11-26: as a
-- bookcase it lay two cells deep).
HouseArt.FOUNTAIN = {
  "11111111111111100111111111111111",
  "10000000000333100133300000000001",
  "10000000333000000000033300000001",
  "10000033000000000000000033000001",
  "10000300000202100120200000300001",
  "10003000222222100122222200030001",
  "10030002222023100132022220003001",
  "10300022222300000000322222000301",
  "10300222223001100110032222200301",
  "13000222230011111111003222200031",
  "13000220223001111110032202200031",
  "13000222221300011000312222200031",
  "13000222201113333331110222200031",
  "13000222223311111111332222200031",
  "13300222222233333333222222200331",
  "13300011222222222222222211000331",
  "13030002222222222222222220003031",
  "13103000222222222222222200030131",
  "13100300000222222222200000300131",
  "13111033000000000000000033011131",
  "13111100333000000000033300111131",
  "10121121000333333333300021111101",
  "10321121111000000000011121121301",
  "10031121111121111121111121123001",
  "10003311111121111121111111330001",
  "10000031121121111121121113000001",
  "10000003331111121111123330000001",
  "10000000003333333333330000000001",
  "10000000000000000000000000000001",
  "10000000000000000000000000000001",
  "10000000000000000000000000000001",
  "11111111111111111111111111111111",
}
HouseArt.FOUNTAIN_PALETTE = 3

HouseArt.VOXEL = { photo = "model", case = "model", fountain = "model" }

-- The 8 by 8 tile at column `tx`, row `ty` (0-based) of `art`: 8 strings.
function HouseArt.tile(art, tx, ty)
  local out = {}
  for r = 1, 8 do
    local line = art[ty * 8 + r] or ""
    out[r] = line:sub(tx * 8 + 1, tx * 8 + 8)
  end
  return out
end

-- The shade (0-3) a character stands for, nil for "." (the base shows).
function HouseArt.shade(ch)
  local n = tonumber(ch)
  if n and n >= 0 and n <= 3 then return n end
  return nil
end

return HouseArt
