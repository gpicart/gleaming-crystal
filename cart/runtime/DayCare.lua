-- Polished's Day Care eggs (engine/events/daycare.asm DayCare_GenerateEgg,
-- engine/pokemon/breeding.asm), on the engine's Day Care.
--
-- The engine's day care (src/core/gen2/Breeding.lua) keeps the deposit and
-- withdraw menus, the yard, the step counter and the hatching; this module
-- answers the three places where Polished's rules differ from Crystal's:
--
--   * CheckBreedmonCompatibility, through the engine's
--     `breeding.compatibility` hook: no egg groups in common, two of the same
--     gender, two Dittos or a genderless mon without a Ditto never breed;
--     the same species is "highly", any other pair "moderately" compatible,
--     one step lower when the two share an OT id.  Crystal's matching-DVs
--     rule is gone.  The four answers map onto the engine's scale (0, 51,
--     128, 254) so its compatibility line reads the same as Polished's.
--   * DayCareStep's odds (Breeding.eggChance, patched): 20, 50 and 70 in a
--     hundred, 40, 80 and 88 with the Oval Charm.
--   * DayCare_GenerateEgg (Breeding.makeEgg, patched): the mother (or the
--     one that is not a Ditto) gives the species, through Polished's own
--     egg species table, and either parent's when both are the same species;
--     the egg is level 1 (EGG_LEVEL); three DVs are inherited (five with a
--     Destiny Knot, and a Power item's stat always); the ability slot is the
--     mother's 60% of the time, the hidden one more often with an Ability
--     Capsule or Patch; an Everstone passes its holder's nature; a shiny is
--     1 in 4096, better with the Shiny Charm and parents of different OTs,
--     plus the SHINY ODDS option's extra roll (ctx.extraShiny);
--     the moves are the level-1 ones, then the level-up moves both parents
--     know, then the father's and the mother's egg moves; the ball is the
--     mother's; the hatch counter is 5 * (the species' hatch rate + 1).
--
-- Left out: forms (no regional form breeds before Goldenrod), and the
-- Mirror Herb (DayCareStep's 1-in-256 egg-move copy between the parents).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local DayCare = {}

DayCare.EGG_LEVEL = 1
DayCare.EGG_NAME = "Egg"
DayCare.DITTO = "DITTO"
DayCare.NIDORAN_F, DayCare.NIDORAN_M = "NIDORAN_F", "NIDORAN_M"
DayCare.NUM_MOVES = 4

-- Polished's wBreedingCompatibility and the engine's numbers for them.
DayCare.INCOMPATIBLE, DayCare.SLIGHTLY, DayCare.MODERATELY, DayCare.HIGHLY = 0, 1, 2, 3
DayCare.ENGINE_VALUE = { [0] = 0, 51, 128, 254 }

-- happiness_egg.asm .got_odds: percent, and with the Oval Charm.
DayCare.ODDS = { [1] = { 20, 40 }, [2] = { 50, 80 }, [3] = { 70, 88 } }

-- HP, Attack, Defense, Speed, Sp. Atk, Sp. Def (PowerItems, InheritDV).
DayCare.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }
DayCare.POWER_ITEMS = { "POWER_WEIGHT", "POWER_BRACER", "POWER_BELT", "POWER_ANKLET", "POWER_LENS", "POWER_BAND" }

DayCare.HATCH = {
  HATCH_FASTEST = 0, HATCH_FASTER = 1, HATCH_FAST = 2, HATCH_MEDIUM_FAST = 3,
  HATCH_MEDIUM_SLOW = 4, HATCH_SLOW = 5, HATCH_SLOWER = 6, HATCH_SLOWEST = 7,
}

-- ---------------------------------------------------------------- helpers

-- "female", "male" or "unknown", from the species' ratio and the gender bit.
function DayCare.gender(ctx, mon)
  if not mon then return "unknown" end
  if mon.species == DayCare.DITTO then return "ditto" end
  local def = ctx.species(mon.species)
  local ratio = def and def.gender
  if ratio == nil or ratio == "GENDER_UNKNOWN" then return "unknown" end
  if ratio == "GENDER_F0" then return "male" end
  if ratio == "GENDER_F100" then return "female" end
  return (mon.dvs and mon.dvs.female) and "female" or "male"
end

local function noEggs(def)
  local groups = def and def.eggGroups
  if type(groups) ~= "table" then return true end
  for _, g in ipairs(groups) do if g ~= "EGG_NONE" then return false end end
  return true
end

local function groupsMatch(ctx, a, b)
  local da, db = ctx.species(a.species), ctx.species(b.species)
  if noEggs(db) or noEggs(da) then return false end
  if b.species == DayCare.DITTO or a.species == DayCare.DITTO then return true end
  for _, x in ipairs(da.eggGroups) do
    for _, y in ipairs(db.eggGroups) do
      if x == y then return true end
    end
  end
  return false
end

-- CheckBreedmonCompatibility: INCOMPATIBLE .. HIGHLY.
function DayCare.compatibility(ctx, mon1, mon2)
  if not (mon1 and mon2) then return DayCare.INCOMPATIBLE end
  if not groupsMatch(ctx, mon1, mon2) then return DayCare.INCOMPATIBLE end
  local g1, g2 = DayCare.gender(ctx, mon1), DayCare.gender(ctx, mon2)
  if g1 == g2 then return DayCare.INCOMPATIBLE end
  if g1 ~= "ditto" and g2 ~= "ditto" and (g1 == "unknown" or g2 == "unknown") then
    return DayCare.INCOMPATIBLE
  end
  local value = mon1.species == mon2.species and DayCare.HIGHLY or DayCare.MODERATELY
  if mon1.otId == mon2.otId then value = value - 1 end
  return value
end

-- The engine's value back to Polished's.
function DayCare.fromEngine(value)
  for k, v in pairs(DayCare.ENGINE_VALUE) do if v == value then return k end end
  return nil
end

-- CheckParentItem: nil, or 1 or 2 (a random one when both hold it).
local function parentItem(ctx, parents, item)
  local a, b = parents[1].item == item, parents[2].item == item
  if a and b then return ctx.random(2) + 1 end
  if a then return 1 end
  if b then return 2 end
  return nil
end

-- FillMoves at a level: the last four level-up moves at or below it.
local function levelMoves(def, level)
  local out = {}
  for _, row in ipairs(def and def.levelMoves or {}) do
    if (row.level or 0) <= level then
      local known = false
      for _, m in ipairs(out) do if m == row.move then known = true end end
      if not known then
        if #out >= DayCare.NUM_MOVES then table.remove(out, 1) end
        out[#out + 1] = row.move
      end
    end
  end
  return out
end

-- InheritMove: skip a known move, else the first empty slot, else shift.
local function inherit(moves, move)
  for _, m in ipairs(moves) do if m == move then return end end
  if #moves >= DayCare.NUM_MOVES then table.remove(moves, 1) end
  moves[#moves + 1] = move
end

local function moveIds(mon)
  local out = {}
  for i = 1, DayCare.NUM_MOVES do
    local m = mon.moves and mon.moves[i]
    local id = type(m) == "table" and m.id or m
    if not id then break end
    out[#out + 1] = id
  end
  return out
end

-- InitEggMoves.
function DayCare.eggMoves(ctx, species, mother, father, mon1, mon2)
  local def = ctx.species(species) or {}
  local moves = levelMoves(def, DayCare.EGG_LEVEL)
  local levelSet, eggSet = {}, {}
  for _, row in ipairs(def.levelMoves or {}) do levelSet[row.move] = true end
  for _, m in ipairs(def.eggMoves or {}) do eggSet[m] = true end
  -- The level-up moves both parents know (breedmon 1's order).
  local second = moveIds(mon2)
  for _, move in ipairs(moveIds(mon1)) do
    local shared = false
    for _, m in ipairs(second) do if m == move then shared = true end end
    if shared and levelSet[move] then inherit(moves, move) end
  end
  for _, parent in ipairs({ father, mother }) do
    for _, move in ipairs(moveIds(parent)) do
      if eggSet[move] then inherit(moves, move) end
    end
  end
  return moves
end

-- ---------------------------------------------------------------- the egg

-- DayCare_GenerateEgg.  `ctx`: species(id) (the cache's Polished record),
-- random(n) (0..n-1), natures (the names, in order), hasKeyItem(name).
-- Answers a table of what the egg is made of; DayCare.build makes the mon.
function DayCare.generate(ctx, mon1, mon2)
  local parents = { mon1, mon2 }
  -- wBreedMotherOrNonDitto: 1 or 2.
  local mother
  if mon1.species == DayCare.DITTO then
    mother = 2
  elseif mon2.species == DayCare.DITTO then
    mother = 1
  else
    mother = DayCare.gender(ctx, mon1) == "female" and 1 or 2
  end
  local father = 3 - mother
  local function motherUnlessSame()
    if mon1.species == mon2.species then return ctx.random(2) + 1 end
    return mother
  end

  local from = parents[motherUnlessSame()]
  local def = ctx.species(from.species) or {}
  local species = (def.egg and def.egg.species) or from.species
  if species == DayCare.NIDORAN_F or species == DayCare.NIDORAN_M then
    species = ctx.random(256) < 128 and DayCare.NIDORAN_F or DayCare.NIDORAN_M
  end
  local eggDef = ctx.species(species) or {}

  -- DVs: three random bytes, then the inheritance.
  local b0, b1, b2 = ctx.random(256), ctx.random(256), ctx.random(256)
  local dvs = {
    hp = math.floor(b0 / 16), attack = b0 % 16,
    defense = math.floor(b1 / 16), speed = b1 % 16,
    specialAttack = math.floor(b2 / 16), specialDefense = b2 % 16,
  }
  local left = parentItem(ctx, parents, "DESTINY_KNOT") and 5 or 3
  local done, count = {}, 0
  local function inheritDV(stat, parent)
    if left == 0 or count == 6 then return false end
    local key = DayCare.STATS[stat + 1]
    if done[key] then return true end
    done[key], count, left = true, count + 1, left - 1
    dvs[key] = (parents[parent].dvs or {})[key] or dvs[key]
    return true
  end
  for stat, item in ipairs(DayCare.POWER_ITEMS) do
    local holder = parentItem(ctx, parents, item)
    if holder then inheritDV(stat - 1, holder) end
  end
  repeat
    local a = ctx.random(12)
    local ok = inheritDV(math.floor(a / 2), a % 2 == 1 and 2 or 1)
  until not ok

  -- The ability slot.
  local patches = 3
  for _, p in ipairs(parents) do
    if p.item == "ABILITYPATCH" or p.item == "ABILITY_CAP" then patches = patches - 1 end
  end
  local slot
  if patches ~= 3 and ctx.random(patches * 2) == 0 then
    slot = 3
  elseif ctx.random(5) >= 2 then
    slot = ((parents[mother].dvs or {}).abilitySlot) or 1
  else
    local r = ctx.random(40)
    slot = r < 2 and 3 or (r < 21 and 2 or 1)
  end

  -- The nature.
  local nature
  local keeper = parentItem(ctx, parents, "EVERSTONE")
  if keeper then
    nature = (parents[keeper].dvs or {}).nature
  end
  if not nature then nature = ctx.natures[ctx.random(#ctx.natures) + 1] end

  -- The shiny bit.
  local shiny = false
  if ctx.random(256) == 0 then
    local roll = ctx.random(16)
    local c = 1
    if ctx.hasKeyItem and ctx.hasKeyItem("SHINY_CHARM") then c = c + 2 end
    if mon1.otId ~= mon2.otId then c = c + 5 end
    shiny = roll < c
  end
  -- SHINY ODDS (the cart's option): one more roll when Polished's said no,
  -- as a wild or gift mon gets (Stats.roll); "always" makes every egg shiny.
  if not shiny and ctx.extraShiny then shiny = ctx.extraShiny(ctx.random) and true or false end

  -- The gender bit: RandomRange(8) < the ratio's eighths.
  local eighths = ({ GENDER_F0 = 0, GENDER_F12_5 = 1, GENDER_F25 = 2, GENDER_F37_5 = 3,
    GENDER_F50 = 4, GENDER_F62_5 = 5, GENDER_F75 = 6, GENDER_F87_5 = 7, GENDER_F100 = 8 })[eggDef.gender or ""]
  local female = eighths ~= nil and ctx.random(8) < eighths

  dvs.special = dvs.specialAttack
  dvs.nature, dvs.abilitySlot, dvs.shiny, dvs.female = nature, slot, shiny, female

  local moves = DayCare.eggMoves(ctx, species, parents[mother], parents[father], mon1, mon2)
  local ballFrom = parents[motherUnlessSame()]
  local ball = (type(ballFrom.caught) == "table" and ballFrom.caught.ball) or ballFrom.caughtBall or "POKE_BALL"
  local hatch = DayCare.HATCH[eggDef.hatch or ""] or 0
  return {
    species = species, dvs = dvs, moves = moves, ball = ball,
    cycles = (hatch + 1) * 5, mother = mother,
  }
end

-- The egg as the engine's mon.  `Mon` is src.battle.gen2.Mon.
function DayCare.build(data, Mon, made, opts)
  opts = opts or {}
  local moves = {}
  for i, id in ipairs(made.moves) do
    local def = data and data.moves and data.moves[id]
    local pp = (def and def.pp) or 0
    moves[i] = { id = id, pp = pp, maxPp = pp }
  end
  local egg = Mon.new(data, made.species, DayCare.EGG_LEVEL, {
    dvs = made.dvs, moves = moves, hp = 0, nickname = DayCare.EGG_NAME,
  })
  if not egg then return nil end
  egg.item = nil
  egg.isEgg = true
  egg.eggSteps = made.cycles
  egg.ot = opts.playerName
  egg.otId = opts.playerId
  egg.caught = { time = 0, level = 0, location = 0, ball = made.ball }
  return egg
end

-- engine/events/odd_egg.asm and data/events/odd_eggs.asm: Polished's Odd
-- Egg, one of ten, every one shiny with its hidden ability, a Quirky nature
-- and 11 in every DV, 20 hatch cycles and Dizzy Punch.  The gender is a
-- random bit (the ratio still decides for a one-gender species).
DayCare.ODD_EGG_ODDS = { 10, 24, 38, 48, 60, 72, 84, 91, 93, 100 }
DayCare.ODD_EGGS = {
  { "PICHU", { "THUNDERSHOCK", "CHARM", "DIZZY_PUNCH" } },
  { "CLEFFA", { "TACKLE", "CHARM", "DIZZY_PUNCH" } },
  { "IGGLYBUFF", { "SING", "CHARM", "DIZZY_PUNCH" } },
  { "TYROGUE", { "TACKLE", "RAGE", "FORESIGHT", "DIZZY_PUNCH" } },
  { "SMOOCHUM", { "TACKLE", "LICK", "DIZZY_PUNCH" } },
  { "ELEKID", { "QUICK_ATTACK", "LEER", "DIZZY_PUNCH" } },
  { "MAGBY", { "HAZE", "LEER", "DIZZY_PUNCH" } },
  { "MIME_JR_", { "BARRIER", "CONFUSION", "TACKLE", "DIZZY_PUNCH" } },
  { "HAPPINY", { "MINIMIZE", "TACKLE", "METRONOME", "DIZZY_PUNCH" } },
  { "MUNCHLAX", { "SWEET_KISS", "METRONOME", "TACKLE", "DIZZY_PUNCH" } },
}
DayCare.ODD_EGG_CYCLES = 20

-- The egg's row for RandomRange(100)'s roll: the first odds entry above it.
function DayCare.oddEggIndex(roll)
  for i, top in ipairs(DayCare.ODD_EGG_ODDS) do
    if roll < top then return i end
  end
  return #DayCare.ODD_EGG_ODDS
end

-- What GiveSpecialEgg writes, as DayCare.build's input.
function DayCare.oddEgg(ctx, roll, femaleBit)
  local row = DayCare.ODD_EGGS[DayCare.oddEggIndex(roll)]
  local dvs = { hp = 11, attack = 11, defense = 11, speed = 11, specialAttack = 11, specialDefense = 11,
    special = 11, nature = "QUIRKY", abilitySlot = 3, shiny = true, female = femaleBit }
  local def = ctx.species and ctx.species(row[1])
  local ratio = def and def.gender
  if ratio == "GENDER_F0" then dvs.female = false elseif ratio == "GENDER_F100" then dvs.female = true end
  local moves = {}
  for i, id in ipairs(row[2]) do moves[i] = id end
  return { species = row[1], dvs = dvs, moves = moves, ball = "POKE_BALL", cycles = DayCare.ODD_EGG_CYCLES }
end

-- data/events/odd_eggs.asm MystriEgg (GiveMystriEgg, the Mystri Stage's
-- egg): a female Togepi with Growl, Charm, Moonblast and Aeroblast, 15 in
-- every DV, shiny with its hidden ability and a Quirky nature, 20 cycles.
DayCare.MYSTRI_EGG = { species = "TOGEPI", moves = { "GROWL", "CHARM", "MOONBLAST", "AEROBLAST" } }

function DayCare.mystriEgg()
  local dvs = { hp = 15, attack = 15, defense = 15, speed = 15, specialAttack = 15, specialDefense = 15,
    special = 15, nature = "QUIRKY", abilitySlot = 3, shiny = true, female = true }
  local moves = {}
  for i, id in ipairs(DayCare.MYSTRI_EGG.moves) do moves[i] = id end
  return { species = DayCare.MYSTRI_EGG.species, dvs = dvs, moves = moves, ball = "POKE_BALL",
    cycles = DayCare.ODD_EGG_CYCLES }
end

-- The special: 1 into the party, 2 into the current box, 0 with both full.
function DayCare.giveOddEgg(ctx, data, Mon, save, Boxes)
  if not save then return 0 end
  return DayCare.giveSpecialEgg(data, Mon, save, Boxes, DayCare.oddEgg(ctx, ctx.random(100), ctx.random(2) == 1))
end

-- GiveSpecialEgg: `made` (DayCare.build's input) into the party, else the
-- current box; 1, 2, or 0 with both full.
function DayCare.giveSpecialEgg(data, Mon, save, Boxes, made)
  if not save then return 0 end
  local egg = DayCare.build(data, Mon, made, { playerName = "Egg" })
  if not egg then return 0 end
  -- GiveSpecialEgg copies .EggName into the OT too.
  egg.otId = 0
  save.party = save.party or {}
  if #save.party < (Mon.PARTY_SIZE or 6) then
    save.party[#save.party + 1] = egg
    return 1
  end
  if Boxes and not Boxes.isFull(save, save.currentBox) then
    local box = Boxes.box(save, save.currentBox)
    box[#box + 1] = egg
    return 2
  end
  return 0
end

-- Installs the hook and the two patches.  `cache` is the cart's Cache.
function DayCare.apply(mod, cache, Log)
  local Breeding = require("src.core.gen2.Breeding")
  local Mon = require("src.battle.gen2.Mon")
  local mons = cache:data("pokemon")
  mons = mons.pokemon or mons
  local Stats = require(mod.path:gsub("[/\\]", ".") .. ".runtime.battle.Stats")
  local function random(n)
    if love and love.math then return love.math.random(0, n - 1) end
    return math.random(0, n - 1)
  end
  local function save() return mod.game and mod.game.save end
  local function hasKeyItem(name)
    local inv = save() and save().inventory
    return type(inv) == "table" and (inv[name] or 0) > 0
  end
  local Options = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Options")
  local ctx = { species = function(id) return mons[id] end, random = random,
    natures = Stats.NATURES, hasKeyItem = hasKeyItem,
    extraShiny = function(rand) return Options.extraShiny(Options.get(save(), "shinyOdds"), rand) end }
  DayCare.ctx = ctx

  mod.hooks:wrap("breeding.compatibility", function(_, c)
    return DayCare.ENGINE_VALUE[DayCare.compatibility(ctx, c.mon1, c.mon2)]
  end, HookOrder.of("breeding.compatibility", "DayCare"))
  local eggChance = Patch.original(Breeding, "eggChance")
  Patch.wrap(Breeding, "eggChance", function(value, ...)
    local level = DayCare.fromEngine(value)
    local odds = level and DayCare.ODDS[level]
    if not odds then return eggChance(value, ...) end
    local percent = hasKeyItem("OVAL_CHARM") and odds[2] or odds[1]
    -- The engine rolls a byte against this; Polished rolls 0-99.
    return math.floor(percent * 256 / 100 + 0.5)
  end)
  local makeEgg = Breeding.makeEgg
  Patch.replace(Breeding, "makeEgg", function(data, mon1, mon2, opts, ...)
    if not (mon1 and mon2) then return makeEgg(data, mon1, mon2, opts, ...) end
    local made = DayCare.generate(ctx, mon1, mon2)
    return DayCare.build(data, Mon, made, opts) or makeEgg(data, mon1, mon2, opts, ...)
  end)
  local Boxes = require("src.core.gen2.Boxes")
  local Specials = require(mod.path:gsub("[/\\]", ".") .. ".runtime.Specials")
  Specials.HANDLERS.GiveOddEgg = function(vm)
    vm.scriptVar = DayCare.giveOddEgg(ctx, mod.game and mod.game.data, Mon, save(), Boxes)
  end
  -- The Mystri Stage's egg: a silent no-op before (tools/coverage.lua).
  Specials.HANDLERS.GiveMystriEgg = function(vm)
    vm.scriptVar = DayCare.giveSpecialEgg(mod.game and mod.game.data, Mon, save(), Boxes, DayCare.mystriEgg())
  end
  if Log then Log.say("day care: Polished's compatibility, odds, eggs, Odd Egg and Mystri egg") end
end

return DayCare
