-- Battles from the debug menu (docs/dev/debug-menu-plan.md, decision 7):
-- fight any trainer row of the cache, or a wild Pokemon of a chosen species
-- and level, from where the player stands.  The tool for reviewing the boss
-- sets (docs/dev/boss-sets-plan.md) by hand.
--
-- The page has three tabs:
--
--   Bosses     the classes Scaling.isBoss names (the leaders, the Elite
--              Four, the rivals, the executives, the named characters), in
--              the cache's class order
--   Trainers   every other class with rows
--   Wild       species, level, shiny, then "Fight"
--
-- A class with one row fights at once; one with more opens its rows (the
-- member number, the name and the team's size and top level as the cache
-- has them, before the difficulty).  Every row of every class of the cache
-- is in exactly one list (BattleTest.classes).
--
-- The battle is built as a script's `startbattle` builds it
-- (World:startScriptedBattle): the record from World:trainerParty, the
-- party from Trainers.party, so the cart's `trainer.party` chain (LEVEL
-- SCALING, DIFFICULTY, the boss sets) gives the team the story would on
-- the current options and badges.  Its type is BATTLETYPE_CANLOSE: a loss
-- does not white out, the player stays where they stood.
--
-- What the battle leaves (BattleTest.snapshot / BattleTest.restore), win or
-- lose:
--   * the same      the money and Mom's, every event flag (so the
--                   trainer's), the cart's counters and the phone book's
--                   battle counts
--   * off for the   NUZLOCKE and RETRY BOSSES (a debug loss kills nothing
--     battle        and asks nothing)
--   * the party     with "Party after: As before" (the default) the
--                   party, its HP, PP, experience and held items, and the
--                   bag, as before the battle; a Pokemon caught in a wild
--                   battle is kept.  "Keeps changes" leaves them as the
--                   battle did.
local MODULE = ...
local BASE = (MODULE or "cart.debug.BattleTest"):gsub("debug%.BattleTest$", "")
local DebugList = require(BASE .. "debug.DebugList")
local DebugNumber = require(BASE .. "debug.DebugNumber")

local BattleTest = {}

BattleTest.ORDER = 30
BattleTest.TABS = { "Bosses", "Trainers", "Wild" }
BattleTest.BATTLETYPE_CANLOSE = 1
-- The options a debug battle turns off while it lasts.
BattleTest.OPTIONS_OFF = { "nuzlocke", "retryBosses" }
-- The save's keys the battle leaves as they were (besides the money and
-- the flags): the cart's counters and the phone book's battle counts.
BattleTest.SAVE_KEYS = { "gleamingCounters", "gleamingPhoneBattles" }

BattleTest.state = {
  tab = 1, restoreParty = true,
  wild = { species = "PIKACHU", level = 50, shiny = false },
}

local function deepCopy(v, seen)
  if type(v) ~= "table" then return v end
  seen = seen or {}
  if seen[v] then return seen[v] end
  local out = {}
  seen[v] = out
  for k, x in pairs(v) do out[deepCopy(k, seen)] = deepCopy(x, seen) end
  return setmetatable(out, getmetatable(v))
end
BattleTest.deepCopy = deepCopy

-- Puts `src`'s fields back on `dst`, the same table (whoever holds it sees
-- the old values).
local function restoreInto(dst, src)
  for k in pairs(dst) do dst[k] = nil end
  for k, v in pairs(src) do dst[k] = deepCopy(v) end
  return dst
end

-- ------------------------------------------------------------ the lists

local function isBoss(class)
  local ok, Scaling = pcall(require, BASE .. "runtime.battle.Scaling")
  return ok and Scaling.isBoss(class) or false
end

-- The classes with their rows, split in bosses and trainers: { bosses =
-- { { id, index, name, rows = { { member, name, id, count, top } } } },
-- trainers = {...} }.  `bossFn(class)` answers whether a class is a boss
-- (Scaling.isBoss by default).  Classes with no rows are left out.
function BattleTest.classes(trainerData, bossFn)
  bossFn = bossFn or isBoss
  local out = { bosses = {}, trainers = {} }
  local list = {}
  for id, class in pairs(type(trainerData) == "table" and trainerData.classes or {}) do
    if type(class) == "table" and type(class.trainers) == "table" and #class.trainers > 0 then
      list[#list + 1] = { id = id, class = class }
    end
  end
  table.sort(list, function(a, b)
    local ia, ib = tonumber(a.class.index) or math.huge, tonumber(b.class.index) or math.huge
    if ia ~= ib then return ia < ib end
    return a.id < b.id
  end)
  for _, e in ipairs(list) do
    local class = e.class
    local entry = { id = e.id, index = class.index, name = class.name or e.id, rows = {} }
    for member, row in ipairs(class.trainers) do
      local top, count = 0, 0
      for _, mon in ipairs(type(row) == "table" and row.party or {}) do
        count = count + 1
        top = math.max(top, tonumber(mon.level) or 0)
      end
      entry.rows[#entry.rows + 1] = { member = member, name = type(row) == "table" and row.name or "?",
        id = type(row) == "table" and row.id or nil, count = count, top = top }
    end
    local boss = bossFn({ id = e.id, index = class.index, boss = class.boss })
    local into = boss and out.bosses or out.trainers
    into[#into + 1] = entry
  end
  return out
end

-- How many rows the lists hold.
function BattleTest.count(groups)
  local n = 0
  for _, key in ipairs({ "bosses", "trainers" }) do
    for _, class in ipairs(groups[key] or {}) do n = n + #class.rows end
  end
  return n
end

-- A row's name: {RIVAL} is the rival's name.
function BattleTest.trainerName(name, save)
  name = tostring(name or "?")
  if name:find("{RIVAL}", 1, true) then
    local rival = type(save) == "table" and type(save.rival) == "table" and save.rival.name or "Silver"
    name = name:gsub("{RIVAL}", function() return rival end)
  end
  return name
end

-- "Lv 19, 4 mons"; "No team" for a row the cache builds elsewhere (the
-- Battle Tower's, the Factory's).
function BattleTest.teamText(row)
  if (row.count or 0) == 0 then return "No team" end
  return ("Lv %d, %d %s"):format(row.top, row.count, row.count == 1 and "mon" or "mons")
end

-- The species for the wild battle, in Pokedex order: { { id, name, dex } }.
-- A name two forms share gets the form's id beside it.
function BattleTest.species(pokemon)
  local out, names = {}, {}
  for id, def in pairs(type(pokemon) == "table" and pokemon or {}) do
    if type(def) == "table" and not def.isEgg and id ~= "EGG" then
      local name = def.name or id
      out[#out + 1] = { id = id, name = name, dex = tonumber(def.dex) or 9999 }
      names[name] = (names[name] or 0) + 1
    end
  end
  table.sort(out, function(a, b)
    if a.dex ~= b.dex then return a.dex < b.dex end
    return a.id < b.id
  end)
  for _, s in ipairs(out) do
    if names[s.name] > 1 then
      local form = s.id:gsub("^[^_]*_?", "")
      s.name = s.name .. (form ~= "" and (" " .. form:sub(1, 1) .. form:sub(2):lower()) or "")
    end
  end
  return out
end

-- ------------------------------------------------------------ the world as it was

-- What the battle may change and must not: { money, mom, events, keys,
-- options, party, bag }.  `world` answers events (Events) or nil.
function BattleTest.snapshot(save, world, restoreParty)
  local snap = { keys = {}, options = {} }
  if type(save) ~= "table" then return snap end
  snap.money = save.player and save.player.money
  snap.mom = save.mom and save.mom.savedMoney
  if world and world.events and world.events.serialize then snap.events = world.events:serialize() end
  for _, key in ipairs(BattleTest.SAVE_KEYS) do snap.keys[key] = { value = deepCopy(save[key]) } end
  local opts = type(save.gleamingOptions) == "table" and save.gleamingOptions or nil
  for _, key in ipairs(BattleTest.OPTIONS_OFF) do snap.options[key] = { value = opts and opts[key] } end
  if restoreParty then
    snap.party = {}
    for i, mon in ipairs(save.party or {}) do snap.party[i] = { ref = mon, copy = deepCopy(mon) } end
    if type(save.inventory) == "table" then snap.bag = deepCopy(save.inventory) end
  end
  return snap
end

-- The options off for the battle (after the snapshot).
function BattleTest.optionsOff(save)
  if type(save) ~= "table" then return end
  if type(save.gleamingOptions) ~= "table" then save.gleamingOptions = {} end
  for _, key in ipairs(BattleTest.OPTIONS_OFF) do save.gleamingOptions[key] = false end
end

function BattleTest.restore(save, world, snap)
  if type(save) ~= "table" or type(snap) ~= "table" then return end
  if save.player and snap.money ~= nil then save.player.money = snap.money end
  if save.mom and snap.mom ~= nil then save.mom.savedMoney = snap.mom end
  if snap.events and world and world.events and world.events.restore then world.events:restore(snap.events) end
  for key, held in pairs(snap.keys or {}) do save[key] = deepCopy(held.value) end
  if type(save.gleamingOptions) == "table" then
    for key, held in pairs(snap.options or {}) do save.gleamingOptions[key] = held.value end
  end
  if snap.party then
    -- The party's own tables, as they were, in their order; a Pokemon that
    -- joined (a catch) stays after them.
    local was, party = {}, {}
    for i, held in ipairs(snap.party) do
      party[i] = restoreInto(held.ref, held.copy)
      was[held.ref] = true
    end
    for _, mon in ipairs(save.party or {}) do
      if not was[mon] then party[#party + 1] = mon end
    end
    save.party = save.party or {}
    for k in pairs(save.party) do save.party[k] = nil end
    for i, mon in ipairs(party) do save.party[i] = mon end
  end
  if snap.bag and type(save.inventory) == "table" then restoreInto(save.inventory, snap.bag) end
end

-- ------------------------------------------------------------ the battles

-- Around a battle: the snapshot before, the restore after.
local function guarded(game, start)
  local save, world = game.save, game.world
  local snap = BattleTest.snapshot(save, world, BattleTest.state.restoreParty)
  BattleTest.optionsOff(save)
  BattleTest.lastResult = nil
  local ok = start(function(outcome)
    BattleTest.restore(save, world, snap)
    BattleTest.lastResult = outcome or "lose"
    if BattleTest.log then BattleTest.log("debug: battle over (%s), the world as before", BattleTest.lastResult) end
  end)
  if not ok then BattleTest.restore(save, world, snap) end
  return ok
end

local function protect(game)
  local Debug = BattleTest.Debug
  if Debug and Debug.protect then Debug.protect(game and game.save) end
end

-- The trainer's battle record, as `startbattle` builds it.
function BattleTest.trainerOpts(game, classIndex, member)
  local world, data = game.world, game.data
  local record = world and world.trainerParty and world:trainerParty(classIndex, member)
  if not record then return nil, "no such trainer" end
  local Trainers = require("src.world.gen2.Trainers")
  local party = Trainers.party(data, record)
  if #party == 0 then return nil, "no team in the cache" end
  local name = BattleTest.trainerName(record.name, game.save)
  local display = (record.className and record.className ~= "") and (record.className .. " " .. name) or name
  return {
    battleType = BattleTest.BATTLETYPE_CANLOSE,
    trainer = {
      class = record.class, classId = record.classId, memberId = record.id,
      name = display, trainerName = name, className = record.className,
      party = party, baseMoney = record.baseMoney, attributes = record.attributes, items = record.items,
    },
  }
end

-- Fights a trainer: the menus close, the battle opens.  Answers ok, why.
function BattleTest.fightTrainer(game, classIndex, member)
  local opts, why = BattleTest.trainerOpts(game, classIndex, member)
  if not opts then return false, why end
  protect(game)
  if game.stack and game.stack.clear then game.stack:clear() end
  if BattleTest.log then
    BattleTest.log("debug: battle with %s (%s, member %d)", opts.trainer.name, tostring(opts.trainer.classId), member)
  end
  return guarded(game, function(done) return game.world:startBattle(opts, done) end)
end

-- The wild Pokemon: species, level, shiny or not.
function BattleTest.wildMon(data, species, level, shiny)
  local Mon = require("src.battle.gen2.Mon")
  local mon = Mon.new(data, species, level, { wild = true, shiny = shiny or nil })
  if not mon then return nil end
  if not shiny then
    mon.shiny = false
    if type(mon.dvs) == "table" then mon.dvs.shiny = false end
  end
  return mon
end

function BattleTest.fightWild(game, species, level, shiny)
  local mon = BattleTest.wildMon(game.data, species, level, shiny)
  if not mon then return false, "cannot build " .. tostring(species) end
  protect(game)
  if game.stack and game.stack.clear then game.stack:clear() end
  if BattleTest.log then
    BattleTest.log("debug: wild %s Lv %d%s", tostring(species), level, shiny and " (shiny)" or "")
  end
  return guarded(game, function(done)
    return game.world:startBattle({ wild = mon, battleType = BattleTest.BATTLETYPE_CANLOSE }, done)
  end)
end

-- ------------------------------------------------------------ the pages

local function partyRow()
  return {
    label = "Party after",
    value = BattleTest.state.restoreParty and "As before" or "Keeps changes",
    colour = BattleTest.state.restoreParty and DebugList.COL.green or nil,
    action = function() BattleTest.state.restoreParty = not BattleTest.state.restoreParty end,
  }
end

local function difficulty(game)
  local ok, Options = pcall(require, BASE .. "runtime.Options")
  local value = ok and Options.get and Options.get(game.save, "difficulty") or nil
  if type(value) ~= "string" then return "" end
  return value:sub(1, 1):upper() .. value:sub(2)
end

local function fail(list, why)
  if list then list:say("Cannot fight: " .. tostring(why), DebugList.COL.red) end
end

-- A class's rows.
function BattleTest.openClass(game, class, title)
  local list = DebugList.new(game, {
    title = title or class.name,
    hint = "A Fight   B Back",
    rows = function()
      local rows = {}
      for _, row in ipairs(class.rows) do
        rows[#rows + 1] = {
          label = ("%d %s"):format(row.member, BattleTest.trainerName(row.name, game.save)),
          value = BattleTest.teamText(row), dim = row.count == 0,
          action = function(l)
            local ok, why = BattleTest.fightTrainer(game, class.index, row.member)
            if not ok then fail(l, why) end
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

local function classRows(game, classes)
  local rows = { partyRow() }
  for _, class in ipairs(classes) do
    local one = #class.rows == 1 and class.rows[1]
    local label = class.name
    if one then label = class.name .. " " .. BattleTest.trainerName(one.name, game.save)
    elseif class.rows[1] then
      -- A boss's class is his own: "Leader Whitney", not "Leader".
      local first = BattleTest.trainerName(class.rows[1].name, game.save)
      local same = true
      for _, r in ipairs(class.rows) do if r.name ~= class.rows[1].name then same = false end end
      if same then label = class.name .. " " .. first end
    end
    rows[#rows + 1] = {
      label = label,
      value = one and BattleTest.teamText(one) or (#class.rows .. " battles"),
      dim = one and one.count == 0,
      action = function(l)
        if one then
          local ok, why = BattleTest.fightTrainer(game, class.index, one.member)
          if not ok then fail(l, why) end
        else
          BattleTest.openClass(game, class, label)
        end
      end,
    }
  end
  return rows
end

-- The wild tab's species list.
function BattleTest.openSpecies(game)
  local species = BattleTest.species(game.data and game.data.pokemon)
  local at = 1
  for i, s in ipairs(species) do if s.id == BattleTest.state.wild.species then at = i end end
  local list = DebugList.new(game, {
    title = "Species",
    index = at,
    hint = "A Pick   L/R Page   B Back",
    rows = function()
      local rows = {}
      for _, s in ipairs(species) do
        rows[#rows + 1] = {
          label = s.name, value = s.dex < 9999 and ("%03d"):format(s.dex) or nil,
          action = function(l)
            BattleTest.state.wild.species = s.id
            l:close()
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

local function speciesName(game, id)
  local def = game.data and game.data.pokemon and game.data.pokemon[id]
  return def and def.name or tostring(id)
end

local function wildRows(game)
  local w = BattleTest.state.wild
  return {
    partyRow(),
    { label = "Species", value = speciesName(game, w.species), action = function() BattleTest.openSpecies(game) end },
    { label = "Level", value = tostring(w.level), action = function()
      DebugNumber.open(game, { title = "Level", label = "Level", value = w.level, min = 1, max = 100,
        onDone = function(v) w.level = v end })
    end },
    { label = "Shiny", value = w.shiny and "Yes" or "No", colour = w.shiny and DebugList.COL.gold or nil,
      action = function() w.shiny = not w.shiny end },
    { label = "Fight", value = ("%s Lv %d"):format(speciesName(game, w.species), w.level),
      colour = DebugList.COL.green,
      action = function(l)
        local ok, why = BattleTest.fightWild(game, w.species, w.level, w.shiny)
        if not ok then fail(l, why) end
      end },
  }
end

function BattleTest.open(game)
  local groups = BattleTest.classes(game.data and game.data.trainers)
  local diff = difficulty(game)
  local list = DebugList.new(game, {
    title = "Battle" .. (diff ~= "" and (" (" .. diff .. ")") or ""),
    tabs = BattleTest.TABS,
    tab = BattleTest.state.tab,
    hint = "A Fight   SEL Tab   B Back",
    onTab = function(i) BattleTest.state.tab = i end,
    rows = function(l)
      if l.tab == 1 then return classRows(game, groups.bosses) end
      if l.tab == 2 then return classRows(game, groups.trainers) end
      return wildRows(game)
    end,
  })
  game.stack:push(list)
  return list
end

-- The root's row (debug/Debug.lua's loader calls this).
function BattleTest.register(Debug)
  BattleTest.Debug = Debug
  BattleTest.log = Debug.log
  Debug.addRow({
    order = BattleTest.ORDER, label = "Battle",
    value = function(game) return difficulty(game) end,
    action = function(_, game) BattleTest.open(game) end,
  })
end

return BattleTest
