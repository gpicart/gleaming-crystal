-- Polished's stats and identity in the engine.
--
-- Stats.lua has the rules; this module puts them where the engine reads a
-- mon.  Every mon the engine builds goes through Mon.new, so wrapping it
-- gives wild, gift, egg and trainer mons Polished's six DVs, nature,
-- ability slot, shiny bit and gender bit; Mon.stats answers with Polished's
-- formula wherever the engine recomputes stats (level up, evolution, the
-- summary, a vitamin).  The patches are listed in docs/dev/
-- cart-seams.md.
--
--   Mon.stats, Mon.hpDV, Mon.new, Mon.gainStatExp   (patches)
--   Battle.hiddenPower                              (patch)
--   shiny.roll, gender.roll, trainer.party          (hooks)
--   item_effects HP_UP .. CALCIUM, ZINC              (registry)
--   save.loaded, battle.started, battle.ended        (events)
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local Stats = require(MODULE:match("^(.-)[^%.]+$") .. "Stats")
local Forms = require((MODULE or "cart.runtime.battle.Identity"):match("^(.-)battle%.[^%.]+$") .. "Forms")
local SaveGuard = require((MODULE or "cart.runtime.battle.Identity"):match("^(.-)battle%.[^%.]+$") .. "SaveGuard")

local Identity = {}

-- 0..n-1.  Tests replace it.
function Identity.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end
local function random(n) return Identity.random(n) end

Identity.state = { species = {}, trainers = {}, heldEffect = {}, itemParam = {}, current = nil,
  converted = 0, typeId = function(name) return name end }

-- The species' three abilities (1, 2, 3 = hidden), by name, or nil.
function Identity.abilitiesOf(mon)
  if type(mon) ~= "table" then return nil end
  local def = Identity.state.species[mon.species]
  -- A variant form has its own three (Forms.lua).
  local form = Forms.record(mon.species, Forms.of(mon))
  return (form and form.abilities) or (def and def.abilities)
end

-- The species' ability for a slot (1, 2, 3 = hidden), by name.
function Identity.abilityOf(mon)
  local list = Identity.abilitiesOf(mon)
  if not list then return nil end
  local slot = mon.dvs and mon.dvs.abilitySlot or 1
  return list[slot] or list[1]
end

-- The roll's context for a mon Mon.new is about to build.
function Identity.rollContext(species, opts, save)
  local def = Identity.state.species[species] or {}
  local ctx = { species = species, ratio = def.gender, wild = opts and opts.wild }
  local lead = save and save.party and save.party[1]
  if type(lead) == "table" and Stats.isPolished(lead.dvs) then
    local ability = Identity.abilityOf(lead)
    -- TryAddMonToParty reads wPartyMon1's ability with no egg check.
    if ability == "SYNCHRONIZE" then ctx.leadNature = lead.dvs.nature end
    -- GetLeadAbility skips an egg.
    if ability == "CUTE_CHARM" and not lead.isEgg then
      ctx.leadCuteCharm = true
      ctx.leadFemale = lead.dvs.female
    end
  end
  local inventory = save and save.inventory
  ctx.shinyCharm = type(inventory) == "table" and (inventory.SHINY_CHARM or 0) > 0
  -- SHINY ODDS.
  local Options = Identity.state.options
  local odds = Options and Options.get(save, "shinyOdds")
  if odds and odds ~= "default" then
    ctx.extraShiny = function(rand) return Options.extraShiny(odds, rand) end
  end
  return ctx
end

-- UpdatePkmnStats' HP rule: the current HP moves by what the max moved, a
-- fainted mon stays fainted, a live one never drops below 1.
function Identity.restat(mon, data)
  local def = data and data.pokemon and data.pokemon[mon.species]
  if not (def and def.baseStats) then return end
  local oldMax = mon.maxHp or (mon.stats and mon.stats.hp) or 0
  local stats = Stats.calc(Forms.baseStats(data, def.baseStats, mon.dvs), mon.dvs, mon.level or 1, mon.statExp)
  mon.stats = stats
  mon.maxHp = stats.hp
  if mon.hp == nil then mon.hp = stats.hp return end
  if mon.hp > 0 then mon.hp = math.max(1, math.min(stats.hp, mon.hp + stats.hp - oldMax)) end
end

-- A save mon from before phase 4, converted in place.
function Identity.convert(mon, data)
  if type(mon) ~= "table" or Stats.isPolished(mon.dvs) then return false end
  local dvs, evs = Stats.fromCrystal(mon)
  mon.dvs = dvs
  mon.statExp = evs
  if not mon.isEgg then Identity.restat(mon, data) end
  return true
end

-- The cache's trainers by class and member id.
function Identity.indexTrainers(classes)
  local out = {}
  for classId, class in pairs(classes or {}) do
    if type(class) == "table" then
      local byId = {}
      for member, tr in pairs(class.trainers or {}) do
        if type(tr) == "table" then
          byId[tr.id or member] = { class = class, trainer = tr, member = tr.index or member }
        end
      end
      out[classId] = byId
    end
  end
  return out
end

-- A trainer the cart writes into a live class at run time (Inver's party,
-- built when his script runs: Inver.lua), indexed as the cache's are, so
-- the trainer.party hook below dresses it and LEVEL SCALING and DIFFICULTY
-- reach it (gpicart's playtest, 2026-12-03: Inver stayed at 65 with LEVEL
-- SCALING All).  Answers the entry.
function Identity.addTrainer(class, trainer, classId)
  classId = classId or (type(class) == "table" and class.id)
  if type(class) ~= "table" or type(trainer) ~= "table" or not classId then return nil end
  local state = Identity.state
  state.trainers = state.trainers or {}
  local byId = state.trainers[classId] or {}
  state.trainers[classId] = byId
  local entry = { class = class, trainer = trainer, member = trainer.index or 1 }
  byId[trainer.id or entry.member] = entry
  return entry
end

-- trainer.party's body: each mon the engine built gets its row's DVs, EVs,
-- personality, happiness and nickname.  The engine dropped rows of species
-- it lacks, so mons are matched to rows in order by species.
function Identity.dressParty(entry, party, data)
  if not entry then return 0 end
  local rows = entry.trainer.party or {}
  local j, dressed = 1, 0
  for _, mon in ipairs(party or {}) do
    while rows[j] and rows[j].species ~= mon.species do j = j + 1 end
    local row = rows[j]
    if not row then break end
    local def = Identity.state.species[row.species] or {}
    local info = Stats.trainerMon(entry.class, row, j, entry.member, def.index or 0)
    mon.dvs = info.dvs
    mon.statExp = info.evs
    mon.happiness = info.happiness
    if info.nickname then mon.nickname = info.nickname end
    mon.shiny = info.dvs.shiny
    -- The row it was built from (Shinies.lua: the engine may drop rows).
    mon.cartRow = j
    -- The row's form (Ariana's Arbok): its types and stats.
    local Mon = require("src.battle.gen2.Mon")
    if row.form then
      Forms.set(mon, row.form)
      local formDef = Forms.def(data, mon.species, row.form)
      if formDef then mon.types = formDef.types end
      -- A row with no moves of its own: the engine gave the species' level
      -- moves; a regional form learns its own (a Galarian Corsola's Ghost
      -- moves, not Corsola's Water ones), as MakeTrainerPartyMon reads them.
      if formDef and not (row.moves and #row.moves > 0) and rawget(formDef, "levelMoves")
          and data and data.moves and Mon.movesAtLevel then
        mon.moves = Mon.movesAtLevel(formDef, mon.level, data.moves)
      end
    end
    local speciesDef = data and data.pokemon and data.pokemon[mon.species]
    mon.gender = Mon.gender(speciesDef, mon.dvs, { species = mon.species, level = mon.level })
    mon.hp = nil
    Identity.restat(mon, data)
    dressed = dressed + 1
    j = j + 1
  end
  return dressed
end

-- gender.roll for a Polished dvs table: GetGender's fixed ratios first,
-- then the stored bit.
function Identity.gender(species, dvs)
  local def = Identity.state.species[species] or {}
  local ratio = def.gender
  if ratio == "GENDER_UNKNOWN" then return "unknown" end
  if ratio == "GENDER_F0" then return "male" end
  if ratio == "GENDER_F100" then return "female" end
  return dvs.female and "female" or "male"
end

-- The held effect of the mon in battle (GiveBattleEVs reads wBattleMonItem,
-- not the item of the mon getting EVs: a cartridge bug Polished keeps).
local function battleItemEffect()
  local battle = Identity.state.current
  local mon = battle and battle.player
  return mon and mon.item and Identity.state.heldEffect[mon.item]
end

-- Mon.refreshStats on a mon that Transformed (gpicart's playtest,
-- 2026-12-04: "Ditto's Transform wears off after a few turns").  The engine
-- runs it on every party menu and summary open, in battle too, and it reads
-- mon.species: on a Ditto that copied a Machamp it rebuilt the stats from
-- Machamp's base stats at the Ditto's own level and DVs and wrote them over
-- the copied ones (Attack 172 -> 57, Speed 83 -> 25 at level 20), and put
-- "Machamp" in the Ditto's name.  The copy still looked like a Machamp and
-- kept its moves, but hit and moved like a weak one from then on.
--
-- On the cart the copy lives in battle ram and the party struct is the
-- Ditto's own, so the refresh is the party mon's: it runs on the identity
-- Transform kept (volatile.preTransform), its five stats go back into that
-- record, and the battle copy is left as it was but for the HP, which
-- Transform never copies.  `refresh` is the engine's refreshStats.
function Identity.refreshTransformed(refresh, mon, data, ...)
  local before = type(mon) == "table" and type(mon.volatile) == "table" and mon.volatile.preTransform
  if not before then return refresh(mon, data, ...) end
  local copy = { species = mon.species, types = mon.types, moves = mon.moves, shiny = mon.shiny,
    stats = mon.stats }
  mon.species, mon.types, mon.moves, mon.shiny = before.species, before.types, before.moves, before.shiny
  local own = {}
  for key, value in pairs(copy.stats or {}) do own[key] = value end
  for key, value in pairs(before.stats or {}) do own[key] = value end
  mon.stats = own
  local out = refresh(mon, data, ...)
  local fresh = mon.stats or own
  for key in pairs(before.stats or {}) do before.stats[key] = fresh[key] end
  before.types, before.shiny = mon.types, mon.shiny
  mon.species, mon.types, mon.moves, mon.shiny = copy.species, copy.types, copy.moves, copy.shiny
  mon.stats = copy.stats or {}
  mon.stats.hp = fresh.hp
  return out
end

function Identity.patch(Mon, Battle)
  local originalHpDV = Patch.original(Mon, "hpDV")
  Patch.wrap(Mon, "hpDV", function(dvs)
    if Stats.isPolished(dvs) then return dvs.hp end
    return originalHpDV(dvs)
  end)
  Patch.replace(Mon, "stats", function(baseStats, dvs, level, statExp)
    return Stats.calc(baseStats, dvs, level, statExp)
  end)
  local originalNew = Patch.original(Mon, "new")
  Patch.wrap(Mon, "new", function(data, species, level, opts)
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    local game = Identity.state.mod and Identity.state.mod.game
    local save = game and game.save
    local bonus
    if not Stats.isPolished(o.dvs) then
      local ctx = Identity.rollContext(species, o, save)
      if type(o.dvs) == "table" then
        Stats.upgrade(o.dvs, random, ctx)
      else
        o.dvs = Stats.roll(random, ctx)
      end
      -- The DexNav chain's bonuses on a wild mon whose DVs
      -- were rolled here (DexNavChain.lua).
      if o.wild and Identity.state.wildBonus then bonus = Identity.state.wildBonus(species, o.dvs, ctx, save) end
    end
    if o.shiny then o.dvs.shiny = true end
    if o.statExp == nil then
      o.statExp = Stats.newEVs()
    elseif not Stats.isEVs(o.statExp) then
      o.statExp = Stats.evsFromStatExp(o.statExp)
    end
    local mon = originalNew(data, species, level, o)
    if bonus and mon and Identity.state.afterWild then Identity.state.afterWild(mon, bonus, data) end
    return mon
  end)
  if Mon.refreshStats then
    local refresh = Patch.original(Mon, "refreshStats")
    Patch.wrap(Mon, "refreshStats", function(mon, data, ...)
      return Identity.refreshTransformed(refresh, mon, data, ...)
    end)
  end
  Patch.replace(Mon, "gainStatExp", function(mon, loserDef, _, doubled)
    if type(mon) ~= "table" then return nil end
    if not Stats.isEVs(mon.statExp) then mon.statExp = Stats.evView(mon.statExp) end
    local id = loserDef and (loserDef.id or loserDef.species)
    local def = id and Identity.state.species[id]
    if not def and loserDef then
      for sid, d in pairs(Identity.state.engineSpecies or {}) do
        if d == loserDef then def = Identity.state.species[sid] break end
      end
    end
    local effect = battleItemEffect()
    return Stats.gainEVs(mon.statExp, def and def.evYield, {
      pokerus = doubled and true or false,
      macho = effect == "HELD_EV_DOUBLE",
      powerStat = effect and Stats.POWER_ITEMS[effect],
    })
  end)
  Patch.replace(Battle, "hiddenPower", function(self, mon)
    local dvs = mon and ((mon.volatile and mon.volatile.transformDvs) or mon.dvs)
    if not dvs then return nil, nil end
    local move = self and self.data and self.data.moves and self.data.moves.HIDDEN_POWER
    return (move and move.power) or 70, Identity.state.typeId(Stats.hiddenPowerType(dvs))
  end)
end

-- VitaminEffect, through the item_effects registry, in the engine's own
-- record shape (the cart is an API 2 mod: `use(ctx)` gets ctx.mon and
-- answers { used, text }, `action` is the party menu's family).
function Identity.vitaminRecord(statKey)
  local labels = { hp = "HEALTH", attack = "ATTACK", defense = "DEFENSE", speed = "SPEED",
    specialAttack = "SPCL.ATK", specialDefense = "SPCL.DEF" }
  return {
    action = "vitamin", field = true, needsTarget = true,
    use = function(ctx)
      local mon = ctx.mon or ctx.target
      local noEffect = { used = false, text = "It won't have any\neffect." }
      if type(mon) ~= "table" or mon.isEgg then return noEffect end
      if not Stats.isEVs(mon.statExp) then mon.statExp = Stats.evView(mon.statExp) end
      if Stats.vitamin(mon.statExp, statKey) == 0 then return noEffect end
      Identity.restat(mon, ctx.data)
      require("src.core.gen2.Happiness").change(mon, "USEDITEM")
      local name = mon.nickname or mon.name or mon.species
      return { used = true, text = ("%s's\n%s rose."):format(name, labels[statKey]) }
    end,
  }
end

-- LowerEVBerry (engine/items/item_effects.asm): the six EV berries take 10
-- EVs off a stat and raise happiness (HAPPINESS_USEDEVBERRY).  No effect
-- only when there is nothing to do on either side: happiness at 255 and the
-- stat's EVs at 0.
Identity.EV_BERRIES = { "POMEG_BERRY", "KELPSY_BERRY", "QUALOT_BERRY", "HONDEW_BERRY", "GREPA_BERRY",
  "TAMATO_BERRY" }
Identity.EV_BERRY_STAT = { hp = "Health", attack = "Attack", defense = "Defense", speed = "Speed",
  specialAttack = "Sp.Atk", specialDefense = "Sp.Def" }
function Identity.evBerryRecord(statKey)
  return {
    action = "vitamin", field = true, battle = false, needsTarget = true,
    use = function(ctx)
      local mon = ctx.mon or ctx.target
      local noEffect = { used = false, text = "It won't have any\neffect." }
      if type(mon) ~= "table" or mon.isEgg then return noEffect end
      if not Stats.isEVs(mon.statExp) then mon.statExp = Stats.evView(mon.statExp) end
      local evs = mon.statExp
      if (mon.happiness or 0) >= 255 and (evs[statKey] or 0) == 0 then return noEffect end
      evs[statKey] = math.max(0, (evs[statKey] or 0) - 10)
      Identity.restat(mon, ctx.data)
      require("src.core.gen2.Happiness").change(mon, "USEDEVBERRY")
      local name = mon.nickname or mon.name or mon.species
      return { used = true, text = ("%s became\nmore friendly.\f%s's base\n%s fell!"):format(name, name,
        Identity.EV_BERRY_STAT[statKey]) }
    end,
  }
end

-- One item_effects record, over the engine's when it has one: 1 when taken.
function Identity.register(effects, id, record, Log)
  local exists = effects:get(id) ~= nil
  local ok, err = pcall(exists and effects.override or effects.register, effects, id, record)
  if ok then return 1 end
  if Log then Log.say("stats: %s refused: %s", id, tostring(err)) end
  return 0
end

function Identity.apply(mod, cache, Species, Log)
  local state = Identity.state
  state.mod = mod
  state.species = cache:data("pokemon") or {}
  state.trainers = Identity.indexTrainers((cache:data("trainers") or {}).classes)
  state.typeId = Species and Species.typeId or state.typeId
  local Items = require(MODULE:match("^(.-)battle%.[^%.]+$") .. "Items")
  local vitamins = {}
  for id, item in pairs(cache:data("items") or {}) do
    if type(item) == "table" and item.heldEffect then
      state.heldEffect[Items.engineId(id)] = item.heldEffect
    end
  end
  for _, id in ipairs({ "HP_UP", "PROTEIN", "IRON", "CARBOS", "CALCIUM", "ZINC" }) do
    local item = (cache:data("items") or {})[id]
    local param = item and item.heldParameter
    if param then vitamins[id] = Stats.ORDER[param + 1] end
  end

  Identity.patch(require("src.battle.gen2.Mon"), require("src.battle.gen2.Battle"))

  mod.hooks:wrap("shiny.roll", function(nextFn, c)
    if Stats.isPolished(c.dvs) then return c.dvs.shiny end
    return nextFn(c)
  end, HookOrder.of("shiny.roll", "Identity"))
  mod.hooks:wrap("gender.roll", function(nextFn, c)
    if Stats.isPolished(c.dvs) then return Identity.gender(c.species, c.dvs) end
    return nextFn(c)
  end, HookOrder.of("gender.roll", "Identity"))
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    local result = nextFn(classId, memberId, party) or party
    local byClass = state.trainers[classId]
    local game = mod.game
    local entry = byClass and byClass[memberId]
    Identity.dressParty(entry, result, game and game.data)
    -- DIFFICULTY and LEVEL SCALING, on the dressed team.
    if state.afterDress and entry then state.afterDress(entry, result, game) end
    return result
  end, HookOrder.of("trainer.party", "Identity"))

  local effects = mod.content.item_effects
  local registered = 0
  for id, key in pairs(vitamins) do
    registered = registered + Identity.register(effects, id, Identity.vitaminRecord(key), Log)
  end
  for _, id in ipairs(Identity.EV_BERRIES) do
    local item = (cache:data("items") or {})[id]
    local key = item and item.heldParameter and Stats.ORDER[item.heldParameter + 1]
    if key then registered = registered + Identity.register(effects, id, Identity.evBerryRecord(key), Log) end
  end

  mod.events:on("game.ready", function()
    state.game = mod.game
    state.engineSpecies = mod.game and mod.game.data and mod.game.data.pokemon
  end)
  mod.events:on("battle.started", function(p) state.current = p and p.battle end)
  mod.events:on("battle.ended", function() state.current = nil end)
  mod.events:on("save.loaded", function(p)
    local game = mod.game
    state.game = game
    local data = game and game.data
    local Mon = require("src.battle.gen2.Mon")
    -- Only the cart's saves (SaveGuard.lua): plain Crystal's keep its stats.
    local mayConvert, verdict, why = SaveGuard.check(p and p.save, Mon.eachSaveMon)
    if not mayConvert then
      if verdict == "foreign" then
        SaveGuard.foreign(p.save)
        if Log then Log.say("stats: not the cart's save (%s); its Pokemon are not converted", why) end
      end
      return
    end
    local n = 0
    Mon.eachSaveMon(p and p.save, function(mon)
      if Identity.convert(mon, data) then n = n + 1 end
    end)
    state.converted = state.converted + n
    if n > 0 and Log then Log.say("stats: %d mons of an older save given six DVs, a nature and EVs", n) end
  end)
  if Log then
    Log.say("stats: Polished's formula, six DVs, natures, EVs and personality on; %d vitamins and EV berries",
      registered)
  end
  return { vitamins = registered }
end

return Identity
