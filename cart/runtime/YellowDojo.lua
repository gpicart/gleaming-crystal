-- Yellow's first Fighting Dojo rematch, any day (gpicart 2026-12-03).
--
-- Polished puts Yellow in Saffron's Fighting Dojo only on Friday
-- afternoons (FightingDojo's MAPCALLBACK_OBJECTS: readvar VAR_WEEKDAY, then
-- checktime), once she is beaten in the Yellow Forest and the Dojo's
-- rematches are open (its event 760).  A player who never comes on a
-- Friday afternoon never meets her there.  The cart stands a Yellow of its
-- own in the Dojo every day until the player beats her there once; from
-- then on only Polished's Friday-afternoon Yellow is left.  On a Friday
-- afternoon before that first win the cart's stays away, so there is never
-- a second Yellow.
--
-- Her battle is Polished's (YELLOW 2, its lines, its daily flag): beaten,
-- she says Polished's beaten line until the next load, and
-- save.gleamingYellowDojo records the win.
--
-- Mechanisms: an object added to data.gen2Maps' FIGHTING_DOJO and its
-- script in data.gen2Scripts (tagged, once), `map.entered` (the object has
-- no event flag, and LoadObjectMasks runs after the objects callback, so a
-- callback's disappear would not hold), and one script op of the cart's
-- (ScriptLink's OWN table).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.YellowDojo"):gsub("YellowDojo$", "")

local RomPlaces = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces")
local PLACE = RomPlaces.keys
local YellowDojo = {}

YellowDojo.MAP = "FIGHTING_DOJO"
YellowDojo.KEY = "gleamingYellowDojo"
YellowDojo.AT = { x = 8, y = 5, facing = "left" }
YellowDojo.SPRITE = "SPRITE_YELLOW"
-- constants/event_flags.asm: EVENT_BEAT_YELLOW; the Dojo callback's own
-- gate (checkevent 760 before its weekday arms).
YellowDojo.EVENT_BEAT_YELLOW = 1488
YellowDojo.EVENT_DOJO_OPEN = 760
-- Polished's Friday Yellow (FightingDojo.asm): her lines.
YellowDojo.DONE = PLACE["YellowText_Done"]
YellowDojo.INTRO = PLACE["YellowText_Greeting"]
YellowDojo.WIN = PLACE["YellowText_WinLoss"]
YellowDojo.CLASS, YellowDojo.MEMBER = 144, 2
YellowDojo.DAILY_FLAG = RomPlaces.flags.ENGINE_GYM_LEADER_REMATCH_3
YellowDojo.FRIDAY = 5
YellowDojo.SCRIPT = "cart:yellowdojo"
YellowDojo.WON_OP = "cart_yellow_dojo_won"

-- Whether Polished's own Yellow stands in the Dojo now: Friday, and the
-- callback's checktime arms (MORN for Lt. Surge, NITE|EVE for Clair) both
-- missed.
function YellowDojo.romYellowThere(weekday, period)
  return weekday == YellowDojo.FRIDAY and period ~= "MORN" and period ~= "NITE" and period ~= "EVE"
end

-- Whether the cart's Yellow stands in the Dojo.
function YellowDojo.shows(p)
  p = p or {}
  if not (p.beatYellow and p.dojoOpen) or p.won then return false end
  return not YellowDojo.romYellowThere(p.weekday, p.period)
end

-- The object, its script and the callback row, once.  Answers true when
-- the map changed.
function YellowDojo.install(maps, scripts, sprites)
  local def = maps and maps[YellowDojo.MAP]
  if type(def) ~= "table" then return false end
  def.objects = def.objects or {}
  for _, o in ipairs(def.objects) do
    if o.cartYellowDojo then return false end
  end
  if type(scripts) ~= "table" then return false end
  local index = #def.objects + 1
  local object = require(ROOT .. "OrangeGyms").object
  def.objects[index] = object(index, YellowDojo.AT.x, YellowDojo.AT.y, YellowDojo.SPRITE, YellowDojo.AT.facing,
    sprites, { scriptKey = YellowDojo.SCRIPT, cartYellowDojo = true })
  scripts[YellowDojo.SCRIPT] = {
    { op = "faceplayer" },
    { op = "opentext" },
    { op = "checkflag", flag = YellowDojo.DAILY_FLAG, args = { YellowDojo.DAILY_FLAG, 0 } },
    { op = "iftrue_jumpopenedtext", text = YellowDojo.DONE, args = { 0, 0 } },
    { op = "writetext", text = YellowDojo.INTRO },
    { op = "waitbutton" },
    { op = "closetext" },
    { op = "winlosstext", winText = YellowDojo.WIN, args = { 0, 0, 0, 0 } },
    { op = "loadtrainer", class = YellowDojo.CLASS, member = YellowDojo.MEMBER,
      args = { YellowDojo.CLASS, YellowDojo.MEMBER } },
    { op = "startbattle" },
    { op = "reloadmapafterbattle" },
    { op = "setflag", flag = YellowDojo.DAILY_FLAG, args = { YellowDojo.DAILY_FLAG, 0 } },
    { op = YellowDojo.WON_OP },
    { op = "end" },
  }
  return true
end

-- The live object's id (its place in def.objects plus one, as
-- World:appearObject and World:disappearObject read it).
local function objectId(world)
  local def = world and world.map and world.map.def
  for i, o in pairs(def and def.objects or {}) do
    if type(o) == "table" and o.cartYellowDojo then return i + 1 end
  end
end

function YellowDojo.progress(game, period)
  local save = game and game.save or {}
  local events = game and game.world and game.world.events
  local function ev(n)
    local ok, on = pcall(function() return events and events:get(n) end)
    return ok and on and true or false
  end
  -- The world's weekday, the one the Dojo callback's readvar reads.
  local world = game and game.world
  local okW, weekday = pcall(function() return world:weekday() end)
  return {
    beatYellow = ev(YellowDojo.EVENT_BEAT_YELLOW), dojoOpen = ev(YellowDojo.EVENT_DOJO_OPEN),
    won = save[YellowDojo.KEY] == true, weekday = okW and weekday or nil, period = period,
  }
end

-- On a load of the Dojo: the cart's Yellow kept or taken off.  Answers
-- whether she stands.
function YellowDojo.check(game, link)
  local world = game and game.world
  if not (world and world.map and world.map.id == YellowDojo.MAP) then return nil end
  local id = objectId(world)
  if not id then return nil end
  local env = link and link.env
  local period = env and env.period and env.period() or nil
  local show = YellowDojo.shows(YellowDojo.progress(game, period))
  if not show then world:disappearObject(id) end
  return show
end

function YellowDojo.apply(mod, link, Log)
  local data = mod and mod.game and mod.game.data
  local done = data and YellowDojo.install(data.gen2Maps, data.gen2Scripts,
    rawget(data, "gen2Sprites") or data.sprites)
  if link and link.OWN then
    link.OWN[YellowDojo.WON_OP] = function()
      local save = mod.game and mod.game.save
      if save then save[YellowDojo.KEY] = true end
      return nil
    end
  end
  if mod.events and mod.events.on then
    mod.events:on("map.entered", function()
      pcall(YellowDojo.check, mod.game, link)
    end)
  end
  if Log then Log.say("yellow dojo: %s", done and "her first rematch any day" or "left as it is") end
  return done
end

return YellowDojo
