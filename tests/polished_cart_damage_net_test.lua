-- A differential net for the two damage formulas (Damage.calc and
-- Rules.damage), written before they were split: thousands of inputs drawn
-- from a fixed generator, every output written as a line, the lines hashed
-- in blocks of 500 and compared with tests/golden/damage_net.txt.  A change
-- of one point in one hit changes its block's hash.
--
--   luajit tests/polished_cart_damage_net_test.lua            check
--   luajit tests/polished_cart_damage_net_test.lua --update   write the golden
--   luajit tests/polished_cart_damage_net_test.lua --print N  print block N's lines
--
-- Damage.calc is called directly.  Rules.damage is called on a stand-in
-- battle with Abilities, HeldItems and Moves replaced by stand-ins that
-- hand back drawn results, and Damage.calc replaced by a spy: the line is
-- the table Rules.damage builds for the formula, which is what it does.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Damage = require("cart.runtime.battle.Damage")
local Rules = require("cart.runtime.battle.Rules")
local Abilities = require("cart.runtime.battle.Abilities")
local HeldItems = require("cart.runtime.battle.HeldItems")
local Moves = require("cart.runtime.battle.Moves")

local GOLDEN = "tests/golden/damage_net.txt"
local BLOCK = 500
local CALC_CASES, RULES_CASES = 20000, 10000

local mode, printBlock = "check", nil
if arg[1] == "--update" then mode = "update" end
if arg[1] == "--print" then mode, printBlock = "print", arg[2] end

-- A fixed generator (a 31-bit LCG), not math.random: the same numbers on
-- every machine and every run.
local function generator(seed)
  local s = seed
  local g = {}
  function g.int(lo, hi)
    s = (s * 1103515245 + 12345) % 2147483648
    return lo + math.floor(s / 65536) % (hi - lo + 1)
  end
  function g.chance(n) return g.int(1, n) == 1 end
  -- v, or nil one time in n (v is drawn either way).
  function g.maybe(n, v) if g.chance(n) then return nil end return v end
  function g.pick(t) return t[g.int(1, #t)] end
  return g
end

-- A value as text, keys sorted, functions as "fn".
local function show(v)
  local t = type(v)
  if t == "table" then
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. show(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
  elseif t == "function" then return "fn"
  elseif t == "number" and v == math.floor(v) then return string.format("%d", v)
  end
  return tostring(v)
end

local function hash(h, line)
  for i = 1, #line do h = (h * 31 + line:byte(i)) % 4294967296 end
  return (h * 31 + 10) % 4294967296
end

local TYPES = { "NORMAL", "FIRE", "WATER", "GRASS", "ROCK", "GROUND", "ICE", "GHOST", "BUG", "STEEL" }
local MATCHUPS = {
  { attacker = "FIRE", defender = "GRASS", multiplier = 20 },
  { attacker = "FIRE", defender = "BUG", multiplier = 20 },
  { attacker = "FIRE", defender = "ICE", multiplier = 20 },
  { attacker = "FIRE", defender = "STEEL", multiplier = 20 },
  { attacker = "FIRE", defender = "WATER", multiplier = 5 },
  { attacker = "FIRE", defender = "ROCK", multiplier = 5 },
  { attacker = "WATER", defender = "FIRE", multiplier = 20 },
  { attacker = "WATER", defender = "GROUND", multiplier = 20 },
  { attacker = "WATER", defender = "GRASS", multiplier = 5 },
  { attacker = "GRASS", defender = "WATER", multiplier = 20 },
  { attacker = "GRASS", defender = "FIRE", multiplier = 5 },
  { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
  { attacker = "NORMAL", defender = "ROCK", multiplier = 5 },
  { attacker = "ROCK", defender = "ICE", multiplier = 20 },
  { attacker = "GROUND", defender = "STEEL", multiplier = 20 },
}

local function mods(g, n)
  if not g.chance(n) then return nil end
  local list = {}
  for i = 1, g.int(1, 2) do list[i] = { g.pick({ 1, 2, 3, 5, 6, 9 }), g.pick({ 1, 2, 4, 5, 10 }) } end
  return list
end

local function types(g)
  local a = g.pick(TYPES)
  if g.chance(2) then return { a } end
  return { a, g.pick(TYPES) }
end

-- ------------------------------------------------------------ Damage.calc
local function calcCase(g)
  local rolls = generator(g.int(1, 1000000))
  local o = {
    level = g.maybe(20, g.int(1, 100)),
    power = g.chance(25) and 0 or g.int(10, 250),
    category = g.pick({ "physical", "special" }),
    attack = g.maybe(30, g.int(1, g.chance(4) and 999 or 300)),
    defense = g.maybe(30, g.int(1, g.chance(4) and 999 or 300)),
    attackStage = g.maybe(3, g.int(-6, 6)),
    defenseStage = g.maybe(3, g.int(-6, 6)),
    ignoreAttackStage = g.chance(8), ignoreDefenseStage = g.chance(8),
    critical = g.chance(4), sniper = g.chance(6), burned = g.chance(5),
    defenseBoosts = g.maybe(2, g.int(0, 2)),
    screen = g.chance(6), attackDoubled = g.chance(8),
    mods = mods(g, 4), afterBurn = mods(g, 8), itemMods = mods(g, 4),
    afterMatchup = mods(g, 6), afterStab = mods(g, 6), afterVariation = mods(g, 8),
    moveType = g.pick(TYPES), attackerTypes = types(g), defenderTypes = types(g),
    matchups = g.maybe(10, MATCHUPS),
    skipStab = g.chance(15), adaptability = g.chance(6),
    weather = g.pick({ false, false, "sun", "rain", "hail", "sandstorm" }) or nil,
    expertBelt = g.chance(6), noVariation = g.chance(6),
    finalMultiplier = g.pick({ false, false, 1, 2, 1.5, 4 }) or nil,
    random = function(n) return rolls.int(0, n - 1) end,
  }
  local damage, info = Damage.calc(o)
  return show(damage) .. " " .. show(info)
end

-- ------------------------------------------------------------ Rules.damage
local real = { weather = Abilities.weather, abilities = Abilities.damage, items = HeldItems.damage,
  moves = Moves.damageMods, calc = Damage.calc }
local current = {}
local captured
local function standIns()
Abilities.weather = function() return current.weather end
Abilities.damage = function(_, _, _, _, _, power, matchupOf)
  local ab = current.ab
  ab.seenPower = power
  ab.seenByte = matchupOf(current.abType, current.abMatchups)
  return ab
end
HeldItems.damage = function(_, _, _, _, _, moveType, boostType)
  current.items.seenType = moveType
  current.items.boostTypeIsRules = boostType == Rules.boostType
  return current.items
end
Moves.damageMods = function() return current.extra end
Damage.calc = function(o)
  captured = o
  return 7, { spied = true }
end
end

local SPECIES = { "PIKACHU", "CUBONE", "MAROWAK", "DITTO", "CHANSEY", "EEVEE" }
local ITEMS = { false, "THICK_CLUB", "LIGHT_BALL", "LEEK", "LEFTOVERS" }

local function drawMon(g)
  return {
    species = g.pick(SPECIES), item = g.pick(ITEMS) or nil, level = g.maybe(20, g.int(1, 100)),
    status = g.pick({ false, false, "burn", "paralyze" }) or nil,
    stats = g.maybe(15, { attack = g.int(1, 400), defense = g.int(1, 400),
      specialAttack = g.int(1, 400), specialDefense = g.int(1, 400) }),
    types = types(g),
    vol = { minimized = g.chance(5), preTransform = g.chance(6) and { species = g.pick(SPECIES) } or nil },
    held = g.pick({ false, "HELD_METAL_POWDER", "HELD_TYPE_BOOST" }) or nil,
    screens = { [true] = g.chance(5), [false] = g.chance(5) },
  }
end

local function drawStages(g)
  if g.chance(4) then return nil end
  return { attack = g.int(-6, 6), defense = g.int(-6, 6), specialAttack = g.int(-6, 6), specialDefense = g.int(-6, 6) }
end

-- What the stand-ins hand back for this case.
local function drawStandIns(g)
  current.weather = g.pick({ false, false, "hail", "sandstorm", "sun", "rain" }) or nil
  current.ab = {
    ignoreAttackStage = g.chance(8) or nil, ignoreDefenseStage = g.chance(8) or nil,
    guts = g.chance(6) or nil, sniper = g.chance(8) or nil, adaptability = g.chance(8) or nil,
    mods = mods(g, 4), afterBurn = mods(g, 8), afterMatchup = mods(g, 6),
    moveType = g.chance(4) and g.pick(TYPES) or nil, matchups = g.chance(6) and MATCHUPS or nil,
  }
  current.abType = g.pick(TYPES)
  current.abMatchups = g.chance(2) and MATCHUPS or nil
  current.items = { boosts = g.int(0, 1), itemMods = mods(g, 4), expertBelt = g.chance(6) or nil }
  current.extra = { power = g.chance(6) and g.int(1, 150) or nil, afterStab = mods(g, 6), afterVariation = mods(g, 8) }
end

local function drawOpts(g)
  if g.chance(8) then return nil end
  return {
    critical = g.chance(4) or nil, power = g.chance(8) and g.int(1, 150) or nil,
    finalMultiplier = g.pick({ false, 2, 1.5 }) or nil, damageMultiplier = g.pick({ false, false, 2 }) or nil,
    rageMultiplier = g.pick({ false, false, 3 }) or nil, matchups = g.chance(3) and MATCHUPS or nil,
    skipStab = g.chance(10) or nil, noVariation = g.chance(10) or nil,
  }
end

local function battleCase(g)
  local user, target = drawMon(g), drawMon(g)
  local stagesOf = {}
  stagesOf.player, stagesOf.enemy = drawStages(g), drawStages(g)
  local battle = {
    player = user, enemy = target, stages = stagesOf,
    sideOf = function(_, m) return m == user and "player" or "enemy" end,
    battlerTypes = function(_, m) return m.types end,
    volatile = function(_, m) return m.vol end,
    heldEffect = function(_, m) return m.held end,
    screenActive = function(_, m, physical) return m.screens[physical == true] end,
    roller = function() return function() return 0 end end,
  }
  local moveId = g.pick({ "TACKLE", "BODY_SLAM", "PSYSTRIKE", "FLAMETHROWER", "PRESENT", "SURF", "NEWMOVE" })
  local def = {
    id = g.maybe(5, moveId),
    effect = g.pick({ false, false, "EFFECT_PSYSTRIKE", "EFFECT_PRESENT", "EFFECT_STOMP" }) or nil,
    power = g.maybe(10, g.int(10, 200)), type = g.pick(TYPES),
  }
  Rules.state.categories = { TACKLE = "physical", BODY_SLAM = "physical", PSYSTRIKE = "special",
    FLAMETHROWER = "special", PRESENT = "physical", SURF = "special" }
  drawStandIns(g)
  local opts = drawOpts(g)
  local c = { battle = (not g.chance(30)) and battle or nil, user = user, target = target, move = def,
    moveId = g.chance(3) and moveId or nil, opts = opts }
  captured = nil
  local before = Rules.state.stats.damage
  local damage, info = Rules.damage(c)
  return table.concat({ show(damage), show(info), show(captured), show(Rules.state.stats.damage - before),
    show(current.ab), show(current.items) }, " ")
end

-- ------------------------------------------------------------ the run
local blocks = {}
local function run(name, count, seed, case)
  local g = generator(seed)
  local h, n = 0, 0
  for i = 1, count do
    local line = case(g)
    local id = ("%s %d"):format(name, math.floor((i - 1) / BLOCK) + 1)
    if mode == "print" and id == printBlock then print(i, line) end
    h = hash(h, line)
    n = n + 1
    if n == BLOCK or i == count then
      blocks[#blocks + 1] = ("%s %08x"):format(id, h)
      h, n = 0, 0
    end
  end
end
run("calc", CALC_CASES, 1, calcCase)
standIns()
run("rules", RULES_CASES, 2, battleCase)

Abilities.weather, Abilities.damage, HeldItems.damage = real.weather, real.abilities, real.items
Moves.damageMods, Damage.calc = real.moves, real.calc

if mode == "print" then return end
if mode == "update" then
  local f = assert(io.open(GOLDEN, "w"))
  f:write("# tests/polished_cart_damage_net_test.lua --update: one hash per block of " .. BLOCK .. " cases\n")
  f:write(table.concat(blocks, "\n"), "\n")
  f:close()
  print(("damage net: golden written, %d blocks"):format(#blocks))
  return
end

local want = {}
for line in io.lines(GOLDEN) do
  if not line:match("^#") then want[#want + 1] = line end
end
local bad = 0
for i = 1, math.max(#want, #blocks) do
  if want[i] ~= blocks[i] then
    bad = bad + 1
    print(("FAIL: block %s, want %s"):format(tostring(blocks[i]), tostring(want[i])))
  end
end
print(("damage net: %d cases, %d blocks, %d differ"):format(CALC_CASES + RULES_CASES, #blocks, bad))
if bad > 0 then os.exit(1) end
