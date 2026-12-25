-- Phase 12, PR 2: DIFFICULTY and the level scaling in the running game
-- (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/scaling.lua
--
-- Trainer teams built the way a battle builds them (Trainers.party, then
-- Battle.new's trainer.party hook), with the party at level 30:
--   1. everything off: Falkner and Mikey as the ROM has them;
--   2. LEVEL SCALING Bosses: Falkner's ace at 32, the team raised alike,
--      Mikey untouched; All: Mikey's ace at 25;
--   3. a boss's Haunter row raised past 37 turns into Gengar (the cart's
--      Linking Cord level);
--   4. DIFFICULTY Ultra: Falkner's mons with 510 EVs and DVs 15, a
--      Youngster unchanged; Hard with one badge: two thirds (168, DV 10);
--   5. WILD SCALING: a Route 29 roll with the table's top at 20 (ai-wild
--      PR 4: a rare slot evolves, a common one 10 levels later), and SCALE
--      FROM Party+Box reading a boxed L60.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Trainers = require("src.world.gen2.Trainers")
local Runtime = require("src.mods.Runtime")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("scaling")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local Scaling = runtimeModule("runtime.battle.Scaling")
  L.check(Options and Scaling, "the cart's options and scaling are loaded")
  local function set(t) for k, v in pairs(t) do Options.set(save, k, v) end end
  local function reset()
    set({ difficulty = "normal", levelScaling = "off", wildScaling = false, scaleFrom = "party" })
  end
  save.party = {
    Mon.new(data, "CYNDAQUIL", 30), Mon.new(data, "TOTODILE", 30), Mon.new(data, "CHIKORITA", 30),
  }
  save.player.badges = {}

  local function team(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local record = Trainers.lookup(data.trainers, class.index, member)
    local battle = Battle.new({ data = data, party = save.party,
      trainer = { class = record.class, classId = record.classId, memberId = record.id,
        party = Trainers.party(data, record), baseMoney = record.baseMoney } })
    return battle.enemyParty
  end
  local function levels(party)
    local out = {}
    for _, mon in ipairs(party) do out[#out + 1] = mon.species .. " " .. mon.level end
    return table.concat(out, ", ")
  end
  local function top(party)
    local n = 0
    for _, mon in ipairs(party) do n = math.max(n, mon.level) end
    return n
  end

  -- 1. Off.
  reset()
  local falkner = team("FALKNER", "FALKNER1")
  local mikey = team("YOUNGSTER", "MIKEY")
  L.say("off: Falkner %s; Mikey %s", levels(falkner), levels(mikey))
  local falknerTop, mikeyTop = top(falkner), top(mikey)
  local spread = falknerTop - falkner[1].level

  -- 2. Bosses, then All.
  set({ levelScaling = "bosses" })
  local scaled = team("FALKNER", "FALKNER1")
  L.say("bosses: Falkner %s", levels(scaled))
  L.check(top(scaled) == 32, "Bosses: Falkner's ace at 30 + 2 (%d)", top(scaled))
  L.check(top(scaled) - scaled[1].level == spread, "the team raised alike")
  L.check(scaled[1].hp == scaled[1].maxHp and scaled[1].maxHp > falkner[1].maxHp, "its stats at the new level")
  L.check(top(team("YOUNGSTER", "MIKEY")) == mikeyTop, "Bosses: Mikey untouched")
  set({ levelScaling = "all" })
  local m = team("YOUNGSTER", "MIKEY")
  L.say("all: Mikey %s", levels(m))
  L.check(top(m) == 25, "All: Mikey's ace at 30 - 5 (%d)", top(m))

  -- 3. A Haunter row past 37.
  local found
  for classId, class in pairs(data.trainers.classes) do
    if Scaling.isBoss(class) then
      for _, tr in pairs(class.trainers or {}) do
        for _, row in ipairs(tr.party or {}) do
          if row.species == "HAUNTER" and (row.level or 0) < 37 and not found then found = { classId, tr.id } end
        end
      end
    end
  end
  if found then
    for _, mon in ipairs(save.party) do mon.level = 70 end
    set({ levelScaling = "bosses" })
    local t = team(found[1], found[2])
    L.say("%s %s at 70: %s", found[1], found[2], levels(t))
    local gengar = false
    for _, mon in ipairs(t) do if mon.species == "GENGAR" then gengar = true end end
    L.check(gengar, "a boss's Haunter raised past 37 is a Gengar")
    for _, mon in ipairs(save.party) do mon.level = 30 end
  else
    L.say("no boss with a Haunter row under 37 in this cache")
  end

  -- 4. DIFFICULTY.
  reset()
  set({ difficulty = "ultra" })
  local ultra = team("FALKNER", "FALKNER1")
  local ok = true
  for _, mon in ipairs(ultra) do
    -- Within the 510 limit: two stats at 252, the rest on the HP.
    local sum = 0
    for _, key in ipairs(Scaling.STATS) do
      sum = sum + mon.statExp[key]
      if mon.dvs[key] ~= 15 then ok = false end
    end
    if sum ~= 510 then ok = false end
  end
  L.say("ultra: Falkner's ace %s, stats %d/%d/%d", ultra[#ultra].species, ultra[#ultra].stats.hp,
    ultra[#ultra].stats.attack, ultra[#ultra].stats.speed)
  L.check(ok, "Ultra: Falkner's mons with 510 EVs and DVs 15")
  L.check(ultra[#ultra].stats.attack > falkner[#falkner].stats.attack, "and stronger than the ROM's")
  local plain = team("YOUNGSTER", "MIKEY")
  L.check(plain[1].statExp.attack == 0, "Ultra: Mikey unchanged")
  set({ difficulty = "hard" })
  save.player.badges = { ZEPHYRBADGE = true }
  local hard = team("FALKNER", "FALKNER1")
  L.check(hard[1].statExp.speed == 168 and hard[1].dvs.attack >= 10,
    "Hard with one badge: two thirds (%d EVs, DV %d)", hard[1].statExp.speed, hard[1].dvs.attack)
  save.player.badges = {}

  -- 5. WILD SCALING on Route 29's table, and SCALE FROM.
  reset()
  local function roll(level, slot)
    local tables = { grass = { ROUTE_29 = { slots = { DAY = { { species = "PIDGEY", level = 2 },
      { species = "SENTRET", level = 4 } } } } } }
    local ctx = { mapId = "ROUTE_29", terrain = "grass", daytime = "DAY", kind = "wild", tables = tables }
    return Runtime.call("encounter.roll", function()
      return { species = "PIDGEY", level = level, slot = slot or 1 }
    end, tables, ctx)
  end
  L.check(roll(2).level == 2, "WILD SCALING Off: the table's level")
  set({ wildScaling = true })
  local enc = roll(2)
  L.check(enc.level == 18, "WILD SCALING On: 2 with the table's top 4 raised to 20 (%d)", enc.level)
  save.boxes = save.boxes or {}
  save.boxes[1] = save.boxes[1] or {}
  table.insert(save.boxes[1], Mon.new(data, "PIDGEY", 60))
  table.insert(save.boxes[1], Mon.new(data, "PIDGEY", 60))
  set({ scaleFrom = "boxes" })
  enc = roll(2)
  L.check(enc.level == 38, "SCALE FROM Party+Box: (60 + 60 + 30) / 3 = 50, the top at 40 (%d)", enc.level)
  -- A common slot evolves 10 levels late (Scaling.COMMON_EVOLVE_DELAY):
  -- at 38 it passes 18 + 10, not 36 + 10.
  L.check(enc.species == "PIDGEOTTO", "a common slot (1) at %d: a Pidgeotto (%s)", enc.level, tostring(enc.species))
  -- (ai-wild PR 4) A rare slot (grass slot 4 to 7) evolves at its level.
  local rare = roll(2, 5)
  L.say("a rare slot at %d: %s", rare.level, tostring(rare.species))
  L.check(rare.species == "PIDGEOT", "a rare slot at 38: a Pidgeot")
  table.remove(save.boxes[1])
  table.remove(save.boxes[1])

  -- A real step in Route 29's grass would need the walk; the hook is the
  -- same one the engine's World:rollEncounter calls.
  reset()
  L.pass("DIFFICULTY and the level scaling: Bosses, All, an evolution, Ultra, Hard, WILD SCALING, SCALE FROM")
end
