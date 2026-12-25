-- The cable car's ride, frame by frame (engine/events/cable_car.asm,
-- Polished 3.3.0): where everything stands, and no drawing.
-- ui/CableCarScene.lua draws it.
--
-- Going up to Mount Moon Square the landscape runs to the left and the car
-- climbs to the right; going down to Route 3 all of it is mirrored in time.
-- The car itself only moves across the screen during the two fades; between
-- them it hangs in the middle while the landscape goes by for 600 frames, or
-- until B or START.
--
-- Coordinates are the Game Boy screen's.  The scene may be wider than 160
-- pixels, so x may be negative or beyond it.
local CableCarRide = {}
CableCarRide.__index = CableCarRide

CableCarRide.FADE = 20  -- frames of each fade, in FADE_STEPS steps
CableCarRide.FADE_STEPS = 10
CableCarRide.MAIN = 600
CableCarRide.SPEED = 1.1 -- the car's and the cliff's, pixels a frame
CableCarRide.CAR_X = 80  -- where the car hangs, mid-screen
CableCarRide.CLOUD_SPEED = 0.4

-- wCableCarSceneParallaxLayers: the first scanline, the pixels after which
-- the layer repeats, and pixels a frame.  Above the first one the sky stands.
-- `columns`: how much of the map holds the pattern, when not all of it does.
CableCarRide.LAYERS = {
  { y = 13, wrap = 255, speed = 0.2 },   -- near clouds
  { y = 30, wrap = 255, speed = 0.05 },  -- far clouds
  { y = 40, wrap = 255, speed = 0.014 },
  { y = 48, wrap = 40, speed = 0.025, columns = 200 }, -- the mountains
  { y = 64, wrap = 4, speed = 0.3 },     -- the far trees
  { y = 68, wrap = 4, speed = 0.35 },
  { y = 72, wrap = 4, speed = 0.4 },
  { y = 76, wrap = 4, speed = 0.45 },
  { y = 80, wrap = 8, speed = 0.5 },     -- the trees halfway
  { y = 89, wrap = 8, speed = 0.58 },
  { y = 97, wrap = 8, speed = 0.66 },
  { y = 105, wrap = 8, speed = 0.73 },
  { y = 112, wrap = 16, speed = 0.8 },   -- the near trees
  { y = 130, wrap = 16, speed = 0.9 },
}
CableCarRide.HEIGHT = 144

-- The cliff: a pattern of 24x12, its edge a staircase that comes in from the
-- right.  EDGE is how far left each scanline starts from the one above
-- (wCableCarWXOffsets); BLANK the pattern's rows to skip at each of its 24
-- columns (wCableCarWYTable).
CableCarRide.CLIFF_TOP, CableCarRide.CLIFF_W, CableCarRide.CLIFF_H = 74, 24, 12
CableCarRide.EDGE = { 7, 1, 1, 1, 0, 8, 1, 2, 1, 1, 1, 0 }
CableCarRide.BLANK = { 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 5, 5, 5, 5, 5, 5, 5, 5, 6, 7, 7, 8, 9, 10 }

-- `down`: from Mount Moon Square to Route 3.
function CableCarRide.new(down)
  local sign = down and -1 or 1
  local self = setmetatable({}, CableCarRide)
  self.sign = sign
  self.phase, self.frame = "in", 0
  self.carX = CableCarRide.CAR_X - sign * CableCarRide.FADE * CableCarRide.SPEED
  self.cloudX = down and 95 or 160
  self.cliffX = 0
  self.scroll = {}
  for i = 1, #CableCarRide.LAYERS do self.scroll[i] = 0 end
  self.bumpTimer = 0
  self.player = { dx = 0, facing = "down", timer = 0, walking = false }
  return self
end

function CableCarRide:done() return self.phase == "done" end

-- 0 while the scene is bare, 1 when it is all white.
function CableCarRide:whiteness()
  local steps, fade = CableCarRide.FADE_STEPS, CableCarRide.FADE
  local step = math.min(steps, math.floor(self.frame * steps / fade)) / steps
  if self.phase == "in" then return 1 - step end
  if self.phase == "out" then return step end
  return self.phase == "done" and 1 or 0
end

local function nextPhase(self, name) self.phase, self.frame = name, 0 end

-- One frame.  `skip`: B or START was pressed.
function CableCarRide:update(skip)
  if self.phase == "done" then return end
  self.frame = self.frame + 1
  self.bumpTimer = (self.bumpTimer + 1) % 256
  if self.phase == "main" then
    self:scrollLandscape()
    if skip or self.frame >= CableCarRide.MAIN then nextPhase(self, "out") end
    return
  end
  self.carX = self.carX + self.sign * CableCarRide.SPEED
  if self.frame >= CableCarRide.FADE then nextPhase(self, self.phase == "in" and "main" or "done") end
end

function CableCarRide:scrollLandscape()
  for i, layer in ipairs(CableCarRide.LAYERS) do
    self.scroll[i] = (self.scroll[i] + layer.speed) % layer.wrap
  end
  self.cloudX = self.cloudX - self.sign * CableCarRide.CLOUD_SPEED
  self.cliffX = (self.cliffX - CableCarRide.SPEED) % CableCarRide.CLIFF_W
end

-- The landscape's bands from top to bottom: { y, h, scroll, wrap, columns },
-- `scroll` the map's column at the screen's left edge.
function CableCarRide:bands()
  local out = { { y = 0, h = CableCarRide.LAYERS[1].y, scroll = 0, wrap = 8 } }
  for i, layer in ipairs(CableCarRide.LAYERS) do
    local below = CableCarRide.LAYERS[i + 1]
    out[#out + 1] = { y = layer.y, h = (below and below.y or CableCarRide.HEIGHT) - layer.y,
      scroll = self.sign * math.floor(self.scroll[i]), wrap = layer.wrap, columns = layer.columns }
  end
  return out
end

-- The pieces { x, column, width } of the map that fill a band from `left` to
-- `right`.  A piece ends where the band's own pattern does: the map
-- leaves a gap between two runs of mountains.
CableCarRide.MAP_W = 256
function CableCarRide.pieces(band, left, right)
  local out, x = {}, left
  local whole = band.columns or math.floor(CableCarRide.MAP_W / band.wrap) * band.wrap
  while x < right do
    local column = (band.scroll + x) % band.wrap
    local width = math.min(whole - column, right - x)
    out[#out + 1] = { x = x, column = column, width = width }
    x = x + width
  end
  return out
end

-- The cliff's scanlines that reach left of `right`: { y, x, row }, `row` the
-- pattern's, 0 to 23.  The staircase goes on above the Game Boy's corner,
-- for a wider screen.
function CableCarRide:cliffRows(right)
  local width, height = CableCarRide.CLIFF_W, CableCarRide.CLIFF_H
  local shift = math.floor(self.cliffX)
  if self.sign < 0 then shift = width - 1 - shift end
  local top = CableCarRide.CLIFF_TOP + 1 - math.floor((shift + 1) / 2)
  -- The first scanline whose edge is on the Game Boy's screen shows the
  -- pattern's row BLANK[shift]; the others follow from it.
  local edges, x, first = {}, 160 + shift, nil
  for k = 0, CableCarRide.HEIGHT - 1 - top do
    x = x - CableCarRide.EDGE[k % height + 1]
    edges[k] = x
    if not first and x < 160 then first = k end
  end
  x = 160 + shift
  for k = -1, -top, -1 do
    edges[k] = x
    x = x + CableCarRide.EDGE[k % height + 1]
  end
  local out = {}
  for k = -top, CableCarRide.HEIGHT - 1 - top do
    if edges[k] < right then
      out[#out + 1] = { y = top + k, x = edges[k], row = (CableCarRide.BLANK[shift + 1] + k - first) % (2 * height) }
    end
  end
  return out
end

-- The car's hanging point: it follows the cable (one down every two to the
-- left) and shakes by a pixel now and then.
function CableCarRide:car()
  local x = math.floor(self.carX)
  local y = math.floor((255 - (x + 24)) / 2) - 26
  local t = self.bumpTimer
  if math.floor(t / 8) % 8 == 0 then
    if math.floor(t / 64) % 2 == 1 then y = y - 1 elseif t < 128 then y = y + 1 end
  end
  return x, y
end

-- The cable's left pixel on a scanline.
function CableCarRide.cableX(y) return 178 - 2 * y end

-- The player's walk inside the car: four pixels to each side.  Returns true
-- when they bump into its wall.
CableCarRide.REACH = 4
function CableCarRide:movePlayer(dir)
  local p = self.player
  if not dir then
    p.timer, p.walking = 0, false
    return false
  end
  p.facing = dir
  p.timer = (p.timer - 16) % 256
  p.walking = p.timer >= 128
  local step = ({ left = -1, right = 1 })[dir]
  if not step or math.abs(p.dx + step) > CableCarRide.REACH then return true end
  p.dx = p.dx + step
  return false
end

-- CableCarSunMoonYCoords: lowest at six, highest at noon and midnight.
function CableCarRide.sunMoonY(hour)
  return 44 - math.floor(math.cos((hour % 12) / 12 * 2 * math.pi) * 20 + 20 + 1e-6)
end

return CableCarRide
