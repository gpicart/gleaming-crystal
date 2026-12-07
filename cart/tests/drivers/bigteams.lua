-- Phase 20, PR 8: the Johto leaders' bigger teams on Hard and Ultra, in
-- the running game (docs/dev/phase20-plan.md, Bosses.EXTRA).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bigteams.lua
--
-- Each team is built through the engine's Trainers.party (the
-- `trainer.party` chain, the cart's steps on it):
--   1. Hard: Falkner with no badge fights 3, Bugsy with one 5, Whitney with
--      two 6; the ace stays last, the added ones hold their items and know
--      four moves at most, at levels between the team's lowest and the ace.
--   2. Ultra: Falkner fights 6.
--   3. Normal: Falkner 3, Bugsy 4.
--   4. The battle against Bugsy on Hard has the five, Butterfree first.
--   5. Morty on Hard with LEVEL SCALING Bosses and a level 40 party: the
--      added Gastly comes at the raised levels as what it grows into, not
--      a Gastly past 25 (gpicart's playtest, 2026-11-18); no Pokemon of the
--      team is below a level row it has.
--   6. The rivals from Ecruteak on (gpicart, 2026-11-18): Silver in the
--      Burned Tower and Lyra on Route 42 fight 6 on Hard, the ROM's 5 on
--      Normal; Cap's Lighthouse and Mahogany and Laser's lighthouse and
--      Cliff Cave are 6 on every difficulty.
--
-- Stand-ins, all logged: the badges, the difficulty and LEVEL SCALING.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Trainers = require("src.world.gen2.Trainers")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- 6: the rivals from Ecruteak on (section 6 above).
local function rivals(team, names, badges, setDifficulty)
  setDifficulty("hard")
  badges(3)
  local s = team("RIVAL1", "RIVAL1_8")
  L.say("Hard, Burned Tower: Silver %s", names(s))
  L.check(#s == 6 and s[6].species == "QUILAVA", "Silver fights 6 in Ecruteak, his starter last (%d)", #s)
  L.check(s[5].cartBossExtra and (s[5].species == "SNEASEL" or s[5].cartScaledEvolved == "SNEASEL"),
    "the added Sneasel before him (%s)", s[5].species)
  badges(5)
  local l = team("LYRA1", "LYRA1_8")
  L.say("Hard, Route 42: Lyra %s", names(l))
  L.check(#l == 6 and l[6].species == "QUILAVA", "Lyra fights 6 on Route 42, her starter last (%d)", #l)
  -- Physical-special plan, PR 3: Silver's last Typhlosion trades Dig
  -- for Earth Power on Hard (SideRows.lua), and keeps Dig on Normal.
  local function moveList(mon)
    local out = {}
    for _, m in ipairs(mon and mon.moves or {}) do out[#out + 1] = m.id end
    return table.concat(out, ",")
  end
  badges(8)
  local last = team("RIVAL1", "RIVAL1_14")
  local ty = last[#last]
  L.say("Hard, RIVAL1_14: Silver's %s %s", ty.species, moveList(ty))
  L.check(moveList(ty):find("EARTH_POWER", 1, true) and not moveList(ty):find("DIG", 1, true),
    "Hard: Silver's Typhlosion carries Earth Power, not Dig (%s)", moveList(ty))
  setDifficulty("normal")
  last = team("RIVAL1", "RIVAL1_14")
  L.check(moveList(last[#last]):find("DIG", 1, true), "Normal: Polished's Dig (%s)", moveList(last[#last]))
  badges(5)
  s = team("RIVAL1", "RIVAL1_8")
  L.check(#s == 5, "Normal: Silver's five in Ecruteak (%d)", #s)
  for _, id in ipairs({ "CAP_3", "CAP_4", "LASER_2", "LASER_3" }) do
    local c = team(id:match("^(%u+)_"), id)
    L.say("Normal: %s %s", id, names(c))
    L.check(#c == 6, "%s fights 6 on every difficulty (%d)", id, #c)
  end
end

return function(game)
  L.open("bigteams")
  L.game = game
  L.U.wait(5)
  local data, save = game.data, game.save
  local Options = cartModule(game, "Options")
  local saved = { party = save.party, badges = save.player.badges, difficulty = Options.get(save, "difficulty") }
  save.party = { Mon.new(data, "TYPHLOSION", 40) }

  local function team(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local record = Trainers.lookup(data.trainers, class.index, member)
    local battle = Battle.new({ data = data, party = save.party, save = save,
      trainer = { class = record.class, classId = record.classId, memberId = record.id, name = record.name,
        party = Trainers.party(data, record), baseMoney = record.baseMoney, items = record.items,
        attributes = record.attributes } })
    return battle.enemyParty, battle
  end
  local function names(p)
    local out = {}
    for _, m in ipairs(p) do out[#out + 1] = ("%s:%d%s"):format(m.species, m.level, m.item and ("@" .. m.item) or "") end
    return table.concat(out, " ")
  end
  local function badges(n)
    local order = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
    local b = {}
    for i = 1, n do b[order[i]] = true end
    save.player.badges = b
  end
  local function setDifficulty(d)
    Options.set(save, "difficulty", d)
    L.say("stand-in: DIFFICULTY %s", d)
  end

  -- ------------------------------------------------ 1: Hard
  setDifficulty("hard")
  badges(0)
  local f = team("FALKNER", "FALKNER1")
  L.say("Hard, no badge: Falkner %s", names(f))
  L.check(#f == 3, "Falkner fights 3 (%d)", #f)
  badges(1)
  local b = team("BUGSY", "BUGSY1")
  L.say("Hard, one badge: Bugsy %s", names(b))
  L.check(#b == 5, "Bugsy fights 5 (%d)", #b)
  L.check(b[5].species == "SCYTHER", "Scyther still last")
  L.check(b[4].species == "HERACROSS" and b[4].item ~= nil, "the added Heracross (BossSets), holding an item")
  L.check(#(b[4].moves or {}) >= 1 and #(b[4].moves or {}) <= 4, "with its moves (%d)", #(b[4].moves or {}))
  L.check(b[4].level >= 14 and b[4].level < b[5].level, "at the team's levels (%d)", b[4].level)
  badges(2)
  local w = team("WHITNEY", "WHITNEY1")
  L.say("Hard, two badges: Whitney %s", names(w))
  L.check(#w == 6 and w[6].species == "MILTANK", "Whitney fights 6, Miltank last (%d)", #w)

  -- ------------------------------------------------ 2: Ultra
  setDifficulty("ultra")
  badges(0)
  f = team("FALKNER", "FALKNER1")
  L.say("Ultra: Falkner %s", names(f))
  -- Ultra raises a boss to the party's reference + 2 whatever LEVEL
  -- SCALING says (ai-trainers-difficulty plan, PR 5): Pidgeotto's line last.
  do
    local top = {}
    for _, m in ipairs(save.party or {}) do top[#top + 1] = m.level or 0 end
    table.sort(top, function(a, c) return a > c end)
    local n, sum = math.min(3, #top), 0
    for i = 1, n do sum = sum + top[i] end
    local ref = n > 0 and math.floor(sum / n) or 0
    L.check(#f == 6 and (f[6].species == "PIDGEOTTO" or f[6].species == "PIDGEOT"),
      "Falkner fights 6, Pidgeotto's line last (%d, %s)", #f, tostring(f[6] and f[6].species))
    L.check(f[6].level >= ref + 2, "Ultra: the ace at the reference + 2 or more (%d, reference %d)", f[6].level, ref)
  end

  -- ------------------------------------------------ 3: Normal
  setDifficulty("normal")
  f = team("FALKNER", "FALKNER1")
  badges(1)
  b = team("BUGSY", "BUGSY1")
  L.check(#f == 3 and #b == 4, "Normal: the ROM's 3 and 4 (%d, %d)", #f, #b)

  -- ------------------------------------------------ 4: a battle
  setDifficulty("hard")
  badges(1)
  local _, battle = team("BUGSY", "BUGSY1")
  L.check(#battle.enemyParty == 5, "the battle has the five (%d)", #battle.enemyParty)
  L.check(battle.enemy == battle.enemyParty[1], "Butterfree leads")

  -- ------------------------------------------------ 5: an added slot, scaled
  local scaling = Options.get(save, "levelScaling")
  Options.set(save, "levelScaling", "bosses")
  L.say("stand-in: LEVEL SCALING Bosses, a level 40 Typhlosion")
  setDifficulty("hard")
  badges(3)
  local m = team("MORTY", "MORTY1")
  L.say("Hard, three badges, scaled: Morty %s", names(m))
  L.check(#m == 6, "Morty fights 6 (%d)", #m)
  local added
  for _, mon in ipairs(m) do if mon.cartBossExtra and mon.cartScaledEvolved == "GASTLY" then added = mon end end
  L.check(added ~= nil and added.level >= 25 and added.species ~= "GASTLY",
    "the added Gastly evolved at %s (%s)", added and added.level or "?", added and added.species or "none")
  for _, mon in ipairs(m) do
    for _, row in ipairs(data.pokemon[mon.species].evolutions or {}) do
      L.check(not (row.method == "EVOLVE_LEVEL" and tonumber(row.level) and mon.level >= tonumber(row.level)),
        "%s at %d is not past its level %s", mon.species, mon.level, tostring(row.level))
    end
  end
  Options.set(save, "levelScaling", scaling)

  -- ------------------------------------------------ 6: the rivals
  rivals(team, names, badges, setDifficulty)

  save.party, save.player.badges = saved.party, saved.badges
  Options.set(save, "difficulty", saved.difficulty)
  L.pass("the Johto leaders' bigger teams: Hard by badge, Ultra six, Normal the ROM's, "
    .. "the added ones evolved when scaled; the rivals six from Ecruteak")
end
