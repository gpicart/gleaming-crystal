-- Polished's stats and identity in the running game (docs/dev/
-- phase4-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/stats.lua
--
-- 1. starter.lua's run: the Cyndaquil from `givepoke` has six DVs, a
--    nature, an ability slot, an EV table and Polished's stats; they are
--    logged for the mGBA comparison on the PC.
-- 2. Trainer teams, built the way a battle builds them (Trainers.party,
--    then Battle.new's `trainer.party` hook): Mikey's Rattata and Pidgey on
--    the Youngster class layer, the first rival's team, Joey's Raticate
--    with its row's spreads and personality, Johnny's nicknamed Bellsprout.
-- 3. Wild Pokemon: six DVs and a nature; over many rolls every nature
--    shows up and the hidden ability comes out near 13/256.
-- 4. EVs from a knockout (Pidgey's Speed), a vitamin, Hidden Power's type,
--    and the summary's recompute agreeing with the formula.
-- 5. A mon from an older save (four DVs, stat exp) is converted on
--    `save.loaded`, keeping its shininess and gender.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Trainers = require("src.world.gen2.Trainers")
local ItemEffects = require("src.core.gen2.ItemEffects")
local Runtime = require("src.mods.Runtime")

local function stats(t)
  return ("%d/%d/%d/%d/%d/%d"):format(t.hp, t.attack, t.defense, t.speed, t.specialAttack, t.specialDefense)
end
local function dvs(d)
  return ("%d/%d/%d/%d/%d/%d"):format(d.hp, d.attack, d.defense, d.speed, d.specialAttack, d.specialDefense)
end

return function(game)
  CART_DRIVER_CHAIN = true
  dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/starter.lua")(game)
  L.open("stats")
  local data = game.data
  local Stats = require("mods.gleaming_crystal.runtime.battle.Stats")
  local Identity = require("mods.gleaming_crystal.runtime.battle.Identity")
  local function formula(mon)
    return Stats.calc(data.pokemon[mon.species].baseStats, mon.dvs, mon.level, mon.statExp)
  end

  -- 1. The starter.
  local starter = game.save.party[1]
  L.check(starter and starter.species == "CYNDAQUIL", "the starter is Cyndaquil")
  L.check(Stats.isPolished(starter.dvs), "it has Polished's DVs and personality")
  for _, key in ipairs(Stats.ORDER) do
    local v = starter.dvs[key]
    L.check(type(v) == "number" and v >= 0 and v <= 15, "its %s DV is 0-15 (%s)", key, tostring(v))
  end
  L.check(Stats.natureIndex(starter.dvs.nature) ~= nil, "a nature (%s)", tostring(starter.dvs.nature))
  L.check(starter.dvs.abilitySlot >= 1 and starter.dvs.abilitySlot <= 3, "an ability slot (%d: %s)",
    starter.dvs.abilitySlot, tostring(Identity.abilityOf(starter)))
  -- Zero, unless a battle on the way out of the lab already gave some.
  L.check(Stats.isEVs(starter.statExp), "an EV table (%d in all)", Stats.evTotal(starter.statExp))
  L.check(stats(starter.stats) == stats(formula(starter)), "its stats are Polished's formula (%s)",
    stats(starter.stats))
  L.check(starter.hp == starter.maxHp, "at full HP (%d)", starter.hp)
  L.say("for mGBA: Cyndaquil L5 DVs (HP/Atk/Def/Spe/SAt/SDf) %s, %s, %s, stats %s, gender %s, shiny %s",
    dvs(starter.dvs), starter.dvs.nature, tostring(Identity.abilityOf(starter)), stats(starter.stats),
    tostring(starter.gender), tostring(starter.shiny))

  -- 2. Trainers.
  local function team(classId, memberId)
    local classes = data.trainers.classes
    local class = classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    L.check(member ~= nil, "%s %s is in the engine", classId, memberId)
    local record = Trainers.lookup(data.trainers, class.index, member)
    local battle = Battle.new({ data = data, party = game.save.party,
      trainer = { class = record.class, classId = record.classId, memberId = record.id,
        party = Trainers.party(data, record), baseMoney = record.baseMoney } })
    return battle.enemyParty
  end
  local mikey = team("YOUNGSTER", "MIKEY")
  L.check(#mikey == 2 and mikey[1].species == "RATTATA" and mikey[2].species == "PIDGEY",
    "Mikey has Rattata and Pidgey")
  for i, mon in ipairs(mikey) do
    L.check(dvs(mon.dvs) == "6/6/6/6/6/6", "Mikey's %s has the Youngster class's DVs (%s)", mon.species, dvs(mon.dvs))
    L.check(mon.dvs.nature == "HARDY" and not mon.shiny, "a neutral nature, not shiny")
    L.check(mon.happiness == 160, "160 happiness")
    L.check(Stats.evTotal(mon.statExp) == 0, "no EVs (the class has 0)")
    L.check(stats(mon.stats) == stats(formula(mon)) and mon.hp == mon.maxHp,
      "Polished's stats at full HP (%s)", stats(mon.stats))
    local index = Identity.state.species[mon.species].index
    -- Mikey is the Youngster class's trainer 6.
    L.check(mon.dvs.abilitySlot == (index + i + 6) % 2 + 1, "ability %d by parity (%s)",
      mon.dvs.abilitySlot, tostring(Identity.abilityOf(mon)))
  end
  local rival = team("RIVAL0", "RIVAL01")
  if rival[1] then
    L.say("the first rival: %s L%d DVs %s, %s, stats %s", rival[1].species, rival[1].level, dvs(rival[1].dvs),
      rival[1].dvs.nature, stats(rival[1].stats))
    L.check(dvs(rival[1].dvs) == "15/15/15/15/15/15", "the rival's class has perfect DVs")
  end
  local joey = team("YOUNGSTER", "JOEY3")
  local raticate = joey[1]
  L.check(raticate and raticate.species == "RATICATE", "Joey 3 has a Raticate")
  L.check(raticate.dvs.nature == "ADAMANT" and raticate.dvs.abilitySlot == 2,
    "with its row's personality (%s, slot %d)", raticate.dvs.nature, raticate.dvs.abilitySlot)
  L.check(raticate.statExp.attack == 80 and raticate.statExp.speed == 80, "and its row's EV spread (80 Atk, 80 Spe)")
  L.check(dvs(raticate.dvs) == "15/15/15/15/15/15", "and its row's DVs (%s)", dvs(raticate.dvs))
  L.check(raticate.gender == "male", "male, as the row says (%s)", tostring(raticate.gender))
  L.say("Joey's Raticate L%d: %s", raticate.level, stats(raticate.stats))
  local johnny = team("SCHOOLBOY", "JOHNNY")
  local nick = {}
  for _, mon in ipairs(johnny) do nick[#nick + 1] = mon.species .. "=" .. tostring(mon.nickname) end
  L.check(johnny[1] and johnny[1].nickname == "Gold", "Johnny's Bellsprout is called Gold (%s)", table.concat(nick,
    ", "))

  -- 3. Wild.
  local natures, hidden, n = {}, 0, 4096
  local female = 0
  for _ = 1, n do
    local mon = Mon.new(data, "PIDGEY", 3, { wild = true })
    natures[mon.dvs.nature] = true
    if mon.dvs.abilitySlot == 3 then hidden = hidden + 1 end
    if mon.gender == "female" then female = female + 1 end
  end
  local count = 0
  for _ in pairs(natures) do count = count + 1 end
  L.check(count == 25, "every nature shows up in %d wild Pidgey (%d)", n, count)
  L.check(hidden > n * 13 / 256 * 0.6 and hidden < n * 13 / 256 * 1.4,
    "the hidden ability about 13/256 of the time (%d of %d)", hidden, n)
  L.check(female > n * 0.4 and female < n * 0.6, "a 50%% species about half female (%d of %d)", female, n)

  -- 4. EVs, a vitamin, Hidden Power, the summary.
  local evsBefore = starter.statExp.speed
  Mon.gainStatExp(starter, data.pokemon.PIDGEY, 1, false, false)
  L.check(starter.statExp.speed == evsBefore + 1, "a Pidgey knockout gives one Speed EV (%d)", starter.statExp.speed)
  local result = ItemEffects.useOnMon("HP_UP", starter, data, { game = game })
  L.check(result.used and starter.statExp.hp == 10, "an HP Up gives 10 HP EVs (%s, %s)", tostring(result.used),
    tostring(starter.statExp.hp))
  local power, type_ = Battle.hiddenPower({ data = data }, starter)
  L.check(power == 70 and type_ ~= nil, "Hidden Power: 70, %s", tostring(type_))
  Mon.refreshStats(starter, data)
  L.check(stats(starter.stats) == stats(formula(starter)), "the summary's recompute is the formula (%s)",
    stats(starter.stats))

  -- 5. An older save's mon.
  local old = { species = "SENTRET", level = 4, dvs = { attack = 10, defense = 10, speed = 10, special = 10 },
    statExp = { hp = 900, attack = 0, defense = 0, speed = 0, special = 400 }, otId = 4321,
    moves = { { id = "SCRATCH", pp = 35, maxPp = 35 } }, hp = 15, maxHp = 18, shiny = true, gender = "female" }
  game.save.party[2] = old
  Runtime.emit("save.loaded", { save = game.save, meta = game.save.meta })
  L.check(Stats.isPolished(old.dvs), "an older save's mon is converted on save.loaded")
  L.check(old.dvs.hp == 0 and old.dvs.specialDefense == 10, "six DVs from its four (%s)", dvs(old.dvs))
  L.check(old.shiny and old.dvs.shiny, "still shiny")
  L.check(old.gender == "female", "still female")
  L.check(old.statExp.hp == 30 and old.statExp.specialAttack == 20, "EVs from its stat exp (HP %d, SpA %d)",
    old.statExp.hp, old.statExp.specialAttack)
  L.check(stats(old.stats) == stats(formula(old)), "and Polished's stats (%s)", stats(old.stats))
  game.save.party[2] = nil
  L.pass("Polished's stats and identity")
end
