-- The cable car ride of Polished 3.3.0 (engine/events/cable_car.asm).  A
-- mixin, like World.lua: Extractor.lua copies these methods onto itself.
--
-- cable_car.lua:
--   image      the 100 tiles of CableCarAssets, 16 a row, in the ROM's order
--   tiles      the first tile of each part in that sheet (0-based)
--   tilemap    32x18 tiles of the landscape, row by row, as sheet tiles
--   attrs      their attributes (palette 0-7, $20 X flip, $40 Y flip)
--   palettes   CableCarPalettes by period: eight BG palettes, then the
--              handle's, the car's, the car's white, the clouds' and the
--              sun and moon's
local ImageWriter = require("src.import.ImageWriter")
local CableCar = {}

local TILES = 100
local MAP_W, MAP_H = 32, 18
local BASE_TILE = 0x9c -- the VRAM tile of the sheet's first
local PALETTES = 13
local SHEET_W, SHEET_H = 16, 7

-- The parts, in tiles (the `rw` and `rb` list after CableCarPalettes).
local PARTS = {
  sunMoon = 0, cumulus = 6, window = 18, car = 20, handle = 34, cable = 38, landscape = 40, cliff = 82,
}

local function slice(bytes, from, count)
  local out = {}
  for i = 1, count do out[i] = bytes[from + i] or 0 end
  return out
end

function CableCar:extractCableCar()
  self:beginStage("Cable car")
  local assets = self:symbol("CableCarAssets")
  local raw = self:lzAt(assets.bank, assets.address)
  local map = TILES * 16
  local tilemap = slice(raw, map, MAP_W * MAP_H)
  -- The map's tiles are VRAM numbers; a blank ROM has none.
  for i, tile in ipairs(tilemap) do tilemap[i] = math.max(0, tile - BASE_TILE) end
  local relative = "gfx/cable_car/tiles.png"
  local sheet = slice(raw, 0, SHEET_W * SHEET_H * 16)
  for i = TILES * 16 + 1, #sheet do sheet[i] = 0 end
  self:save(ImageWriter.decode2bpp(sheet, SHEET_W * 8, SHEET_H * 8, true), relative)
  local palettes = self:symbol("CableCarPalettes")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:CableCarAssets, CableCarPalettes",
    image = "assets/generated/" .. relative,
    tiles = PARTS,
    width = MAP_W, height = MAP_H,
    tilemap = tilemap,
    attrs = slice(raw, map + MAP_W * MAP_H, MAP_W * MAP_H),
    palettes = self:palettesByTime(palettes.bank, palettes.address, PALETTES),
  }
  self:write("cable_car", out)
  return out
end

return CableCar
