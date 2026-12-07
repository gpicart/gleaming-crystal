-- The bed.
--
-- Not Polished's: the cart's, in the player's room (PLAYERS_HOUSE_2F).
-- The bed's two tiles read "Sleep until…" with MORNING / DAY / EVENING /
-- NIGHT / CANCEL; a choice fades the screen to black, moves the game's
-- clock (GameClock.lua) forward to the next 6:00, 10:00, 18:00 or 21:00
-- (past midnight when that hour has gone by today, which is a new day:
-- the daily events renew) and fades back in with the new period's
-- colours.  The party is not healed: the bed is a clock, not a Center.
-- The period already current answers "It's already <period>!".
--
-- A place installed with `heal` (the house's, House.lua)
-- heals the party as a Center does (the ROM's special HealParty) while the
-- screen is dark, and says so; "It's already <period>!" heals there too,
-- with a line of its own, so that bed is never refused as a heal.  The
-- bedroom's bed in New Bark stays a clock.
--
-- Mechanisms: two bg events added to the room with a one-command script,
-- and the script link's own command, which runs the ROM's specials
-- FadeOutPalettes and FadeInPalettes around the clock.
local MODULE = ...
local GameClock = require((MODULE or "cart.runtime.Bed"):gsub("Bed$", "GameClock"))

local Bed = {}

Bed.MAP = "PLAYERS_HOUSE_2F"
Bed.CELLS = { { 0, 4 }, { 0, 5 } }
Bed.OP = "cart_bed"
Bed.SCRIPT = "cart:bed"
Bed.CHOICES = {
  { label = "MORNING", hour = 6, period = "morning" },
  { label = "DAY", hour = 10, period = "day" },
  { label = "EVENING", hour = 18, period = "evening" },
  { label = "NIGHT", hour = 21, period = "night" },
}
Bed.FADE_OUT, Bed.FADE_IN = 37, 39 -- specialOrder: FadeOutPalettes, FadeInPalettes
Bed.TEXT = {
  ask = "Sleep until…",
  already = "It's already\n%s!",
  woke = "…Zzz… Good\n%s!",
  healed = "Your Pokémon are\nfully rested!",
  rested = "It's already\n%s.\vYou lie down for\na short rest…",
}
Bed.HEAL_PARTY = 20 -- specialOrder: HealParty
Bed.GREETING = { morning = "morning", day = "day", evening = "evening", night = "night" }

-- Polished's periods by hour, the game's own (MapPalettes.clockDaytime:
-- MORN 5-8, DAY 9-16, EVE 17-20, NITE 21-4, GetValueByTimeOfDay in the ROM).
local PERIOD = { MORN = "morning", DAY = "day", EVE = "evening", NITE = "night" }
function Bed.periodOf(hour)
  local MapPalettes = require((MODULE or "cart.runtime.Bed"):gsub("Bed$", "MapPalettes"))
  return PERIOD[MapPalettes.clockDaytime(tonumber(hour) or 0)] or "day"
end

function Bed.menuLabels()
  local out = {}
  for _, c in ipairs(Bed.CHOICES) do out[#out + 1] = c.label end
  out[#out + 1] = "CANCEL"
  return out
end

-- The rooms with a bed: the player's room first, then any a
-- module adds (phase 24: the house, House.lua) through Bed.install's
-- `place`.
Bed.PLACES = { { map = Bed.MAP, cells = Bed.CELLS } }

-- The bed's bg events in `place` (default the player's room).  Returns how
-- many cells went in.
function Bed.install(maps, scripts, place)
  place = place or Bed.PLACES[1]
  local def = maps and maps[place.map]
  if type(def) ~= "table" then return 0 end
  def.bgEvents = def.bgEvents or {}
  for _, bg in ipairs(def.bgEvents) do
    if bg.cartBed then return 0 end
  end
  for _, cell in ipairs(place.cells) do
    def.bgEvents[#def.bgEvents + 1] = {
      x = cell[1], y = cell[2], kind = 0, polishedKind = 0, event = "BGEVENT_READ",
      scriptKey = Bed.SCRIPT, cartBed = true,
    }
  end
  if place ~= Bed.PLACES[1] then
    local known = false
    for _, p in ipairs(Bed.PLACES) do if p.map == place.map then known = true end end
    if not known then Bed.PLACES[#Bed.PLACES + 1] = place end
  end
  if scripts then
    scripts[Bed.SCRIPT] = { { op = "opentext" }, { op = Bed.OP }, { op = "closetext" }, { op = "end" } }
  end
  return #place.cells
end

Bed.state = {}

-- The place `mapId` is, or nil.
function Bed.placeOf(mapId)
  for _, p in ipairs(Bed.PLACES) do
    if p.map == mapId then return p end
  end
  return nil
end

local function heal(run)
  run("special", { special = "HealParty", id = Bed.HEAL_PARTY, args = { Bed.HEAL_PARTY } })
end

-- The bed's talk on `vm`; `run(op, row)` runs a script command; `env`:
-- menu(text, labels, done), hour(), setHour(h).  `place` (optional): the
-- bed's place; with `heal` the party is healed.
function Bed.talk(vm, run, env, place)
  local heals = place and place.heal
  local S = require("src.script.gen2.Specials").shared
  local choice = S.block(vm, function(done) env.menu(Bed.TEXT.ask, Bed.menuLabels(), done) end) or 0
  local row = Bed.CHOICES[choice]
  if not row then return "cancel" end
  if Bed.periodOf(env.hour()) == row.period then
    if not heals then
      vm:showRaw(Bed.TEXT.already:format(Bed.GREETING[row.period]))
      return "already"
    end
    vm:showRaw(Bed.TEXT.rested:format(Bed.GREETING[row.period]))
    run("closetext", {})
    run("special", { special = "FadeOutPalettes", id = Bed.FADE_OUT, args = { Bed.FADE_OUT } })
    heal(run)
    run("special", { special = "FadeInPalettes", id = Bed.FADE_IN, args = { Bed.FADE_IN } })
    run("opentext", {})
    vm:showRaw(Bed.TEXT.healed)
    return "rested"
  end
  run("closetext", {})
  run("special", { special = "FadeOutPalettes", id = Bed.FADE_OUT, args = { Bed.FADE_OUT } })
  if heals then heal(run) end
  env.setHour(row.hour)
  run("special", { special = "FadeInPalettes", id = Bed.FADE_IN, args = { Bed.FADE_IN } })
  run("opentext", {})
  local text = Bed.TEXT.woke:format(Bed.GREETING[row.period])
  if heals then text = text .. "\v" .. Bed.TEXT.healed end
  vm:showRaw(text)
  return row.period
end

function Bed.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then added = Bed.install(data.gen2Maps, data.gen2Scripts) end
  local People = require((MODULE or "cart.runtime.Bed"):gsub("Bed$", "GoldenrodPeople"))
  local penv = People.env(mod)
  local Clock = require("src.core.gen2.Clock")
  local env = {
    menu = function(text, labels, done) penv.menu(text, People.menuHeader(labels), done) end,
    hour = function()
      local g = mod.game
      return g and g.save and Clock.hour(g.save) or 0
    end,
    setHour = function(h)
      local g = mod.game
      if g and g.save then GameClock.advanceTo(g.save, h) end
    end,
  }
  Bed.state.env = env
  if link and link.OWN then
    link.OWN[Bed.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      if not vm then return nil end
      -- A place may have no bed set up (phase 25: the house's bed anchor).
      -- The house's furniture beds (HouseFurniture.lua) run their own
      -- script, `standing` set: a bed is there.
      local g = mod.game
      local mapId = g and g.world and g.world.map and g.world.map.id
      local place = Bed.placeOf(mapId)
      if place and place.active and not (cmd and cmd.standing) and not place.active(g.save) then
        Bed.state.last = "none"
        return nil
      end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      Bed.state.last = Bed.talk(vm, run, env, place)
      return nil
    end
  end
  if Log then Log.say("bed: %d tiles in the player's room (sleep until morning, day, evening or night)", added) end
  return added
end

return Bed
