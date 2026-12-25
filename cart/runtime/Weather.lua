-- Polished's overworld rain (engine/overworld/weather.asm), drawn over the
-- engine's world.
--
-- On the Game Boy the rain is OAM sprites: the raindrop and splash tiles of
-- gfx/overworld/rain_splash.png in PAL_OW_RAIN, behind the people.  Every
-- other frame DoOverworldRain spawns three drops (half at the top edge,
-- half at the right edge), moves each one down at least 8 px and left at
-- least 4 (2 more on even OAM slots, less the player's step vector times
-- four), turns 5% of them into splashes, and RainSplashCleanup hides the
-- splashes every eighth frame.  A thunderstorm (SetCurrentWeather:
-- fixed for Polished's own rainy maps, one time in four for the cart's
-- daily weather) flashes the screen white 0.5% of its frames with
-- SFX_THUNDER_OW.  Changing to or from no rain lets the drops on screen
-- finish falling for 32 weather frames (the cooldown).
--
-- Here: the same simulation on a pool of slots in screen pixels (Weather.sim,
-- tested without LOVE), stepped from World:tickFrameClocks (the engine's
-- 60 Hz logic clock) and drawn from World:drawWorldBody between the ground
-- and the people.  Both are engine patches (docs/dev/cart-seams.md).
-- Left out: WeatherSpriteLimitCheck's ten-sprites-a-line limit; the pool
-- is the 40 OAM slots scaled to the view when the view is wider than the
-- Game Boy's, less four for each person on screen (Weather.capacity).
-- Only the people on screen take OAM: counting every person on the map
-- left a town such as Azalea (a dozen people and Slowpokes) four drops
-- over the whole view, and the rain could not be seen (playtest
-- 2026-11-25).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Weather = {}

Weather.NONE, Weather.RAIN, Weather.THUNDERSTORM = 0, 1, 3
Weather.OAM_COUNT = 40
Weather.SCREEN_W, Weather.SCREEN_H = 160, 144
Weather.HIDDEN = 160 -- OAM_YCOORD_HIDDEN
Weather.COOLDOWN = 32
Weather.DROP, Weather.SPLASH = 1, 2
Weather.RAIN_PALETTE = 26 -- PAL_OW_RAIN in objectPaletteOrder (1-based)

-- A new simulation.  `random(n)` answers 0..n-1 (RandomRange); `byte()`
-- answers 0..255 (Random).
function Weather.sim(random, byte)
  random = random or function(n) return math.random(0, n - 1) end
  byte = byte or function() return math.random(0, 255) end
  return { slots = {}, timer = 0, cooldown = 0, weather = Weather.NONE,
    prev = Weather.NONE, random = random, byte = byte, flash = 0,
    width = Weather.SCREEN_W, height = Weather.SCREEN_H, capacity = Weather.OAM_COUNT }
end

local function percent(p) return math.floor(p * 255 / 100) end

-- SetCurrentWeather: the new weather, with its cooldown.  `storm` says
-- whether the rain is a thunderstorm; nil rolls for it (25%).
function Weather.set(sim, raining, storm)
  local new = Weather.NONE
  if raining then
    if storm == nil then storm = sim.byte() < percent(25) end
    new = storm and Weather.THUNDERSTORM or Weather.RAIN
  end
  local cur = sim.weather
  local rainy = function(w) return w == Weather.RAIN or w == Weather.THUNDERSTORM end
  if cur == Weather.NONE or (rainy(cur) and rainy(new)) or cur == new then
    sim.weather, sim.cooldown = new, 0
  else
    sim.prev, sim.weather, sim.cooldown = cur, new, Weather.COOLDOWN
  end
  return new
end

-- The pool of drop slots: the 40 OAM slots over a `width` x `height` view
-- (scaled from the Game Boy's 160x144), less four for each of the
-- `people` on screen (the player among them).
function Weather.capacity(width, height, people)
  local area = (width * height) / (Weather.SCREEN_W * Weather.SCREEN_H)
  return math.max(0, math.floor(Weather.OAM_COUNT * area) - 4 * (people or 0))
end

-- How many of `world`'s people stand in its view (the player too).
function Weather.peopleOnScreen(world)
  local cam, vw, vh = world.camera, world.viewW, world.viewH
  local count = world.player and 1 or 0
  if not (cam and vw and vh) then return count + #(world.npcs or {}) end
  local filter = world.spriteFilter
  for _, npc in ipairs(world.npcs or {}) do
    local x, y = npc.px or 0, npc.py or 0
    if not npc.hiddenByMovement and (not filter or filter(npc))
        and x + 16 > cam.x and x < cam.x + vw and y + 16 > cam.y and y < cam.y + vh then
      count = count + 1
    end
  end
  return count
end

-- ClearWeather: every sprite off.
function Weather.clear(sim) sim.slots = {} end

local function freeSlot(sim)
  for i = 1, sim.capacity do
    if not sim.slots[i] then return i end
  end
  return nil
end

-- SpawnRainDrop, in OAM coordinates (y + 16, x + 8 on screen).
local function spawnDrop(sim)
  local i = freeSlot(sim)
  if not i then return end
  local w, h = sim.width, sim.height
  local d
  if sim.byte() % 2 == 1 then
    d = { y = 0, x = sim.random(w + 7) + 8 }
  else
    d = { y = sim.random(h + 16), x = w + 8 }
  end
  d.tile = Weather.DROP
  sim.slots[i] = d
end

-- DoRainFall, with the player's step vector (pixels this frame).
local function fall(sim, stepX, stepY)
  local h = sim.height + 16
  for i = 1, sim.capacity do
    local d = sim.slots[i]
    if d then
      local even = (i - 1) % 2 == 0 and 1 or 0
      if d.tile == Weather.SPLASH then
        d.y = d.y - 2 * stepY
        d.x = d.x - 2 * stepX
        if d.y >= h or d.y < 0 then sim.slots[i] = nil end
      elseif sim.byte() < percent(5) then
        d.tile = Weather.SPLASH
      else
        d.y = d.y - 4 * stepY + 2 * even + 8
        d.x = d.x - 4 * stepX - 2 * even - 4
        if d.y >= h or d.y < 0 or d.x < 0 then sim.slots[i] = nil end
      end
    end
  end
end

-- RainSplashCleanup: the splashes go every eighth frame.
local function cleanup(sim)
  if sim.timer % 16 >= 2 then return end
  for i = 1, sim.capacity do
    local d = sim.slots[i]
    if d and d.tile == Weather.SPLASH then sim.slots[i] = nil end
  end
end

-- One 60 Hz frame.  Answers "lightning" on the frame a bolt strikes.
function Weather.step(sim, stepX, stepY)
  stepX, stepY = stepX or 0, stepY or 0
  local struck
  if sim.flash > 0 then sim.flash = sim.flash - 1 end
  if sim.timer % 2 == 1 then
    if sim.cooldown > 0 then
      sim.cooldown = sim.cooldown - 1
      if sim.prev == Weather.RAIN or sim.prev == Weather.THUNDERSTORM then
        fall(sim, stepX, stepY)
        cleanup(sim)
      end
      if sim.cooldown == 0 then Weather.clear(sim) end
    elseif sim.weather == Weather.RAIN or sim.weather == Weather.THUNDERSTORM then
      if sim.weather == Weather.THUNDERSTORM and sim.byte() < percent(1)
          and sim.byte() < percent(50) then
        struck = "lightning"
        sim.flash = Weather.FLASH_FRAMES
      end
      for _ = 1, 3 do spawnDrop(sim) end
      fall(sim, stepX, stepY)
      cleanup(sim)
    end
  end
  sim.timer = (sim.timer + 1) % 256
  return struck
end

-- Lightning: one white frame, then OWFadePalettesInit's fade back.
Weather.FLASH_FRAMES = 16

-- The sprites to draw: { x, y (screen pixels), tile }.
function Weather.sprites(sim)
  local out = {}
  for i = 1, sim.capacity do
    local d = sim.slots[i]
    if d then out[#out + 1] = { x = d.x - 8, y = d.y - 16, tile = d.tile } end
  end
  return out
end

-- ---------------------------------------------------------------- LOVE side

local function tileImages(cache, colors)
  local path = cache:assetPath("assets/generated/gfx/overworld/rain_splash.png")
  local ok, data = pcall(love.image.newImageData, path)
  if not ok or not data then return nil end
  local out = {}
  for t = 0, 1 do
    local img = love.image.newImageData(8, 8)
    for y = 0, 7 do
      for x = 0, 7 do
        local v = data:getPixel(t * 8 + x, y)
        -- 2bpp grey: white is colour 0 (clear), then 1, 2, 3.
        local shade = 3 - math.floor(v * 3 + 0.5)
        local c = shade > 0 and colors and colors[shade + 1]
        if c then
          img:setPixel(x, y, c[1] / 255, c[2] / 255, c[3] / 255, 1)
        else
          img:setPixel(x, y, 0, 0, 0, 0)
        end
      end
    end
    out[t + 1] = love.graphics.newImage(img)
    out[t + 1]:setFilter("nearest", "nearest")
  end
  return out
end

-- Installs the simulation on the engine's world.  `cache` is the cart's
-- Cache (the tiles), `index()` GetOvercastIndex for the map on screen and
-- `storm()` whether its rain is a thunderstorm (Overcast.storm).
function Weather.apply(mod, cache, index, Log, storm)
  local World = require("src.world.gen2.World")
  if World.cartWeather then return end
  World.cartWeather = true
  local sim = Weather.sim()
  Weather.state = sim
  World.cartWeatherState = sim -- for the drivers
  local images, imagesKey

  mod.events:on("map.entered", function(ev)
    if ev and ev.via ~= "connection" then Weather.clear(sim) end
    Weather.set(sim, (index() or 0) ~= 0, storm and storm())
  end)

  local tick = Patch.original(World, "tickFrameClocks")
  Patch.wrap(World, "tickFrameClocks", function(self, ...)
    local cam = self.camera
    local cx, cy = cam and cam.x or 0, cam and cam.y or 0
    local dx, dy = cx - (sim.camX or cx), cy - (sim.camY or cy)
    sim.camX, sim.camY = cx, cy
    -- A warp jumps the camera: no step vector then.
    if math.abs(dx) > 8 or math.abs(dy) > 8 then dx, dy = 0, 0 end
    sim.width = math.max(Weather.SCREEN_W, self.viewW or Weather.SCREEN_W)
    sim.height = math.max(Weather.SCREEN_H, self.viewH or Weather.SCREEN_H)
    sim.capacity = Weather.capacity(sim.width, sim.height, Weather.peopleOnScreen(self))
    -- The overcast index can change on the map itself (the day turns, the
    -- Slowpokes come back): the rain follows the palettes, which ask it
    -- every frame, once a second.
    if sim.timer % 64 == 0 then
      local raining = (index() or 0) ~= 0
      local rainy = sim.weather == Weather.RAIN or sim.weather == Weather.THUNDERSTORM
      if raining ~= rainy then Weather.set(sim, raining, storm and storm()) end
    end
    if Weather.step(sim, dx, dy) == "lightning" then
      local data = self.game and self.game.data
      pcall(function() require("src.core.Sound").play(data, "SFX_THUNDER_OW") end)
    end
    return tick(self, ...)
  end)

  -- The drops at scale `s` from the top-left of the 160x144 frame.
  local function drawDrops(self, s)
    local G = love.graphics
    local sprites = Weather.sprites(sim)
    if #sprites == 0 then return end
    local Palettes = require("src.world.gen2.Palettes")
    local objects = Palettes.objectSet(self.palettes, self.daytime)
    local colors = objects and objects[Weather.RAIN_PALETTE]
    local key = colors and colors[2] and colors[3]
      and table.concat({ colors[2][1], colors[2][2], colors[2][3], colors[3][1], colors[3][2], colors[3][3] }, ",")
    if key ~= imagesKey then images, imagesKey = tileImages(cache, colors), key end
    if images then
      G.setColor(1, 1, 1, 1)
      for _, sp in ipairs(sprites) do
        G.draw(images[sp.tile], math.floor(sp.x * s), math.floor(sp.y * s), 0, s, s)
      end
    end
  end
  local function drawFlash(w, h)
    if sim.flash > 0 then
      local G = love.graphics
      G.setColor(1, 1, 1, sim.flash / Weather.FLASH_FRAMES)
      G.rectangle("fill", 0, 0, w, h)
      G.setColor(1, 1, 1, 1)
    end
  end
  function Weather.active()
    return not (sim.weather == Weather.NONE and sim.cooldown == 0 and sim.flash == 0)
  end
  -- The same rain over a frame the cart did not draw (the
  -- voxel mod's 3D world): screen space, the simulation's frame (the 2D
  -- view it falls over) scaled to cover the w x h screen and centred, then
  -- the lightning's flash.
  function Weather.drawScreen(world, w, h)
    if not Weather.active() then return end
    local G = love.graphics
    local fw, fh = sim.width or Weather.SCREEN_W, sim.height or Weather.SCREEN_H
    local s = math.max(w / fw, h / fh)
    G.push()
    G.translate(math.floor((w - fw * s) / 2), math.floor((h - fh * s) / 2))
    drawDrops(world, s)
    G.pop()
    drawFlash(w, h)
  end

  local drawBody = Patch.original(World, "drawWorldBody")
  Patch.wrap(World, "drawWorldBody", function(self, s)
    if not Weather.active() then
      return drawBody(self, s)
    end
    self:drawGround(s)
    if self.bgOverlay then self.bgOverlay(s) end
    drawDrops(self, s)
    if not self.peopleHidden then self:drawPeople(s) end
    drawFlash(self.pixelW or love.graphics.getWidth(), self.pixelH or love.graphics.getHeight())
  end)
  if Log then Log.say("weather: Polished's overworld rain on the overcast maps") end
end

return Weather
