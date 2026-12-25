-- Polished's capture (cart/runtime/battle/Balls.lua) on stand-in battles: the
-- modified rate against hand-worked poke_balls.asm steps, every conditional
-- ball, the critical capture, the wobble table and the throw; then the
-- patches (the wobble count, the line, the Heal and Friend Balls) and the
-- crit count EVOLVE_CRIT reads.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Balls = dofile("cart/runtime/battle/Balls.lua")
local Evolutions = dofile("cart/runtime/Evolutions.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local rate = Balls.modifiedRate
local NONE = { types = {} }
local function c(t) for k, v in pairs(NONE) do if t[k] == nil then t[k] = v end end return t end

-- The base formula, worked by hand on poke_balls.asm's steps.
eq(rate(c{ ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255 }), 85, "Pidgey at full HP, Poke Ball")
eq(rate(c{ ball = "POKE_BALL", hp = 1, maxHp = 15, catchRate = 255 }), 243, "Pidgey at 1 HP")
eq(rate(c{ ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255, status = "sleep" }), 212, "asleep x2.5")
eq(rate(c{ ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255, status = "freeze" }), 212, "frozen x2.5")
eq(rate(c{ ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255, status = "paralyze" }), 127, "paralysed x1.5")
eq(rate(c{ ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255, status = "toxic" }), 127, "badly poisoned x1.5")
eq(rate(c{ ball = "ULTRA_BALL", hp = 300, maxHp = 300, catchRate = 25 }), 16,
  "Snorlax at full HP, Ultra Ball (M over 255 halved)")
eq(rate(c{ ball = "GREAT_BALL", hp = 15, maxHp = 15, catchRate = 255 }), 124,
  "Great Ball x1.5 (floored before the rate: 22 x 255)")
eq(rate(c{ ball = "PARK_BALL", hp = 15, maxHp = 15, catchRate = 255 }), 124, "Park Ball x1.5")
eq(rate(c{ ball = "FRIEND_BALL", hp = 15, maxHp = 15, catchRate = 255 }), 85, "Friend Ball x1")
eq(rate(c{ ball = "POKE_BALL", hp = 255, maxHp = 255, catchRate = 1 }), 1, "a rate of 0 is 1")
eq(rate(c{ ball = "MASTER_BALL", hp = 300, maxHp = 300, catchRate = 3 }), 255, "Master Ball")
eq(rate(c{ ball = "POKE_BALL", hp = 300, maxHp = 300, catchRate = 3, tutorial = true }), 255, "the tutorial")
eq(rate(c{ ball = "ULTRA_BALL", hp = 1, maxHp = 999, catchRate = 255, status = "sleep" }), 255, "capped at 255")

-- The Heavy Ball's change to the species rate.
eq(Balls.heavyRate(255, 18), 235, "Pidgey (1.8 kg): -20")
eq(Balls.heavyRate(15, 18), 1, "a rate under 20 goes to 1")
eq(Balls.heavyRate(20, 18), 1, "a rate of 20 goes to 1 too")
eq(Balls.heavyRate(25, 4600), 65, "Snorlax (460 kg): +40")
eq(Balls.heavyRate(45, 1024), 45, "102.4 kg: +0")
eq(Balls.heavyRate(45, 2047), 45, "204.7 kg: still +0")
eq(Balls.heavyRate(45, 2048), 65, "204.8 kg: +20")
eq(Balls.heavyRate(45, 3072), 75, "307.2 kg: +30")
eq(Balls.heavyRate(45, 4096), 85, "409.6 kg: +40")
eq(Balls.heavyRate(250, 4600), 255, "capped at 255")

-- The conditional balls.
local function on(ball, t) t.ball = ball; t.hp = t.hp or 15; t.maxHp = t.maxHp or 15; t.catchRate = t.catchRate or 45; return rate(c(t)) end
local plain = on("POKE_BALL", {})
eq(plain, 15, "the plain rate the balls below scale")
eq(on("LEVEL_BALL", { level = 9, playerLevel = 40 }), 120, "Level Ball under a quarter: x8")
eq(on("LEVEL_BALL", { level = 15, playerLevel = 40 }), 60, "Level Ball under a half: x4")
eq(on("LEVEL_BALL", { level = 39, playerLevel = 40 }), 30, "Level Ball under: x2")
eq(on("LEVEL_BALL", { level = 40, playerLevel = 40 }), 15, "Level Ball at the same level: x1")
eq(on("LURE_BALL", { fishing = true }), 75, "Lure Ball on a rod: x5")
eq(on("LURE_BALL", {}), 15, "Lure Ball in the grass: x1")
eq(on("MOON_BALL", { moonStone = true }), 60, "Moon Ball on a Moon Stone line: x4")
local STONE, MOON = { method = "EVOLVE_ITEM", item = "FIRE_STONE" }, { method = "EVOLVE_ITEM", item = "MOON_STONE" }
check(Balls.usesMoonStone({ STONE, MOON }), "Eevee: a Moon Stone further down the list counts")
check(not Balls.usesMoonStone({ STONE }) and not Balls.usesMoonStone(nil), "no Moon Stone: no bonus")
eq(on("FAST_BALL", { baseSpeed = 100 }), 60, "Fast Ball at base 100: x4")
eq(on("FAST_BALL", { baseSpeed = 99 }), 15, "Fast Ball at base 99: x1")
eq(on("LOVE_BALL", { loveMatch = true }), 120, "Love Ball: x8")
eq(on("REPEAT_BALL", { caughtBefore = true }), 52, "Repeat Ball: x3.5")
eq(on("TIMER_BALL", { turns = 1 }), 15, "Timer Ball on turn 1: x1")
eq(on("TIMER_BALL", { turns = 2 }), 19, "Timer Ball on turn 2: x1.3")
eq(on("TIMER_BALL", { turns = 11 }), 60, "Timer Ball on turn 11: x4")
eq(on("TIMER_BALL", { turns = 50 }), 60, "Timer Ball capped at x4")
eq(on("NEST_BALL", { level = 1 }), 120, "Nest Ball at level 1: x8")
eq(on("NEST_BALL", { level = 35 }), 18, "Nest Ball at level 35: x1.2")
eq(on("NEST_BALL", { level = 36 }), 15, "Nest Ball at level 36: x1")
eq(on("NET_BALL", { types = { BUG = true } }), 52, "Net Ball on a Bug: x3.5")
eq(on("NET_BALL", { types = { WATER = true } }), 52, "Net Ball on a Water type: x3.5")
eq(on("NET_BALL", { types = { GRASS = true } }), 15, "Net Ball on a Grass type: x1")
eq(on("DIVE_BALL", { surfing = true }), 52, "Dive Ball surfing: x3.5")
eq(on("DIVE_BALL", { fishing = true }), 52, "Dive Ball on a rod: x3.5")
eq(on("QUICK_BALL", { turns = 1 }), 75, "Quick Ball on turn 1: x5")
eq(on("QUICK_BALL", { turns = 2 }), 15, "Quick Ball on turn 2: x1")
eq(on("DUSK_BALL", { timeOfDay = "NITE" }), 45, "Dusk Ball at night: x3")
eq(on("DUSK_BALL", { timeOfDay = "EVE" }), 45, "Dusk Ball in the evening: x3")
eq(on("DUSK_BALL", { timeOfDay = "DAY", cave = true }), 45, "Dusk Ball in a cave: x3")
eq(on("DUSK_BALL", { timeOfDay = "DAY" }), 15, "Dusk Ball by day: x1")
eq(on("DREAM_BALL", { status = "sleep" }), 150, "Dream Ball on a sleeper: x4 and x2.5")

-- The critical capture.
eq(Balls.criticalThreshold(120, 30, false), 0, "30 owned: x0 (the rows are 'at most')")
eq(Balls.criticalThreshold(120, 31, false), 10, "31 owned: rate/12")
eq(Balls.criticalThreshold(120, 31, true), 20, "31 owned with the Catch Charm: rate/6")
eq(Balls.criticalThreshold(120, 251, false), 50, "251 owned: 5/12")
eq(Balls.criticalThreshold(255, 400, true), 212, "the most it can be")

-- The wobble table.
eq(Balls.wobbleChance(1), 90, "rate 1")
eq(Balls.wobbleChance(40), 180, "rate 40 uses the row before (39)")
eq(Balls.wobbleChance(41), 181, "rate 41")
eq(Balls.wobbleChance(254), 255, "rate 254 uses 250's row")

-- The throw, on scripted rolls.
local function script(list) local i = 0 return function() i = i + 1 return list[i] or 0 end end
local caught, throw = Balls.roll(85, script{ 0, 10, 10, 10, 10 }, 0, false)
check(caught and throw.wobbles == 3 and not throw.critical, "four checks pass: caught after three wobbles")
caught, throw = Balls.roll(85, script{ 0, 10, 250 }, 0, false)
check(not caught and throw.wobbles == 1 and throw.shakes == 1, "the second check fails: one wobble, the one-shake line")
caught, throw = Balls.roll(85, script{ 0, 208 }, 0, false)
check(not caught and throw.wobbles == 0 and throw.shakes == 0, "a roll at the chance fails (it must come in under)")
caught, throw = Balls.roll(85, script{ 0, 250, 250, 250, 250 }, 300, true)
check(throw.critical and caught and throw.wobbles == 1,
  "a critical always holds (Gleaming): one wobble, even on rolls that would fail")
caught, throw = Balls.roll(1, script{ 0, 255 }, 300, true)
check(not throw.critical and not caught, "no critical at a rate whose threshold is 0")
caught = Balls.roll(255, script{ 255, 255, 255, 255, 255 }, 0, false)
check(caught, "rate 255 never checks")

-- The conditions out of a battle.
local save = { pokedex = { caught = { PIDGEY = true, RATTATA = true } }, inventory = { CATCH_CHARM = 1 }, playerState = "surf" }
local battle = { save = save, player = { species = "NIDORAN_M", level = 20, gender = "male" },
  battleType = 4, timeOfDay = "NITE", turn = 0 }
local enemy = { species = "PIDGEY", level = 3, hp = 15, maxHp = 15, gender = "female" }
local def = { types = { "NORMAL", "FLYING" }, baseStats = { speed = 56 }, catchRate = 255 }
local cond = Balls.conditions(battle, "POKE_BALL", enemy, def, {})
check(cond.fishing and cond.surfing and cond.timeOfDay == "NITE", "the rod, the surf and the night")
eq(cond.turns, 1, "the first throw is on turn 1 (wTotalBattleTurns)")
check(cond.caughtBefore and cond.owned == 2 and cond.charm, "the Pokedex and the charm")
check(not cond.loveMatch, "a different species is no Love Ball match")
battle.player.species = "PIDGEY"
check(Balls.conditions(battle, "LOVE_BALL", enemy, def, {}).loveMatch, "same species, opposite gender")
enemy.gender = "unknown"
check(not Balls.conditions(battle, "LOVE_BALL", enemy, def, {}).loveMatch, "genderless never matches")

-- The Dusk Ball's period.  The engine stores its wTimeOfDay id (a number,
-- MORN 0 / DAY 1 / NITE 2 / DARK 3) in battle.timeOfDay, never "NITE", so the
-- period comes from the world's clock through Polished's four periods.
local real = { save = { pokedex = { caught = {} }, inventory = {} }, player = { level = 5 },
  turn = 0, timeOfDay = 2 }
eq(Balls.period(real, nil), "NITE", "no world: the engine's id 2 is the night")
eq(Balls.period({ timeOfDay = 3 }, nil), "NITE", "no world: DARK reads as night")
eq(Balls.period({ timeOfDay = 1 }, nil), "DAY", "no world: id 1 is the day")
local function at(hour) return { hour = function() return hour end } end
eq(Balls.period(real, at(23)), "NITE", "23:00 is the night")
eq(Balls.period(real, at(2)), "NITE", "02:00 is the night")
eq(Balls.period(real, at(18)), "EVE", "18:00 is the evening (the engine has no EVE)")
eq(Balls.period(real, at(12)), "DAY", "noon is the day, whatever the battle's id")
local function duskAt(hour, environment)
  Balls.game = { world = { hour = function() return hour end, map = { def = { environment = environment } } } }
  local cond2 = Balls.conditions(real, "DUSK_BALL", enemy, def, {})
  Balls.game = nil
  cond2.catchRate = 45
  return rate(cond2)
end
eq(duskAt(22, "ROUTE"), 45, "a real battle at 22:00: the Dusk Ball's x3")
eq(duskAt(19, "ROUTE"), 45, "a real battle at 19:00: x3")
eq(duskAt(12, "ROUTE"), 15, "a real battle at noon: x1")
eq(duskAt(12, "CAVE"), 45, "a real battle in a cave at noon: x3")

-- The Heavy Ball's change is for its own throw.
Balls.cache = { data = function(_, name)
  if name == "pokedex" then return { entries = { PIDGEY = { weight = 18 } } } end
  if name == "pokemon" then return { PIDGEY = { evolutions = { { method = "EVOLVE_LEVEL" } } } } end
end }
local b2 = { save = { pokedex = { caught = {} }, inventory = {} }, player = { level = 5 }, turn = 0,
  random = script{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } }
local mon = { species = "PIDGEY", level = 3, hp = 15, maxHp = 15 }
local _, heavy = Balls.attempt(b2, "HEAVY_BALL", mon, def, {})
eq(heavy, 78, "the Heavy Ball throws at 235 of 255")
local _, r = Balls.attempt(b2, "POKE_BALL", mon, def, {})
eq(r, 85, "a later Poke Ball throws at the species' own rate")
check(b2.cartBallThrow and b2.cartBallThrow.rate == 85, "the throw's record is on the battle")

-- The patches.
local calls = {}
local BattleState = {
  pokeballWobble = function() calls.wobble = true return 7 end,
  ballFailureText = function(self) return "line" .. tostring(self.ballThrow.wobble) end,
  pushCaught = function(self, e, item)
    calls.pushed = item
    if self and self.queue then self.queue[#self.queue + 1] = { kind = "caught" } end
    return e
  end,
  push = function(self, event) self.queue[#self.queue + 1] = event end,
}
local Catching = { FRIEND_BALL_HAPPINESS = 200 }
local Mon = { restoreAllPp = function(m) m.ppRestored = true end }
Balls.patch(BattleState, Catching, Mon)
eq(Catching.FRIEND_BALL_HAPPINESS, 150, "the Friend Ball's happiness is Polished's 150")
local st = { battle = { cartBallThrow = { wobbles = 1, caught = false, shakes = 3 } }, ballThrow = { wobble = 0 } }
eq(BattleState.pokeballWobble(st), 0, "the first call wobbles")
eq(BattleState.pokeballWobble(st), 2, "the second breaks free")
eq(BattleState.ballFailureText(st), "line4", "a failed critical gets the three-shake line")
eq(st.ballThrow.wobble, 2, "and the counter is left as it was")
local st2 = { battle = { cartBallThrow = { wobbles = 3, caught = true, shakes = 4 } }, ballThrow = { wobble = 0 } }
local seq = {}
for i = 1, 4 do seq[i] = BattleState.pokeballWobble(st2) end
check(seq[1] == 0 and seq[3] == 0 and seq[4] == 1, "a catch wobbles three times and clicks")
local plainState = { battle = {}, ballThrow = { wobble = 0 } }
BattleState.pokeballWobble(plainState)
check(calls.wobble, "no throw record: the engine's wobble")
local healed = { hp = 1, maxHp = 30, status = "poison" }
BattleState.pushCaught({ save = { party = { {}, {} } } }, healed, "HEAL_BALL")
check(healed.hp == 30 and healed.status == nil and healed.ppRestored, "the Heal Ball heals into the party")
local boxed = { hp = 1, maxHp = 30, status = "poison" }
BattleState.pushCaught({ save = { party = { {}, {}, {}, {}, {}, {} } } }, boxed, "HEAL_BALL")
check(boxed.hp == 1 and boxed.status == "poison", "not into the box")

-- The critical capture's line: once, before "Gotcha!" or the failure line.
local critCaught = setmetatable({ queue = {}, save = { party = {} }, battle = { cartBallThrow = { critical = true, caught = true } } }, { __index = BattleState })
BattleState.pushCaught(critCaught, { hp = 1 }, "POKE_BALL")
eq(critCaught.queue[1] and critCaught.queue[1].text, Balls.CRITICAL_LINE, "a critical catch says so first")
eq(critCaught.queue[2] and critCaught.queue[2].kind, "caught", "then the catch")
local critFailed = setmetatable({ queue = {}, battle = { cartBallThrow = { critical = true, caught = false } } }, { __index = BattleState })
BattleState.push(critFailed, { kind = "ball-result" })
BattleState.push(critFailed, { kind = "ball-result" })
eq(#critFailed.queue, 3, "a failed critical: the line once, before its ball-result")
eq(critFailed.queue[1].text, Balls.CRITICAL_LINE, "the line comes first")
local plainThrow = setmetatable({ queue = {}, save = { party = {} }, battle = { cartBallThrow = { critical = false } } }, { __index = BattleState })
BattleState.push(plainThrow, { kind = "ball-result" })
BattleState.pushCaught(plainThrow, { hp = 1 }, "POKE_BALL")
eq(#plainThrow.queue, 2, "no line without a critical")

-- The crit count for EVOLVE_CRIT.
local Battle = { dealDamage = function(_, _, _, damage) return damage end }
Evolutions.countCrits(Battle)
local farfetchd = { species = "FARFETCH_D" }
local fight = { player = farfetchd, enemy = {} }
Evolutions.state.crits = setmetatable({}, { __mode = "k" })
for _ = 1, 2 do Battle.dealDamage(fight, farfetchd, fight.enemy, 10, { critical = true }) end
Battle.dealDamage(fight, farfetchd, fight.enemy, 10, { critical = false })
Battle.dealDamage(fight, fight.enemy, farfetchd, 10, { critical = true })
eq(Evolutions.state.crits[farfetchd], 2, "the player's two crits count; the foe's and a plain hit do not")
eq(Battle.dealDamage(fight, farfetchd, fight.enemy, 10, { critical = true }), 10, "the damage still comes back")
local tower = { player = farfetchd, inBattleTowerBattle = true }
Battle.dealDamage(tower, farfetchd, {}, 10, { critical = true })
eq(Evolutions.state.crits[farfetchd], 3, "not in the Battle Tower")
local crit = Evolutions.METHODS.EVOLVE_CRIT
check(crit and crit.check(nil, farfetchd, {}), "three crits: EVOLVE_CRIT passes")

print(("polished cart balls: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
