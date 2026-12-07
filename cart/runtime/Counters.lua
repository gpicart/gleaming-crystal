-- The counters of RECORDS 2.
--
-- Not Polished's.  `save.gleamingCounters` keeps what the save did not:
--
--   trainerWins   trainer battles won (the facilities' too; link battles
--                 never)
--   wildKOs       wild Pokemon knocked out
--   caught        Pokemon caught
--   hatched       eggs hatched
--   shiniesMet    shiny wild Pokemon met
--   steps         steps walked (the engine's wStepCount is a byte that
--                 wraps, a timer for eggs and happiness, not a counter)
--   alphas        daily alphas caught (Alpha.lua)
--
-- Each trainer's battles, won or lost, for the phone's SELECT page
-- (PhoneBook.countBattle, save.gleamingPhoneBattles).
--
-- DEFENSES, the Champion's challenger's streak and best
-- (save.gleamingChallenger, Challenger.lua), shown as "now/best".
--
-- The best Battle Tower streak (save.cartTowerStreaks.towerTop) and the
-- play time (save.playTime) are the save's own.  A save from before this
-- version starts every counter at zero (docs/extras.md says so).
--
-- The engine emits `battle.started` and `battle.ended` twice for one Gen 2
-- battle (the core and the screen); only the screen's emit is read (it
-- knows Lyra's lesson and a link battle), as MetCounter.lua does.
--
-- Mechanisms: the `battle.started`, `battle.ended`, `pokemon.caught`,
-- `egg.hatched` and `world.stepped` events.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Counters"):gsub("Counters$", "")

local Counters = {}

Counters.KEY = "gleamingCounters"
Counters.MAX = 9999999

-- { key, the page's label }, in the page's order.  Labels are eight glyphs
-- at most, as Records.LIST's.
Counters.LIST = {
  { "trainerWins", "Trainers" }, { "wildKOs", "Wild KOs" }, { "caught", "Caught" },
  { "hatched", "Hatched" }, { "shiniesMet", "Shinies" }, { "alphas", "Alphas" }, { "steps", "Steps" },
  { "towerBest", "Tower" }, { "challenger", "Defenses" }, { "cups", "Cups" }, { "playTime", "Time" },
}

function Counters.state(save)
  local t = save[Counters.KEY]
  if type(t) ~= "table" then
    t = {}
    save[Counters.KEY] = t
  end
  return t
end

function Counters.get(save, key)
  local t = save and save[Counters.KEY]
  return (type(t) == "table" and tonumber(t[key])) or 0
end

function Counters.add(save, key, n)
  if not save then return 0 end
  local t = Counters.state(save)
  t[key] = math.min(Counters.MAX, (tonumber(t[key]) or 0) + (n or 1))
  return t[key]
end

-- The value a row shows, as text (right-aligned by the page).
function Counters.value(save, key)
  save = save or {}
  if key == "towerBest" then
    local s = save.cartTowerStreaks
    return tostring(math.floor(tonumber(type(s) == "table" and s.towerTop) or 0))
  end
  if key == "challenger" then return require(ROOT .. "Challenger").recordsValue(save) end
  -- The weekly cups won (save.gleamingCup, Cup.lua).
  if key == "cups" then return require(ROOT .. "Cup").recordsValue(save) end
  if key == "playTime" then
    local t = type(save.playTime) == "table" and save.playTime or {}
    return ("%d:%02d"):format(math.floor(tonumber(t.hours) or 0), math.floor(tonumber(t.minutes) or 0))
  end
  return tostring(math.floor(Counters.get(save, key)))
end

local function screenOf(payload)
  local b = payload and payload.battle
  if type(b) == "table" and type(b.battle) == "table" then return b, b.battle end
  return nil
end

local function shiny(mon)
  return type(mon) == "table" and (mon.shiny == true or (type(mon.dvs) == "table" and mon.dvs.shiny == true))
end

Counters.seenStart = setmetatable({}, { __mode = "k" })
Counters.seenEnd = setmetatable({}, { __mode = "k" })

-- `battle.started`: a shiny wild mon met.
function Counters.onStarted(save, payload)
  local screen, core = screenOf(payload)
  if not (save and screen) or Counters.seenStart[core] then return end
  Counters.seenStart[core] = true
  if screen.tutorial or screen.link or not core.wild then return end
  if shiny(core.enemy) then Counters.add(save, "shiniesMet") end
end

-- `battle.ended`: a trainer battle won, a wild mon knocked out.
function Counters.onEnded(save, payload)
  local screen, core = screenOf(payload)
  if not (save and screen) or Counters.seenEnd[core] then return end
  Counters.seenEnd[core] = true
  if screen.tutorial or screen.link then return end
  local trainer = not core.wild and core.trainer
  if type(trainer) == "table" then require(ROOT .. "PhoneBook").countBattle(save, trainer.memberId) end
  local result = payload.result or core.outcome
  if result ~= "win" then return end
  Counters.add(save, core.wild and "wildKOs" or "trainerWins")
end

function Counters.apply(mod, Log)
  local function save() return mod.game and mod.game.save end
  mod.events:on("battle.started", function(p) Counters.onStarted(save(), p) end)
  mod.events:on("battle.ended", function(p) Counters.onEnded(save(), p) end)
  mod.events:on("pokemon.caught", function()
    local s = save()
    if s then Counters.add(s, "caught") end
  end)
  mod.events:on("egg.hatched", function()
    local s = save()
    if s then Counters.add(s, "hatched") end
  end)
  mod.events:on("world.stepped", function()
    local s = save()
    if s then Counters.add(s, "steps") end
  end)
  if Log then Log.say("counters: trainer wins, wild knock-outs, catches, eggs, shinies met, steps") end
end

return Counters
