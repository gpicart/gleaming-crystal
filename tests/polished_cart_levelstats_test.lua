-- The battle's level-up stats box (cart/runtime/battle/LevelStats.lua):
-- the stats before the award are kept, the box turns from "+N" to the new
-- stats on the first A or B and closes on the second, and a mon without a
-- record shows the stats alone.  Engine modules are faked: no LOVE, no ROM.
package.path = "./?.lua;./?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

-- The engine's Mon and BattleState, cut down to what the patches touch.
local Mon = {}
function Mon.gainExperience(mon, amount)
  mon.experience = (mon.experience or 0) + amount
  if mon.experience < 100 then return { levels = 0, learned = {} } end
  mon.level = mon.level + 2
  mon.maxHp = mon.maxHp + 5
  mon.stats = { hp = mon.maxHp, attack = mon.stats.attack + 3, defense = mon.stats.defense + 2,
    specialAttack = mon.stats.specialAttack + 12, specialDefense = mon.stats.specialDefense + 1,
    speed = mon.stats.speed + 4 }
  return { levels = 2, learned = {} }
end
local BattleState = {}
BattleState.__index = BattleState
function BattleState.drawStatsBox() end
-- The engine's stats-box arm: A or B closes it.
function BattleState:update()
  if self.phase == "stats-box" and self.pressed then
    self.statsBoxMon = nil
    self.phase = "resolving"
  end
end
package.loaded["src.battle.gen2.Mon"] = Mon
package.loaded["src.ui.gen2.BattleState"] = BattleState

local StatDiff = require("cart.runtime.ui.StatDiff")
local drawn
StatDiff.draw = function(rows, width, phase, ox) drawn = { rows = rows, width = width, phase = phase, ox = ox } end

local LevelStats = require("cart.runtime.battle.LevelStats")
LevelStats.apply()
LevelStats.apply()  -- once only

local mon = { level = 10, experience = 0, maxHp = 30,
  stats = { hp = 30, attack = 20, defense = 18, specialAttack = 22, specialDefense = 19, speed = 25 } }

-- No level: no record.
Mon.gainExperience(mon, 10)
eq(LevelStats.before[mon], nil, "no level, no record")
-- Two levels in one award: one record, the stats before it.
Mon.gainExperience(mon, 100)
eq(LevelStats.before[mon] and LevelStats.before[mon].attack, 20, "the attack before the award")
eq(LevelStats.before[mon] and LevelStats.before[mon].hp, 30, "the max HP before the award")

local screen = setmetatable({ phase = "stats-box", statsBoxMon = mon }, BattleState)
screen:drawStatsBox(mon, 3)
eq(drawn.phase, "diff", "first page: +N")
eq(drawn.ox, 3, "the wide screen's offset")
eq(drawn.rows[1].name, "Health", "Health first")
eq(drawn.rows[1].old, 30, "old Health")
eq(drawn.rows[1].gain, 5, "+5 Health")
eq(drawn.rows[4].gain, 12, "+12 Sp.Atk")
eq(drawn.rows[4].stat, 34, "Sp.Atk now")
eq(drawn.width, 3, "a two-digit gain widens the box")

-- No press: nothing changes.
screen:update()
eq(screen.phase, "stats-box", "no press: still open")
-- The first press turns the page.
screen.pressed = true
screen:update()
eq(screen.phase, "stats-box", "first press: still open")
eq(screen.statsBoxMon, mon, "first press: the same mon")
screen:drawStatsBox(mon, 0)
eq(drawn.phase, "totals", "second page: the stats")
-- The second press closes it.
screen:update()
eq(screen.phase, "resolving", "second press: closed")
eq(screen.statsBoxMon, nil, "second press: no mon")
eq(LevelStats.before[mon], nil, "the record is dropped")

-- A mon without a record (a level from elsewhere): the stats alone, one press.
local other = { level = 5, maxHp = 20,
  stats = { hp = 20, attack = 9, defense = 9, specialAttack = 9, specialDefense = 9, speed = 9 } }
screen = setmetatable({ phase = "stats-box", statsBoxMon = other }, BattleState)
screen:drawStatsBox(other, 0)
eq(drawn.phase, "totals", "no record: the stats")
screen.pressed = true
screen:update()
eq(screen.phase, "resolving", "no record: one press closes")

-- The pure pieces.
local box = LevelStats.boxFor(mon, { [mon] = StatDiff.statsOf(mon) })
eq(box.phase, "diff", "a record opens on +N")
eq(box.rows[2].gain, 0, "no gain: +0")
eq(LevelStats.press(box), "totals", "first press turns")
eq(LevelStats.press(box), "close", "second press closes")

print(("levelstats: %d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
