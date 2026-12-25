-- The cable car's ride (Special_CableCar): draws what CableCarRide.lua moves.
--
-- The landscape is one map of 256x144 that repeats, cut into bands that run
-- at their own speed; the cliff goes over it, the car over both.  The Game
-- Boy shows 160 pixels of it.  A wider window shows more landscape, more
-- cable and more cliff to both sides instead of a frame.
--
-- The art and the colours are the ROM's (cable_car.lua, CableCar.lua of the
-- importer), with one set of colours per period of the day.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.CableCarScene"):gsub("ui%.CableCarScene$", "")
local Chrome = require("src.ui.gen2.Chrome")
local GbcPalette = require("src.render.GbcPalette")
local Assets = require("src.render.Assets")
local Palettes = require("src.world.gen2.Palettes")
local Ride = require(ROOT .. "CableCarRide")
local Players = require(ROOT .. "Players")

local CableCarScene = {}
CableCarScene.__index = CableCarScene
CableCarScene.isOpaque = true

local W, H = 160, Ride.HEIGHT
local TILE, SHEET_COLS = 8, 16
local CLIFF_PALETTE = 8 -- the rock's
local CLIFF_WIDTH = 768 -- the cliff's rows repeat to here: wider than any window
local HANDLE, CAR, CAR_WHITE, CLOUD, SUN = 9, 10, 11, 12, 13 -- palettes

-- The car's 8x16 pieces, from its hanging point: { x, y, part, tile, palette,
-- flip }, back to front (CableCarOAMData, wCableCarSceneObjPosOffsets).  The
-- right half is the left one mirrored.
local BODY = {
  { -20, 8, "car", 0, CAR }, { -20, 24, "car", 2, CAR },
  { -12, 0, "car", 4, CAR }, { -12, 16, "car", 6, CAR_WHITE }, { -12, 32, "car", 8, CAR },
  { -4, 15, "car", 10, CAR_WHITE }, { -4, 31, "car", 12, CAR },
  { 4, 0, "car", 4, CAR, true }, { 4, 16, "car", 6, CAR_WHITE, true }, { 4, 32, "car", 8, CAR, true },
  { 12, 8, "car", 0, CAR, true }, { 12, 24, "car", 2, CAR, true },
  { -12, 0, "handle", 0, HANDLE }, { 4, 0, "handle", 0, HANDLE, true }, { -4, -1, "handle", 2, HANDLE },
}
local WINDOWS = { { -16, 16, "window", 0, CAR_WHITE, true }, { 8, 16, "window", 0, CAR_WHITE } }
CableCarScene.BODY, CableCarScene.WINDOWS = BODY, WINDOWS

-- The player stands behind the car's side: only their top ten rows show.
local PLAYER_Y, PLAYER_ROWS = 21, 10
local FRAMES = { down = 0, up = 1, left = 2, right = 2 }

function CableCarScene.drawsWidescreen() return true end
function CableCarScene.wantsFillScale() return true end

-- opts: down, hour, period, onDone.
function CableCarScene.new(ctx, game, opts)
  local self = setmetatable({}, CableCarScene)
  self.game, self.opts, self.data = game, opts, ctx.data
  self.ride = Ride.new(opts.down)
  self.hour = opts.hour
  self.night = opts.period == "NITE"
  self.palettes = ctx.data.palettes[opts.period] or ctx.data.palettes.DAY
  self.path = ctx.assetPath(ctx.data.image)
  self.sheet = Assets.image(self.path)
  self.sheet:setFilter("nearest", "nearest")
  self.quads = {}
  self:bake(love.image.newImageData(self.path))
  self:loadPlayer()
  return self
end

function CableCarScene:loadPlayer()
  local data = self.game.data
  local def = data.gen2Sprites and data.gen2Sprites[Players.sprite(Players.key(self.game.save), "normal")]
  local ok, image = pcall(Assets.image, def and def.image)
  if not (ok and image) then return end
  image:setFilter("nearest", "nearest")
  self.playerImage = image
  self.playerColors = Palettes.spritePalette(data.gen2Palettes, self.opts.period, def)
  self.playerQuad = love.graphics.newQuad(0, 0, 16, PLAYER_ROWS, image:getDimensions())
end

--------------------------------------------------------------------------
-- The baked pictures: the landscape, the landscape without each tile's
-- first colour (the sun stands behind the rest) and the cliff.
--------------------------------------------------------------------------

-- A pixel's shade, 0 to 3; the sheet's shade 0 is transparent.
local function shadeAt(sheet, tile, x, y)
  local r, _, _, a = sheet:getPixel(tile % SHEET_COLS * TILE + x, math.floor(tile / SHEET_COLS) * TILE + y)
  return a < 0.5 and 0 or math.floor((1 - r) * 3 + 0.5)
end

local function paint(out, sheet, tile, x, y, look)
  for py = 0, TILE - 1 do
    for px = 0, TILE - 1 do
      local shade = shadeAt(sheet, tile, look.xflip and 7 - px or px, look.yflip and 7 - py or py)
      local c = GbcPalette.color(look.colors, shade + 1)
      out:setPixel(x + px, y + py, c[1] / 255, c[2] / 255, c[3] / 255, (look.keyed and shade == 0) and 0 or 1)
    end
  end
end

local function has(attr, bit) return math.floor(attr / bit) % 2 == 1 end

function CableCarScene:bakeLandscape(sheet, keyed)
  local data = self.data
  local out = love.image.newImageData(data.width * TILE, data.height * TILE)
  for i, tile in ipairs(data.tilemap) do
    local attr = data.attrs[i]
    local x, y = (i - 1) % data.width, math.floor((i - 1) / data.width)
    paint(out, sheet, tile, x * TILE, y * TILE, { colors = self.palettes[attr % 8 + 1],
      xflip = has(attr, 0x20), yflip = has(attr, 0x40), keyed = keyed })
  end
  return out
end

-- Three rows of tiles: four of their own, then a pair that repeats.
function CableCarScene:bakeCliff(sheet)
  local out = love.image.newImageData(CLIFF_WIDTH, 2 * Ride.CLIFF_H)
  for row = 0, 2 do
    for col = 0, CLIFF_WIDTH / TILE - 1 do
      local n = col < 4 and col or 4 + col % 2
      paint(out, sheet, self.data.tiles.cliff + row * 6 + n, col * TILE, row * TILE,
        { colors = self.palettes[CLIFF_PALETTE] })
    end
  end
  return out
end

function CableCarScene:bake(sheet)
  local function image(pixels)
    local out = love.graphics.newImage(pixels)
    out:setFilter("nearest", "nearest")
    return out
  end
  local land = self:bakeLandscape(sheet)
  self.land = image(land)
  self.landOver = image(self:bakeLandscape(sheet, true))
  self.cliff = image(self:bakeCliff(sheet))
  self.above = { land:getPixel(0, 0) }
  self.below = { land:getPixel(0, H - 1) }
  self.strip = love.graphics.newQuad(0, 0, 1, 1, self.land:getDimensions())
  self.cliffStrip = love.graphics.newQuad(0, 0, 1, 1, self.cliff:getDimensions())
end

--------------------------------------------------------------------------
-- The frame
--------------------------------------------------------------------------

local DIRS = { "down", "up", "left", "right" }

function CableCarScene:update()
  if self.finished then return end
  local input = self.game.input
  local dir
  for _, key in ipairs(DIRS) do
    if input and input:isDown(key) then dir = key end
  end
  if self.ride:movePlayer(dir) then self:bumpSound() end
  self.ride:update(input and (input:wasPressed("b") or input:wasPressed("start")))
  if self.ride:done() then
    self.finished = true
    if self.opts.onDone then self.opts.onDone() end
  end
end

function CableCarScene:bumpSound()
  local Sound = require("src.core.Sound")
  if not Sound.sfxBusy() then Sound.play(self.game.data, "Sfx_Bump") end
end

local function withColors(colors, draw)
  local shaded = GbcPalette.available() and GbcPalette.use(colors)
  draw()
  if shaded then GbcPalette.clear() end
end

-- An 8x16 piece of the sheet.
function CableCarScene:piece(x, y, part, tile, palette, flip)
  local n = self.data.tiles[part] + tile
  local G = love.graphics
  withColors(self.palettes[palette], function()
    for i = 0, 1 do
      local quad = self.quads[n + i]
      if not quad then
        quad = G.newQuad((n + i) % SHEET_COLS * TILE, math.floor((n + i) / SHEET_COLS) * TILE, TILE, TILE,
          self.sheet:getDimensions())
        self.quads[n + i] = quad
      end
      G.draw(self.sheet, quad, flip and x + TILE or x, y + i * TILE, 0, flip and -1 or 1, 1)
    end
  end)
end

function CableCarScene:drawLandscape(image, left, right)
  for _, band in ipairs(self.ride:bands()) do
    for _, piece in ipairs(Ride.pieces(band, left, right)) do
      self.strip:setViewport(piece.column, band.y, piece.width, band.h)
      love.graphics.draw(image, self.strip, piece.x, band.y)
    end
  end
end

function CableCarScene:drawSky()
  local y = Ride.sunMoonY(self.hour)
  if self.night then
    self:piece(24, y, "sunMoon", 2, SUN)
    self:piece(32, y, "sunMoon", 4, SUN)
  else
    self:piece(24, y, "sunMoon", 0, SUN)
    self:piece(32, y, "sunMoon", 0, SUN, true)
  end
end

function CableCarScene:drawCliff(right)
  for _, row in ipairs(self.ride:cliffRows(right)) do
    self.cliffStrip:setViewport(0, row.row, math.min(CLIFF_WIDTH, right - row.x), 1)
    love.graphics.draw(self.cliff, self.cliffStrip, row.x, row.y)
  end
end

function CableCarScene:drawCable(left, right)
  local n = self.data.tiles.cable
  local quad = love.graphics.newQuad(n % SHEET_COLS * TILE, math.floor(n / SHEET_COLS) * TILE, TILE, 1,
    self.sheet:getDimensions())
  withColors(self.palettes[HANDLE], function()
    for y = 0, H - 1 do
      local x = Ride.cableX(y)
      if x > left - TILE and x < right then love.graphics.draw(self.sheet, quad, x, y) end
    end
  end)
end

function CableCarScene:drawPlayer(x, y)
  if not self.playerImage then return end
  local p = self.ride.player
  local frame = FRAMES[p.facing] + (p.walking and 3 or 0)
  self.playerQuad:setViewport(0, frame * 16, 16, PLAYER_ROWS)
  local flip = p.facing == "right"
  local px = x - 8 + p.dx
  withColors(self.playerColors, function()
    love.graphics.draw(self.playerImage, self.playerQuad, flip and px + 16 or px, y + PLAYER_Y, 0, flip and -1 or 1, 1)
  end)
end

function CableCarScene:drawCar()
  local x, y = self.ride:car()
  local function pieces(list)
    for _, p in ipairs(list) do self:piece(x + p[1], y + p[2], p[3], p[4], p[5], p[6]) end
  end
  pieces(BODY)
  self:drawPlayer(x, y)
  pieces(WINDOWS)
end

-- The columns from `left` to `right`, in Game Boy pixels.
function CableCarScene:drawColumns(left, right)
  local G = love.graphics
  G.setColor(1, 1, 1, 1)
  self:drawLandscape(self.land, left, right)
  self:drawSky()
  self:drawLandscape(self.landOver, left, right)
  self:drawCliff(right)
  for i = 0, 5 do self:piece(math.floor(self.ride.cloudX) + i * TILE, 1, "cumulus", i * 2, CLOUD) end
  self:drawCable(left, right)
  self:drawCar()
  local white = self.ride:whiteness()
  if white > 0 then
    G.setColor(1, 1, 1, white)
    G.rectangle("fill", left, 0, right - left, H)
    G.setColor(1, 1, 1, 1)
  end
end

function CableCarScene:draw()
  Chrome.withClip(function() self:drawColumns(0, W) end)
end

-- What a tall window leaves above and below: more sky, more trees.
function CableCarScene:drawBeyond(winW, winH, oy, scale)
  local G = love.graphics
  local white = self.ride:whiteness()
  local function fill(c, y, h)
    if h <= 0 then return end
    G.setColor(c[1] + (1 - c[1]) * white, c[2] + (1 - c[2]) * white, c[3] + (1 - c[3]) * white, 1)
    G.rectangle("fill", 0, y, winW, h)
  end
  fill(self.above, 0, oy)
  fill(self.below, oy + H * scale, winH - oy - H * scale)
end

function CableCarScene:drawWidescreen(winW, winH)
  local G = love.graphics
  local scale = Chrome.fitScale(winW, winH)
  local ox, oy = Chrome.fitOrigin(winW, winH, scale)
  G.push("all")
  self:drawBeyond(winW, winH, oy, scale)
  G.translate(ox, oy)
  G.scale(scale, scale)
  self:drawColumns(-math.ceil(ox / scale), math.ceil((winW - ox) / scale))
  G.pop()
end

function CableCarScene.apply(mod, cache, Log)
  local data = cache:data("cable_car")
  if not data then return end
  local ctx = { data = data, assetPath = function(path) return cache:assetPath(path) end }
  mod.content.screens:register("GleamingCableCar", {
    new = function(game, opts) return CableCarScene.new(ctx, game, opts) end,
  })
  if Log then Log.say("cable car: the ride between Route 3 and Mount Moon Square") end
end

return CableCarScene
