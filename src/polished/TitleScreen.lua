-- Polished Crystal 3.3.0's title screen and copyright card, painted from
-- their decompressed tiles.  Movie.lua's extractTitle calls it after the
-- engine's CrystalMovie, whose layout is Crystal's; the files and the keys
-- are the same, so what draws the title does not change.
--
-- engine/movie/title.asm, checked against polishedcrystal v3.3.0:
--   * The logo is 18x7 tiles at hlcoord 1, 3, on palettes 2 (four rows) and
--     3 (three), with POLISHED CRYSTAL (row 9, columns 5-15) on 1.
--   * The copyright line is its own graphic, a full row on the window, pal 7.
--   * Suicune and the Unowns are one 18x7 picture at hlcoord 1, 11 with four
--     frames, each a tilemap over two banks' worth of tiles.  Suicune's own
--     8x6 box is on palette 4, the rest on 0.
--   * The gem's 8x16 sprites use four palettes, and six more lie under it.
--   * hSCY is 8, so background row r is on screen line (r - 1) * 8.

local ImageWriter = require("src.import.ImageWriter")

local TitleScreen = {}

local TILE_BYTES = 16
local TILE = 8
local SCREEN_W, SCREEN_H = 160, 144
local SCROLL_Y = 8

local LOGO = { col = 1, row = 3, width = 18, height = 7 }
local LOGO_BAND = { y = LOGO.row * TILE - SCROLL_Y, height = LOGO.height * TILE }
local WORDMARK = { first = 5, last = 15, row = 9 }
local WINDOW_Y = 136
local SUICUNE = { col = 1, row = 11, width = 18, height = 7, frames = 4 }
local SUICUNE_BOX = { left = 5, right = 12, top = 1 }   -- hlbgcoord 6, 12, 8x6
local BANK_TILES = 128
local GEM = { columns = 6, strips = 5 }

-- InitializeCrystalSprites: the palette of each sprite that is not on 1.
local GEM_PALETTES = { [0] = 0, [1] = 0, [2] = 0, [6] = 0, [7] = 2, [8] = 3,
  [19] = 2, [20] = 2, [21] = 0, [24] = 0, [25] = 0, [26] = 0 }
-- .OverlappingSprites, from the gem's own corner: x, y, tile, palette.
local GEM_UNDER = {
  { 0, 16, 0x3c, 1 }, { 8, 16, 0x3e, 4 }, { 0, 64, 0x40, 1 },
  { 8, 63, 0x42, 1 }, { 16, 64, 0x44, 1 }, { 32, 48, 0x46, 0 },
}

-- A picture in colour and in the four greys, drawn together.
local function canvas(width, height)
  return { color = ImageWriter.blank(width, height, 0, 0, 0, 0),
    gray = ImageWriter.blank(width, height, 0, 0, 0, 0) }
end

local function pixelShade(raw, first, x, y)
  local low, high = raw[first + y * 2 + 1], raw[first + y * 2 + 2]
  local divisor = 2 ^ (7 - x)
  return math.floor(high / divisor) % 2 * 2 + math.floor(low / divisor) % 2
end

-- Tile `id` of `raw` at (tx, ty); colour 0 stays clear.
local function drawTile(target, raw, id, tx, ty, palette)
  local first = id * TILE_BYTES
  if not raw[first + TILE_BYTES] then return end
  for y = 0, 7 do
    for x = 0, 7 do
      local shade = pixelShade(raw, first, x, y)
      if shade ~= 0 then
        local c, g = palette[shade + 1], ImageWriter.SHADES[shade + 1]
        target.color:setPixel(tx + x, ty + y, c[1] / 255, c[2] / 255, c[3] / 255, 1)
        if target.gray then target.gray:setPixel(tx + x, ty + y, g[1], g[2], g[3], 1) end
      end
    end
  end
end

-- ---------------------------------------------------------------- the screen

local function logoPalette(col, row)
  if row == WORDMARK.row and col >= WORDMARK.first and col <= WORDMARK.last then return 1 end
  return row <= 6 and 2 or 3
end

local function paintScreen(self, bg)
  local screen = canvas(SCREEN_W, SCREEN_H)
  local logo = self:decompressLz3Symbol("TitleLogoGFX")
  for index = 0, LOGO.width * LOGO.height - 1 do
    local col = LOGO.col + index % LOGO.width
    local row = LOGO.row + math.floor(index / LOGO.width)
    drawTile(screen, logo, index, col * TILE, row * TILE - SCROLL_Y, bg[logoPalette(col, row) + 1])
  end
  local line = self:decompressLz3Symbol("TitleVersionGFX")
  for col = 0, SCREEN_W / TILE - 1 do
    drawTile(screen, line, col, col * TILE, WINDOW_Y, bg[8])
  end
  return screen
end

local function crop(image, x, y, width, height)
  local out = ImageWriter.blank(width, height, 0, 0, 0, 0)
  ImageWriter.blit(out, image, 0, 0, x, y, width, height)
  return out
end

local function saveScreen(self, bg)
  local screen = paintScreen(self, bg)
  self:save(screen.color, "title/crystal_screen.png")
  self:save(screen.gray, "title/crystal_screen_gray.png")
  self:save(crop(screen.color, 0, LOGO_BAND.y, SCREEN_W, LOGO_BAND.height),
    "title/crystal_logo.png")
  self:save(crop(screen.color, WORDMARK.first * TILE, WORDMARK.row * TILE - SCROLL_Y,
    (WORDMARK.last - WORDMARK.first + 1) * TILE, TILE), "title/crystal_wordmark.png")
end

-- ---------------------------------------------------------------- Suicune

-- Tile ids $00-$7f are the first graphic (vTiles2) and $80-$ff the second.
local function suicuneTiles(self)
  local tiles = self:decompressLz3Symbol("TitleSuicuneUnownsGFX0")
  for i, byte in ipairs(self:decompressLz3Symbol("TitleSuicuneUnownsGFX1")) do
    tiles[BANK_TILES * TILE_BYTES + i] = byte
  end
  return tiles
end

local function suicunePalette(col, row)
  local inside = col >= SUICUNE_BOX.left and col <= SUICUNE_BOX.right and row >= SUICUNE_BOX.top
  return inside and 4 or 0
end

local function paintSuicune(tiles, map, bg)
  local frame = canvas(SUICUNE.width * TILE, SUICUNE.height * TILE)
  for index, id in ipairs(map) do
    local col = (index - 1) % SUICUNE.width
    local row = math.floor((index - 1) / SUICUNE.width)
    drawTile(frame, tiles, id, col * TILE, row * TILE, bg[suicunePalette(col, row) + 1])
  end
  return frame
end

local function saveSuicune(self, bg)
  local tiles, at = suicuneTiles(self), self:symbol("SuicuneUnownsTilemaps")
  local size = SUICUNE.width * SUICUNE.height
  for index = 1, SUICUNE.frames do
    local map = self.rom:bytes(at.bank, at.address + (index - 1) * size, size)
    local frame = paintSuicune(tiles, map, bg)
    self:save(frame.color, ("title/crystal_suicune_%d.png"):format(index))
    self:save(frame.gray, ("title/crystal_suicune_%d_gray.png"):format(index))
    if index == 1 then self:save(frame.color, "title/crystal_suicune.png") end
  end
end

-- ---------------------------------------------------------------- the gem

local function saveGem(self, obj)
  local tiles = self:decompressLz3Symbol("TitleCrystalGFX")
  local gem = canvas(GEM.columns * TILE, GEM.strips * 2 * TILE)
  local function sprite(x, y, tile, palette)
    drawTile(gem, tiles, tile, x, y, obj[palette + 1])
    drawTile(gem, tiles, tile + 1, x, y + TILE, obj[palette + 1])
  end
  -- The first sprite in OAM is on top.
  for i = #GEM_UNDER, 1, -1 do sprite(unpack(GEM_UNDER[i])) end
  for index = 0, GEM.columns * GEM.strips - 1 do
    sprite(index % GEM.columns * TILE, math.floor(index / GEM.columns) * 2 * TILE,
      index * 2, GEM_PALETTES[index] or 1)
  end
  self:save(gem.color, "title/crystal_gem.png")
  self:save(gem.gray, "title/crystal_gem_gray.png")
end

-- Repaints the title's pictures and points `data` (CrystalMovie's) at them.
function TitleScreen.write(self, data)
  if love and love.image then
    saveScreen(self, data.palettes.bg)
    saveSuicune(self, data.palettes.bg)
    saveGem(self, data.palettes.obj)
  end
  data.suicuneX = SUICUNE.col * TILE
  data.suicuneY = SUICUNE.row * TILE - SCROLL_Y
  data.source = "ROM:TitleLogoGFX + TitleVersionGFX + TitleSuicuneUnownsGFX0/1"
    .. " + SuicuneUnownsTilemaps + TitleCrystalGFX + TitleScreenPalettes + CopyrightGFX"
end

-- ---------------------------------------------------------------- copyright

TitleScreen.COPYRIGHT_TILES = 30     -- $60-$7d

-- data/copyright.asm at hlcoord 2, 7; its `<NEXT>` goes down two rows.
local COPYRIGHT_LINES = {
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x6b, 0x6c },
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x6d, 0x6e, 0x6f, 0x70, 0x71, 0x72, 0x73, 0x74, 0x75 },
  { 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x7b, 0x7c, 0x7d,
    0x74, 0x75 },
}
-- PREDEFPAL_GAMEFREAK_LOGO_BG (engine/menus/intro_menu.asm Copyright).
local COPYRIGHT_BG = { { 0, 0, 0 }, { 66, 90, 90 }, { 173, 173, 173 }, { 255, 255, 255 } }

function TitleScreen.copyrightCard(raw)
  local card = { color = ImageWriter.blank(SCREEN_W, SCREEN_H, 0, 0, 0, 1) }
  for line, ids in ipairs(COPYRIGHT_LINES) do
    for column, id in ipairs(ids) do
      drawTile(card, raw, id - 0x60, (1 + column) * TILE, (5 + line * 2) * TILE, COPYRIGHT_BG)
    end
  end
  return card.color
end

return TitleScreen
