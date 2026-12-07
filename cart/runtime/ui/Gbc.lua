-- A small Game Boy Color screen for the cart's own screens.
--
-- Polished's summary screen is not drawn the way the engine's screens are:
-- it is a tilemap and an attribute map, a window whose rows are shown and
-- hidden line by line from an HBlank table (summary_screen.asm,
-- .PinkInterrupts and friends), a background nudged 4 pixels down at line
-- 127, and sprites over all of it.  Transcribing that into engine helpers
-- would mean placing every row by eye; this module keeps the ASM's own
-- model instead, so a page is the same `ld [hl], a` the ROM does:
--
--   screen.bg      the 32x32 background map: tile ids and attribute bytes
--   screen.win     the window map, same shape
--   screen.oam     sprites: { y, x, tile, attr } in OAM coordinates
--   screen.bgPals  eight BG palettes, screen.obPals eight OBJ palettes,
--                  four { r, g, b } colours each (0-255)
--   screen.vram    [bank][tile id] = { source, index }: which tile of which
--                  sheet sits at that BG tile id
--   screen.ovram   the same for OBJ tile ids.  On the CGB, OBJ ids 0-127 are
--                  vTiles0 and BG ids 0-127 are vTiles2, while ids 128-255
--                  are vTiles1 for both, so an OBJ id of 128 or more falls
--                  back to the BG table
--
-- Attribute bytes are the CGB's: bits 0-2 the palette, bit 3 the VRAM bank,
-- bit 5 X flip, bit 6 Y flip.
--
-- Everything up to `render` is plain Lua and is tested without LOVE.
local Gbc = {}
local here = ((...) or "cart.runtime.ui.Gbc"):match("^(.-)[^%.]+$")
Gbc.__index = Gbc

Gbc.WIDTH, Gbc.HEIGHT = 160, 144
Gbc.MAP = 32
Gbc.PAL_MASK, Gbc.BANK, Gbc.XFLIP, Gbc.YFLIP = 0x07, 0x08, 0x20, 0x40
Gbc.SPACE = 0x7f

local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }

local function grid(fill)
  local out = {}
  for y = 0, Gbc.MAP - 1 do
    local row = {}
    for x = 0, Gbc.MAP - 1 do row[x] = fill end
    out[y] = row
  end
  return out
end

function Gbc.new()
  local self = setmetatable({}, Gbc)
  return self:reset()
end

-- Back to a blank screen.  The tile sheets and canvases are kept, so a
-- screen that redraws on every change reloads nothing.
function Gbc:reset()
  self.bg = { t = grid(Gbc.SPACE), a = grid(0) }
  self.win = { t = grid(Gbc.SPACE), a = grid(0) }
  self.oam = {}
  self.bgPals, self.obPals = {}, {}
  for i = 0, 7 do
    self.bgPals[i] = { WHITE, WHITE, BLACK, BLACK }
    self.obPals[i] = { WHITE, WHITE, BLACK, BLACK }
  end
  self.vram = { [0] = {}, [1] = {} }
  self.ovram = { [0] = {}, [1] = {} }
  -- The window's place on screen (hWX - 7, hWY) and the HBlank table:
  -- { line, "show" | "hide" | "scroll" }, in the order the ROM runs it.
  self.wx, self.wy = 0, 0
  -- hSCX/hSCY at the top of the frame; "scx"/"scy" entries in the HBlank
  -- table change them from a line on (the Pokedex's list, lcd.asm).
  self.scx, self.scy = 0, 0
  self.windowOn = true
  self.interrupts = {}
  -- BG rows whose tile ids below 128 read vTiles0 (LCDC's $8000 block, the
  -- OBJ table) instead of vTiles2: the Pokedex's area map switches the
  -- block for the lines that show only those rows (area.asm,
  -- PHB_AreaSwitchTileMode).
  self.objRows = nil
  self.lineCache = nil
  return self
end

-- ------------------------------------------------------------ the maps

function Gbc:layer(name)
  return self[name] or error("no layer " .. tostring(name))
end

function Gbc:put(layer, x, y, tile)
  local l = self:layer(layer)
  if x < 0 or y < 0 or x >= Gbc.MAP or y >= Gbc.MAP then return end
  l.t[y][x] = tile
end

function Gbc:attr(layer, x, y, value)
  local l = self:layer(layer)
  if x < 0 or y < 0 or x >= Gbc.MAP or y >= Gbc.MAP then return end
  l.a[y][x] = value
end

function Gbc:tile(layer, x, y)
  local l = self:layer(layer)
  return l.t[y] and l.t[y][x], l.a[y] and l.a[y][x]
end

-- FillBoxWithByte on the tilemap or the attribute map: `h` rows of `w`.
function Gbc:fill(layer, x, y, w, h, tile)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do self:put(layer, x + dx, y + dy, tile) end
  end
end

function Gbc:fillAttr(layer, x, y, w, h, value)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do self:attr(layer, x + dx, y + dy, value) end
  end
end

-- ClearBox: spaces, attributes left alone.
function Gbc:clearBox(layer, x, y, w, h)
  self:fill(layer, x, y, w, h, Gbc.SPACE)
end

-- ------------------------------------------------------------ text

-- The cache's font.lua charmap, matched longest first like the engine's.
function Gbc.encoder(charmap)
  local bySeq, longest = {}, 1
  for _, entry in ipairs(charmap or {}) do
    if entry.seq and entry.code and bySeq[entry.seq] == nil then
      bySeq[entry.seq] = entry.code
      longest = math.max(longest, #entry.seq)
    end
  end
  if bySeq[" "] == nil then bySeq[" "] = Gbc.SPACE end
  return function(text)
    local out, i = {}, 1
    while i <= #text do
      local code, len
      for n = math.min(longest, #text - i + 1), 1, -1 do
        local c = bySeq[text:sub(i, i + n - 1)]
        if c then code, len = c, n break end
      end
      if not code then
        -- A byte the charmap does not have (or the middle of one it splits):
        -- a blank, so the columns after it still line up.
        local b = text:byte(i)
        len = (b >= 0xf0 and 4) or (b >= 0xe0 and 3) or (b >= 0xc0 and 2) or 1
        code = Gbc.SPACE
      end
      out[#out + 1] = code
      i = i + len
    end
    return out
  end
end

function Gbc:setCharmap(charmap)
  if self.charmap == charmap and self.encoder then return end
  self.charmap = charmap
  self.encoder = Gbc.encoder(charmap)
end

-- PlaceString on one row.  "\n" goes down `lineStep` rows (2 by default, 1
-- with NO_LINE_SPACING_F) back at the starting column.  Returns the column
-- after the last character.
function Gbc:print(layer, x, y, text, lineStep)
  local encode = self.encoder or Gbc.encoder({})
  local cx = x
  for line in (tostring(text) .. "\n"):gmatch("(.-)\n") do
    cx = x
    for _, code in ipairs(encode(line)) do
      self:put(layer, cx, y, code)
      cx = cx + 1
    end
    y = y + (lineStep or 2)
  end
  return cx
end

-- PrintNum: `digits` columns, right-aligned with spaces (or zeros), or
-- left-aligned.
function Gbc:printNum(layer, x, y, value, digits, flags)
  flags = flags or {}
  value = math.floor(tonumber(value) or 0)
  local s = tostring(value)
  if #s > digits then s = s:sub(-digits) end
  if flags.leadingZeros then
    s = string.rep("0", digits - #s) .. s
  elseif not flags.left then
    s = string.rep(" ", digits - #s) .. s
  end
  return self:print(layer, x, y, s)
end

-- ------------------------------------------------------------ sprites

function Gbc:sprite(slot, y, x, tile, attr)
  self.oam[slot] = { y = y, x = x, tile = tile, attr = attr or 0 }
end

function Gbc:clearSprites(from, to)
  for i = from or 0, to or 39 do self.oam[i] = nil end
end

-- ------------------------------------------------------------ VRAM

-- Points `count` BG tile ids from `first` at consecutive tiles of `source`.
function Gbc:load(bank, first, source, index, count)
  for i = 0, (count or 1) - 1 do
    self.vram[bank][first + i] = { source = source, index = (index or 0) + i }
  end
end

-- The same for OBJ tile ids.
function Gbc:loadObj(bank, first, source, index, count)
  for i = 0, (count or 1) - 1 do
    self.ovram[bank][first + i] = { source = source, index = (index or 0) + i }
  end
end

-- The tile behind an id: `obj` for a sprite's.
function Gbc:slot(bank, tile, obj)
  if obj then
    local s = self.ovram[bank][tile]
    if s or tile < 128 then return s end
  end
  return self.vram[bank][tile]
end

-- ------------------------------------------------------------ the window

-- Which window line each screen line shows (nil: the background), from the
-- HBlank table.  The window's own line counter only moves on lines it is
-- drawn on, which is how the summary spaces its rows unevenly.
--
-- Timing, measured on the ROM (PyBoy, a tile per window row whose pixels
-- spell its line number): an entry at line N takes effect from line N + 1,
-- for "show", "hide" and "scroll" alike, and the window is on at the top of
-- every frame (the VBlank handler puts hWX back in rWX), so the blue page
-- shows window lines 0-15 on screen lines 16-31, 16-23 on 36-43, and so on.
Gbc.EVENT_DELAY = 1

function Gbc:windowLines()
  local events = {}
  for _, e in ipairs(self.interrupts) do events[e[1] + Gbc.EVENT_DELAY] = e[2] end
  local shown, on, counter = {}, self.windowOn, 0
  for y = 0, Gbc.HEIGHT - 1 do
    local e = events[y]
    if e == "show" then on = true elseif e == "hide" then on = false end
    if on and y >= self.wy then
      shown[y] = counter
      counter = counter + 1
    end
  end
  return shown
end

-- The background line each screen line shows: SCY plus every "scroll"
-- (LCDSummaryScreenScrollBackground adds 4) above it.
function Gbc:backgroundLines(scy)
  local events, sets = {}, {}
  for _, e in ipairs(self.interrupts) do
    local at = e[1] + Gbc.EVENT_DELAY
    if e[2] == "scroll" then
      events[at] = (events[at] or 0) + 4
    elseif e[2] == "scy" then
      sets[at] = e[3]
    end
  end
  local out, offset = {}, scy or self.scy or 0
  for y = 0, Gbc.HEIGHT - 1 do
    if sets[y] then offset = sets[y] end
    offset = offset + (events[y] or 0)
    out[y] = y + offset
  end
  return out
end

-- SCX on each screen line: hSCX, then every "scx" entry above it.
function Gbc:backgroundColumns()
  local sets = {}
  for _, e in ipairs(self.interrupts) do
    if e[2] == "scx" then sets[e[1] + Gbc.EVENT_DELAY] = e[3] end
  end
  local out, scx = {}, self.scx or 0
  for y = 0, Gbc.HEIGHT - 1 do
    if sets[y] then scx = sets[y] end
    out[y] = scx
  end
  return out
end

-- ------------------------------------------------------------ drawing (LOVE)

-- A source is a tile sheet: { image = path, perRow = n }.  Each is loaded
-- twice: opaque, and with colour 0 cleared for sprites.  Sheets come as the
-- cache writes them: grayscale (255, 170, 85, 0 for colours 0-3), or a
-- 1bpp font with a clear ground and black ink.
-- `opts.whiteCorners`: WhiteOutDecompressedItemIconCorners, the four corner
-- pixels of a 24x24 item icon cleared to colour 0.
-- The "frame" sheet (Polished's frame tiles, by the FRAME option) is the
-- card's outline on FRAME "Gleaming" (ui/BoxCard.lua).
function Gbc:addSource(name, path, perRow, assetPath, opts)
  self.sources = self.sources or {}
  if name == "frame" then
    local BoxCard = require(here .. "BoxCard")
    if BoxCard.on() then
      path, perRow, assetPath = "BoxCard", 8, function() return BoxCard.frameImage() end
    end
  end
  self.sources[name] = { path = path, perRow = perRow, assetPath = assetPath,
    whiteCorners = opts and opts.whiteCorners }
end

local function loadSource(src)
  if src.loaded ~= nil then return src.loaded end
  src.loaded = false
  local ok, err = pcall(function()
    local data = love.image.newImageData(src.assetPath(src.path))
    data:mapPixel(function(_, _, r, g, b, a)
      if a < 0.5 then return 1, 1, 1, 1 end
      return r, g, b, 1
    end)
    if src.whiteCorners then
      local w, h = data:getDimensions()
      for _, p in ipairs({ { 0, 0 }, { w - 1, 0 }, { 0, h - 1 }, { w - 1, h - 1 } }) do
        data:setPixel(p[1], p[2], 1, 1, 1, 1)
      end
    end
    local keyed = data:clone()
    keyed:mapPixel(function(_, _, r, g, b, a)
      if r > 0.99 then return 1, 1, 1, 0 end
      return r, g, b, a
    end)
    src.opaque = love.graphics.newImage(data)
    src.keyed = love.graphics.newImage(keyed)
    src.opaque:setFilter("nearest", "nearest")
    src.keyed:setFilter("nearest", "nearest")
    src.w, src.h = data:getDimensions()
    src.quads = {}
    src.loaded = true
  end)
  if not ok then src.error = err end
  return src.loaded
end

local function quadOf(src, index)
  local q = src.quads[index]
  if not q then
    local perRow = src.perRow or math.floor(src.w / 8)
    q = love.graphics.newQuad((index % perRow) * 8, math.floor(index / perRow) * 8, 8, 8, src.w, src.h)
    src.quads[index] = q
  end
  return q
end

local GbcPalette
local function withPalette(colors, body)
  GbcPalette = GbcPalette or require("src.render.GbcPalette")
  love.graphics.setColor(1, 1, 1, 1)
  if GbcPalette.available() then
    local previous = love.graphics.getShader()
    GbcPalette.use(colors)
    body()
    love.graphics.setShader(previous)
  else
    body()
  end
end

-- One 8x8 tile at pixel (px, py), with its attribute byte and palette set.
function Gbc:drawTile(tile, attr, px, py, pals, keyed, objBlock)
  local bank = (attr % 16 >= 8) and 1 or 0
  local slot = self:slot(bank, tile, keyed or objBlock)
  local colors = pals[attr % 8]
  if not slot then
    if keyed then return end
    -- An empty slot is colour 0.
    local c = colors[1]
    love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
    love.graphics.rectangle("fill", px, py, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    return
  end
  local src = self.sources and self.sources[slot.source]
  if not (src and loadSource(src)) then return end
  local xflip = math.floor(attr / 32) % 2 == 1
  local yflip = math.floor(attr / 64) % 2 == 1
  local sx, sy = xflip and -1 or 1, yflip and -1 or 1
  local image = keyed and src.keyed or src.opaque
  withPalette(colors, function()
    love.graphics.draw(image, quadOf(src, slot.index), px + (xflip and 8 or 0), py + (yflip and 8 or 0), 0, sx, sy)
  end)
end

local function mapCanvas(self, layer, w, h)
  local key = layer .. "Canvas"
  local canvas = self[key]
  if not canvas then
    canvas = love.graphics.newCanvas(w * 8, h * 8)
    canvas:setFilter("nearest", "nearest")
    self[key] = canvas
  end
  love.graphics.push("all")
  love.graphics.setCanvas(canvas)
  love.graphics.origin()
  -- A screen may refresh from inside its draw, under the panel's scissor
  -- (screen coordinates): without this the canvas kept only what fell
  -- inside it.
  love.graphics.setScissor()
  love.graphics.clear(1, 1, 1, 1)
  local l = self:layer(layer)
  local objRows = layer == "bg" and self.objRows or {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      self:drawTile(l.t[y][x], l.a[y][x], x * 8, y * 8, self.bgPals, false, objRows[y])
    end
  end
  love.graphics.pop()
  return canvas
end

-- Redraws the two maps into their canvases.  Call after a change; `render`
-- reuses them every frame.
function Gbc:refresh(bgRows, winRows, bgCols)
  self.bgCanvas = mapCanvas(self, "bg", bgCols or 20, bgRows or 19)
  self.winCanvas = mapCanvas(self, "win", 12, winRows or 10)
  self.lineCache = nil
end

local function runs(map, columns)
  -- Consecutive screen lines whose source lines are consecutive (and whose
  -- SCX is the same), as one draw.
  local out, start, prev = {}, nil, nil
  local function sx(y) return columns and columns[y] or 0 end
  for y = 0, Gbc.HEIGHT do
    local v = map[y]
    if v ~= nil and start ~= nil and prev ~= nil and v == prev + 1 and sx(y) == sx(start) then
      prev = v
    else
      if start then out[#out + 1] = { y = start, src = map[start], h = y - start, scx = sx(start) } end
      if v ~= nil then start, prev = y, v else start, prev = nil, nil end
    end
  end
  return out
end

-- Composites background, window and the given sprites into the current
-- target at (0, 0), in the current transform.  `between` is drawn after the
-- maps and before the sprites (the summary's pic is background tiles).
function Gbc:render(between)
  local G = love.graphics
  if not (self.bgCanvas and self.winCanvas) then self:refresh() end
  if not self.lineCache then
    local bw, bh = self.bgCanvas:getDimensions()
    local ww, wh = self.winCanvas:getDimensions()
    local cache = { bg = runs(self:backgroundLines(), self:backgroundColumns()), win = runs(self:windowLines()) }
    for _, r in ipairs(cache.bg) do r.quad = G.newQuad(r.scx, r.src, Gbc.WIDTH, r.h, bw, bh) end
    local w = math.min(ww, Gbc.WIDTH - self.wx)
    for _, r in ipairs(cache.win) do
      if w > 0 then r.quad = G.newQuad(0, r.src, w, r.h, ww, wh) end
    end
    self.lineCache = cache
  end
  G.setColor(1, 1, 1, 1)
  for _, r in ipairs(self.lineCache.bg) do G.draw(self.bgCanvas, r.quad, 0, r.y) end
  for _, r in ipairs(self.lineCache.win) do
    if r.quad then G.draw(self.winCanvas, r.quad, self.wx, r.y) end
  end
  if between then between() end
  -- Lower OAM slots win: draw from the last.  `lastSlot` is past 39 for a
  -- screen of 8x16 sprites split in two (ui/TypeChart.lua).
  for slot = self.lastSlot or 39, 0, -1 do
    local s = self.oam[slot]
    if s and s.y > 0 and s.y < 160 and s.x > 0 and s.x < 168 then
      self:drawTile(s.tile, s.attr, s.x - 8, s.y - 16, self.obPals, true)
    end
  end
  G.setColor(1, 1, 1, 1)
end

return Gbc
