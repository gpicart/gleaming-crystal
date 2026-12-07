-- Polished's Wonder Trade (engine/events/wonder_trade.asm), phase 7, PR 6.
--
-- `special WonderTrade` from Teala in Goldenrod's PokeCom Center.  It asks,
-- takes a party mon and swaps it for a random one:
--
--   1. WonderTradeQuestionText and a yes/no, WonderTradePromptText, the
--      party menu.  No, or B, leaves wScriptVar at 0.
--   2. A spiky-eared Pichu is refused (WonderTradeCantTradeSpikyEaredPichu).
--   3. WonderTradeConfirmText with the mon's nickname and a yes/no, then
--      WonderTradeSetupText, DoWonderTrade (wScriptVar = 1),
--      WonderTradeReadyText and the trade animation.
--
-- DoWonderTrade, in order (WonderTrade.make):
--
--   species   RandomRange16(NUM_SPECIES) until ValidPokemonLevels' row has
--             min <= the given mon's level <= max, and it is not the given
--             species
--   party     the given mon leaves, the new one goes on the end at the given
--             mon's level (RemoveMonFromParty, TryAddMonToParty: moves for
--             that level, the Pokedex's seen and caught)
--   ID        two random bytes, big-endian; the OT's name is
--             WonderTradeOTNames1 for an even high byte, 2 for an odd one,
--             and the low byte is the row
--   ball      RandomRange(44): 21 or more is a Poke Ball, else ball + 2,
--             rerolled on the Master and Safari Balls
--   DVs       three random bytes
--   nature    RandomRange(NUM_NATURES); the ability slot RandomRange(3) + 1,
--             so the hidden ability a third of the time
--   shiny     Random == 0, then Random < $40: 1 in 1024
--   gender    a random bit (a one-gender or genderless species keeps its own)
--   egg       an Egg for an Egg: the new mon is an egg named "Egg"
--   item      GetScaledItemReward over WonderTradeBaseItems / RareItems by
--             level; none for an egg
--   stats     ComputeNPCTrademonStatsAndEggSteps: full HP, or 0 HP and
--             (hatch + 1) * 5 cycles for an egg
--   Pokerus   GivePokerusToWonderTradeMon: Random == 0, then hRandomAdd <
--             $20 (1 in 2048), a strain of 1-4 lasting that many days
--
-- Left out, and logged: the cosmetic form (GetWonderTradeOTForm; the cart
-- has no forms on a party mon yet, so the new mon is the plain one).
-- Polished's fixed first trade after the Elite Four (the spiky-eared Pichu
-- and the GS Ball, hScriptVar = 2) is gone: Kurt gives both
-- (KurtGsBall.lua), so every trade is a random one and the script never
-- reads 2.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.WonderTrade"):gsub("WonderTrade$", "")

local WonderTrade = {}

WonderTrade.BALL_ROLL = 44 -- PREMIER_BALL * 2 - 2
WonderTrade.POKE_BALL_FROM = 21 -- PREMIER_BALL - 2
-- MASTER_BALL - 2 and SAFARI_BALL - 2: rerolled.
WonderTrade.BALL_REROLL = { [2] = true, [3] = true }
WonderTrade.SHINY_BELOW = 0x40
WonderTrade.POKERUS_BELOW = 0x20
WonderTrade.EGG_NAME = "Egg"

-- 0..n-1.  Tests replace it.
function WonderTrade.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- The species for a mon of `level`.  `rows` is the cache's levels table;
-- `known(id)` says whether the engine has the species (a row it does not
-- have is rerolled, so the trade never hands over a mon it cannot build).
function WonderTrade.pickSpecies(rows, level, given, random, known)
  random = random or WonderTrade.random
  if #rows == 0 then return nil end
  for _ = 1, 100000 do
    local row = rows[random(#rows) + 1]
    if row and row.min <= level and level <= row.max and row.species ~= given
        and (not known or known(row.species)) then
      return row.species
    end
  end
  return nil
end

-- The ID and the OT's name.
function WonderTrade.trainer(ui, random)
  random = random or WonderTrade.random
  local high, low = random(256), random(256)
  local list = ui.otNames and ui.otNames[high % 2 == 0 and 1 or 2] or {}
  return high * 256 + low, list[low + 1] or "?"
end

-- The ball by item name; `itemOrder` is the constants' (itemOrder[1] is
-- NO_ITEM, so the item byte b is itemOrder[b + 1]).
function WonderTrade.ball(itemOrder, random)
  random = random or WonderTrade.random
  while true do
    local a = random(WonderTrade.BALL_ROLL)
    if a >= WonderTrade.POKE_BALL_FROM then return "POKE_BALL" end
    if not WonderTrade.BALL_REROLL[a] then return itemOrder[a + 2 + 1] or "POKE_BALL" end
  end
end

-- The personality: { nature, abilitySlot, shiny, femaleBit }.
function WonderTrade.personality(Stats, random)
  random = random or WonderTrade.random
  local nature = Stats.natureName(random(#Stats.NATURES))
  local slot = random(3) + 1
  local shiny = false
  if random(256) == 0 and random(256) < WonderTrade.SHINY_BELOW then shiny = true end
  local female = random(2) == 1
  return { nature = nature, abilitySlot = slot, shiny = shiny, femaleBit = female }
end

-- The gender bit is the gender, but a species with one gender or none
-- keeps it.
function WonderTrade.female(bit, ratio)
  if ratio == "GENDER_F0" or ratio == "GENDER_UNKNOWN" then return false end
  if ratio == "GENDER_F100" then return true end
  return bit and true or false
end

-- GivePokerusToWonderTradeMon's byte, in the engine's format (strain in the
-- high nybble, days in the low one), or nil.
function WonderTrade.pokerus(random)
  random = random or WonderTrade.random
  if random(256) ~= 0 then return nil end
  if random(256) >= WonderTrade.POKERUS_BELOW then return nil end
  local strain = random(4) + 1
  return strain * 16 + strain
end

-- DoWonderTrade.  `ctx`: data, save, ui (the cache's wonder_trade), Mon,
-- Stats, species(id) (the cache's species record), itemOrder, scaledItem,
-- eggSteps(record), random.  Answers the two mons, given first, or nil when
-- nothing fits.
function WonderTrade.make(ctx, index)
  local random = ctx.random or WonderTrade.random
  local party = ctx.save and ctx.save.party
  local given = party and party[index]
  if not given then return nil end
  local isEgg = given.isEgg == true or given.species == "EGG"
  local level = given.level or 1
  local species = WonderTrade.pickSpecies(ctx.ui.levels or {}, level,
    isEgg and "EGG" or given.species, random,
    function(id) return ctx.data.pokemon and ctx.data.pokemon[id] ~= nil end)
  if not species then return nil end
  local otId, otName = WonderTrade.trainer(ctx.ui, random)
  local ball = WonderTrade.ball(ctx.itemOrder or {}, random)
  local dvs = ctx.Stats.fromBytes(random(256), random(256), random(256))
  local p = WonderTrade.personality(ctx.Stats, random)
  local record = ctx.species(species) or {}
  dvs.special = dvs.specialAttack
  dvs.nature, dvs.abilitySlot, dvs.shiny = p.nature, p.abilitySlot, p.shiny
  dvs.female = WonderTrade.female(p.femaleBit, record.gender)
  local received = ctx.Mon.new(ctx.data, species, level, {
    dvs = dvs, nickname = isEgg and WonderTrade.EGG_NAME or nil,
  })
  if not received then return nil end
  received.ot, received.otName, received.otId = otName, otName, otId
  received.caughtBall = ball
  if ctx.Mon.setGiftCaughtData then pcall(ctx.Mon.setGiftCaughtData, received, "unknown") end
  if type(received.caught) ~= "table" then
    received.caught = { time = 0, level = 0, location = 0, ball = ball }
  end
  received.caught.ball = ball
  received.caughtBall = nil
  if isEgg then
    received.isEgg = true
    received.item = nil
    received.hp = 0
    received.eggSteps = ctx.eggSteps(record)
  else
    received.item = ctx.scaledItem(level, ctx.ui.baseItems or {}, ctx.ui.rareItems or {}, random) or nil
    received.hp = received.maxHp or received.hp
  end
  received.pokerus = WonderTrade.pokerus(random)
  -- RemoveMonFromParty, then TryAddMonToParty on the end.
  table.remove(party, index)
  if ctx.Mail then ctx.Mail.removeSlot(ctx.save, index) end
  party[#party + 1] = received
  -- TryAddMonToParty's SetSeenAndCaughtMon runs before the egg bit is set,
  -- so even an Egg for an Egg marks its species.
  local dex = ctx.save
  dex.pokedex = dex.pokedex or {}
  dex.pokedex.seen = dex.pokedex.seen or {}
  dex.pokedex.caught = dex.pokedex.caught or {}
  dex.pokedex.seen[species] = true
  dex.pokedex.caught[species] = true
  return given, received
end

local function isSpikyEared(mon)
  return mon.species == "PICHU" and (mon.form == "SPIKY_EARED" or mon.form == "PICHU_SPIKY_EARED_FORM")
end

-- `special WonderTrade`.  `env`: texts (rom_text), make(index), animate(given,
-- received, done), name(mon).
function WonderTrade.handler(env)
  return function(vm)
    local EngineSpecials = require("src.script.gen2.Specials")
    local shared = EngineSpecials.shared
    local texts = env.texts or {}
    vm.scriptVar = 0
    shared.showRawHeld(vm, texts.WonderTradeQuestionText)
    if not coroutine.yield({ kind = "yesorno" }) then return end
    vm:showRaw(texts.WonderTradePromptText)
    local index, mon = shared.selectMon(vm, "choose")
    if not mon then return end
    if isSpikyEared(mon) and not mon.isEgg then
      return vm:showRaw(texts.WonderTradeCantTradeSpikyEaredPichuText)
    end
    -- Red's, Yellow's and Spark's Pikachu (TrainerPikachu.lua): Polished's
    -- InvalidVariants, refused like the spiky-eared Pichu.
    local TrainerPikachu = require(ROOT .. "TrainerPikachu")
    if TrainerPikachu.isForm(mon) and not mon.isEgg then
      return vm:showRaw(TrainerPikachu.TEXT.noTrade)
    end
    local confirm = (texts.WonderTradeConfirmText or "{STRBUF}?")
      :gsub("{STRBUF}", (env.name(mon):gsub("%%", "%%%%")))
    shared.showRawHeld(vm, confirm)
    if not coroutine.yield({ kind = "yesorno" }) then return end
    vm:showRaw(texts.WonderTradeSetupText)
    local given, received = env.make(index)
    if not given then return end
    vm.scriptVar = 1
    vm:showRaw(texts.WonderTradeReadyText)
    shared.block(vm, function(done) env.animate(given, received, done) end)
  end
end

function WonderTrade.apply(mod, cache, Log)
  local ok, ui = pcall(cache.data, cache, "wonder_trade")
  if not (ok and type(ui) == "table" and ui.levels and #ui.levels > 0) then
    if Log then Log.say("wonder trade: off (no wonder_trade in the cache)") end
    return false
  end
  local root = (MODULE or ""):gsub("WonderTrade$", "")
  local Specials = require(root .. "Specials")
  local Stats = require(root .. "battle.Stats")
  local FieldAbilities = require(root .. "battle.FieldAbilities")
  local DayCare = require(root .. "DayCare")
  local Mon = require("src.battle.gen2.Mon")
  local okMail, Mail = Patch.require("src.core.gen2.Mail")
  local romText = (select(2, pcall(cache.data, cache, "rom_text"))) or {}
  local constants = (select(2, pcall(cache.data, cache, "constants"))) or {}
  local mons = (select(2, pcall(cache.data, cache, "pokemon"))) or {}
  local function game() return mod.game end
  local ctx = {
    ui = ui, Mon = Mon, Stats = Stats, Mail = okMail and Mail or nil,
    itemOrder = (constants.items or {}).itemOrder or {},
    species = function(id) return mons[id] end,
    scaledItem = FieldAbilities.scaledItem,
    eggSteps = function(record) return ((DayCare.HATCH[record.hatch or ""] or 0) + 1) * 5 end,
  }
  local env = {
    texts = romText,
    name = function(mon)
      local data = game() and game().data
      local def = data and data.pokemon and data.pokemon[mon.species]
      return mon.nickname or (def and def.name) or mon.species or "?"
    end,
    make = function(index)
      local g = game()
      ctx.data, ctx.save = g and g.data, g and g.save
      local given, received = WonderTrade.make(ctx, index)
      if Log then
        Log.say("wonder trade: %s Lv%d for %s (OT %s, %s%s%s)", tostring(given and given.species),
          given and given.level or 0, tostring(received and received.species),
          tostring(received and received.otName), tostring(received and received.caught and received.caught.ball),
          received and received.item and (", " .. received.item) or "",
          received and received.pokerus and ", Pokerus" or "")
      end
      WonderTrade.last = { given = given, received = received }
      return given, received
    end,
    animate = function(given, received, done)
      local g = game()
      if not (g and g.stack) then return done() end
      local Screens = require("src.ui.Screens")
      local world = g.world
      Screens.push(g, "Gen2TradeAnim", {
        row = { otName = received.otName, otId = received.otId, get = received.species },
        given = given, received = received, save = g.save, cartLabel = "Wonder Trade",
        eventTables = world and world.eventTables or {},
        onDone = function()
          g.stack:pop()
          done()
        end,
      })
    end,
  }
  Specials.HANDLERS.WonderTrade = WonderTrade.handler(env)
  WonderTrade.state = { ctx = ctx, env = env, ui = ui }
  if Log then
    Log.say("wonder trade: Polished's (%d species rows, %d+%d trainer names; no cosmetic forms; no fixed trade)",
      #ui.levels, #(ui.otNames and ui.otNames[1] or {}), #(ui.otNames and ui.otNames[2] or {}))
  end
  return true
end

return WonderTrade
