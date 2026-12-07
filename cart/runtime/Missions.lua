-- The daily missions.
--
-- Not Polished's: the cart's own.  Every day three missions, drawn from the
-- day number and the trainer ID (as the outbreak is: a reload never rerolls
-- them), from this pool:
--
--   trainers   win 3 or 5 trainer battles
--   wild       knock out 10 or 20 wild Pokemon
--   catch      catch 2 or 3 Pokemon
--   type       catch a Pokemon of one type (a type the reachable routes'
--              wild Pokemon have)
--   hatch      hatch an egg
--   steps      walk 1,000 or 2,000 steps
--   fish       catch 2 Pokemon by fishing (with a rod in the bag)
--   facility   win 3 battles in a battle facility (once the player has
--              entered the Battle Tower)
--
-- A mission's progress is a counter's value now minus its value when the
-- day's missions were drawn: Counters.lua's (trainer wins, wild knock-outs,
-- catches, eggs, steps) and three of this module's (the type catches, the
-- fishing catches, the facility wins; `save.gleamingMissionCounts`).
--
-- Done: at the next settled moment on the map, a box "Mission complete!" and
-- the reward: an item drawn with the mission (Rare Candy, Bottle Cap, PP Up,
-- Nugget, an Exp. Candy by badges once the player has the Candy Jar (a Potion or a Poke Ball before),
-- Ability Capsule, or a berry) to the bag, or to
-- the PC's items when the bag has no room, and 3 Battle Points.  A mission
-- not finished is gone at the next day's draw; nothing carries over.
--
-- The missions start with the Pokegear.  They are read on a board the cart
-- adds to every Pokemon Center (the picture on the wall left of the
-- Pokemon Journal) and on the AGENDA card (ui/Agenda.lua).
--
-- Mechanisms: the `pokemon.caught`, `battle.ended` and `map.entered`
-- events, Snapshot.onStep (the reward's box), a bg event with a
-- one-command script on each Center's map (the GoldenrodPeople.lua
-- precedent), the script link's own command.
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Missions"):gsub("Missions$", "")

local Missions = {}

-- EXTRAS (Options.extrasOn) takes it away with the rest of the extras.
local function extrasOn(save)
  local ok, Options = pcall(require, ROOT .. "Options")
  return not ok or Options.extrasOn(save)
end

Missions.KEY = "gleamingMissions"
Missions.COUNTS = "gleamingMissionCounts"
Missions.COUNT = 3
Missions.BP = 3
Missions.OP = "cart_missions"
Missions.SCRIPT = "cart:missions:board"
Missions.STAR = "★"

-- kind -> { the counter, the N choices, the board's line, the AGENDA's label }
Missions.KINDS = {
  trainers = { counter = "trainerWins", ns = { 3, 5 }, line = "Beat %d trainers.", label = "Trainers" },
  wild = { counter = "wildKOs", ns = { 10, 20 }, line = "Beat %d wild mons.", label = "Wild KOs" },
  catch = { counter = "caught", ns = { 2, 3 }, line = "Catch %d Pokémon.", label = "Catch" },
  type = { own = true, ns = { 1 }, line = "Catch 1 %s.", label = "Catch %s" },
  hatch = { counter = "hatched", ns = { 1 }, line = "Hatch an Egg.", label = "Hatch" },
  steps = { counter = "steps", ns = { 1000, 2000 }, line = "Walk %d steps.", label = "Steps" },
  fish = { own = true, ns = { 2 }, line = "Fish up %d Pokémon.", label = "Fishing", needs = "rod" },
  facility = { own = true, ns = { 3 }, line = "%d facility wins.", label = "Facility", needs = "facility" },
}
Missions.ORDER = { "trainers", "wild", "catch", "type", "hatch", "steps", "fish", "facility" }

-- The rewards (default tier list); "BERRY" draws one of the ROM's berries.
-- "EXP_CANDY" is an Exp. Candy by badges (CANDY_TIERS).
Missions.REWARDS = { "RARE_CANDY", "BOTTLE_CAP", "PP_UP", "NUGGET", "EXP_CANDY", "EXP_CANDY",
  "ABILITY_CAP", "BERRY" }
-- Playtest (2026-11-16): an Exp. Candy M (3,000 exp.) on the first routes
-- was too much free experience, and Polished keeps the candies in the
-- Candy Jar (CandyJar.lua), so before the jar the reward went where the
-- player could not see it.  Now: a candy only with the Candy Jar in the
-- bag (otherwise a Potion or a Poke Ball, gpicart's pick), and its size by badges: S under 4 badges, M
-- under 8, then M or L.
Missions.NO_JAR = { "POTION", "POKE_BALL" }
Missions.CANDY_TIERS = {
  { below = 4, items = { "EXP_CANDY_S" } },
  { below = 8, items = { "EXP_CANDY_M" } },
  { items = { "EXP_CANDY_M", "EXP_CANDY_L" } },
}

-- The candy for `badges` (a pick from the tier with `roll`).
function Missions.candyFor(badges, roll)
  badges = tonumber(badges) or 0
  for _, tier in ipairs(Missions.CANDY_TIERS) do
    if not tier.below or badges < tier.below then
      return tier.items[((tonumber(roll) or 0) % #tier.items) + 1]
    end
  end
end

Missions.RODS = { "OLD_ROD", "GOOD_ROD", "SUPER_ROD" }
Missions.FACILITY_MAPS = { "^BATTLE_TOWER_BATTLE_ROOM$", "^BATTLE_FACTORY_BATTLE_ROOM$",
  "^CART_HALL_ROOM$", "^CART_ARCADE_ROOM$", "^CART_TRIAL_ISLE_ROOM$" }

Missions.TEXT = {
  header = "DAILY MISSIONS\nEach: item + 3 BP.",
  none = "No missions yet.\nGet a Pokégear!",
  off = "No missions: the\nEXTRAS are off.",
  done = "Done!",
  sofar = "So far: %d/%d.",
  complete = "Mission complete!\fGot %s\nand %d BP!",
  toPc = "Mission complete!\fGot %s and\n%d BP! The item\fwent to the PC.",
}

local function hash(...)
  return require(ROOT .. "Outbreaks").hash(...)
end

-- "FIGHTING" -> "Fighting"; Polished's PSYCHIC_TYPE -> "Psychic".
function Missions.typeName(t)
  t = tostring(t or ""):gsub("_TYPE$", "")
  return t:sub(1, 1) .. t:sub(2):lower()
end

-- ------------------------------------------------------------ the draw

-- Three distinct kinds for (day, trainer ID).  ctx: { rod = bool,
-- facility = bool, types = { sorted type ids }, berries = { sorted ids } }.
-- Returns rows { kind, n, type, item }.
function Missions.draw(day, tid, ctx)
  ctx = ctx or {}
  local kinds = {}
  for _, kind in ipairs(Missions.ORDER) do
    local k = Missions.KINDS[kind]
    local ok = true
    if k.needs == "rod" and not ctx.rod then ok = false end
    if k.needs == "facility" and not ctx.facility then ok = false end
    if kind == "type" and not (ctx.types and #ctx.types > 0) then ok = false end
    if ok then kinds[#kinds + 1] = kind end
  end
  local rows = {}
  for i = 1, math.min(Missions.COUNT, #kinds) do
    local pick = (hash(day, tid, 101, i) % #kinds) + 1
    local kind = table.remove(kinds, pick)
    local k = Missions.KINDS[kind]
    local row = { kind = kind, n = k.ns[(hash(day, tid, 202, i) % #k.ns) + 1] }
    if kind == "type" then row.type = ctx.types[(hash(day, tid, 303, i) % #ctx.types) + 1] end
    local item = Missions.REWARDS[(hash(day, tid, 404, i) % #Missions.REWARDS) + 1]
    if item == "EXP_CANDY" then
      if ctx.candyJar then
        item = Missions.candyFor(ctx.badges, hash(day, tid, 606, i))
      else
        item = Missions.NO_JAR[(hash(day, tid, 606, i) % #Missions.NO_JAR) + 1]
      end
    end
    if item == "BERRY" then
      local berries = ctx.berries or {}
      item = #berries > 0 and berries[(hash(day, tid, 505, i) % #berries) + 1] or "ORAN_BERRY"
    end
    row.item = item
    rows[#rows + 1] = row
  end
  return rows
end

-- ------------------------------------------------------------ the counters

function Missions.counts(save)
  local t = save[Missions.COUNTS]
  if type(t) ~= "table" then
    t = { types = {} }
    save[Missions.COUNTS] = t
  end
  t.types = type(t.types) == "table" and t.types or {}
  return t
end

-- The counter a row reads, now.
function Missions.counter(save, row)
  local k = Missions.KINDS[row.kind]
  if not k then return 0 end
  if not k.own then return require(ROOT .. "Counters").get(save, k.counter) end
  local c = Missions.counts(save)
  if row.kind == "type" then return tonumber(c.types[row.type]) or 0 end
  return tonumber(c[row.kind]) or 0
end

function Missions.progress(save, row)
  return math.max(0, math.min(row.n, Missions.counter(save, row) - (row.base or 0)))
end

-- A catch: the type and the fishing counters.
function Missions.onCaught(save, mon, fishing)
  if type(save) ~= "table" then return end
  local c = Missions.counts(save)
  if fishing then c.fish = (tonumber(c.fish) or 0) + 1 end
  for _, t in ipairs(type(mon) == "table" and mon.types or {}) do
    c.types[t] = (tonumber(c.types[t]) or 0) + 1
  end
end

function Missions.facilityMap(mapId)
  if type(mapId) ~= "string" then return false end
  for _, p in ipairs(Missions.FACILITY_MAPS) do
    if mapId:find(p) then return true end
  end
  return false
end

-- ------------------------------------------------------------ the day's record

Missions.state = { ctx = nil, pending = {}, showing = false }

local function today()
  return GameClock.today()
end
Missions.today = today

-- The draw's context for `save`: a rod in the bag, the Tower entered, the
-- reachable routes' types (Johto, Kanto too after the Hall of Fame).
function Missions.context(save, data)
  local ctx = { berries = Missions.state.berries or {} }
  local inv = save.inventory or {}
  for _, rod in ipairs(Missions.RODS) do
    if (tonumber(inv[rod]) or 0) > 0 then ctx.rod = true end
  end
  ctx.facility = type(save.cartTowerStreaks) == "table"
  ctx.candyJar = (tonumber(inv.CANDY_JAR) or 0) > 0
  local player = save.player or {}
  local badges = 0
  for _, flags in ipairs({ player.badges or {}, player.kantoBadges or {} }) do
    for _, has in pairs(flags) do if has then badges = badges + 1 end end
  end
  ctx.badges = badges
  local Outbreaks = require(ROOT .. "Outbreaks")
  local pools = Outbreaks.state and Outbreaks.state.pools
  local seen, types = {}, {}
  if pools and data and data.pokemon then
    local ok, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
    local hof = ok and HallOfFame.hasEntered and HallOfFame.hasEntered(save)
    local maps = {}
    for _, m in ipairs(pools.routes.johto or {}) do maps[#maps + 1] = m end
    if hof then for _, m in ipairs(pools.routes.kanto or {}) do maps[#maps + 1] = m end end
    for _, m in ipairs(maps) do
      for species in pairs(pools.onRoute[m] or {}) do
        local def = data.pokemon[species]
        for _, t in ipairs(def and def.types or {}) do
          if not seen[t] then seen[t] = true types[#types + 1] = t end
        end
      end
    end
  end
  table.sort(types)
  ctx.types = types
  return ctx
end

-- Today's record, drawn (with each row's base) when the day changed.
-- Returns nil before the Pokegear.
function Missions.record(save, data, day)
  if type(save) ~= "table" or not extrasOn(save) then return nil end
  if not Missions.started(save) then return nil end
  day = day or today()
  local rec = save[Missions.KEY]
  if type(rec) == "table" and rec.day == day and type(rec.rows) == "table" then return rec end
  local player = save.player or {}
  local rows = Missions.draw(day, tonumber(player.id) or 0, Missions.context(save, data))
  for _, row in ipairs(rows) do row.base = Missions.counter(save, row) end
  rec = { day = day, rows = rows }
  save[Missions.KEY] = rec
  return rec
end

-- The Pokegear: the engine's flag, or the save's overrides.
function Missions.started(save)
  if save.pokegearReceived == true then return true end
  if type(save.pokegearFlags) == "table" and next(save.pokegearFlags) then return true end
  local game = Missions.state.game
  local world = game and game.world
  if world and world.engineFlag and world.engineFlagId then
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId("ENGINE_POKEGEAR", 4)) end)
    if ok and on then return true end
  end
  return ((save.inventory or {}).POKEGEAR or 0) > 0
end

-- The board's pages.
function Missions.boardText(save, data, day)
  local rec = Missions.record(save, data, day)
  if not rec then
    return { (type(save) == "table" and not extrasOn(save)) and Missions.TEXT.off or Missions.TEXT.none }
  end
  local pages = { Missions.TEXT.header }
  for _, row in ipairs(rec.rows) do
    local k = Missions.KINDS[row.kind]
    local line = row.kind == "type" and k.line:format(Missions.typeName(row.type)) or k.line:format(row.n)
    local p = Missions.progress(save, row)
    pages[#pages + 1] = line .. "\n" .. ((row.done or p >= row.n) and Missions.TEXT.done
      or Missions.TEXT.sofar:format(p, row.n))
  end
  return pages
end

-- The AGENDA's rows (ui/Agenda.lua): { { label, p, n, done, map } }, one
-- a mission, or nil before the first draw.  A facility mission points at
-- the Battle Tower.
Missions.AGENDA_MAPS = { facility = "BATTLE_TOWER_OUTSIDE" }

function Missions.agendaList(save, data, day)
  local rec = Missions.record(save, data, day)
  if not rec then return nil end
  local out = {}
  for _, row in ipairs(rec.rows) do
    local k = Missions.KINDS[row.kind]
    local label = row.kind == "type" and k.label:format(Missions.typeName(row.type)) or k.label
    local p = Missions.progress(save, row)
    out[#out + 1] = { label = label, p = math.min(p, row.n), n = row.n, done = (row.done or p >= row.n) or nil,
      map = Missions.AGENDA_MAPS[row.kind] }
  end
  return out
end

-- ------------------------------------------------------------ the reward

local function itemName(data, id)
  local def = data and data.items and data.items[id]
  return (def and def.name) or id
end

-- Pays the rows that are done and not paid; returns the boxes to show.
-- `give(id)` puts the item in the bag and answers true, or false when the
-- bag has no room; `pc(id)` puts it in the PC.
function Missions.pay(save, data, give, pc, day)
  local rec = Missions.record(save, data, day)
  if not rec then return {} end
  local boxes = {}
  for _, row in ipairs(rec.rows) do
    if not row.done and Missions.progress(save, row) >= row.n then
      row.done = true
      local name = itemName(data, row.item)
      local inBag = give(row.item)
      if not inBag then pc(row.item) end
      save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + Missions.BP)
      boxes[#boxes + 1] = (inBag and Missions.TEXT.complete or Missions.TEXT.toPc):format(name, Missions.BP)
    end
  end
  return boxes
end

function Missions.step(game)
  local save = game and game.save
  if not save then return end
  local Snapshot = require(ROOT .. "Snapshot")
  local st = Missions.state
  if not Snapshot.settled(game) then return end
  if #st.pending == 0 and not st.showing then
    local Bag = require("src.inventory.Bag")
    local Items = require(ROOT .. "Items")
    local data = game.data
    local boxes = Missions.pay(save, data, function(id)
      return Bag.add(save, Items.engineId(id), 1, data) and true or false
    end, function(id)
      Bag.pcAdd(save, Items.engineId(id), 1, data)
    end)
    for _, b in ipairs(boxes) do st.pending[#st.pending + 1] = b end
  end
  if #st.pending == 0 or st.showing then return end
  local world = game.world
  if not (world and world.showText) then return end
  local line = table.remove(st.pending, 1)
  st.showing = true
  world:showText(line, function() st.showing = false end)
end

-- ------------------------------------------------------------ the board

-- The board's bg event: the wall picture one tile up and one left of the
-- Pokemon Journal (every Center's (10,1) bookshelf), read from below.
function Missions.install(maps, scripts)
  local added = 0
  for id, def in pairs(maps or {}) do
    if type(id) == "string" and id:match("POKECENTER_1F$") and type(def) == "table" then
      local journal
      for _, bg in ipairs(def.bgEvents or {}) do
        if bg.x == 10 and bg.y == 1 then journal = bg end
        if bg.cartMissions then journal = nil break end
      end
      if journal then
        def.bgEvents[#def.bgEvents + 1] = {
          x = journal.x - 1, y = journal.y - 1, kind = 1, polishedKind = 1, event = "BGEVENT_UP",
          scriptKey = Missions.SCRIPT, cartMissions = true,
        }
        added = added + 1
      end
    end
  end
  if scripts then
    scripts[Missions.SCRIPT] = { { op = "opentext" }, { op = Missions.OP }, { op = "closetext" }, { op = "end" } }
  end
  return added
end

function Missions.apply(mod, link, Log, cache)
  local game = mod.game
  Missions.state.game = game
  local data = game and game.data
  local berries = {}
  local okI, items = pcall(function() return cache and cache:data("items") end)
  for id, def in pairs(okI and type(items) == "table" and items or {}) do
    if type(def) == "table" and def.pocket == "BERRIES" and def.price and def.price > 0 then berries[#berries + 1] = id end
  end
  table.sort(berries)
  Missions.state.berries = berries
  local added = 0
  if data then added = Missions.install(data.gen2Maps, data.gen2Scripts) end
  if link and link.OWN then
    link.OWN[Missions.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if not vm then return nil end
      local g = mod.game
      for _, page in ipairs(Missions.boardText(g and g.save, g and g.data)) do vm:showRaw(page) end
      return nil
    end
  end
  if mod.events then
    mod.events:on("pokemon.caught", function(p)
      local g = mod.game
      local save = g and g.save
      if not save then return end
      local battle = p and p.battle
      local Battle = package.loaded["src.battle.gen2.Battle"]
      local fishing = battle and Battle and battle.battleType ~= nil and battle.battleType == Battle.BATTLETYPE_FISH
      Missions.onCaught(save, p and p.mon, fishing)
    end)
    mod.events:on("battle.ended", function(p)
      local g = mod.game
      local save = g and g.save
      local b = p and p.battle
      if not (save and type(b) == "table" and type(b.battle) == "table") then return end
      local core = b.battle
      if Missions.state.seen and Missions.state.seen[core] then return end
      Missions.state.seen = Missions.state.seen or setmetatable({}, { __mode = "k" })
      Missions.state.seen[core] = true
      if core.wild or (p.result or core.outcome) ~= "win" then return end
      local world = g.world
      local mapId = world and world.map and world.map.id
      if Missions.facilityMap(mapId) then
        local c = Missions.counts(save)
        c.facility = (tonumber(c.facility) or 0) + 1
      end
    end)
    local function touch()
      local g = mod.game
      Missions.state.game = g
      if g and g.save then pcall(Missions.record, g.save, g.data) end
    end
    mod.events:on("map.entered", touch)
    mod.events:on("save.loaded", function() Missions.state.pending = {} Missions.state.showing = false touch() end)
    mod.events:on("game.ready", touch)
  end
  require(ROOT .. "Snapshot").onStep(Missions.step)
  if Log then Log.say("missions: three a day, a board in %d Pokemon Centers, %d berries in the rewards",
    added, #berries) end
  return added
end

return Missions
