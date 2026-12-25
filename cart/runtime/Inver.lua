-- Psychic Inver's inverse battle: PsychicInversHouse.asm
-- on Route 16.
--
--   * PickPsychicInverParty (engine/battle/pick_psychic_inver_party.asm):
--     Inver's party is six of PsychicInverGroup's seven mons, shuffled
--     (ShuffleRange), written to wInverGroup, which party_pointers.asm
--     names as INVER's party.  The extractor reads parties from the ROM's
--     party data, so INVER has none in the cache: the cart writes the six
--     into the live trainer class before `loadtrainer INVER, 1` reads it.
--     The seven are data/trainers/psychic_inver.asm's (the non-FAITHFUL
--     build); the engine's trainer mons keep level, species, item and
--     moves, not the abilities and natures (Trainers.lua).
--   * BATTLETYPE_INVERSE (_CheckTypeMatchup): the battle reads
--     InverseTypeMatchups, which is the type chart with every row turned
--     over (super effective to not very, not very and no effect to super),
--     and one row more: Ground on Flying is super effective, because an
--     inverse battle skips CheckAirborne's Flying type (the Air Balloon
--     and Levitate still float).  The rows after $fe (Foresight's) are not
--     there: Normal and Fighting hit Ghost super effectively, identified
--     or not.
--   * wInverseBattleScore (BattleCommand_supereffectivetext): 0 at the
--     battle's start, +1 for each super effective hit (to 127), -2 for each
--     not very effective one, whoever hits.  The script reads it after the
--     battle (`readmem`) and gives the reward by score.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local MODULE = ...
local Inver = {}

Inver.ADDRESS_SCORE = Addresses.ram.wInverseBattleScore
Inver.LEVEL = 65
Inver.PARTY_LENGTH = 6

-- data/trainers/psychic_inver.asm (tr_mon 65, species @ item; tr_moves).
Inver.MONS = {
  { species = "EXEGGUTOR", item = "FIGY_BERRY", moves = { "PSYCHIC_M", "SUNNY_DAY", "HP_FIRE", "SOLAR_BEAM" } },
  { species = "WEAVILE", moves = { "NIGHT_SLASH", "ICE_PUNCH", "SLASH", "SWORDS_DANCE" } },
  { species = "PARASECT", item = "KINGS_ROCK", moves = { "LEECH_LIFE", "SEED_BOMB", "SLUDGE_BOMB", "CUT" } },
  { species = "PORYGON2", item = "EVIOLITE", moves = { "RECOVER", "TRI_ATTACK", "THUNDER_WAVE", "SHADOW_BALL" } },
  { species = "SNORLAX", item = "LEFTOVERS", moves = { "CURSE", "REST", "SLEEP_TALK", "RETURN" } },
  { species = "JYNX", item = "WIDE_LENS", moves = { "PSYCHIC_M", "BLIZZARD", "NASTY_PLOT", "SING" } },
  { species = "ALAKAZAM", item = "FOCUS_SASH", moves = { "PSYCHIC_M", "ENERGY_BALL", "FOCUS_BLAST", "NASTY_PLOT" } },
}

-- ShuffleRange: indexes 0..n-1, then from the top down each swapped with
-- one at or below it (RandomRange).  `random(n)` answers 0..n-1.
function Inver.shuffle(n, random)
  local out = {}
  for i = 0, n - 1 do out[i + 1] = i end
  for c = n - 1, 1, -1 do
    local j = random(c + 1)
    out[c + 1], out[j + 1] = out[j + 1], out[c + 1]
  end
  return out
end

-- The party: wInverIndexes[c] for c = 6 down to 1 (the loop reads index c,
-- so the shuffle's first slot is never used).  `itemId` maps an item.
function Inver.party(random, itemId)
  local order = Inver.shuffle(#Inver.MONS, random)
  local party = {}
  for c = Inver.PARTY_LENGTH, 1, -1 do
    local src = Inver.MONS[order[c + 1] + 1]
    local moves = {}
    for i, m in ipairs(src.moves) do moves[i] = m end
    party[#party + 1] = {
      level = Inver.LEVEL, species = src.species, moves = moves,
      item = src.item and (itemId and itemId(src.item) or src.item) or nil,
    }
  end
  return party
end

-- InverseTypeMatchups from the chart's rows (multipliers 0, 5, 20).
Inver.INVERTED = { [20] = 5, [5] = 20, [0] = 20 }
-- `extra`: the chart's Foresight rows, when the chart keeps them apart.
function Inver.inverseRows(rows, extra)
  local out, seen = {}, {}
  for _, list in ipairs({ rows or {}, extra or {} }) do
    for _, row in ipairs(list) do
      local key = tostring(row.attacker) .. ">" .. tostring(row.defender)
      local m = Inver.INVERTED[row.multiplier]
      if m and not seen[key] then
        seen[key] = true
        out[#out + 1] = { attacker = row.attacker, defender = row.defender, multiplier = m }
      end
    end
  end
  out[#out + 1] = { attacker = "GROUND", defender = "FLYING", multiplier = 20 }
  return out
end

-- The score after one hit of `effectiveness` (the engine's x10).
function Inver.scored(score, effectiveness)
  score = score or 0
  if not effectiveness or effectiveness == 10 or effectiveness == 0 then return score end
  if effectiveness > 10 then return math.min(127, score + 1) end
  return math.max(-128, score - 2)
end

Inver.state = { score = 0, reward = nil }

function Inver.apply(mod, _cache, Log)
  local root = MODULE:match("^(.-)[^%.]+$")
  local BattleTypes = require(root .. "BattleTypes")
  local Items = require(root .. "Items")
  local Specials = require(root .. "Specials")
  local Identity = require(root .. "battle.Identity")
  local Battle = require("src.battle.gen2.Battle")
  local H = require(root .. "battle.HeldItems")
  local H2 = require(root .. "battle.HeldItems2")

  Specials.HANDLERS.PickPsychicInverParty = function()
    local game = mod.game
    local classes = game and game.data and game.data.trainers and game.data.trainers.classes
    local class = classes and classes.INVER
    if not class then return end
    class.trainers = class.trainers or {}
    class.trainers[1] = {
      id = "INVER1", index = 1, name = "Inver",
      party = Inver.party(function(n) return math.random(0, n - 1) end, Items.engineId),
      trainerType = "TRAINERTYPE_ITEM_MOVES",
    }
    -- The cache has no party for INVER, so Identity's index had no entry
    -- and the trainer.party hook left the team as built: no DVs, EVs or
    -- natures, no LEVEL SCALING, no DIFFICULTY (gpicart's playtest,
    -- 2026-12-03).  The party written above goes into that index.
    Identity.addTrainer(class, class.trainers[1], "INVER")
  end

  local function inverse() return BattleTypes.current == "INVERSE" end
  -- The INVERSE challenge (challenge/Runs.lua) turns the
  -- chart for every battle; Inver's score stays his battle's.
  local function inverseOn() return inverse() or (Inver.always ~= nil and Inver.always() and true or false) end

  -- The chart: the inverse rows (built once), then the Air Balloon's
  -- Ground rows for a holder (CheckAirborne without the Flying type).
  local inverted
  local matchupsAgainst = Patch.original(Battle, "matchupsAgainst")
  Patch.wrap(Battle, "matchupsAgainst", function(self, defender)
    if not inverseOn() then return matchupsAgainst(self, defender) end
    local chart = self.data and self.data.type_chart
    if not inverted then inverted = Inver.inverseRows(chart and chart.matchups, chart and chart.foresightMatchups) end
    if defender and not H2.grounded(self, defender) and H.held(self, defender) == "HELD_AIR_BALLOON" then
      local out = {}
      for i, row in ipairs(inverted) do out[i] = row end
      for _, t in ipairs(self:battlerTypes(defender) or {}) do
        out[#out + 1] = { attacker = "GROUND", defender = t, multiplier = 0 }
      end
      return out
    end
    return inverted
  end)

  -- The score, from each hit's effectiveness.
  local emit = Patch.original(Battle, "emit")
  Patch.wrap(Battle, "emit", function(self, event)
    if inverse() and type(event) == "table" and event.kind == "damage" then
      Inver.state.score = Inver.scored(Inver.state.score, event.effectiveness)
    end
    return emit(self, event)
  end)

  -- Inner to ScriptLink's link (HookOrder.lua): the reward below hands the
  -- next link an engine index, which ScriptLink would read again as one of
  -- Polished's numbers (272 is no item, 109 is the Ability Patch).
  -- Inner to BattleTypes' link too, which has already turned Polished's
  -- INVERSE (10) into the engine's NORMAL (0) by the time the row gets here:
  -- the battle's type is read off BattleTypes.current, which that link set
  -- (PR 1: the value was compared before, so the score never went
  -- back to 0 and a second inverse battle in a session started with the
  -- first one's).
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    local vm = ctx and ctx.vm
    if op == "loadvar" and type(cmd) == "table" then
      local a = cmd.args or args or {}
      if (cmd.var or a[1]) == BattleTypes.VAR_BATTLETYPE and inverse() then
        Inver.state.score = 0
      end
    elseif op == "readmem" and vm and cmd and cmd.args
        and Addresses.word(cmd) == Inver.ADDRESS_SCORE then
      vm.scriptVar = (Inver.state.score or 0) % 256
      Inver.state.reward = true
      return nil
    elseif op == "verbosegiveitem" and vm and Inver.state.reward and cmd and cmd.item == 0xff then
      -- The reward is Polished's item number in wScriptVar (setval, or
      -- random + addval LUM_BERRY / FIRST_STONE): the engine's index for it.
      Inver.state.reward = nil
      local numbering = Items.state and Items.state.numbering
      local id = numbering and numbering.regular and numbering.regular[vm.scriptVar or 0]
      local items = mod.game and mod.game.data and mod.game.data.items
      local def = id and items and items[id]
      if type(def) == "table" and def.index then
        local row = {}
        for k, v in pairs(cmd) do row[k] = v end
        row.item = def.index
        row.args = { def.index, (cmd.args or {})[2] }
        return nextFn(ctx, op, row.args, row)
      end
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "Inver"))
  if Log then Log.say("Psychic Inver: his party and the inverse battle") end
end

return Inver
