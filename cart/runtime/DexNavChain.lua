-- The DexNav chain.
--
-- Not Polished's (Polished has no DexNav; the chain is the cart's, after
-- the later games' chaining).  `save.gleamingDexNav.chain = { species,
-- count, map }`:
--
--   * a wild battle against the chain's species that ends with a catch or
--     a knock-out adds one; the same against another species starts a new
--     chain of that species at 1;
--   * running away, the wild Pokemon fleeing, a loss or a draw ends it, and
--     so does entering another map (as a swarm would);
--   * the next wild Pokemon of the chained species gets, when it is built:
--       from 5    one perfect DV (15) in a random stat,
--       from 10   two,
--       from 20   three, and one of its egg moves in place of its fourth
--                 move (one it does not know already),
--       from 30   the hidden ability one time in four,
--     and the shiny roll is tried `1 + floor(count / 10)` times (at most 8)
--     instead of once, on top of SHINY ODDS.
--
-- Phase 22, PR 2, the fishing chain (Fishing.lua): while the chain's
-- species is on the rod's list of the map, a bite is the chained species
-- 30% of the time plus 2% per count (up to 70%), and running from a hooked
-- Pokemon of another species does not end the chain.
--
-- Nothing changes for a player who ignores it.  Any wild battle counts (the
-- grass, the DexNav's call, the water), not only the DexNav's calls: the
-- DexNav is where the chain is shown (the status row reads "CHAIN Pidgey
-- ×10", the species' row has a <STAR>).
--
-- The chain needs the Nav Booster (InfoUnlocks.lua, the first Elite Four
-- win; INFO All opens it too): without it no battle counts, no wild
-- Pokemon gets a bonus, the rods are not swayed and the DexNav draws no
-- chain (DexNavChain.active).
--
-- Mechanisms: the `battle.ended` and `map.entered` events, and
-- battle/Identity.lua's Mon.new wrap (Identity.state.wildBonus, before the
-- stats are computed, and Identity.state.afterWild, once the mon is built).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.DexNavChain"):gsub("DexNavChain$", "")

local DexNavChain = {}
local Fishing

DexNavChain.KEY = "gleamingDexNav"
DexNavChain.MAX_SHINY_TRIES = 8
DexNavChain.HIDDEN_ODDS = 4          -- one time in four, from 30
DexNavChain.MAX_DV = 15
DexNavChain.MAX_COUNT = 999

DexNavChain.STEPS = {
  { from = 30, perfect = 3, eggMove = true, hidden = true },
  { from = 20, perfect = 3, eggMove = true },
  { from = 10, perfect = 2 },
  { from = 5, perfect = 1 },
}

DexNavChain.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }

-- 0..n-1.  Tests replace it.
function DexNavChain.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- Whether the chain works for this save: the Nav Booster.
function DexNavChain.on(save)
  return require(ROOT .. "InfoUnlocks").has(save, "NAV_BOOSTER")
end

-- The chain when it works (the Nav Booster), or nil.
function DexNavChain.active(save)
  if not DexNavChain.on(save) then return nil end
  return DexNavChain.get(save)
end

-- The chain, or nil.
function DexNavChain.get(save)
  local rec = save and save[DexNavChain.KEY]
  local chain = type(rec) == "table" and rec.chain
  if type(chain) == "table" and chain.species and (tonumber(chain.count) or 0) > 0 then return chain end
  return nil
end

function DexNavChain.set(save, chain)
  if not save then return end
  local rec = save[DexNavChain.KEY]
  if type(rec) ~= "table" then
    rec = {}
    save[DexNavChain.KEY] = rec
  end
  rec.chain = chain
  if chain and (chain.count or 0) > (tonumber(rec.best) or 0) then rec.best = chain.count end
end

-- The longest chain this save has made (RECORDS 2).
function DexNavChain.best(save)
  local rec = save and save[DexNavChain.KEY]
  return type(rec) == "table" and tonumber(rec.best) or 0
end

-- A wild battle's end.  result: the battle's outcome ("win" a knock-out,
-- "caught", "run", "fled", "lose", "draw").  Returns the chain's count, or
-- nil when it ended.
function DexNavChain.onBattleEnded(save, species, result, map, fished)
  if not (save and species) then return nil end
  if not DexNavChain.on(save) then return nil end
  local chain = DexNavChain.get(save)
  local won = result == "win" or result == "caught"
  -- Running from a hooked Pokemon of another species keeps
  -- the chain, while the chain's species is on the rod's list.
  if result == "run" and chain and chain.species ~= species and type(fished) == "table"
      and fished.chainOnList and fished.species == species then
    return chain.count
  end
  if not won then
    DexNavChain.set(save, nil)
    return nil
  end
  if chain and chain.species == species then
    chain.count = math.min(DexNavChain.MAX_COUNT, chain.count + 1)
    chain.map = map or chain.map
    DexNavChain.set(save, chain)
    return chain.count
  end
  DexNavChain.set(save, { species = species, count = 1, map = map })
  return 1
end

-- Entering a map: another map ends the chain.
function DexNavChain.onMapEntered(save, map)
  local chain = DexNavChain.get(save)
  if chain and chain.map ~= nil and map ~= nil and chain.map ~= map then
    DexNavChain.set(save, nil)
    return true
  end
  return false
end

-- What a count gives.
function DexNavChain.bonuses(count)
  count = tonumber(count) or 0
  local out = { perfect = 0, eggMove = false, hidden = false,
    shinyTries = math.min(DexNavChain.MAX_SHINY_TRIES, 1 + math.floor(count / 10)) }
  for _, step in ipairs(DexNavChain.STEPS) do
    if count >= step.from then
      out.perfect, out.eggMove, out.hidden = step.perfect, step.eggMove or false, step.hidden or false
      break
    end
  end
  return out
end

-- The bonuses for a wild build of `species`, or nil.
function DexNavChain.forWild(save, species)
  local chain = DexNavChain.active(save)
  if not (chain and chain.species == species) then return nil end
  return DexNavChain.bonuses(chain.count)
end

-- The DVs: `perfect` random stats below 15 set to 15; the hidden ability
-- one time in four; the extra shiny tries (`shinyRoll(random)` is one more
-- of the roll the DVs came from).  Changes `dvs` in place.
function DexNavChain.applyDVs(dvs, b, random, shinyRoll)
  random = random or DexNavChain.random
  if not (type(dvs) == "table" and b) then return dvs end
  local open = {}
  for _, key in ipairs(DexNavChain.STATS) do
    if (tonumber(dvs[key]) or 0) < DexNavChain.MAX_DV then open[#open + 1] = key end
  end
  for _ = 1, b.perfect do
    if #open == 0 then break end
    local i = random(#open) + 1
    dvs[open[i]] = DexNavChain.MAX_DV
    table.remove(open, i)
  end
  if b.hidden and random(DexNavChain.HIDDEN_ODDS) == 0 then dvs.abilitySlot = 3 end
  if not dvs.shiny and shinyRoll then
    for _ = 2, b.shinyTries do
      if shinyRoll(random) then dvs.shiny = true break end
    end
  end
  return dvs
end

-- The egg move: one of the species' egg moves the mon does not know, in
-- place of its fourth move (or after its last).  `moves` is game.data.moves.
function DexNavChain.applyEggMove(mon, eggMoves, moves, random)
  random = random or DexNavChain.random
  if type(mon) ~= "table" then return nil end
  local known = {}
  for _, m in ipairs(mon.moves or {}) do known[type(m) == "table" and m.id or m] = true end
  local open = {}
  for _, id in ipairs(eggMoves or {}) do
    if not known[id] and (moves == nil or moves[id] ~= nil) then open[#open + 1] = id end
  end
  if #open == 0 then return nil end
  local id = open[random(#open) + 1]
  local def = moves and moves[id]
  local pp = (def and tonumber(def.pp)) or 10
  mon.moves = mon.moves or {}
  local slot = math.min(#mon.moves + 1, 4)
  mon.moves[slot] = { id = id, pp = pp, maxPp = pp }
  return id
end

-- The status row's text for the DexNav (18 columns): "CHAIN Pidgey ×10".
function DexNavChain.statusText(chain, name)
  if not chain then return nil end
  local tail = " ×" .. tostring(chain.count)
  local room = 18 - #"CHAIN " - #tail
  name = tostring(name or chain.species)
  if #name > room then name = name:sub(1, room) end
  return "CHAIN " .. name .. tail
end

function DexNavChain.apply(mod, Identity, Log)
  local function game() return mod.game end
  local seen = setmetatable({}, { __mode = "k" })
  local Stats = require(ROOT .. "battle.Stats")
  -- The rods read the chain; a hooked battle's end is told
  -- apart by Fishing.state.fished.
  Fishing = require(ROOT .. "Fishing")
  Fishing.state.chain = DexNavChain.active
  Identity.state.wildBonus = function(species, dvs, opts, save)
    local b = DexNavChain.forWild(save, species)
    if not b then return nil end
    DexNavChain.applyDVs(dvs, b, nil, function(random)
      if random(256) ~= 0 then return false end
      local numerator = opts and opts.shinyCharm and Stats.CHARMED_SHINY_NUMERATOR or Stats.SHINY_NUMERATOR
      return random(256) < numerator
    end)
    return b
  end
  Identity.state.afterWild = function(mon, b, data)
    if b and b.eggMove then
      -- A form's own egg list (an Alolan Vulpix's), else the species'.
      local okT, Teachables = pcall(require, ROOT .. "Teachables")
      local pokemon = data and data.pokemon
      local def = okT and Teachables.defFor(pokemon, mon) or (pokemon and pokemon[mon.species])
      DexNavChain.applyEggMove(mon, def and def.eggMoves, data and data.moves)
    end
  end
  mod.events:on("battle.ended", function(p)
    local state = p and p.battle
    local core = state and state.battle
    if not (core and core.wild) or seen[core] then return end
    seen[core] = true
    if state.tutorial or state.link then return end
    local g = game()
    local enemy = core.enemy
    local map = g and g.world and g.world.map and g.world.map.id
    local fished = Fishing.state.fished
    Fishing.state.fished = nil
    DexNavChain.onBattleEnded(g and g.save, enemy and enemy.species, p.result or core.outcome, map, fished)
  end)
  mod.events:on("map.entered", function(p)
    local g = game()
    DexNavChain.onMapEntered(g and g.save, p and p.mapId)
  end)
  if Log then Log.say("dexnav chain: perfect DVs from 5, an egg move from 20, the hidden ability from 30, shiny tries") end
end

return DexNavChain
