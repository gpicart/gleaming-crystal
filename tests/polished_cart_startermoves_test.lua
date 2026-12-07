-- MOVESETS GLEAMING's starter lists (cart/runtime/learnsets/Starters.lua,
-- read through cart/runtime/Learnsets.lua,
-- docs/dev/starter-movesets-plan.md): the 19 lists as data, the swap on the
-- game's species and forms, and with a Polished cache every move named is
-- one the game has.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Learnsets = require("cart.runtime.Learnsets")
local EarlyMoves = require("cart.runtime.EarlyMoves")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function levelOf(rows, move, from)
  for i = from or 1, #(rows or {}) do
    if rows[i].move == move then return rows[i].level, i end
  end
  return nil
end
local function has(rows, move) return levelOf(rows, move) ~= nil end

-- 1. Nineteen learnsets: the six lines' three stages and Hisuian Typhlosion.
local keys = {}
for _, k in ipairs(Learnsets.keys()) do
  if k.source == "Starters" then keys[#keys + 1] = k end
end
eq(#keys, 19, "19 learnsets")
local names = {}
for _, k in ipairs(keys) do names[#names + 1] = k.species .. (k.form and ("/" .. k.form) or "") end
eq(table.concat(names, " "),
  "CYNDAQUIL QUILAVA TYPHLOSION TOTODILE CROCONAW FERALIGATR BULBASAUR IVYSAUR VENUSAUR "
    .. "CHARMANDER CHARMELEON CHARIZARD SQUIRTLE WARTORTLE BLASTOISE CHIKORITA BAYLEEF MEGANIUM "
    .. "TYPHLOSION/HISUIAN_FORM", "the 19, in order")
check(Learnsets.replaces("TYPHLOSION", "HISUIAN_FORM"), "Hisuian Typhlosion has its own list")
check(not Learnsets.replaces("DITTO"), "a species outside the lines has none")
check(not Learnsets.replaces("TYPHLOSION", "ALOLAN_FORM"), "nor a form that is not written")
eq(Learnsets.listFor("DITTO"), nil, "listFor: nil outside the lines")

-- 2. Each list: sorted, nothing above 60, a few rows, no move twice at the
-- same level, and a new copy on each call.
for _, k in ipairs(keys) do
  local label = k.species .. (k.form and ("/" .. k.form) or "")
  local rows = Learnsets.listFor(k.species, k.form)
  check(rows and #rows >= 12, label .. ": a full list")
  local sorted, top, dup = true, 0, false
  local seen = {}
  for i, r in ipairs(rows) do
    if i > 1 and r.level < rows[i - 1].level then sorted = false end
    if r.level > top then top = r.level end
    local key = r.level .. ":" .. r.move
    if seen[key] then dup = true end
    seen[key] = true
  end
  check(sorted, label .. ": sorted by level")
  check(top <= 60, label .. ": no row above 60 (" .. top .. ")")
  check(not dup, label .. ": no move twice at one level")
  check(rows ~= Learnsets.listFor(k.species, k.form), label .. ": a new copy each call")
end
eq(Learnsets.MAX_LEVEL, 65, "the cap for every list is 65; the starters' lists stay at 60 for now")

-- 3. The plan's rows.
local typh = Learnsets.listFor("TYPHLOSION")
eq(typh[1].level .. ":" .. typh[1].move, "1:FLAMETHROWER", "Typhlosion's evolution move: Flamethrower")
eq(levelOf(typh, "FLAMETHROWER", 2), 35, "Typhlosion: Flamethrower at 35")
eq(levelOf(Learnsets.listFor("QUILAVA"), "FLAMETHROWER"), 35, "Quilava: Flamethrower at 35")
eq(levelOf(Learnsets.listFor("CYNDAQUIL"), "FLAMETHROWER"), 33, "Cyndaquil: Flamethrower at 33")
eq(levelOf(typh, "FIRE_BLAST"), 60, "Typhlosion: Fire Blast at 60")
eq(levelOf(Learnsets.listFor("QUILAVA"), "LAVA_PLUME"), 28, "Quilava: Lava Plume at 28")
eq(levelOf(Learnsets.listFor("CHARMELEON"), "FLARE_BLITZ"), 56, "Charmeleon: Flare Blitz at 56, before Charizard's 57")
for _, out in ipairs({ "DIG", "ROLLOUT", "DOUBLE_EDGE", "EARTHQUAKE", "FLARE_BLITZ", "FIRE_PUNCH",
    "DEFENSE_CURL", "REVERSAL" }) do
  check(not has(typh, out), "Typhlosion: no " .. out)
end
local hisui = Learnsets.listFor("TYPHLOSION", "HISUIAN_FORM")
eq(hisui[1].move .. " " .. hisui[2].move, "SHADOW_CLAW ASTONISH", "Hisuian Typhlosion keeps Shadow Claw and Astonish")
eq(levelOf(hisui, "LAVA_PLUME"), 28, "Hisuian Typhlosion: Lava Plume at 28 (the closing PR)")
eq(levelOf(hisui, "HEX"), 31, "Hisuian Typhlosion: Hex at 31")
eq(levelOf(hisui, "DARK_PULSE"), 54, "and Dark Pulse at 54")
check(not has(hisui, "ROLLOUT") and not has(hisui, "FLARE_BLITZ"), "and no Rollout or Flare Blitz")

local fera = Learnsets.listFor("FERALIGATR")
eq(levelOf(fera, "LIQUIDATION"), 32, "Feraligatr: Liquidation at 32 (the closing PR, in place of Waterfall)")
eq(levelOf(fera, "DRAGON_DANCE"), 50, "Feraligatr: Dragon Dance at 50")
eq(levelOf(fera, "WAVE_CRASH"), 54, "Feraligatr: Wave Crash at 54 (in place of Aqua Tail)")
eq(levelOf(fera, "CLOSE_COMBAT"), 60, "Feraligatr: Close Combat at 60")
eq(levelOf(Learnsets.listFor("CROCONAW"), "LIQUIDATION"), 30, "Croconaw: Liquidation at 30")
eq(levelOf(Learnsets.listFor("TOTODILE"), "AQUA_JET"), 8, "Totodile: Aqua Jet at 8")
check(not has(fera, "HYDRO_PUMP") and not has(fera, "RAGE") and not has(fera, "SCREECH"),
  "Feraligatr: no Hydro Pump, Rage, Screech")

local venu = Learnsets.listFor("VENUSAUR")
eq(levelOf(venu, "GIGA_DRAIN"), 31, "Venusaur: Giga Drain at 31")
eq(levelOf(venu, "SOLAR_BEAM"), 60, "Venusaur: Solar Beam at 60")
check(not has(venu, "SEED_BOMB") and not has(venu, "TAKE_DOWN"), "Venusaur: no Seed Bomb or Take Down")
check(not has(Learnsets.listFor("IVYSAUR"), "SOLAR_BEAM"), "Ivysaur: no Solar Beam")

local zard = Learnsets.listFor("CHARIZARD")
eq(levelOf(zard, "DRAGON_PULSE"), 51, "Charizard: Dragon Pulse at 51")
eq(levelOf(zard, "HURRICANE"), 60, "Charizard: Hurricane at 60")
eq(levelOf(Learnsets.listFor("CHARMELEON"), "DRAGONBREATH"), 28, "Charmeleon: DragonBreath at 28")
eq(levelOf(Learnsets.listFor("BLASTOISE"), "IRON_HEAD"), 60, "Blastoise: Iron Head at 60")
eq(levelOf(Learnsets.listFor("BLASTOISE"), "DARK_PULSE"), 39, "Blastoise: Dark Pulse at 39")
eq(levelOf(Learnsets.listFor("MEGANIUM"), "MOONBLAST"), 60, "Meganium: Moonblast at 60")
check(not has(Learnsets.listFor("MEGANIUM"), "OUTRAGE"), "Meganium: no Outrage")

-- 4. A move the ROM's table lacks is left out and heard.
do
  local missing = {}
  local rows = Learnsets.listFor("TOTODILE", nil, { SCRATCH = {}, LEER = {} },
    function(m) missing[#missing + 1] = m end)
  eq(#rows, 2, "only the moves the table has")
  check(#missing > 0 and missing[1] == "WATER_GUN", "the first missing move is heard: " .. tostring(missing[1]))
end

-- 5. The swap on the game's data: GLEAMING gives the starter list,
-- POLISHED the ROM's own table.
local MOVES = setmetatable({}, { __index = function(_, id)
  -- Every move exists.
  if id == "FLAME_CHARGE" then return { type = "FIRE", power = 50, effect = "EFFECT_SPEED_UP_HIT" } end
  if id == "EMBER" then return { type = "FIRE", power = 40, effect = "EFFECT_BURN_HIT" } end
  return { type = "NORMAL", power = 0, effect = "EFFECT_X" }
end })
EarlyMoves.state.moves = MOVES
EarlyMoves.state.starters = {}
local romChar = { { level = 1, move = "SCRATCH" }, { level = 7, move = "EMBER" },
  { level = 28, move = "FLAME_CHARGE" } }
local romTyph = { { level = 1, move = "FIRE_PUNCH" }, { level = 35, move = "DIG" } }
local romBell = { { level = 1, move = "EMBER" }, { level = 28, move = "FLAME_CHARGE" } }
local data = { pokemon = {
  CHARMANDER = { levelMoves = romChar },
  TYPHLOSION = { levelMoves = romTyph },
  DITTO = { levelMoves = romBell },
} }
EarlyMoves.sync(data, "gleaming")
eq(levelOf(data.pokemon.CHARMANDER.levelMoves, "FLAME_CHARGE"), 28,
  "GLEAMING: Charmander's list as written, Flame Charge at 28")
eq(levelOf(data.pokemon.CHARMANDER.levelMoves, "DRAGONBREATH"), 25, "and DragonBreath at 25")
eq(levelOf(data.pokemon.TYPHLOSION.levelMoves, "FLAMETHROWER", 2), 35, "GLEAMING: Typhlosion's Flamethrower at 35")
check(not has(data.pokemon.TYPHLOSION.levelMoves, "DIG"), "and no Dig")
eq(levelOf(data.pokemon.DITTO.levelMoves, "FLAME_CHARGE"), 28, "a species outside the lines: the ROM's rows")
local first = data.pokemon.TYPHLOSION.levelMoves
EarlyMoves.sync(data, "gleaming")
check(data.pokemon.TYPHLOSION.levelMoves == first, "GLEAMING twice: the list is built once")
EarlyMoves.sync(data, "polished")
check(data.pokemon.CHARMANDER.levelMoves == romChar, "POLISHED: Charmander's ROM table")
check(data.pokemon.TYPHLOSION.levelMoves == romTyph, "POLISHED: Typhlosion's ROM table")

-- A form record (Forms.def) built after a GLEAMING sync, then synced.
EarlyMoves.sync(data, "gleaming")
local formDef = setmetatable({}, { __index = data.pokemon.TYPHLOSION })
local formRom = { { level = 1, move = "SHADOW_CLAW" }, { level = 61, move = "ROLLOUT" } }
formDef.levelMoves = EarlyMoves.track(formDef, formRom, "TYPHLOSION", "HISUIAN_FORM")
eq(levelOf(formDef.levelMoves, "HEX"), 31, "a Hisuian Typhlosion built under GLEAMING: Hex at 31")
check(not has(formDef.levelMoves, "ROLLOUT"), "and no Rollout")
EarlyMoves.sync(data, "polished", { TYPHLOSION = { HISUIAN_FORM = formDef } })
check(formDef.levelMoves == formRom, "POLISHED: the form's ROM rows")
EarlyMoves.sync(data, "gleaming", { TYPHLOSION = { HISUIAN_FORM = formDef } })
eq(levelOf(formDef.levelMoves, "DARK_PULSE"), 54, "GLEAMING again: the form's list")

-- gleamingRows, for the tools.
eq(levelOf(EarlyMoves.gleamingRows(romChar, MOVES, "CHARMANDER"), "FLAME_CHARGE"), 28, "gleamingRows: the starter list")
eq(levelOf(EarlyMoves.gleamingRows(romBell, MOVES, "DITTO"), "FLAME_CHARGE"), 28,
  "gleamingRows: the ROM's rows otherwise")

-- 6. A new game reads GLEAMING.
eq(Options.get({}, "movesets"), "gleaming", "MOVESETS: GLEAMING by default")
eq(Options.BY_KEY.movesets.values[1], "gleaming", "GLEAMING first on the row")

-- 7. With a Polished cache: every move named is one the game has, and the
-- ROM's starter learnsets are where the plan read them.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
if not root then
  local home = os.getenv("HOME") or ""
  local guess = home .. "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/polished-v32"
  local f = io.open(guess .. "/data/generated/moves.lua", "r")
  if f then f:close() root = guess end
end
local dir
if root then
  for _, d in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(d .. "/moves.lua", "r")
    if f then f:close() dir = d break end
  end
end
if dir then
  local moves, pokemon = dofile(dir .. "/moves.lua"), dofile(dir .. "/pokemon.lua")
  require("cart.runtime.NewMoves").extend(moves) -- the cart's own moves, as in the game
  for _, k in ipairs(keys) do
    local label = k.species .. (k.form and ("/" .. k.form) or "")
    local missing = {}
    local rows = Learnsets.listFor(k.species, k.form, moves, function(m) missing[#missing + 1] = m end)
    eq(table.concat(missing, ","), "", label .. ": every move is in the game")
    check(#rows == #Learnsets.listFor(k.species, k.form), label .. ": nothing left out")
    local mon = pokemon[k.species]
    local rec = k.form and mon and mon.forms and mon.forms[k.form] or mon
    check(rec and rec.levelMoves, label .. ": the cache has its ROM learnset")
  end
  eq(levelOf(pokemon.TYPHLOSION.levelMoves, "FLAMETHROWER"), 48, "the ROM's Typhlosion: Flamethrower at 48")
  eq(levelOf(pokemon.FERALIGATR.levelMoves, "AQUA_TAIL"), 73, "the ROM's Feraligatr: Aqua Tail at 73")
else
  print("No POKEPORT_POLISHED_CACHE: the move names were not checked against 3.2.3")
end

print(("startermoves: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
