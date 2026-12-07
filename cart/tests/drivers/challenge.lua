-- Phase 18: DIFFICULTY Hard and Ultra's challenge in the running game
-- (docs/dev/phase18-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/challenge.lua
--
-- Every scene is a real Battle with the cart's data and its hooks:
-- 1. (PR 1) The sharper AI: Falkner's class (CONTEXT_USE, one Super Potion
--    in the ROM's bag) carries two on Hard; his Pidgeotto at two fifths of
--    its HP drinks one in ten battles out of ten (Polished: one time in
--    five), and on Normal it does not every time.  The first turn: a stat-up
--    is encouraged on the enemy's first turn on Hard; (ai-wild PR 2) not
--    when the player's assumed STAB would take half the HP left.
--    (trainer-sets PR 2) With one badge a plain trainer's AI word has
--    Types, Status and Setup on Hard, Basic alone on Normal.
-- 2. (PR 2) The lethal layer and the switch: a Rattata with Quick Attack
--    and Hyper Fang against a Pidgey that either knocks out picks Quick
--    Attack every time on Hard; a Rattata that cannot touch a Gastly
--    switches to its Houndour (Bite), never to its Geodude, whose Tackle
--    cannot touch a Ghost either.
-- 2c. (ai-wild PR 1) The replacement after a faint: the bench's best
--    matchup (a Houndour against a Gastly), not the party's order.
-- 2d. (ai-wild PR 3) A wild AI: the alpha's Staryu picks Water Gun over
--    Tackle against a Geodude every time; a grass Staryu at random.
-- 3. (PR 3) Items for every Pokemon: Camper Todd's second battle (two
--    Geodude and a Psyduck, no item in the ROM) on Hard with three badges:
--    every Pokemon holds an item of the repertoire's first two tiers, the
--    same ones a second time; on Normal, and on Hard with no badge, none.
-- 3b. (ai-wild PR 5) The first chosen trainer with two Pokemon has
--    three on Hard (the new one first, at the lowest level), two on Normal.
-- 4. (PR 4) Movesets and spreads: Camper Todd's fourth battle (no moves in
--    the ROM) on Hard with five badges: four moves each, no TM move over 80
--    power, a nature of the role's pair and two stats with two thirds of
--    252; on Normal, the ROM's level-up moves and the neutral nature.
--    (trainer-sets PR 1) Every set-up move fits its set, the two Graveler
--    differ, and the archetype marks are gone after the step.
-- 4b. (trainer-sets PR 3) A themed team: Elder Gaku on Hard with six
--    badges brings a screen, and its setter uses it in a battle.
-- 5. (PR 5) The boss tables: Falkner's first battle on Hard, every Pokemon
--    with an item and two Super Potions in the bag; on Normal, Polished's
--    one berry and one potion.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local EngineAi = require("src.battle.gen2.Ai")
local Trainers = require("src.world.gen2.Trainers")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("challenge")
  L.game = game
  L.U.wait(5)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local Ai = runtimeModule("runtime.battle.Ai")
  local AiSharp = runtimeModule("runtime.battle.AiSharp")
  L.check(Options and Ai and AiSharp and Ai.sharp, "the cart's options and the sharper AI are loaded")
  local F = EngineAi.FLAGS
  local savedParty, savedBadges = save.party, save.player.badges
  local savedDifficulty = Options.get(save, "difficulty")

  local function mon(species, level, moves)
    local m = Mon.new(data, species, level or 20)
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    end
    return m
  end
  local falkner = data.trainers.classes.FALKNER

  -- 1. The heal at its threshold, ten battles on each difficulty.
  local function potionBattle()
    local hurt = mon("PIDGEOTTO", 13, { "GUST" })
    hurt.hp = math.floor((hurt.maxHp or hurt.stats.hp) * 2 / 5)
    save.party = { mon("TOTODILE", 14, { "WATER_GUN" }) }
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "FALKNER", class = falkner.index, classId = "FALKNER", party = { hurt },
        items = { "SUPER_POTION" }, attributes = falkner.attributes } })
    local before = hurt.hp
    local acted = b:enemyTrySwitchOrItem()
    return acted and hurt.hp > before, b
  end
  local function tally(difficulty)
    Options.set(save, "difficulty", difficulty)
    local n, bag = 0, nil
    for _ = 1, 10 do
      local drank, b = potionBattle()
      if drank then n = n + 1 end
      bag = bag or (#b.trainer.items + (drank and 1 or 0))
    end
    return n, bag
  end
  local hardDrinks, hardBag = tally("hard")
  local normalDrinks, normalBag = tally("normal")
  L.say("Pidgeotto at 2/5 HP: Hard drank %d/10 (bag %d), Normal %d/10 (bag %d)",
    hardDrinks, hardBag, normalDrinks, normalBag)
  L.check(hardBag == 2 and normalBag == 1, "Hard fills Falkner's bag with a second Super Potion")
  L.check(hardDrinks == 10, "Hard: the potion at the threshold every time")
  L.check(normalDrinks < 10, "Normal: Polished's one time in five")

  -- 1a. The badge layers (trainer-sets plan, PR 2): with one badge a
  -- plain trainer gets Types, Status and Setup on Hard, Basic on Normal.
  local function earlyFlags(difficulty)
    Options.set(save, "difficulty", difficulty)
    save.player.badges = { ZEPHYRBADGE = true }
    local b = Battle.new({ data = data, party = { mon("TOTODILE", 12, { "WATER_GUN" }) }, save = save,
      trainer = { name = "TEST", class = 33, party = { mon("RATTATA", 10, { "TACKLE" }) }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    local previous = Ai.state.battle
    Ai.state.battle = b
    local flags = EngineAi.flagsOf(b.trainer.attributes)
    Ai.state.battle = previous
    return flags
  end
  local hardEarly, normalEarly = earlyFlags("hard"), earlyFlags("normal")
  L.say("1 badge, a plain trainer's AI flags: Hard %d, Normal %d", hardEarly, normalEarly)
  L.check(hardEarly == F.BASIC + F.STATUS + F.SETUP + F.AGGRESSIVE, "Hard, 1 badge: Status, Setup and Aggressive")
  L.check(normalEarly == F.BASIC, "Normal, 1 badge: Basic only, as Polished")

  -- 1b. The first turn: Swords Dance on the enemy's first turn.
  local function setupChoices(difficulty, hpShare)
    Options.set(save, "difficulty", difficulty)
    save.party = { mon("TOTODILE", 20, { "WATER_GUN" }) }
    save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
      STORMBADGE = true, MINERALBADGE = true }
    local scyther = mon("SCYTHER", 20, { "SWORDS_DANCE", "QUICK_ATTACK" })
    if hpShare then scyther.hp = math.max(1, math.floor((scyther.maxHp or scyther.stats.hp) * hpShare)) end
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "TEST", class = 33, party = { scyther }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    local n = 0
    for _ = 1, 30 do if b:enemyMove() == "SWORDS_DANCE" then n = n + 1 end end
    return n
  end
  -- The engine's move records carry no effect number; AI_Setup reads it
  -- from the cache's (fixed in phase 18: on Normal too it never fired).
  L.check(Ai.EFFECT_IDS.EFFECT_ATTACK_UP_2 == 42, "AI_Setup knows Swords Dance's effect number")
  local hardSetup, normalSetup = setupChoices("hard"), setupChoices("normal")
  L.say("Swords Dance on the first turn (6 badges, AI_Setup): Hard %d/30, Normal %d/30", hardSetup, normalSetup)
  L.check(hardSetup == 30, "Hard: AI_Setup's first-turn stat-up runs (Polished's dead branch)")
  L.check(normalSetup < 30, "Normal: discouraged as on the ROM")
  -- (ai-wild PR 2) On Hard the stat-up reads the damage: at a fifth of
  -- its HP the Totodile's assumed Water STAB (80 power at six badges)
  -- would take half of what is left, so no Swords Dance.
  local hurtSetup = setupChoices("hard", 0.2)
  L.say("Swords Dance at a fifth of the HP on Hard: %d/30", hurtSetup)
  L.check(hurtSetup == 0, "Hard: no stat-up when the assumed STAB takes half the HP")

  -- 2. The lethal layer.
  local function lethalChoices(difficulty)
    Options.set(save, "difficulty", difficulty)
    local pidgey = mon("PIDGEY", 20, { "TACKLE" })
    pidgey.hp = 6
    save.party = { pidgey }
    save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
      STORMBADGE = true, MINERALBADGE = true, GLACIERBADGE = true, RISINGBADGE = true }
    local rattata = mon("RATTATA", 20, { "QUICK_ATTACK", "HYPER_FANG" })
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "TEST", class = 33, party = { rattata }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    local n = 0
    for _ = 1, 30 do if b:enemyMove() == "QUICK_ATTACK" then n = n + 1 end end
    return n
  end
  local hardQuick, normalQuick = lethalChoices("hard"), lethalChoices("normal")
  L.say("both moves knock the Pidgey out: Quick Attack on Hard %d/30, Normal %d/30", hardQuick, normalQuick)
  L.check(hardQuick == 30, "Hard: the priority knock-out every time")
  -- Normal's FINISH (battle AI audit PR 4, AiSharp.finishScore): a sure
  -- knock-out is taken from no badges, a priority one first, so Normal
  -- no longer leaves it to Polished's Aggressive.
  L.check(normalQuick == 30, "Normal: FINISH takes the priority knock-out too")

  -- 2a. (Toxic plan) Toxic in the damage race, on every difficulty.  A
  -- Raticate whose Hyper Fang takes a Pidgey in two hits does not spend a
  -- turn on Toxic; a Chansey whose Pound barely scratches an Onix, with
  -- Softboiled to stall, poisons it first.
  local function toxicChoices(difficulty, attacker, attack, target, extra)
    Options.set(save, "difficulty", difficulty)
    save.party = { mon(target, 30, { "TACKLE" }) }
    save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
      STORMBADGE = true, MINERALBADGE = true, GLACIERBADGE = true, RISINGBADGE = true }
    local moves = { "TOXIC", attack }
    if extra then moves[#moves + 1] = extra end
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "TEST", class = 33, party = { mon(attacker, 30, moves) }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    b:volatile(b.player).usedMoves = { "TACKLE" }
    local n = 0
    for _ = 1, 30 do if b:enemyMove() == "TOXIC" then n = n + 1 end end
    return n
  end
  local fangN = toxicChoices("normal", "RATICATE", "HYPER_FANG", "PIDGEY")
  local fangH = toxicChoices("hard", "RATICATE", "HYPER_FANG", "PIDGEY")
  local wallN = toxicChoices("normal", "CHANSEY", "POUND", "ONIX", "SOFTBOILED")
  L.say("Toxic: Raticate vs Pidgey Normal %d/30, Hard %d/30; Chansey vs Onix Normal %d/30", fangN, fangH, wallN)
  L.check(fangN == 0 and fangH == 0, "a two-hit attack beats Toxic on Normal and Hard")
  L.check(wallN == 30, "Normal: a bulky Chansey with Softboiled poisons the Onix first")

  -- 2b. (Battle AI audit, PR 2) Hard: Swagger against a physical attacker
  -- is left out; sleep on a healthy target comes first.
  local function statusChoices(difficulty, attacker, moves, target, shown, wanted)
    Options.set(save, "difficulty", difficulty)
    save.party = { mon(target, 30, { shown }) }
    save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
      STORMBADGE = true, MINERALBADGE = true, GLACIERBADGE = true, RISINGBADGE = true }
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "TEST", class = 33, party = { mon(attacker, 30, moves) }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    b:volatile(b.player).usedMoves = { shown }
    b:volatile(b.player).lastMove = shown
    local n = 0
    for _ = 1, 30 do if b:enemyMove() == wanted then n = n + 1 end end
    return n
  end
  local swaggerN = statusChoices("normal", "PERSIAN", { "SWAGGER", "SLASH" }, "MACHOKE", "KARATE_CHOP", "SWAGGER")
  local swaggerH = statusChoices("hard", "PERSIAN", { "SWAGGER", "SLASH" }, "MACHOKE", "KARATE_CHOP", "SWAGGER")
  local sleepN = statusChoices("normal", "DROWZEE", { "HYPNOSIS", "HEADBUTT" }, "RATICATE", "TACKLE", "HYPNOSIS")
  local sleepH = statusChoices("hard", "DROWZEE", { "HYPNOSIS", "HEADBUTT" }, "RATICATE", "TACKLE", "HYPNOSIS")
  L.say("Swagger vs Machoke Normal %d/30, Hard %d/30; Hypnosis vs Raticate Normal %d/30, Hard %d/30",
    swaggerN, swaggerH, sleepN, sleepH)
  L.check(swaggerH == 0, "Hard: no Swagger against a physical attacker")
  L.check(sleepH == 30, "Hard: a healthy target is put to sleep first")

  -- 2b. The switch with a reason.
  local function switchTally(difficulty)
    Options.set(save, "difficulty", difficulty)
    local tally2 = {}
    for _ = 1, 10 do
      local gastly = mon("GASTLY", 25, { "LICK", "SHADOW_BALL" })
      save.party = { gastly }
      local rattata = mon("RATTATA", 20, { "TACKLE", "QUICK_ATTACK" })
      local geodude = mon("GEODUDE", 12, { "TACKLE", "ROCK_THROW" })
      local houndour = mon("HOUNDOUR", 20, { "BITE", "EMBER" })
      local b = Battle.new({ data = data, party = save.party, save = save,
        trainer = { name = "TEST", class = 33, party = { rattata, geodude, houndour }, items = {},
          attributes = { 0, 0, 25, F.BASIC % 256, 0, Ai.SWITCH_RARELY, 0 } } })
      b:volatile(gastly).usedMoves = { "SHADOW_BALL" }
      b:enemyTrySwitchOrItem()
      local now = b.enemy and b.enemy.species or "?"
      tally2[now] = (tally2[now] or 0) + 1
    end
    return tally2
  end
  local hardSwitch, normalSwitch = switchTally("hard"), switchTally("normal")
  local function show(t)
    local out = {}
    for k, v in pairs(t) do out[#out + 1] = k .. " " .. v end
    table.sort(out)
    return table.concat(out, ", ")
  end
  L.say("Rattata against a Gastly (SWITCH_RARELY): Hard %s; Normal %s", show(hardSwitch), show(normalSwitch))
  L.check((hardSwitch.HOUNDOUR or 0) == 10, "Hard: out to the Houndour every time")
  L.check((hardSwitch.GEODUDE or 0) == 0, "never to the Geodude")

  -- 2c. (ai-wild PR 1) The replacement after a faint: the Rattata goes
  -- down against the Gastly; Polished's GetSwitchScores sends the Houndour
  -- (Bite), not the Geodude the party's order would send, on every
  -- difficulty.
  local function replacement(difficulty)
    Options.set(save, "difficulty", difficulty)
    local gastly = mon("GASTLY", 25, { "LICK", "SHADOW_BALL" })
    save.party = { gastly }
    local rattata = mon("RATTATA", 20, { "TACKLE", "QUICK_ATTACK" })
    local geodude = mon("GEODUDE", 12, { "TACKLE", "ROCK_THROW" })
    local houndour = mon("HOUNDOUR", 20, { "BITE", "EMBER" })
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { name = "TEST", class = 33, party = { rattata, geodude, houndour }, items = {},
        attributes = { 0, 0, 25, F.BASIC % 256, 0, 0, 0 } } })
    b:volatile(gastly).usedMoves = { "SHADOW_BALL" }
    rattata.hp = 0
    b:resolveFaints(true)
    return b.enemy and b.enemy.species or "?"
  end
  local normalNext, hardNext = replacement("normal"), replacement("hard")
  L.say("after the Rattata faints: Normal sends %s, Hard %s", normalNext, hardNext)
  L.check(normalNext == "HOUNDOUR", "Normal: the ROM's best matchup, not the party's order")
  L.check(hardNext == "HOUNDOUR", "Hard: the same pick")

  -- 2d. (ai-wild PR 3) A wild AI: a Staryu with Tackle and Water Gun
  -- against a Geodude (Tackle resisted, Water Gun four times).  Marked as
  -- the alpha it picks Water Gun every time; an ordinary wild Staryu picks
  -- at random.
  local function wildChoices(mark)
    Options.set(save, "difficulty", "normal")
    save.party = { mon("GEODUDE", 20, { "TACKLE" }) }
    local staryu = mon("STARYU", 20, { "TACKLE", "WATER_GUN" })
    local b = Battle.new({ data = data, party = save.party, save = save, wild = staryu })
    b.cartWildAi = mark
    local n = 0
    for _ = 1, 30 do if b:enemyMove() == "WATER_GUN" then n = n + 1 end end
    return n
  end
  local alphaWater, grassWater = wildChoices("alpha"), wildChoices(false)
  L.say("Staryu against a Geodude: Water Gun as the alpha %d/30, as a grass Staryu %d/30", alphaWater, grassWater)
  L.check(alphaWater == 30, "a wild AI: the super-effective move every time")
  L.check(grassWater < 30, "an ordinary wild Pokemon: a random move")

  -- 3. Items for every Pokemon.
  local ChallengeItems = runtimeModule("runtime.battle.challenge.Items")
  L.check(ChallengeItems, "the challenge's items are loaded")
  local function team(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local record = Trainers.lookup(data.trainers, class.index, member)
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { class = record.class, classId = record.classId, memberId = record.id,
        party = Trainers.party(data, record), baseMoney = record.baseMoney } })
    return b.enemyParty
  end
  local function items(party)
    local out = {}
    for _, m in ipairs(party) do out[#out + 1] = m.species .. ":" .. tostring(m.item) end
    return table.concat(out, ", ")
  end
  save.party = { mon("TOTODILE", 25, { "WATER_GUN" }) }
  save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true }
  Options.set(save, "difficulty", "hard")
  local todd = team("CAMPER", "TODD2")
  local todd2 = team("CAMPER", "TODD2")
  L.say("Hard, 3 badges: Todd %s; again %s", items(todd), items(todd2))
  local allTiered, same = #todd > 0, items(todd) == items(todd2)
  -- The mons hold the engine's ids (Sitrus Berry is the engine's GOLD_BERRY).
  local polishedId = {}
  for from, to in pairs(runtimeModule("runtime.Items").RENAMES or {}) do polishedId[to] = from end
  for _, m in ipairs(todd) do
    local r = m.item and ChallengeItems.REPERTOIRE[polishedId[m.item] or m.item]
    if not (r and r[1] <= 3) then allTiered = false end
  end
  L.check(allTiered, "every Pokemon holds an item of the 1-2 or 3-5 tier")
  L.check(same, "the same trainer holds the same items a second time")
  Options.set(save, "difficulty", "normal")
  local plain = team("CAMPER", "TODD2")
  L.say("Normal: Todd %s", items(plain))
  local none = true
  for _, m in ipairs(plain) do if m.item then none = false end end
  L.check(none, "Normal: the ROM's team, no item")
  Options.set(save, "difficulty", "hard")
  save.player.badges = {}
  local early = team("CAMPER", "TODD2")
  none = true
  for _, m in ipairs(early) do if m.item then none = false end end
  L.check(none, "Hard with no badge: an ordinary trainer is the ROM's")

  -- 3b. (ai-wild PR 5) A third Pokemon: the first ordinary trainer with
  -- two Pokemon in the chosen third gets one more on Hard, first, at the
  -- team's lowest level; on Normal the ROM's two.
  local Company = runtimeModule("runtime.battle.challenge.Company")
  local Scaling = runtimeModule("runtime.battle.Scaling")
  L.check(Company and Scaling, "the company is loaded")
  local pickClass, pickId
  local classIds = {}
  for id in pairs(data.trainers.classes) do classIds[#classIds + 1] = id end
  table.sort(classIds)
  for _, cid in ipairs(classIds) do
    local class = data.trainers.classes[cid]
    if type(class) == "table" and class.index and not Scaling.isBoss({ index = class.index }) then
      local members = {}
      for m in pairs(class.trainers or {}) do members[#members + 1] = m end
      table.sort(members)
      for _, m in ipairs(members) do
        local tr = class.trainers[m]
        local prebuilt = false
        for _, row in ipairs(tr.party or {}) do if row.stats then prebuilt = true end end
        if not pickId and not prebuilt and #(tr.party or {}) == 2 and Company.chosen(class.index, m) then
          pickClass, pickId = cid, tr.id
        end
      end
    end
    if pickId then break end
  end
  L.check(pickId ~= nil, "a chosen trainer with two Pokemon exists")
  save.party = { mon("TOTODILE", 25, { "WATER_GUN" }) }
  save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true }
  Options.set(save, "difficulty", "hard")
  local withCompany = team(pickClass, pickId)
  local withCompany2 = team(pickClass, pickId)
  Options.set(save, "difficulty", "normal")
  local romTeam = team(pickClass, pickId)
  local function names(party)
    local out = {}
    for _, m in ipairs(party) do out[#out + 1] = m.species .. " L" .. tostring(m.level) end
    return table.concat(out, ", ")
  end
  L.say("%s %s: Hard %s; Normal %s", pickClass, pickId, names(withCompany), names(romTeam))
  L.check(#withCompany == 3 and #romTeam == 2, "Hard: three Pokemon; Normal: the ROM's two")
  L.check(withCompany[3].species == romTeam[2].species, "the trainer's own last stays last")
  L.check(withCompany[1].level == math.min(withCompany[2].level, withCompany[3].level),
    "the new one at the lowest level")
  L.check(names(withCompany) == names(withCompany2), "the same team a second time")

  -- 3c. (playtest, 2026-11-18) The Kimono Girls, Giovanni's Mewtwo and
  -- Victor's Pikachu keep their one Pokemon on Hard and Ultra, even in
  -- the chosen third (Naoko, Sayo and Miki are).
  for _, difficulty in ipairs({ "hard", "ultra" }) do
    Options.set(save, "difficulty", difficulty)
    for _, who in ipairs({ { "KIMONO_GIRL", "NAOKO" }, { "KIMONO_GIRL", "SAYO" }, { "KIMONO_GIRL", "MIKI" },
        { "GIOVANNI", "GIOVANNI1" }, { "VICTOR", "VICTOR1" } }) do
      local party = team(who[1], who[2])
      L.say("%s %s: %s", difficulty, who[2], names(party))
      L.check(#party == 1, difficulty .. ": " .. who[2] .. " keeps one Pokemon")
    end
  end
  Options.set(save, "difficulty", "normal")

  -- 4. Movesets and spreads.
  local Sets = runtimeModule("runtime.battle.challenge.Sets")
  local function describe(party)
    local out = {}
    for _, m in ipairs(party) do
      local ids = {}
      for _, mv in ipairs(m.moves or {}) do ids[#ids + 1] = mv.id end
      out[#out + 1] = ("%s[%s|%s]"):format(m.species, table.concat(ids, ","), tostring(m.dvs and m.dvs.nature))
    end
    return table.concat(out, " ")
  end
  save.party = { mon("TOTODILE", 30, { "WATER_GUN" }) }
  save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
    STORMBADGE = true }
  Options.set(save, "difficulty", "hard")
  local sets = team("CAMPER", "TODD4")
  L.say("Hard, 5 badges: %s", describe(sets))
  local okMoves, okPower, okNature, okEvs = true, true, true, true
  local NATURE_PAIRS = { ADAMANT = true, JOLLY = true, MODEST = true, TIMID = true, BOLD = true, CALM = true }
  for _, m in ipairs(sets) do
    local def = data.pokemon[m.species]
    if #m.moves < math.min(4, #Sets.pool(def, m.level, 5, data.moves)) then okMoves = false end
    for _, mv in ipairs(m.moves) do
      local md = data.moves[mv.id]
      local level = false
      for _, e in ipairs(def.levelMoves or {}) do if e.move == mv.id and e.level <= m.level then level = true end end
      if not level and md and (md.power or 0) > 80 then okPower = false end
    end
    if not NATURE_PAIRS[m.dvs.nature] then okNature = false end
    local top = 0
    for _, v in pairs(m.statExp) do if v == 168 then top = top + 1 end end
    if top < 2 then okEvs = false end
  end
  L.check(okMoves, "four chosen moves each (or all the pool has)")
  L.check(okPower, "no TM move over 80 power at five badges")
  L.check(okNature, "a nature of the role's pair")
  L.check(okEvs, "two stats with two thirds of 252")
  -- (trainer-sets PR 1) A set-up move fits the set's attacks, the two
  -- Graveler differ, and the archetype marks are gone after the step.
  local okFit, marks, firstTwo = true, false, {}
  for i, m in ipairs(sets) do
    local attacks, setup = {}, nil
    for _, mv in ipairs(m.moves) do
      local md = data.moves[mv.id]
      if md and (md.power or 0) > 0 then attacks[#attacks + 1] = md
      elseif md and Sets.SETUP_SIDE[md.effect] then setup = md.effect end
    end
    local def = data.pokemon[m.species]
    if setup and not Sets.fits(setup, attacks, def.baseStats, def.types) then okFit = false end
    if m.cartArchetype ~= nil then marks = true end
    if i <= 2 then
      local ids = {}
      for _, mv in ipairs(m.moves) do ids[#ids + 1] = mv.id end
      firstTwo[i] = table.concat(ids, ",")
    end
  end
  L.check(okFit, "every set-up move fits its set")
  L.check(firstTwo[1] ~= firstTwo[2], "Todd's two Graveler carry different sets")
  L.check(not marks, "the archetype marks are cleared after the step")
  Options.set(save, "difficulty", "normal")
  local rom = team("CAMPER", "TODD4")
  L.say("Normal: %s", describe(rom))
  local neutral = true
  for _, m in ipairs(rom) do if m.dvs.nature ~= "HARDY" then neutral = false end end
  L.check(neutral, "Normal: the neutral nature")
  L.check(describe(rom) ~= describe(sets), "Normal: the ROM's moves, not the chosen ones")

  -- 4b. (trainer-sets PR 3) A themed team: Elder Gaku (three Pokemon, no
  -- moves in the ROM) on Hard with six badges brings the screens; one
  -- Pokemon carries Reflect or Light Screen, the setter's mark is gone
  -- after the step, and the setter uses its screen in a battle.
  save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true, PLAINBADGE = true, FOGBADGE = true,
    STORMBADGE = true, MINERALBADGE = true }
  Options.set(save, "difficulty", "hard")
  local elder = team("ELDER", "GAKU")
  L.say("Hard, 6 badges, Elder Gaku: %s", describe(elder))
  local setter, marked = nil, false
  for _, m in ipairs(elder) do
    for _, mv in ipairs(m.moves or {}) do
      if mv.id == "REFLECT" or mv.id == "LIGHT_SCREEN" then setter = setter or m end
    end
    if m.cartTactic ~= nil then marked = true end
  end
  L.check(setter ~= nil, "a Psychic-themed class brings a screen")
  L.check(not marked, "the setter's mark is cleared after the step")
  if setter then
    -- Asleep already: on Hard a healthy target is put to sleep first
    -- (battle AI audit PR 2), and the screen is the next turn's move.
    save.party = { mon("TOTODILE", 37, { "WATER_GUN" }) }
    save.party[1].status = "sleep"
    save.party[1].statusTurns = 3
    local used = 0
    for _ = 1, 40 do
      local b = Battle.new({ data = data, party = save.party, save = save,
        trainer = { name = "ELDER", class = data.trainers.classes.ELDER.index, classId = "ELDER",
          party = { setter }, items = {}, attributes = data.trainers.classes.ELDER.attributes } })
      local pick = b:enemyMove()
      if pick == "REFLECT" or pick == "LIGHT_SCREEN" then used = used + 1 end
    end
    L.say("the setter's screen in 40 first turns: %d", used)
    L.check(used > 0, "the setter uses its screen")
  end
  Options.set(save, "difficulty", "normal")
  L.say("Normal, Elder Gaku: %s", describe(team("ELDER", "GAKU")))

  -- 5. The boss tables.
  local function bossBattle(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local record = Trainers.lookup(data.trainers, class.index, member)
    return Battle.new({ data = data, party = save.party, save = save,
      trainer = { class = record.class, classId = record.classId, memberId = record.id, name = record.name,
        party = Trainers.party(data, record), baseMoney = record.baseMoney, items = record.items,
        attributes = record.attributes } })
  end
  save.player.badges = {}
  Options.set(save, "difficulty", "hard")
  local fb = bossBattle("FALKNER", "FALKNER1")
  L.say("Hard: Falkner %s; bag %s", items(fb.enemyParty), table.concat(fb.trainer.items, ","))
  local all = true
  for _, m in ipairs(fb.enemyParty) do if not m.item then all = false end end
  L.check(all, "Hard: every Pokemon of Falkner's holds an item")
  L.check(#fb.trainer.items == 2, "and two Super Potions in the bag")
  Options.set(save, "difficulty", "normal")
  local fn = bossBattle("FALKNER", "FALKNER1")
  L.say("Normal: Falkner %s; bag %s", items(fn.enemyParty), table.concat(fn.trainer.items, ","))
  local held = 0
  for _, m in ipairs(fn.enemyParty) do if m.item then held = held + 1 end end
  L.check(held == 1 and #fn.trainer.items == 1, "Normal: Polished's one item and one potion")
  Options.set(save, "difficulty", "hard")
  local bb = bossBattle("BROCK", "BROCK1")
  L.say("Hard: Brock %s", items(bb.enemyParty))
  local full, seen, twice = true, {}, false
  for _, m in ipairs(bb.enemyParty) do
    if not m.item then full = false elseif seen[m.item] then twice = true end
    if m.item then seen[m.item] = true end
  end
  L.check(full and #bb.enemyParty == 6, "Hard: Brock's six hold an item each")
  L.check(not twice, "no item twice in his team")
  Options.set(save, "difficulty", "normal")

  -- 6. The shops: Violet's mart, the live hook (Items.martFor), the
  -- engine's prices.
  local Items = runtimeModule("runtime.Items")
  local violet = 2   -- MART_VIOLET, Polished's third list
  local function shop(diff, badges)
    Options.set(save, "difficulty", diff)
    save.player.badges = badges
    local staged
    local _, slot = Items.martFor(Items.state, "MARTTYPE_STANDARD", violet, function(_, ids) staged = ids end, save)
    return staged or Items.state.lists[slot], slot
  end
  local function lists(ids, id) for _, x in ipairs(ids or {}) do if x == id then return true end end return false end
  local hv = shop("hard", { ZEPHYRBADGE = true })
  local charcoal = data.items.CHARCOAL
  L.say("Hard, one badge: Violet sells %d rows; Charcoal at %s", #hv, tostring(charcoal and charcoal.price))
  L.check(lists(hv, "CHARCOAL") and charcoal and charcoal.price == 1000,
    "Hard, one badge: Violet sells Charcoal at 1000")
  L.check(not lists(hv, "LEFTOVERS"), "and no Leftovers")
  local nv = shop("normal", { ZEPHYRBADGE = true })
  L.check(#nv == #Items.state.lists[violet] and not lists(nv, "CHARCOAL"), "Normal: the ROM's list")
  local zero = shop("hard", {})
  L.check(not lists(zero, "CHARCOAL"), "Hard, no badge: the ROM's list")

  save.party, save.player.badges = savedParty, savedBadges
  Options.set(save, "difficulty", savedDifficulty)
  L.pass("DIFFICULTY's challenge: the sharper AI's heal, the full bag, the first turn, the lethal layer, the switch, the items, the sets, the Johto and Kanto boss tables, the shops")
end
