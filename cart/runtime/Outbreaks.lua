-- The daily outbreaks.
--
-- Not Polished's (Polished keeps Crystal's phone swarms, which the engine
-- already runs; this is the cart's own, after the later games' mass
-- outbreaks).  Every day one route has an outbreak of one species:
--
--   * the route: a route with grass of Johto (the cache's `regions`), and
--     of Kanto too once the player has entered the Hall of Fame; the Orange
--     Islands never;
--   * the species: one met in the wild somewhere (the grass, the water, the
--     swarms, the rods, the trees and the rocks; its plain form), none of
--     the "no eggs" group (the legendaries, Unown, the babies), none the
--     route already has, and none too far evolved or too strong for the
--     route's level (OutbreakLevels.lua: no Arbok at level 3);
--   * both from a hash of the day (BugContest.now, the engine's wCurDay)
--     and the trainer ID, so the day's outbreak is the same all day and
--     differs between players;
--   * the outbreak takes the third grass slot (20%) of the route, morning,
--     day and night, at that slot's level; the slot's form, if it had one,
--     is dropped while the outbreak lasts.  The next day the route gets its
--     slot back.
--
-- With RANDOMIZER Wild or All, the species is mapped like any other slot
-- (phase 19's band mapping), so the radio, the DexNav and the grass agree.
--
-- Oak's Pokemon Talk tells it: the first of Oak's lines on a day it is not
-- told yet ("Oak: Yanma / may be seen around / Route 35.") names the
-- outbreak in place of the roll; the rest of the program is the engine's.
-- The DexNav marks the row with a "!" at column 15, and the status row
-- reads "OUTBREAK Yanma" while the cursor is on it.  Catching one counts
-- for RECORDS 2's OUTBREAK (`save.gleamingOutbreak.caught`).
--
-- Mechanisms: a write into data.gen2Encounters.grass (the same tables
-- Encounters.lua relevels and Randomizer.lua maps), on `map.entered`,
-- `save.loaded` and `game.ready`, after the randomizer; the radio's
-- PrintRadioLine (Pokegear.Radio.printLine, already wrapped by
-- RadioTexts.lua); the `pokemon.caught` event.
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Outbreaks"):gsub("Outbreaks$", "")

local Levels = require(ROOT .. "OutbreakLevels")

local Outbreaks = {}

-- EXTRAS (Options.extrasOn) takes it away with the rest of the extras.
local function extrasOn(save)
  local ok, Options = pcall(require, ROOT .. "Options")
  return not ok or Options.extrasOn(save)
end

Outbreaks.KEY = "gleamingOutbreak"
Outbreaks.SLOT = 3
Outbreaks.TODS = { "MORN", "DAY", "NITE" }
Outbreaks.MARK = "!"
Outbreaks.MARK_COLUMN = 15
Outbreaks.SOURCES = { "grass", "water", "swarmGrass", "swarmWater", "fishGroups", "treeSets" }

-- A small integer hash (a MINSTD step on each input), stable across Lua
-- versions: every value stays below 2^31.  The answer is the high bits
-- (the low bits are the weaker), 0 to 32767.
function Outbreaks.hash(...)
  local h = 2166136261 % 2147483647
  for _, v in ipairs({ ... }) do
    v = math.floor(tonumber(v) or 0) % 2147483647
    h = (h * 31 + v) % 2147483647
    h = (h * 48271) % 2147483647  -- MINSTD: the product stays below 2^53
  end
  return math.floor(h / 65536)
end

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- Every plain species in the tables of `kinds` (default SOURCES).
local function speciesIn(encounters, kinds)
  local out, seen = {}, {}
  local function walk(t)
    if type(t) ~= "table" or seen[t] then return end
    seen[t] = true
    if type(t.species) == "string" and not t.form then out[t.species] = true end
    for _, v in pairs(t) do
      if type(v) == "table" then walk(v) end
    end
  end
  for _, kind in ipairs(kinds or Outbreaks.SOURCES) do walk(encounters[kind]) end
  return out
end

-- The pools, from the cache's encounters.lua and pokemon rows:
-- { routes = { johto = {...}, kanto = {...} }, species = {...},
--   onRoute = { map -> { species -> true } }, slot = { map -> level bytes },
--   levels = OutbreakLevels' { reach, met, base } }, every list sorted.
function Outbreaks.build(encounters, pokemon)
  encounters, pokemon = encounters or {}, pokemon or {}
  local regions = encounters.regions or {}
  local routes = { johto = {}, kanto = {} }
  local onRoute, slotBytes = {}, {}
  for _, map in ipairs(sortedKeys(encounters.grass or {})) do
    local region = tostring(regions[map] or ""):lower()
    local row = encounters.grass[map]
    if map:match("^ROUTE_") and routes[region] and row.slots then
      routes[region][#routes[region] + 1] = map
      local here = {}
      for _, list in pairs(row.slots) do
        for _, slot in ipairs(list) do
          if slot.species then here[slot.species] = true end
        end
      end
      for _, kind in ipairs({ "water", "swarmGrass", "swarmWater" }) do
        local other = encounters[kind] and encounters[kind][map]
        if other then
          for s in pairs(speciesIn({ x = other }, { "x" })) do here[s] = true end
        end
      end
      onRoute[map] = here
      slotBytes[map] = Levels.slotBytes(row, Outbreaks.SLOT, Outbreaks.TODS)
    end
  end
  local species = {}
  for _, id in ipairs(sortedKeys(speciesIn(encounters))) do
    local def = pokemon[id]
    local none = false
    for _, g in ipairs(type(def) == "table" and def.eggGroups or {}) do
      if tostring(g):match("NONE") then none = true end
    end
    if type(def) == "table" and not none then species[#species + 1] = id end
  end
  local levels = { reach = Levels.reach(pokemon), met = Levels.met(encounters, Outbreaks.SOURCES),
    base = encounters.badgeBaseLevels or {} }
  return { routes = routes, species = species, onRoute = onRoute, slot = slotBytes, levels = levels }
end

-- The day's outbreak: { map, species, day } (the cache's species), or nil.
function Outbreaks.pick(pools, day, trainerId, kanto, badges)
  if not pools then return nil end
  local list = {}
  for _, m in ipairs(pools.routes.johto or {}) do list[#list + 1] = m end
  if kanto then
    for _, m in ipairs(pools.routes.kanto or {}) do list[#list + 1] = m end
  end
  if #list == 0 then return nil end
  local h = Outbreaks.hash(day, trainerId)
  local map = list[h % #list + 1]
  local here = pools.onRoute[map] or {}
  local low, high = Levels.range(pools.slot[map], badges or 0, pools.levels.base)
  local choices = {}
  for _, s in ipairs(pools.species) do
    if not here[s] and Levels.fits(pools.levels, s, low, high, badges or 0) then choices[#choices + 1] = s end
  end
  if #choices == 0 then return nil end
  local species = choices[Outbreaks.hash(h, day) % #choices + 1]
  return { map = map, species = species, day = day }
end

Outbreaks.state = { pools = nil, forms = nil, swapped = nil }

local function today()
  return GameClock.today()
end

local function hofEntered(save)
  local ok, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  return ok and HallOfFame.hasEntered and HallOfFame.hasEntered(save) and true or false
end

local function randomizer()
  local ok, R = pcall(require, ROOT .. "Randomizer")
  return ok and R or nil
end

-- The badges the day's outbreak is chosen with: the ones the player had
-- when the day was first asked about, so a badge won today changes the
-- species tomorrow and not at noon.
function Outbreaks.badges(save, day)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  local now = ok and Whiteout.badgeCount(save) or 0
  local rec = Outbreaks.record(save)
  if rec.badgeDay ~= day then rec.badgeDay, rec.badges = day, now end
  return rec.badges or now
end

-- The outbreak in play for `save` (the species as met: mapped when the
-- randomizer maps the wild), or nil.
function Outbreaks.today(save, day)
  if type(save) ~= "table" or not extrasOn(save) then return nil end
  local player = save.player or {}
  day = day or today()
  local o = Outbreaks.pick(Outbreaks.state.pools, day, tonumber(player.id) or 0, hofEntered(save),
    Outbreaks.badges(save, day))
  if not o then return nil end
  local R = randomizer()
  o.met = (R and R.state.map) and R.mapped(R.state.map, o.species) or o.species
  return o
end

function Outbreaks.record(save)
  local t = save[Outbreaks.KEY]
  if type(t) ~= "table" then
    t = {}
    save[Outbreaks.KEY] = t
  end
  return t
end

-- Puts back the slots the last outbreak took.
function Outbreaks.restore(grass)
  local s = Outbreaks.state.swapped
  if not s then return end
  local row = grass and grass[s.map]
  for tod, original in pairs(s.slots) do
    if row and row.slots and row.slots[tod] then row.slots[tod][Outbreaks.SLOT] = original end
  end
  local forms = Outbreaks.state.forms
  local byTod = forms and forms.grass and forms.grass[s.map]
  for tod, form in pairs(s.forms) do
    if byTod and byTod[tod] then byTod[tod][Outbreaks.SLOT] = form end
  end
  Outbreaks.state.swapped = nil
end

-- Writes the outbreak into the third slot of its route (a new slot table
-- at the old one's level; the old one kept to be put back).  `o` nil only
-- restores.
function Outbreaks.write(grass, o)
  Outbreaks.restore(grass)
  local row = o and grass and grass[o.map]
  if not (row and row.slots) then return false end
  local s = { map = o.map, slots = {}, forms = {} }
  local forms = Outbreaks.state.forms
  local byTod = forms and forms.grass and forms.grass[o.map]
  for _, tod in ipairs(Outbreaks.TODS) do
    local list = row.slots[tod]
    local old = list and list[Outbreaks.SLOT]
    if old then
      s.slots[tod] = old
      list[Outbreaks.SLOT] = { species = o.met or o.species, level = old.level, outbreak = true }
      if byTod and byTod[tod] and byTod[tod][Outbreaks.SLOT] then
        s.forms[tod] = byTod[tod][Outbreaks.SLOT]
        byTod[tod][Outbreaks.SLOT] = nil
      end
    end
  end
  Outbreaks.state.swapped = s
  return next(s.slots) ~= nil
end

-- The live tables for the game in play: the randomizer's mapping first
-- (it collects the slots once, from the cache's species), then the day's.
function Outbreaks.refresh(game)
  local data = game and game.data
  local grass = data and data.gen2Encounters and data.gen2Encounters.grass
  if not grass then return nil end
  local R = randomizer()
  if R and R.refresh then R.refresh(game) end
  local o = Outbreaks.today(game.save)
  local s = Outbreaks.state.swapped
  if s and o and s.map == o.map and s.species == o.met then
    -- The levels follow the badges (Encounters.lua relevels the old slots).
    local row = grass[o.map]
    for tod, old in pairs(s.slots) do
      local slot = row and row.slots and row.slots[tod] and row.slots[tod][Outbreaks.SLOT]
      if slot and slot.outbreak then slot.level = old.level end
    end
    return o
  end
  Outbreaks.write(grass, o)
  if Outbreaks.state.swapped then Outbreaks.state.swapped.species = o.met end
  return o
end

-- Oak's first line of the day: the text and the vars swapped for the
-- outbreak's.  Returns the new text, or nil to leave the line alone.
function Outbreaks.oakLine(R, text, nextLine, save, o)
  if nextLine ~= "OAKS_POKEMON_TALK_5" or not (o and save) then return nil end
  local rec = Outbreaks.record(save)
  if rec.told == o.day then return nil end
  local landmark = R.data and R.data.mapLandmark and R.data.mapLandmark[o.map]
  if landmark == nil then return nil end
  rec.told = o.day
  local old = R.vars and R.vars.species
  R.vars = R.vars or {}
  R.vars.species = o.met
  R.vars.landmark = landmark
  local s, e
  if old then s, e = tostring(text):find(tostring(old), 1, true) end
  if s then return tostring(text):sub(1, s - 1) .. o.met .. tostring(text):sub(e + 1) end
  return tostring(text) .. o.met
end

-- The DexNav's row: whether `species` on `mapId` is the day's outbreak.
function Outbreaks.isOutbreak(save, mapId, species)
  local o = Outbreaks.today(save)
  return o ~= nil and o.map == mapId and o.met == species
end

function Outbreaks.statusText(name)
  local text = "OUTBREAK " .. tostring(name or "")
  if #text > 18 then return "OUTBREAK!" end
  return text
end

function Outbreaks.onCaught(save, mapId, species)
  if not (save and species) then return false end
  if Outbreaks.isOutbreak(save, mapId, species) then
    Outbreaks.record(save).caught = true
    return true
  end
  return false
end

function Outbreaks.apply(mod, cache, Log)
  local ok, encounters = pcall(cache.data, cache, "encounters")
  local okP, pokemon = pcall(cache.data, cache, "pokemon")
  if not (ok and type(encounters) == "table") then
    if Log then Log.say("outbreaks: no encounters table") end
    return false
  end
  pokemon = okP and type(pokemon) == "table" and (pokemon.pokemon or pokemon) or {}
  Outbreaks.state.pools = Outbreaks.build(encounters, pokemon)
  Outbreaks.state.forms = require(ROOT .. "Forms").state.slotForms
  local function refresh() Outbreaks.refresh(mod.game) end
  mod.events:on("map.entered", refresh)
  mod.events:on("save.loaded", refresh)
  mod.events:on("game.ready", refresh)
  mod.events:on("pokemon.caught", function(p)
    local game = mod.game
    local map = game and game.world and game.world.map
    Outbreaks.onCaught(game and game.save, map and map.id, p and p.species)
  end)
  local okG, Pokegear = Patch.require("src.ui.gen2.Pokegear")
  local Radio = okG and type(Pokegear) == "table" and Pokegear.Radio
  if Radio and Radio.printLine then
    local printLine = Patch.original(Radio, "printLine")
    Patch.wrap(Radio, "printLine", function(R, text, nextLine, ...)
      local game = mod.game
      local save = game and game.save
      if nextLine == "OAKS_POKEMON_TALK_5" and save then
        local swapped = Outbreaks.oakLine(R, text, nextLine, save, Outbreaks.today(save))
        if swapped then text = swapped end
      end
      return printLine(R, text, nextLine, ...)
    end)
  end
  local p = Outbreaks.state.pools
  if Log then
    Log.say("outbreaks: %d Johto and %d Kanto routes, %d species", #p.routes.johto, #p.routes.kanto, #p.species)
  end
  return true
end

return Outbreaks
