-- Events that start on the player's own steps, wherever they step.
--
-- Not Polished's: the cart's.  gpicart's playtest (2026-11-17): "in the
-- rematches you can sometimes walk away or skip the event; make them start
-- as soon as you move, wherever you go".  Cap's and Laser's catch-up
-- (Rivals.lua) and the rematches that wait in a room (the house's visitor,
-- the finale's invitation and summit) register here.
--
-- Each map load starts a new count.  After every step the player takes on
-- the map (a cell left for another), each registered event is asked, in
-- the order they registered, `fn(world, steps)`; the first that answers
-- true has started its script and the others wait for the next step.  An
-- event that should start only once a load keeps that mark itself
-- (StepEvents.once).
--
-- The step's own coordinate events go first: the engine's tryCoordScript
-- (and the rivals' trigger cells wrapped around it) run, and only when
-- none of them started a script are these asked.
--
-- Mechanisms: wraps of World:setMap and World:tryCoordScript, listed in
-- cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local StepEvents = {}

StepEvents.events = {}
-- { map, x, y, steps, load, fired = { name = true }, off (the drivers
-- written before it, which talk to the people themselves) }
StepEvents.state = {}

function StepEvents.register(name, fn)
  for _, e in ipairs(StepEvents.events) do
    if e.name == name then e.fn = fn return end
  end
  StepEvents.events[#StepEvents.events + 1] = { name = name, fn = fn }
end

-- A new map: the count starts again.  The marks of StepEvents.once stay
-- while the map is the same one (the map loaded again after a battle), so
-- a rematch lost or put off does not start again on the next step; they
-- go once the player has been on another map.
function StepEvents.reset(mapId)
  local s = StepEvents.state
  if s.map ~= mapId then s.fired = {} end
  s.map, s.x, s.y, s.steps = mapId, nil, nil, 0
  s.load = (s.load or 0) + 1
end

-- The player stands on (x, y) of `mapId`: answers the steps taken on this
-- map since it loaded.
function StepEvents.observe(mapId, x, y)
  local s = StepEvents.state
  if s.map ~= mapId then StepEvents.reset(mapId) end
  if s.x == nil then
    s.x, s.y = x, y
  elseif s.x ~= x or s.y ~= y then
    s.x, s.y = x, y
    s.steps = s.steps + 1
  end
  return s.steps
end

-- True the first time `name` asks on this map load, false after.
function StepEvents.once(name)
  local s = StepEvents.state
  s.fired = s.fired or {}
  if s.fired[name] then return false end
  s.fired[name] = true
  return true
end

function StepEvents.fired(name)
  local f = StepEvents.state.fired
  return f and f[name] and true or false
end

-- The events asked for the world as it stands.  Answers true when one started.
function StepEvents.check(world)
  if StepEvents.state.off then return false end
  if not (world and world.map and world.player and world.vm) then return false end
  if world.player.moving or world:busy() then return false end
  local steps = StepEvents.observe(world.map.id, world.player.cellX, world.player.cellY)
  if steps < 1 then return false end
  for _, e in ipairs(StepEvents.events) do
    local ok, started = pcall(e.fn, world, steps)
    if ok and started then return true end
  end
  return false
end

StepEvents.installed = false
function StepEvents.install()
  if StepEvents.installed then return end
  StepEvents.installed = true
  local World = require("src.world.gen2.World")
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, mapId, ...)
    StepEvents.reset(mapId)
    local r = { setMap(self, mapId, ...) }
    -- The cell the player arrives on, so the first step off it counts.
    local p = self.player
    if p and self.map and self.map.id == mapId and p.cellX and p.cellY then
      StepEvents.state.x, StepEvents.state.y = p.cellX, p.cellY
    end
    return unpack(r)
  end)
  local tryCoord = Patch.original(World, "tryCoordScript")
  Patch.wrap(World, "tryCoordScript", function(self, ...)
    local started = tryCoord(self, ...)
    if started then return started end
    if StepEvents.check(self) then return true end
    return started
  end)
end

return StepEvents
