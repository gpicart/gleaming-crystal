-- Polished's experience.
--
-- The engine pays Crystal's: the base experience split between the
-- participants before the boosts, then a second pass for the Exp. Share
-- holders, a mon that both fought and held the Share paid twice with two
-- lines.  Polished's GiveExperiencePoints (engine/battle/core.asm) is one
-- pass over the party:
--
--   * a mon that is alive and either fought (GetParticipantsNotFainted) or
--     holds an Exp. Share (GetExpShareParticipants) gets its EVs
--     (GiveBattleEVs: the phase 4 award, untouched), then, unless EXP GAIN
--     is No or it is at level 100, its experience and one line;
--   * the base experience times the foe's level over 7 (EXP GAIN New:
--     GetNewBaseExp over 5), then x1.5 for a traded mon, x1.5 in a trainer
--     battle and x1.5 with a Lucky Egg, each floored;
--   * .MaybeScaleExp: with participants (p) and holders (e) both present,
--     times (P + E) over 2·e·p, where P is e for a participant and E is p
--     for a holder; otherwise over p (or e); then, with New, times
--     d/e twice and isqrt(d)/isqrt(e) once (d = 2·L + 10, e = L + L' + 10);
--   * at least 1.
--
-- GiveExperiencePointsAfterCatch runs the same after a catch, except in the
-- catch lesson (PokeBallEffect jumps to FinishTutorial first).
--
-- EXP SHARE (the cart's row, gpicart's earlier port): Held is the above.
-- Gen 6 pays every live mon: the participants their whole amount (no
-- split), the rest half (Reduced: a quarter) with one line, "The rest of
-- your team gained EXP. Points!"; the Exp. Share item does nothing, and
-- the rest get their EVs whole.
--
-- EXP RATE (the cart's row, gpicart 2026-11-08, against the level scaling's
-- feedback): 100%, 75%, 50% or 25% of the amount, floored, after
-- everything else and before the minimum of 1.
--
-- Mechanism: the battle.exp_award hook (the award itself, through the
-- engine's applyShare, which pays the EVs, the experience, the levels and
-- the moves) and the exp.gain hook (the amount each applyShare pays);
-- battle.catch_exp for the catch.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Experience = {}
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")

Experience.REST_TEXT = "The rest of your\nteam gained\vExp.Points!"
Experience.MAX_LEVEL = 100
-- data/pokemon/base_exp_exceptions.asm: species and the byte stored with
-- it (the plain form, with the extended-species bit for Happiny), and the
-- base experience.  GetNewBaseExp looks the mon up by its species and its
-- form byte ANDed with EXTSPECIES_MASK ($20) alone, so the form's own bits
-- never reach the key and no entry matches: in the ROM, Chansey, Blissey
-- and Happiny get the stage formula like any mon (measured
-- in a battle: a level 30 Chansey pays 948 at level 30, 158 x 30 / 5, not
-- 395's 2370).  The lookup is kept as the ROM does it.
Experience.NEW_BASE_EXCEPTIONS = {
  CHANSEY = { key = 0x01, exp = 395 }, BLISSEY = { key = 0x01, exp = 635 }, HAPPINY = { key = 0x21, exp = 110 },
}
Experience.EXTSPECIES_MASK = 0x20
-- LegendaryMons (data/pokemon/legendary_mons.asm, both lists).
Experience.LEGENDARIES = { ARTICUNO = true, ZAPDOS = true, MOLTRES = true, RAIKOU = true,
  ENTEI = true, SUICUNE = true, MEWTWO = true, MEW = true, LUGIA = true, HO_OH = true, CELEBI = true }
Experience.PLAIN_FORM = 1
Experience.NO_FORM = 0

local floor = math.floor

-- .GetSqrt: the integer square root, 15 from 225 up.
function Experience.isqrt(a)
  if a >= 225 then return 15 end
  local c = 0
  repeat c = c + 1 until c * c >= a
  if c * c == a then return c end
  return c - 1
end

local function bst(def)
  local b = def and def.baseStats or {}
  return (b.hp or 0) + (b.attack or 0) + (b.defense or 0) + (b.speed or 0)
    + (b.specialAttack or 0) + (b.specialDefense or 0)
end

-- The stage multiplier of GetNewBaseExp (in twentieths): 10 for a
-- legendary or a second stage, 4 for a basic mon that evolves, 7 for a
-- first stage or a mon that never evolves.  `pokemon` is the cache's
-- table (egg species and evolutions), `form` the mon's form number.
-- The code is followed in its odd corners too: an egg species written
-- with NO_FORM (Ekans, Magikarp, Dunsparce) never equals the mon's form, so
-- such a mon counts as a second stage; a family with no egg species ($ff)
-- counts as 7.
function Experience.stageMultiplier(pokemon, species, form)
  if Experience.LEGENDARIES[species] then return 10 end
  local def = pokemon[species]
  if not def then return 7 end
  local egg = def.egg
  if not egg or egg.species == "EGG" or egg.speciesId == 255 then return 7 end
  if egg.species == species and egg.form == form then
    local evos = def.evolutions
    if type(evos) == "table" and #evos > 0 then return 4 end
    return 7
  end
  local base = pokemon[egg.species]
  for _, evo in ipairs(base and base.evolutions or {}) do
    if evo.into == species and (evo.form == Experience.NO_FORM or evo.form == nil or evo.form == form) then
      return 7
    end
  end
  return 10
end

-- GetNewBaseExp: the base stats' total times the stage over 20, halved
-- with .5 rounding up.  The exceptions' table is looked up as the ROM
-- does (see NEW_BASE_EXCEPTIONS): with the extended-species bit as the key's
-- second byte, which matches none of its entries.
function Experience.newBaseExp(pokemon, species, form, def)
  form = form or Experience.PLAIN_FORM
  def = def or pokemon[species]
  local row = Experience.NEW_BASE_EXCEPTIONS[species]
  local id = def and (def.speciesId or def.id)
  local ext = type(id) == "number" and id > 255 and Experience.EXTSPECIES_MASK or 0
  if row and row.key == ext then return row.exp end
  local m = Experience.stageMultiplier(pokemon, species, form)
  local tenths = floor(bst(def) * m / 10)
  return floor(tenths / 2) + tenths % 2
end

-- The amount one mon gets.  p:
--   base        the foe's base experience (Old) or GetNewBaseExp (New)
--   mode        "old" | "new"
--   foeLevel, level
--   traded, trainer, luckyEgg
--   participant, holder   this mon's flags
--   participants, holders the counts (alive)
--   share       nil (Polished's split) or a fraction (Gen 6: 1, 1/2, 1/4)
--   rate        EXP RATE, a percentage (nil or 100: all of it)
function Experience.amount(p)
  local q = (p.base or 0) * (p.foeLevel or 1)
  q = floor(q / (p.mode == "new" and 5 or 7))
  if p.traded then q = floor(q * 3 / 2) end
  if p.trainer then q = floor(q * 3 / 2) end
  if p.luckyEgg then q = floor(q * 3 / 2) end
  if p.share then
    q = floor(q * p.share)
  else
    local parts, holders = p.participants or 0, p.holders or 0
    if parts == 0 or holders == 0 then
      local n = parts == 0 and holders or parts
      q = floor(q / math.max(1, n))
    else
      local m = 0
      if p.holder then m = m + parts end
      if p.participant then m = m + holders end
      q = floor(q * m)
      q = floor(q / (2 * holders * parts))
    end
  end
  if p.mode == "new" then
    local L = p.foeLevel or 1
    local d = 2 * L + 10
    local e = L + (p.level or 1) + 10
    q = floor(q * d / e)
    q = floor(q * d / e)
    q = floor(q * Experience.isqrt(d) / Experience.isqrt(e))
  end
  -- EXP RATE (the cart's row): a percentage of the whole, last.
  if p.rate and p.rate ~= 100 then q = floor(q * p.rate / 100) end
  if q < 1 then q = 1 end
  return q
end

-- Who gets what, in party order.  `party` the party, `participantSet` the
-- indices that fought (fainted ones are dropped here), `opts`:
--   expShare  "held" | "gen6" | "gen6reduced"
--   isHolder(mon)
-- Returns rows { index, mon, participant, holder, share, rest }.
function Experience.recipients(party, participantSet, opts)
  opts = opts or {}
  local alive = function(mon) return mon and (mon.hp or 0) > 0 and not mon.isEgg end
  local parts, holders = 0, 0
  local flags = {}
  for i, mon in ipairs(party) do
    if alive(mon) then
      local isP = participantSet[i] and true or false
      local isH = opts.expShare == "held" and opts.isHolder and opts.isHolder(mon) or false
      flags[i] = { participant = isP, holder = isH }
      if isP then parts = parts + 1 end
      if isH then holders = holders + 1 end
    end
  end
  local rows = {}
  for i, mon in ipairs(party) do
    local f = flags[i]
    if f then
      if opts.expShare == "gen6" or opts.expShare == "gen6reduced" then
        local share = f.participant and 1 or (opts.expShare == "gen6" and 1 / 2 or 1 / 4)
        rows[#rows + 1] = { index = i, mon = mon, participant = f.participant, holder = false,
          share = share, rest = not f.participant }
      elseif f.participant or f.holder then
        rows[#rows + 1] = { index = i, mon = mon, participant = f.participant, holder = f.holder }
      end
    end
  end
  return rows, parts, holders
end

-- The rows cut down to the mon at party index `index`, paid as the only
-- participant: rows, participants, holders.
function Experience.onlyRow(rows, index)
  for _, row in ipairs(rows) do
    if row.index == index then
      return { { index = index, mon = row.mon, participant = true, holder = false } }, 1, 0
    end
  end
  return {}, 0, 0
end

-- The award, for the battle.exp_award hook: `battle` the engine's battle,
-- `ctx` the hook's.  `settings` = { exp, expShare }.  `pending` is the
-- table the exp.gain hook reads the amounts from.
function Experience.award(battle, ctx, settings, env)
  local party = battle.party or {}
  local loser = ctx.loser or battle.enemy
  local participantSet = {}
  for _, index in ipairs(ctx.recipients or {}) do participantSet[index] = true end
  local rows, parts, holders = Experience.recipients(party, participantSet, {
    expShare = settings.expShare,
    isHolder = function(mon) return mon.item == "EXP_SHARE" end,
  })
  -- ctx.only (the Solo run, challenge/Runs.lua): that mon alone is paid,
  -- as the one participant, whatever EXP SHARE says.
  if ctx.only then
    rows, parts, holders = Experience.onlyRow(rows, ctx.only)
  end
  local foeLevel = loser and loser.level or 1
  local base
  if settings.exp == "new" then
    base = env.newBase(loser)
  else
    local def = battle.speciesDef and battle:speciesDef(loser)
    base = def and def.baseExp or 0
  end
  local restSaid = false
  -- LEVEL CAP (LevelCap.lua): no experience at the cap, and
  -- none past its first point.
  local cap = settings.levelCap
  local capped = {}
  for _, row in ipairs(rows) do
    local mon = row.mon
    local pays = settings.exp ~= "none" and (mon.level or 1) < Experience.MAX_LEVEL
    if pays and cap and (mon.level or 1) >= cap then
      pays = false
      capped[#capped + 1] = mon
    end
    local amount = 0
    if pays then
      amount = Experience.amount({
        base = base, mode = settings.exp, foeLevel = foeLevel, level = mon.level,
        traded = battle.isOutsider and battle:isOutsider(mon) or false,
        trainer = battle.trainer ~= nil,
        luckyEgg = mon.item == "LUCKY_EGG",
        participant = row.participant, holder = row.holder,
        participants = parts, holders = holders,
        share = row.share, rate = settings.expRate,
      })
      if cap and env.expAt then
        local toCap = env.expAt(mon, cap)
        if toCap then amount = math.max(0, math.min(amount, toCap - (mon.experience or 0))) end
      end
    end
    if row.rest and pays and not restSaid then
      restSaid = true
      if battle.emit then battle:emit({ kind = "message", text = env.restText() }) end
    end
    env.pending[mon] = amount
    if pays and not row.rest then
      ctx.applyShare(mon, 1, true)
    else
      ctx.applyShare(mon, 1, nil)
    end
    env.pending[mon] = nil
  end
  -- "X is at the level cap!", once a battle for each.
  if #capped > 0 and battle.emit and env.capLine then
    battle.cartCapSaid = battle.cartCapSaid or {}
    for _, mon in ipairs(capped) do
      if not battle.cartCapSaid[mon] then
        battle.cartCapSaid[mon] = true
        battle:emit({ kind = "message", text = env.capLine(mon) })
      end
    end
  end
end

-- GiveExperiencePointsAfterCatch's place (engine/items/item_effects.asm):
-- "Gotcha!", ClearSprites, then the EXP, its level-ups and new moves, and
-- only then the #DEX and the nickname.  The engine pays the EXP at the
-- throw (Battle:caught) but leaves its lines in the battle's queue, which
-- the catch site does not read: the level-up line never showed (playtest,
-- 2026-11-16).  The lines go right after the clear-sprites step.
function Experience.catchLines(BattleState)
  local pushCaught = Patch.original(BattleState, "pushCaught")
  Patch.wrap(BattleState, "pushCaught", function(self, enemy, itemId, ...)
    local battle = self.battle
    local events = battle and battle.takeEvents and battle:takeEvents() or {}
    if #events == 0 then return pushCaught(self, enemy, itemId, ...) end
    local injected = false
    local push = self.push
    self.push = function(s, item, ...)
      local out = push(s, item, ...)
      if not injected and type(item) == "table" and item.kind == "clear-sprites" then
        injected = true
        for _, e in ipairs(events) do push(s, e) end
      end
      return out
    end
    local results = { pcall(pushCaught, self, enemy, itemId, ...) }
    self.push = nil
    if not injected then
      -- The tutorial's catch, or a site with no clear-sprites step: after
      -- whatever it said.
      for _, e in ipairs(events) do self:push(e) end
    end
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2)
  end)
end

function Experience.apply(mod, cache, Options, Log)
  local pokemon = cache:data("pokemon") or {}
  local env = { pending = setmetatable({}, { __mode = "k" }) }
  function env.newBase(loser)
    local species = loser and loser.species
    local def = pokemon[species]
    local form = Experience.PLAIN_FORM
    local name = loser and (loser.form or (type(loser.dvs) == "table" and loser.dvs.form))
    local formDef = name and def and def.forms and def.forms[name]
    if formDef then form = formDef.form or form end
    local useDef = def
    if formDef and formDef.baseStats then useDef = formDef end
    return Experience.newBaseExp(pokemon, species, form, useDef)
  end
  function env.restText()
    local ok, Strings = pcall(require, "src.core.Strings")
    if ok and Strings then return Strings(Experience.REST_TEXT) end
    return Experience.REST_TEXT
  end
  -- The experience a level starts at, for the level cap.
  function env.expAt(mon, level)
    local data = mod.game and mod.game.data
    local def = data and data.pokemon and data.pokemon[mon.species]
    if not def then return nil end
    local Mon = require("src.battle.gen2.Mon")
    return Mon.experienceForLevel(Mon.growthFor(data, def.growthRate), level)
  end
  function env.capLine(mon)
    local data = mod.game and mod.game.data
    local def = data and data.pokemon and data.pokemon[mon.species]
    local name = mon.nickname or (def and def.name) or mon.species or "?"
    local text = ("%s is at the level cap!"):format(name)
    local ok, Strings = pcall(require, "src.core.Strings")
    if ok and Strings then return Strings(text) end
    return text
  end
  Experience.env = env

  mod.hooks:wrap("battle.exp_award", function(nextFn, ctx)
    local battle = ctx and ctx.battle
    -- Only the engine's Gen 2 battle hands the indices this needs.
    if not (battle and ctx.recipients and ctx.applyShare) then return nextFn(ctx) end
    local save = battle.save or (mod.game and mod.game.save)
    Experience.award(battle, ctx, {
      exp = Options.get(save, "exp"), expShare = Options.get(save, "expShare"),
      expRate = Options.get(save, "expRate"),
      levelCap = Experience.levelCap and Experience.levelCap(save) or nil,
    }, env)
  end, HookOrder.of("battle.exp_award", "Experience"))
  mod.hooks:wrap("exp.gain", function(nextFn, c)
    local amount = c and c.mon and env.pending[c.mon]
    if amount ~= nil then return amount end
    return nextFn(c)
  end, HookOrder.of("exp.gain", "Experience"))
  -- GiveExperiencePointsAfterCatch: every catch but the lesson's.
  mod.hooks:wrap("battle.catch_exp", function(nextFn, c)
    local battle = c and c.battle
    if not battle then return nextFn(c) end
    if battle.tutorial or battle.battleType == 3 then return false end
    return true
  end, HookOrder.of("battle.catch_exp", "Experience"))
  local okB, BattleState = pcall(require, "src.ui.gen2.BattleState")
  if okB and type(BattleState) == "table" and BattleState.pushCaught then Experience.catchLines(BattleState) end
  if Log then
    Log.say("experience: Polished's GiveExperiencePoints (one pass, the Exp. Share split, Old/New/No, the catch)")
  end
end

return Experience
