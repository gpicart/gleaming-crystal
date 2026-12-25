-- Polished Crystal 3.3.0's abilities out of battle.
--
--   encounters   the lead's ApplyAbilityEffectsOnEncounterMon: Arena Trap,
--                Illuminate and No Guard double the rate; Infiltrator,
--                Quick Feet, Stench and White Smoke halve it; Intimidate
--                and Keen Eye halve it against a wild mon 5+ levels below
--                the battler; Flash Fire, Harvest, Magnet Pull, Lightning
--                Rod and Static pull their type half the time; Hustle,
--                Pressure and Vital Spirit raise its level by an eighth
--                half the time
--   long grass   the rolls start at 20 of 100, so the rare slots come up
--                more (LONG_GRASS_BIAS)
--   fishing      Suction Cups and Sticky Hold give the rod a second try
--   after battle RunPostBattleAbilities: Natural Cure, Pickup, Honey Gather
--   eggs         DoEggStep: Flame Body and Magma Armor tick eggs twice, the
--                Oval Charm doubles that, and every egg ticks
--   poison       DoPoisonStep: Immunity and Pastel Veil cure it, Poison
--                Heal and Magic Guard take no damage, and a mon at 1 HP
--                recovers instead of fainting
--
-- Every rule is read from Polished's engine/overworld/wildmons.asm,
-- engine/events/overworld.asm, engine/battle/abilities.asm,
-- engine/overworld/scripting.asm, engine/pokemon/breeding.asm and
-- engine/events/poisonstep.asm (tag v3.3.0).
--
-- Mechanisms (docs/dev/cart-seams.md lists the patches):
--
--   encounter.roll (hook), battle.ended (event)
--   World.tryWildEncounter, World.rollFishing, World.poisonFaintScript,
--   Encounter.triggers, Encounter.grassSlot, Breeding.doEggStep,
--   StepEvents.poisonStep                                      (patches)
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Identity = require(BASE .. "Identity")

local F = {}

F.state = {
  -- The wild step being rolled: { rate, byte, ability, battler }.
  step = nil,
  -- The rod being cast: { ability, done }.
  fish = nil,
  mod = nil,
  stats = { doubled = 0, halved = 0, forced = 0, refused = 0, raised = 0, picked = 0, cured = 0 },
}
local st = F.state

function F.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

local function set(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

local function isEgg(mon) return type(mon) == "table" and mon.isEgg and true or false end

-- GetLeadAbility: party slot 1 unless it is an egg.  No HP check.
function F.leadAbility(save)
  local lead = save and save.party and save.party[1]
  if type(lead) ~= "table" or isEgg(lead) then return nil end
  return Identity.abilityOf(lead)
end

-- SetBattlerLevel: the first party mon with HP.
function F.battlerLevel(save)
  for _, mon in ipairs((save and save.party) or {}) do
    if (mon.hp or 0) > 0 then return mon.level or 0 end
  end
  return 0
end

-- ---------------------------------------------------------------------------
-- Encounters (ApplyAbilityEffectsOnEncounterMon).

F.DOUBLE = set({ "ARENA_TRAP", "ILLUMINATE", "NO_GUARD" })
F.HALVE = set({ "INFILTRATOR", "QUICK_FEET", "STENCH", "WHITE_SMOKE" })
F.LEVEL_HALVE = set({ "INTIMIDATE", "KEEN_EYE" })
F.FORCE_TYPE = {
  FLASH_FIRE = "FIRE",
  HARVEST = "GRASS",
  MAGNET_PULL = "STEEL",
  LIGHTNING_ROD = "ELECTRIC",
  STATIC = "ELECTRIC",
}

-- `.double_encounter_rate`: `sla b`, $ff on a carry.
-- `.WhiteSmoke`: `srl b` from 2 up, so a rate of 1 stays and 0 stays 0.
function F.double(rate) return math.min(rate * 2, 0xff) end
function F.halve(rate)
  if rate < 2 then return rate end
  return math.floor(rate / 2)
end

F.LEVEL_UP = set({ "HUSTLE", "PRESSURE", "VITAL_SPIRIT" })
-- `.Hustle`: the wild mon's level and an eighth of it, rounded, at least 1.
function F.raisedLevel(level)
  local more = math.max(1, math.floor((math.floor(level / 4) + 1) / 2))
  return math.min(100, level + more)
end

F.LONG_GRASS = 0x14
F.LONG_GRASS_BIAS = 20
-- ChooseWildEncounter's roll in long grass: 20 to 99 for the slots.
function F.longGrassRoll(n)
  if n ~= 100 then return F.random(n) end
  return F.LONG_GRASS_BIAS + F.random(100 - F.LONG_GRASS_BIAS)
end
-- Whether the player stands in long grass (COLL_LONG_GRASS).
function F.inLongGrass(world)
  local map, player = world and world.map, world and world.player
  if not (map and player and map.cellCollision) then return false end
  return map:cellCollision(player.cellX, player.cellY) == F.LONG_GRASS
end

-- The rate a lead's ability leaves, for the abilities that do not need the
-- wild mon.  Intimidate and Keen Eye are decided once the mon is known
-- (F.levelRefuses).
function F.rate(rate, ability)
  if not (rate and ability) then return rate end
  if F.DOUBLE[ability] then return F.double(rate) end
  if F.HALVE[ability] then return F.halve(rate) end
  return rate
end

-- Polished picks the wild mon before the rate check, and the engine after
-- it.  So Intimidate and Keen Eye let the step through on the full rate and
-- keep the byte it rolled; once the mon is known, one 5+ levels below the
-- battler is refused unless the byte was also under the halved rate.  That
-- is the same chance as Polished's halved rate.
function F.levelRefuses(step, level)
  if not (step and step.byte and level) then return false end
  if level + 4 >= (step.battler or 0) then return false end
  return step.byte >= F.halve(step.rate)
end

-- The slots a roll can land on, for the type check `_ChooseWildEncounter`
-- makes before it forces one.
local function slotList(tables, ctx)
  if not (tables and ctx) then return nil end
  if ctx.terrain == "water" then
    local entry = tables.water and tables.water[ctx.mapId]
    return entry and entry.slots
  end
  local entry = tables.grass and tables.grass[ctx.mapId]
  local slots = entry and entry.slots
  if not slots then return nil end
  local key = (ctx.daytime == "DARK") and "NITE" or (ctx.daytime or "DAY")
  return slots[key] or slots.DAY
end

function F.hasType(data, species, t)
  local def = data and data.pokemon and data.pokemon[species]
  for _, x in ipairs((def and def.types) or {}) do
    if x == t then return true end
  end
  return false
end

-- `.force_wildtype`: half the time (`Random / and 1`), `_ChooseWildEncounter`
-- with c = the type.  It first checks that a slot of that type exists, then
-- rolls slots until one has it, so the choice is weighted by the slots'
-- own chances.  With no such slot it is an ordinary roll.
function F.forceType(vanilla, tables, ctx, t)
  local data = ctx.data
  local any = false
  for _, slot in ipairs(slotList(tables, ctx) or {}) do
    if slot.species and F.hasType(data, slot.species, t) then any = true break end
  end
  if not any then return vanilla(tables, ctx) end
  for _ = 1, 1000 do
    local enc = vanilla(tables, ctx)
    if not enc then return nil end
    if F.hasType(data, enc.species, t) then return enc end
  end
  return vanilla(tables, ctx)
end

-- The encounter.roll link.  Steps ("wild") and Sweet Scent go through
-- ApplyAbilityEffectsOnEncounterMon (sweet_honey.asm calls it too); the
-- contest and `randomwildmon` do not.
function F.roll(nextFn, tables, ctx)
  local kind = ctx and ctx.kind
  if kind ~= "wild" and kind ~= "sweet_scent" then return nextFn(tables, ctx) end
  local enc = nextFn(tables, ctx)
  if not enc then return enc end
  local step = kind == "wild" and st.step or nil
  if step and step.byte then
    if F.levelRefuses(step, enc.level) then
      st.stats.refused = st.stats.refused + 1
      return nil
    end
  end
  local save = st.mod and st.mod.game and st.mod.game.save
  local ability = F.leadAbility(save) or ""
  if F.LEVEL_UP[ability] and tonumber(enc.level) and F.random(256) < 128 then
    st.stats.raised = st.stats.raised + 1
    enc.level = F.raisedLevel(enc.level)
    return enc
  end
  local t = F.FORCE_TYPE[ability]
  if t and F.random(2) == 0 then
    st.stats.forced = st.stats.forced + 1
    return F.forceType(nextFn, tables, ctx, t)
  end
  return enc
end

-- ---------------------------------------------------------------------------
-- After a battle (RunPostBattleAbilities, from Script_reloadmapafterbattle).

F.PICKUP_BASE = {
  "POTION", "ANTIDOTE", "SUPER_POTION", "GREAT_BALL", "REPEL", "ESCAPE_ROPE",
  "FULL_HEAL", "HYPER_POTION", "ULTRA_BALL", "REVIVE", "RARE_CANDY", "DUSK_STONE",
  "SHINY_STONE", "MAX_ETHER", "FULL_RESTORE", "MAX_REVIVE", "PP_UP", "MAX_ELIXIR",
}
F.PICKUP_RARE = {
  "HYPER_POTION", "NUGGET", "KINGS_ROCK", "FULL_RESTORE", "ETHER", "LUCKY_EGG",
  "DESTINY_KNOT", "ELIXIR", "BIG_NUGGET", "LEFTOVERS", "BOTTLE_CAP",
}
local PICKUP_STEPS = { 6, 10, 20, 30, 40, 50, 60, 70 }

-- GetScaledItemReward: (level - 1) / 10 picks the start, then a roll of 100:
-- under 2 is the rare table (+1 half the time), otherwise +1 for each of
-- 6, 10, 20, ... 70 the roll is under.  Pickup and Wonder Trade share it,
-- each with its own two tables.
function F.scaledItem(level, base, rare, random)
  random = random or F.random
  local index = math.floor(((level or 1) - 1) / 10)
  local r = random(100)
  if r < 2 then
    -- `cp 1 + 50 percent`: 1 + 127.
    if random(256) < 128 then index = index + 1 end
    return rare[index + 1]
  end
  for _, step in ipairs(PICKUP_STEPS) do
    if r < step then index = index + 1 end
  end
  return base[index + 1]
end

function F.pickupItem(level, random)
  return F.scaledItem(level, F.PICKUP_BASE, F.PICKUP_RARE, random)
end

-- Honey Gather: r in 1..20, honey when (level + 9) / r is 11 or more.
function F.honey(level, random)
  random = random or F.random
  local r = random(20) + 1
  return math.floor(((level or 1) + 9) / r) >= 11
end

-- `.was_wild`'s `bit 1, a`: a flee (DRAW) skips it, and so does a loss.
local SKIPPED = set({ "lose", "run", "fled", "draw" })

local function nameOf(mon) return mon.nickname or mon.name or mon.species or "?" end
local function itemName(data, item)
  local def = data and data.items and data.items[item]
  return (def and def.name) or item
end

-- ReceiveBattleItem: the mon's empty hand first, then the bag; with neither
-- the item is lost and nothing is said.
function F.give(save, mon, item, data)
  if not mon.item then
    mon.item = item
    return true
  end
  local Bag = require("src.inventory.Bag")
  return Bag.add(save, item, 1, data) and true or false
end

-- The whole party, last to first (`dec a` from wPartyCount), eggs skipped.
-- Returns the lines to print.
function F.postBattle(save, data, random)
  random = random or F.random
  local lines = {}
  local party = (save and save.party) or {}
  for i = #party, 1, -1 do
    local mon = party[i]
    if type(mon) == "table" and not isEgg(mon) then
      local ability = Identity.abilityOf(mon)
      local item
      if ability == "NATURAL_CURE" then
        if mon.status then st.stats.cured = st.stats.cured + 1 end
        mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
      elseif ability == "PICKUP" then
        if random(10) == 0 then item = F.pickupItem(mon.level, random) end
      elseif ability == "HONEY_GATHER" then
        if F.honey(mon.level, random) then item = "SWEET_HONEY" end
      end
      if item and F.give(save, mon, item, data) then
        st.stats.picked = st.stats.picked + 1
        lines[#lines + 1] = string.format("%s picked\nup %s.", nameOf(mon), itemName(data, item))
      end
    end
  end
  return lines
end

-- The lines go out as a queued script: the first overworld frame after the
-- battle, ahead of anything else queued (Bill's call when the box filled).
function F.queueLines(world, lines)
  if not (world and #lines > 0) then return end
  local script = {}
  for _, line in ipairs(lines) do
    script[#script + 1] = { op = "opentext" }
    script[#script + 1] = { op = "rawtext", text = line }
    script[#script + 1] = { op = "waitbutton" }
    script[#script + 1] = { op = "closetext" }
  end
  local queued = world.queuedScript
  if type(queued) == "table" then
    for _, row in ipairs(queued) do script[#script + 1] = row end
    for k, v in pairs(queued) do
      if type(k) ~= "number" then script[k] = v end
    end
  else
    script[#script + 1] = { op = "end" }
  end
  world.queuedScript = script
end

function F.battleEnded(p)
  local state = p and p.battle
  local inner = state and state.battle
  if not inner then return end
  if state.contest or state.tutorial or inner.link then return end
  if SKIPPED[p.result or inner.outcome or ""] then return end
  local game = st.mod and st.mod.game
  local save = (game and game.save) or state.save
  if not save then return end
  local lines = F.postBattle(save, (game and game.data) or inner.data)
  F.queueLines(game and game.world, lines)
end

-- ---------------------------------------------------------------------------
-- Eggs (DoEggStep).

F.HATCH_FAST = set({ "FLAME_BODY", "MAGMA_ARMOR" })

-- Two cycles when a party mon that is not an egg has Flame Body or Magma
-- Armor (no HP check), twice that with the Oval Charm.
function F.eggCycles(save)
  local cycles = 1
  for _, mon in ipairs((save and save.party) or {}) do
    if type(mon) == "table" and not isEgg(mon) and F.HATCH_FAST[Identity.abilityOf(mon) or ""] then
      cycles = 2
      break
    end
  end
  local inv = save and save.inventory
  if type(inv) == "table" and (inv.OVAL_CHARM or 0) > 0 then cycles = cycles * 2 end
  return cycles
end

-- Every egg ticks, floored at 0, and the step hatches when any reached 0.
-- (Crystal stops at the first egg that hatches.)
function F.doEggStep(save)
  local d = F.eggCycles(save)
  local hatch = false
  for _, mon in ipairs((save and save.party) or {}) do
    if isEgg(mon) then
      local left = (mon.eggSteps or 0) - d
      if left < 0 then left = 0 end
      mon.eggSteps = left
      if left == 0 then hatch = true end
    end
  end
  return hatch
end

-- ---------------------------------------------------------------------------
-- Poison on the field (DoPoisonStep).

local function isPoisoned(mon)
  local status = mon and mon.status
  return status == "psn" or status == "tox" or status == "poison" or status == "toxic"
end

F.POISON_CURE = set({ "IMMUNITY", "PASTEL_VEIL" })
F.POISON_SAFE = set({ "POISON_HEAL", "MAGIC_GUARD" })

-- `.DamageMonIfPoisoned`: Immunity and Pastel Veil cure, Poison Heal and
-- Magic Guard take nothing, a mon at 1 HP recovers, anyone else loses 1 HP.
-- A recovery is the %10 flag: the recovery text and the happiness drop
-- Crystal gives a faint.  So nothing faints from poison.
function F.poisonStep(party)
  party = party or {}
  local hurt, recovered = {}, {}
  for index, mon in ipairs(party) do
    if isPoisoned(mon) and (mon.hp or 0) > 0 then
      local ability = Identity.abilityOf(mon)
      if F.POISON_CURE[ability or ""] or (not F.POISON_SAFE[ability or ""] and mon.hp == 1) then
        mon.status, mon.statusTurns, mon.toxicCounter = nil, nil, nil
        recovered[#recovered + 1] = index
      elseif not F.POISON_SAFE[ability or ""] then
        mon.hp = mon.hp - 1
        hurt[#hurt + 1] = index
      end
    end
  end
  if #recovered > 0 then
    return { kind = "poisonFaint", fainted = recovered, recovered = true, hurt = hurt, blocks = true }
  end
  if #hurt > 0 then return { kind = "poisonHurt", hurt = hurt, blocks = false } end
  return nil
end

-- .Script_MonRecoveredFromPoison: the sound, then one _PoisonFaintText per
-- mon, then CheckPlayerPartyForFitPkmn.  A copy of the engine's
-- World:poisonFaintScript with Polished's line.
function F.recoveredScript(world, event)
  local save = world.game and world.game.save
  local party = (save and save.party) or {}
  local Happiness = require("src.core.gen2.Happiness")
  local CallAsm = require("src.script.gen2.CallAsm")
  local Strings = require("src.core.Strings")
  local lines = {}
  for _, index in ipairs(event.fainted or {}) do
    local mon = party[index]
    if mon then
      Happiness.change(mon, "HAPPINESS_POISONFAINT")
      lines[#lines + 1] = Strings("%s\nrecovered from\vits poisoning!", nameOf(mon))
    end
  end
  CallAsm.run(world, "PlayPoisonSFX")
  local i = 0
  local function next()
    i = i + 1
    if lines[i] then
      world:showText(lines[i], next)
      return
    end
    if event.whiteout then world:whiteOut() end
  end
  next()
end

-- ---------------------------------------------------------------------------

function F.patch(World, Encounter, Breeding, StepEvents)
  local tryWild = Patch.original(World, "tryWildEncounter")
  Patch.wrap(World, "tryWildEncounter", function(self, ...)
    local save = self.game and self.game.save
    st.step = { ability = F.leadAbility(save), battler = F.battlerLevel(save) }
    local ok, result = pcall(tryWild, self, ...)
    st.step = nil
    if not ok then error(result, 0) end
    return result
  end)

  -- The slots' roll, for the step and the Sweet Scent alike.
  local grassSlot = Patch.original(Encounter, "grassSlot")
  Patch.wrap(Encounter, "grassSlot", function(encounters, mapId, daytime, random)
    if random == nil and F.inLongGrass(st.mod and st.mod.game and st.mod.game.world) then random = F.longGrassRoll end
    return grassSlot(encounters, mapId, daytime, random)
  end)

  local rollFishing = Patch.original(World, "rollFishing")
  Patch.wrap(World, "rollFishing", function(self, ...)
    local save = self.game and self.game.save
    st.fish = { ability = F.leadAbility(save) }
    local ok, a, b, c = pcall(rollFishing, self, ...)
    st.fish = nil
    if not ok then error(a, 0) end
    return a, b, c
  end)

  -- The step's rate check and the rod's bite check are the first
  -- Encounter.triggers each one makes.
  local triggers = Encounter.triggers
  Patch.replace(Encounter, "triggers", function(rate, random)
    local step, fish = st.step, st.fish
    if step and not step.done and random == nil then
      step.done = true
      local ability = step.ability
      if F.LEVEL_HALVE[ability or ""] and rate and rate > 0 then
        step.rate = rate
        return triggers(rate, function(n)
          local v = F.random(n)
          step.byte = v
          return v
        end)
      end
      local new = F.rate(rate, ability)
      if rate and new ~= rate then
        if new > rate then st.stats.doubled = st.stats.doubled + 1 else st.stats.halved = st.stats.halved + 1 end
      end
      return triggers(new, random)
    end
    if fish and not fish.done and random == nil then
      fish.done = true
      -- Fish runs twice for these two (`.fish_attempt1`).
      if fish.ability == "SUCTION_CUPS" or fish.ability == "STICKY_HOLD" then
        return triggers(rate, random) or triggers(rate, random)
      end
    end
    return triggers(rate, random)
  end)

  local poisonFaint = Patch.original(World, "poisonFaintScript")
  Patch.wrap(World, "poisonFaintScript", function(self, event)
    if event and event.recovered then return F.recoveredScript(self, event) end
    return poisonFaint(self, event)
  end)

  Patch.replace(Breeding, "doEggStep", F.doEggStep)
  Patch.replace(StepEvents, "poisonStep", F.poisonStep)
end

function F.apply(mod, _cache, Log)
  st.mod = mod
  F.patch(require("src.world.gen2.World"), require("src.battle.gen2.Encounter"),
    require("src.core.gen2.Breeding"), require("src.world.gen2.StepEvents"))
  mod.hooks:wrap("encounter.roll", F.roll, HookOrder.of("encounter.roll", "FieldAbilities"))
  mod.events:on("battle.ended", F.battleEnded)
  if Log then Log.say("abilities: out of battle (encounters, fishing, Pickup, eggs, poison) on") end
end

return F
