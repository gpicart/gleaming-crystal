-- CATCH RATE (phase 24, PR 1): Balls.probability against the frequency of
-- Balls.roll over a seeded run, for a table of balls, HP and status; the
-- certain cases; the preview (no Heavy Ball write); and the marks and the
-- percent of ui/CatchRate.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Balls = dofile("cart/runtime/battle/Balls.lua")
package.loaded["cart.runtime.battle.Balls"] = Balls
local CatchRate = dofile("cart/runtime/ui/CatchRate.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A small LCG so the run is the same everywhere.
local function rng(seed)
  local s = seed
  return function(n)
    s = (s * 1103515245 + 12345) % 2147483648
    return math.floor(s / 65536) % n
  end
end

local CASES = {
  { ball = "POKE_BALL", hp = 15, maxHp = 15, catchRate = 255 },
  { ball = "POKE_BALL", hp = 1, maxHp = 15, catchRate = 255 },
  { ball = "GREAT_BALL", hp = 40, maxHp = 40, catchRate = 45 },
  { ball = "ULTRA_BALL", hp = 300, maxHp = 300, catchRate = 25 },
  { ball = "ULTRA_BALL", hp = 20, maxHp = 300, catchRate = 25, status = "sleep" },
  { ball = "POKE_BALL", hp = 90, maxHp = 90, catchRate = 3 },
  { ball = "POKE_BALL", hp = 1, maxHp = 90, catchRate = 3, status = "paralyze" },
  { ball = "TIMER_BALL", hp = 50, maxHp = 50, catchRate = 45, turns = 11 },
  { ball = "QUICK_BALL", hp = 50, maxHp = 50, catchRate = 45, turns = 1 },
  { ball = "NEST_BALL", hp = 20, maxHp = 20, catchRate = 190, level = 5 },
}
local N = 40000
for i, c in ipairs(CASES) do
  c.types = {}
  for _, owned in ipairs({ 10, 260 }) do
    local r = Balls.modifiedRate(c)
    local p = Balls.probability(r, owned, false)
    local random = rng(1000 + i * 7 + owned)
    local hits = 0
    for _ = 1, N do
      if Balls.roll(r, random, owned, false) then hits = hits + 1 end
    end
    local freq = hits / N
    local sigma = math.sqrt(math.max(p * (1 - p), 1e-6) / N)
    check(math.abs(freq - p) <= 5 * sigma + 1e-9,
      ("case %d (%s, rate %d, owned %d): p %.4f vs freq %.4f"):format(i, c.ball, r, owned, p, freq))
  end
end

-- The charm doubles the critical threshold, and the probability follows it.
do
  local pNo = Balls.probability(30, 260, false)
  local pCharm = Balls.probability(30, 260, true)
  check(pCharm > pNo, "the Catch Charm raises the chance")
end

-- A critical capture is a sure catch (Gleaming): chance = c + (1 - c) * p^4.
do
  local c = Balls.criticalThreshold(85, 300, true) / 256
  local p = Balls.wobbleChance(85) / 256
  local got = Balls.probability(85, 300, true)
  check(math.abs(got - (c + (1 - c) * p ^ 4)) < 1e-12, "a critical counts as a catch")
end

-- Certain only at 255.
do
  local p, certain = Balls.probability(255, 0, false)
  eq(p, 1, "rate 255: probability 1"); eq(certain, true, "rate 255: certain")
  local p2, certain2 = Balls.probability(254, 0, false)
  check(p2 < 1, "rate 254: below 1"); eq(certain2, false, "rate 254: not certain")
end

-- The texts.
eq(CatchRate.text("marks", { chance = 0.05 }), "★", "marks under 20%")
eq(CatchRate.text("marks", { chance = 0.2 }), "★★", "marks at 20%")
eq(CatchRate.text("marks", { chance = 0.59 }), "★★", "marks under 60%")
eq(CatchRate.text("marks", { chance = 0.6 }), "★★★", "marks at 60%")
eq(CatchRate.text("marks", { chance = 1, certain = true }), "MAX", "marks when certain")
eq(CatchRate.text("percent", { chance = 0.001 }), "1%", "percent at least 1")
eq(CatchRate.text("percent", { chance = 0.4449 }), "44%", "percent rounded")
eq(CatchRate.text("percent", { chance = 0.999 }), "99%", "percent 100 only when certain")
eq(CatchRate.text("percent", { chance = 1, certain = true }), "100%", "percent when certain")
eq(CatchRate.text("off", { chance = 0.5 }), nil, "off: nothing")
eq(CatchRate.width("★★★"), 3, "the stars are one cell each")

-- The bag's tags (CatchRate.forMenu): only in a wild battle's Balls pocket.
do
  package.loaded["src.ui.gen2.BattleState"] = {}
  local state = { battle = { wild = true, enemy = {} },
    catchOptions = function() return nil end }
  CatchRate.state = state
  local function bag(id, extra)
    local m = { battle = true, pocket = function() return { id = id } end }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
  end
  check(type(CatchRate.forMenu(bag("BALL"), "percent")) == "function", "the Balls pocket in a wild battle")
  eq(CatchRate.forMenu(bag("BALL"), "off"), nil, "Off: no tag")
  eq(CatchRate.forMenu(bag("ITEM"), "marks"), nil, "another pocket: no tag")
  eq(CatchRate.forMenu(bag("BALL", { tutorial = true }), "marks"), nil, "the catching lesson: no tag")
  -- Before Kurt is home (decision 12 of the info unlocks plan): no tag.
  eq(CatchRate.forMenu(bag("BALL"), "percent", false), nil, "before Kurt: no tag")
  check(type(CatchRate.forMenu(bag("BALL"), "percent", true)) == "function", "after Kurt: the tags")
  local well = function(n) return n == CatchRate.KURT_EVENT end
  eq(CatchRate.opened({}, function() return false end), false, "Kurt's event not set: closed")
  eq(CatchRate.opened({}, well), true, "Kurt's event set: open")
  eq(CatchRate.opened({ gleamingOptions = { info = "all" } }, nil), true, "INFO All: open")
  eq(CatchRate.forMenu(bag("BALL", { battle = false }), "marks"), nil, "outside a battle: no tag")
  CatchRate.state = { battle = { wild = false, enemy = {} } }
  eq(CatchRate.forMenu(bag("BALL"), "marks"), nil, "a trainer battle: no tag")
  CatchRate.state = nil
end

-- The preview does not keep the Heavy Ball's change; a throw does.
do
  local battle = { random = rng(5), turn = 0 }
  local mon = { species = "SNORLAX", hp = 300, maxHp = 300, level = 30 }
  local def = { catchRate = 25, types = { "NORMAL" }, baseStats = { speed = 30 } }
  Balls.cache = { data = function(_, name)
    if name == "pokedex" then return { entries = { SNORLAX = { weight = 4600 } } } end
    return nil
  end }
  package.loaded["src.world.gen2.FieldMoves"] = { isSurfing = function() return false end }
  package.loaded["src.battle.gen2.Battle"] = { BATTLETYPE_FISH = 99 }
  local heavy = Balls.preview(battle, "HEAVY_BALL", mon, def, {})
  local plain = Balls.preview(battle, "POKE_BALL", mon, def, {})
  check(heavy.rate > plain.rate, "the Heavy Ball's preview uses the weight")
  eq(Balls.preview(battle, "POKE_BALL", mon, def, {}).rate, plain.rate, "and changes nothing for the next ball")
  local master = Balls.preview(battle, "MASTER_BALL", mon, def, {})
  eq(master.certain, true, "the Master Ball is certain")
end

print(("catch rate: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
