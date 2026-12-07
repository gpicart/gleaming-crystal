-- Polished's evolutions.
--
-- The engine evolves through the `evolution_methods` registry: a species row
-- { method, into, level, item, time, comparison } is checked by the record of
-- its method (`check(entry, mon, ctx)`, src/core/gen2/Evolution.lua), on the
-- after-battle sweep, a Rare Candy, or a stone used on the mon (`ctx.force`,
-- `ctx.item`).  It knows Crystal's five methods.  Polished's
-- engine/pokemon/evolve.asm (CheckHowToEvolve) has nine:
--
--   EVOLVE_LEVEL, EVOLVE_ITEM, EVOLVE_STAT   as Crystal's (the stat one reads
--                                            the current stats, as the engine)
--   EVOLVE_HAPPINESS   160 happiness, no Everstone, and the period: TR_MORNDAY
--                      is before NITE, TR_EVENITE is NITE and EVE (Polished's
--                      EVE is 3, after NITE: `cp NITE`); a spiky-eared Pichu
--                      never evolves
--   EVOLVE_HOLDING     the held item and the period; the item is used up
--   EVOLVE_LOCATION    the map's landmark (GetWorldMapLocation)
--   EVOLVE_MOVE        a known move
--   EVOLVE_PARTY       a species in the party
--   EVOLVE_CRIT        three critical hits in one battle (no species of 3.2.3
--                      in the cache uses it; the record is there for one)
--   EVOLVE_TRADE       in Polished, the Linking Cord used like a stone, or a
--                      held item on a trade.  Not Polished's here (gpicart,
--                      2026-11-03): the Linking Cord rows (Kadabra, Machoke,
--                      Graveler, Haunter) evolve by level, at 37; the item
--                      rows (King's Rock, Metal Coat, Dragon Scale, Up-Grade,
--                      Dubious Disc, Protector, Electirizer, Magmarizer,
--                      Charcoal) evolve when the item is used on the mon, like
--                      a stone.  A real trade still evolves an item row with
--                      the item held, as in Polished.
--
-- The species rows can only carry the registry's fields, so the parameters
-- Crystal has no field for (the landmark, the move, the party species) are
-- kept here by species and target (`Evolutions.params`).
--
-- Personality.  Polished evolves the party struct in place (TryToEvolve's
-- CopyBytes over wTempMon), so the DVs, the nature, the ability slot, the
-- shininess, the EVs and the caught data all stay.  The engine's
-- Evolution.apply rebuilds the mon through Mon.new with the same `dvs` and
-- `statExp`, which battle/Identity.lua keeps as Polished's, and carries every
-- field it does not own (so `mon.caught` stays too).  Two things it does
-- differently are patched: a trade row drops the held item (only a real trade
-- should: the used item is the bag's, and a level 37 row uses none), and
-- LearnEvolutionMove, the new species' evolution move, taught before the
-- level moves.
--
-- Mechanisms: the `evolution_methods` registry (every method), the
-- `item_effects` registry and `items` overrides (the trade items used from
-- the bag), patches of Evolution.apply and Evolution.learnedOnEvolve
-- (docs/dev/cart-seams.md), and the `battle.critical` count.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RUNTIME = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local Evolutions = {}

Evolutions.CORD_LEVEL = 37
Evolutions.LINKING_CORD = "LINKING_CORD"
Evolutions.HAPPINESS_TO_EVOLVE = 160 -- Polished's HAPPINESS_TO_EVOLVE (Crystal 220)

-- Polished's TR_* periods as the registry's `time` enum.
Evolutions.TIME = { TR_ANYTIME = "ANYTIME", TR_MORNDAY = "MORNDAY", TR_EVENITE = "NITE" }

-- The trade items, used from the bag like a stone (the Linking Cord is not).
Evolutions.TRADE_ITEMS = {
  KINGS_ROCK = true, METAL_COAT = true, DRAGON_SCALE = true, UPGRADE = true,
  DUBIOUS_DISC = true, PROTECTOR = true, ELECTIRIZER = true, MAGMARIZER = true,
  CHARCOAL = true,
}

Evolutions.params = {}
Evolutions.state = { crits = setmetatable({}, { __mode = "k" }), traded = setmetatable({}, { __mode = "k" }),
  landmarks = {}, engineId = function(id) return id end }

local function isNight(tod)
  return tod == "NITE" or tod == "EVE" or tod == "DARK" or tod == "NITE_F"
end

local function everstone(mon) return (mon and mon.item) == "EVERSTONE" end

local function periodOk(time, tod)
  if time == "MORNDAY" then return not isNight(tod) end
  if time == "NITE" then return isNight(tod) end
  return true
end

local function paramsFor(mon, entry)
  local bySpecies = Evolutions.params[mon and mon.species]
  return bySpecies and bySpecies[entry.into .. "/" .. entry.method] or {}
end

local function knows(mon, move)
  for _, m in ipairs((mon and mon.moves) or {}) do
    if (type(m) == "table" and m.id or m) == move then return true end
  end
  return false
end

-- The current map's landmark name.  `ctx.landmark` wins (a test); else the
-- live world's map through the landmark table.
local function landmarkOf(ctx)
  if ctx.landmark then return ctx.landmark end
  local game = Evolutions.state.game
  local world = game and game.world
  local index = world and world.map and world.map.def and world.map.def.landmark
  return index and Evolutions.state.landmarks[index] or nil
end

local function partyOf(ctx)
  if ctx.party then return ctx.party end
  local game = Evolutions.state.game
  return (game and game.save and game.save.party) or {}
end

local function trainerForm(mon)
  return require(RUNTIME .. "TrainerPikachu").isForm(mon)
end

-- The records, keyed by method.  `check(entry, mon, ctx)` -> ok, reason, eats.
Evolutions.METHODS = {
  EVOLVE_HAPPINESS = { check = function(entry, mon, ctx)
    if ((mon and mon.happiness) or 0) < Evolutions.HAPPINESS_TO_EVOLVE then return false, "happiness" end
    if everstone(mon) then return false, "everstone" end
    if mon.species == "PICHU" and (mon.form == "SPIKY_EARED" or mon.form == "PICHU_SPIKY_EARED_FORM") then return false, "spiky-eared" end
    if not periodOk(entry.time, ctx.timeOfDay) then return false, "period" end
    return true
  end },
  -- The engine's stone row (Evolution.METHODS.EVOLVE_ITEM), and Red's,
  -- Yellow's and Spark's Pikachu never evolve (TrainerPikachu.lua): a
  -- Thunder Stone is NOT ABLE, as for the spiky-eared Pichu.
  EVOLVE_ITEM = { requiresForce = true, check = function(entry, mon, ctx)
    if trainerForm(mon) then return false, "trainer form" end
    if entry.item and ctx.item ~= entry.item then return false, "wrong item" end
    if not ctx.force then return false, "not forced" end
    return true
  end },
  EVOLVE_HOLDING = { check = function(entry, mon, ctx)
    if not periodOk(entry.time, ctx.timeOfDay) then return false, "period" end
    if not entry.item or (mon and mon.item) ~= entry.item then return false, "item" end
    return true, nil, true
  end },
  EVOLVE_LOCATION = { check = function(entry, mon, ctx)
    local p = paramsFor(mon, entry)
    local here = landmarkOf(ctx)
    local ok = here ~= nil and ((p.landmarks and p.landmarks[here]) or p.landmark == here)
    if not ok then return false, "location" end
    return true
  end },
  EVOLVE_MOVE = { check = function(entry, mon)
    local move = paramsFor(mon, entry).move
    if not move or not knows(mon, move) then return false, "move" end
    return true
  end },
  EVOLVE_PARTY = { check = function(entry, mon, ctx)
    local species = paramsFor(mon, entry).party
    for _, member in ipairs(partyOf(ctx)) do
      if member ~= mon and member.species == species and not member.isEgg then return true end
    end
    return false, "party"
  end },
  EVOLVE_CRIT = { check = function(_, mon)
    if (Evolutions.state.crits[mon] or 0) < 3 then return false, "crits" end
    return true
  end },
  -- requiresLink: checked ahead of the engine's link and force gates, since
  -- this one row answers all three ways.
  EVOLVE_TRADE = { requiresLink = true, check = function(entry, mon, ctx)
    if everstone(mon) then return false, "everstone" end
    if entry.item == Evolutions.LINKING_CORD or entry.item == nil then
      if ctx.link or ctx.force then return false, "by level" end
      if ((mon and mon.level) or 1) < Evolutions.CORD_LEVEL then return false, "level" end
      return true
    end
    if ctx.force then
      if ctx.item ~= entry.item then return false, "wrong item" end
      return true
    end
    if ctx.link then
      if ctx.timeCapsule then return false, "time capsule" end
      if (mon and mon.item) ~= entry.item then return false, "wrong item" end
      Evolutions.state.traded[mon] = true
      return true, nil, true
    end
    return false, "not used"
  end },
}

-- The species rows the registry takes, and the parameters kept here.  `row`
-- is the cache's evolution; `known(kind, id)` says whether an item or a
-- species is in the engine.  Returns the row, or nil and why.
function Evolutions.row(species, row, known, engineId)
  engineId = engineId or Evolutions.state.engineId
  if not known("pokemon", row.into) then return nil, "target" end
  local out = { method = row.method, into = row.into }
  if row.level then out.level = row.level end
  if row.item then
    local item = engineId(row.item)
    if not known("items", item) then return nil, "item" end
    out.item = item
  end
  if row.time then out.time = Evolutions.TIME[row.time] or "ANYTIME" end
  -- The row's form (evo_data's fourth byte, CheckHowToEvolve's
  -- wEvolutionNewForm): a named one is the evolved mon's form (the Odd
  -- Souvenir's Alolan Raichu, Exeggutor and Marowak).  The registry's row
  -- has no field for it, so it is kept here by species, target and item.
  if row.formName and row.formName ~= "PLAIN_FORM" then
    Evolutions.forms[species] = Evolutions.forms[species] or {}
    Evolutions.forms[species][row.into .. "/" .. tostring(out.item)] = row.formName
  end
  if row.comparison then out.comparison = row.comparison end
  if row.landmark or row.move or row.party then
    Evolutions.params[species] = Evolutions.params[species] or {}
    local key = row.into .. "/" .. row.method
    local prev = Evolutions.params[species][key]
    -- A species can have several rows of one method into one species, each
    -- with its own landmark (Magneton in Magnet Tunnel and in Dim Cave,
    -- Ursaring's and Stantler's four): the landmarks are kept together, so
    -- a later row does not drop an earlier one.
    local landmarks = prev and prev.landmarks or {}
    if row.landmark then landmarks[row.landmark] = true end
    Evolutions.params[species][key] = {
      landmark = row.landmark or (prev and prev.landmark), landmarks = landmarks,
      move = row.move, party = row.party,
    }
  end
  return out
end

-- Whether one of `mon`'s rows can be met right now, for
-- the "can evolve" mark.  `ctx`: data (the species records), has(itemId)
-- (the bag), timeOfDay, and landmark / party as the methods read them.  A
-- level row at or past its level (the player cancelled it), the Linking
-- Cord's at CORD_LEVEL, a stone or trade item in the bag, the methods' own
-- checks for happiness, a held item, a place, a move and a party mate, a
-- stat row with its comparison.  An Everstone or an Egg: never.  Answers
-- the row, or nil.
function Evolutions.canNow(mon, ctx)
  ctx = ctx or {}
  if type(mon) ~= "table" or mon.isEgg or mon.egg or mon.species == "EGG" then return nil end
  if everstone(mon) or trainerForm(mon) then return nil end
  local def = ctx.data and ctx.data.pokemon and ctx.data.pokemon[mon.species]
  local has = ctx.has or function() return false end
  local level = mon.level or 1
  for _, entry in ipairs((def and def.evolutions) or {}) do
    local m = entry.method
    local ok = false
    if m == "EVOLVE_LEVEL" then
      ok = level >= (entry.level or 0)
    elseif m == "EVOLVE_ITEM" then
      ok = entry.item ~= nil and has(entry.item)
    elseif m == "EVOLVE_STAT" then
      if level >= (entry.level or 0) then
        local okE, Evolution = pcall(require, "src.core.gen2.Evolution")
        ok = okE and entry.comparison == Evolution.statComparison(mon) or false
      end
    elseif m == "EVOLVE_TRADE" then
      if entry.item == Evolutions.LINKING_CORD or entry.item == nil then
        ok = level >= Evolutions.CORD_LEVEL
      else
        ok = has(entry.item)
      end
    elseif m ~= "EVOLVE_CRIT" and Evolutions.METHODS[m] then
      ok = Evolutions.METHODS[m].check(entry, mon, ctx) and true or false
    end
    if ok then return entry end
  end
  return nil
end

-- canNow in the running game: the game's data, its bag and the world's
-- period.
function Evolutions.canNowInGame(mon)
  local game = Evolutions.state.game
  if not (game and game.data) then return nil end
  local inventory = (game.save and game.save.inventory) or {}
  local world = game.world
  local tod = world and world.timeOfDayId and select(2, pcall(world.timeOfDayId, world)) or nil
  return Evolutions.canNow(mon, {
    data = game.data, timeOfDay = tod,
    has = function(id) return (tonumber(inventory[id]) or 0) > 0 end,
  })
end

-- The form a row gives (Evolutions.row), or nil to keep the mon's.
Evolutions.forms = {}
function Evolutions.formOf(species, entry)
  local bySpecies = species and Evolutions.forms[species]
  return bySpecies and bySpecies[tostring(entry.into) .. "/" .. tostring(entry.item)] or nil
end

-- Evolution.apply: a trade row that did not come from a real trade keeps the
-- held item (the engine drops it for every trade row with an item).
function Evolutions.patch(Evolution)
  local apply = Patch.original(Evolution, "apply")
  Patch.wrap(Evolution, "apply", function(data, mon, entry, ...)
    if entry and entry.method == "EVOLVE_TRADE" and not Evolutions.state.traded[mon] then
      local copy = {}
      for k, v in pairs(entry) do copy[k] = v end
      copy.method = "EVOLVE_ITEM"
      local evolved = apply(data, mon, copy, ...)
      return evolved
    end
    -- A row with a form names it ahead of the rebuild (Forms.pend), so
    -- Mon.new builds the evolved mon from the form's record.
    local form = entry and Evolutions.formOf(mon and mon.species, entry)
    local Forms = form and require(RUNTIME .. "Forms")
    if Forms then Forms.pend(entry.into, form) end
    local evolved = apply(data, mon, entry, ...)
    if Forms then
      Forms.take(entry.into)
      if evolved and evolved.form ~= form then Forms.set(evolved, form) end
    end
    -- EVOLVE_HOLDING eats the item (`xor a / ld [wTempMonItem], a`).
    if evolved and entry and entry.method == "EVOLVE_HOLDING" and evolved.item == entry.item then
      evolved.item = nil
    end
    return evolved
  end)
  -- LearnEvolutionMove, then LearnLevelMoves.
  local learned = Patch.original(Evolution, "learnedOnEvolve")
  Patch.wrap(Evolution, "learnedOnEvolve", function(data, species, level, mon, ...)
    local out = learned(data, species, level, mon, ...)
    local move = Evolutions.state.evolutionMoves[species]
    if move and not knows(mon, move) then
      for _, m in ipairs(out) do if m == move then return out end end
      table.insert(out, 1, move)
    end
    return out
  end)
end

Evolutions.state.evolutionMoves = {}

-- Registers the methods.  Runs before Species.apply, which keeps only the
-- rows whose method the registry knows.
function Evolutions.register(mod, Items, Log)
  local registry = mod.content.evolution_methods
  local n = 0
  for id, rec in pairs(Evolutions.METHODS) do
    local exists = registry:get(id) ~= nil
    local ok, err = pcall(exists and registry.override or registry.register, registry, id, rec)
    if ok then n = n + 1 elseif Log then Log.say("evolutions: %s refused: %s", id, tostring(err)) end
  end
  Evolutions.state.engineId = Items and Items.engineId or Evolutions.state.engineId
  return n
end

-- The trade items' bag use, and the rest of the wiring.
-- BattleCommand_criticaltext's count (effect_commands.asm): a critical hit
-- the player's mon lands, outside a link or Battle Tower battle (the engine
-- has no link battle), adds one to
-- wCriticalCount for its party slot; EVOLVE_CRIT reads it after the battle.
-- The cart counts per mon, which is the slot's mon.  Battle.dealDamage is
-- where the engine prints "A critical hit!" (cart-seams.md).
function Evolutions.countCrits(Battle)
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts, ...)
    local a, b, c = dealDamage(self, attacker, defender, damage, opts, ...)
    if opts and opts.critical and attacker and attacker == self.player
        and not self.inBattleTowerBattle then
      local crits = Evolutions.state.crits
      crits[attacker] = (crits[attacker] or 0) + 1
    end
    return a, b, c
  end)
end

function Evolutions.apply(mod, cache, Items, ItemUse, Log)
  local state = Evolutions.state
  for id, def in pairs(cache:data("pokemon") or {}) do
    if type(def) == "table" and def.evolutionMove then state.evolutionMoves[id] = def.evolutionMove end
  end
  for name, row in pairs((cache:data("landmarks") or {}).landmarks or {}) do
    if type(row) == "table" and row.index then state.landmarks[row.index] = name end
  end
  local effects, items = mod.content.item_effects, mod.content.items
  local stones = 0
  for polishedId in pairs(Evolutions.TRADE_ITEMS) do
    local id = Items.engineId(polishedId)
    local ok = pcall(function()
      items:patch(id, { fieldMenu = "ITEMMENU_PARTY" })
      local rec = ItemUse.stoneRecord()
      if effects:get(id) ~= nil then effects:override(id, rec) else effects:register(id, rec) end
    end)
    if ok then stones = stones + 1 end
  end
  -- The Linking Cord does nothing now: Oak's "not the time" from the bag.
  pcall(items.patch, items, Evolutions.LINKING_CORD, { fieldMenu = "ITEMMENU_NOUSE" })
  Evolutions.patch(require("src.core.gen2.Evolution"))

  Evolutions.countCrits(require("src.battle.gen2.Battle"))
  mod.events:on("game.ready", function() state.game = mod.game end)
  mod.events:on("battle.started", function(_p)
    state.game = mod.game
    state.crits = setmetatable({}, { __mode = "k" })
  end)
  if Log then Log.say("evolutions: Polished's methods on; %d trade items used like a stone, the Linking Cord's rows at level %d",
    stones, Evolutions.CORD_LEVEL) end
  return { stones = stones }
end

return Evolutions
