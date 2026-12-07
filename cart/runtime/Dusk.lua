-- The slow change of colours between periods (docs/dev/game-clock-plan.md,
-- PR 3, decision 9; gpicart's pick, 2026-11-26: "atardecer lento").
--
-- In the last WINDOW game minutes before a period starts (5:00 morning,
-- 9:00 day, 17:00 evening, 21:00 night: MapPalettes.HOURS) the map's
-- colours move from the period now to the next one in STEPS steps; at the
-- hour the next period's own colours come in, as before.  With the default
-- 72-minute day the window is 90 real seconds, a step every 11.
--
-- Only maps that follow the clock blend: a map header that pins a palette
-- (most interiors, PALETTE_DAY) or a dark cave keeps its colours.  People
-- and the objects drawn with the map's colours keep the period's own
-- colours until the hour (their bakes are keyed by period, so a blend there
-- would be stale).  In 3D, Gmarc's DAYTIME=SYNC light already moves by
-- itself.
--
-- Mechanisms: World.applyPalettes is wrapped to work out the blend from the
-- world's hour and minute (Dusk.at) and to answer "changed" when its step
-- moves, so World:pollTimeOfDay re-bakes the map once a step;
-- World.mapCacheKey is wrapped so each step's bake has a key of its own;
-- MapPalettes.bgSet (the cart's) mixes the two periods' sets.
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")
local MapPalettes = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "MapPalettes")

local Dusk = {}

Dusk.WINDOW = 30 -- game minutes before the hour
Dusk.STEPS = 8

-- The blend at `hour`:`minute`: { from, to, t, step } or nil outside a
-- window (and on its first step, which would look the same).
function Dusk.at(hour, minute)
  local now = (math.floor(tonumber(hour) or 0) % 24) * 60 + math.floor(tonumber(minute) or 0)
  for _, h in pairs(MapPalettes.HOURS) do
    local left = (h * 60 - now) % 1440
    if left > 0 and left <= Dusk.WINDOW then
      local step = math.floor((Dusk.WINDOW - left) / Dusk.WINDOW * Dusk.STEPS)
      if step < 1 then return nil end
      return { from = MapPalettes.clockDaytime(math.floor(now / 60)), to = MapPalettes.clockDaytime(h),
        t = step / Dusk.STEPS, step = step }
    end
  end
  return nil
end

-- Whether a map's colours follow the clock.
function Dusk.follows(mapDef)
  if type(mapDef) ~= "table" then return false end
  if mapDef.inDarkness then return false end
  return mapDef.palette == nil or mapDef.palette == "PALETTE_AUTO"
end

local function mix(a, b, t)
  return math.floor(a + (b - a) * t + 0.5)
end

-- Two { {r,g,b} x4 } x8 sets mixed at `t`.
function Dusk.lerpSet(a, b, t)
  local out = {}
  for slot, row in ipairs(a) do
    out[slot] = {}
    for i, c in ipairs(row) do
      local d = b[slot] and b[slot][i] or c
      out[slot][i] = { mix(c[1], d[1], t), mix(c[2], d[2], t), mix(c[3], d[3], t) }
    end
  end
  return out
end

Dusk.current = nil

-- MapPalettes.bgSet with the blend: called by the engine's Palettes.bgSet
-- for each map it bakes.
function Dusk.wrapBgSet()
  local bgSet = MapPalettes.bgSet
  if Dusk.bgSetWrapped then return false end
  Dusk.bgSetWrapped = bgSet
  MapPalettes.bgSet = function(pal, mapDef, daytime, ...)
    local blend = Dusk.current
    if not (blend and daytime == blend.from and Dusk.follows(mapDef)) then
      return bgSet(pal, mapDef, daytime, ...)
    end
    local a = bgSet(pal, mapDef, blend.from, ...)
    local b = bgSet(pal, mapDef, blend.to, ...)
    if not (a and b) then return a end
    local set = Dusk.lerpSet(a, b, blend.t)
    -- The objects' COPY_BG rows follow the period's own set (see above).
    bgSet(pal, mapDef, blend.from, ...)
    return set
  end
  return true
end

function Dusk.install(World)
  World = World or require("src.world.gen2.World")
  Dusk.wrapBgSet()
  local applyPalettes = Patch.original(World, "applyPalettes")
  Patch.wrap(World, "applyPalettes", function(self, ...)
    local blend = nil
    if self.map and Dusk.follows(self.map.def) then
      local okH, hour = pcall(self.hour, self)
      local okM, minute = pcall(self.minute, self)
      -- A driver's pinned hour has no minute of its own: no blend.
      if okH and okM and not self.clockHour then blend = Dusk.at(hour, minute) end
    end
    Dusk.current = blend
    local changed = applyPalettes(self, ...)
    local step = blend and (blend.from .. ">" .. blend.to .. ":" .. blend.step) or nil
    if step ~= self.cartDuskStep then
      self.cartDuskStep = step
      changed = true
    end
    return changed
  end)
  local mapCacheKey = Patch.original(World, "mapCacheKey")
  Patch.wrap(World, "mapCacheKey", function(self, mapId, ...)
    local key = mapCacheKey(self, mapId, ...)
    local step = self.cartDuskStep
    if step and Dusk.follows(self.maps and self.maps[mapId]) then key = key .. "|dusk:" .. step end
    return key
  end)
  return true
end

return Dusk
