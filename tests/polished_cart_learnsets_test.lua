-- The learnset audit's foundation (docs/dev/learnset-audit-plan.md, PR 1):
-- the one table of written lists (cart/runtime/Learnsets.lua), the cart's
-- own moves (NewMoves.lua, Wave Crash first), the checks, the batches and
-- the roles (cart/runtime/learnsets/), and with a Polished cache the real
-- data: every written list names moves the game has, every role is a fully
-- evolved Pokemon's, every line is in a batch, and Wave Crash's animation
-- is built.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Learnsets = require("cart.runtime.Learnsets")
local NewMoves = require("cart.runtime.NewMoves")
local Checks = require("cart.runtime.learnsets.Checks")
local Batches = require("cart.runtime.learnsets.Batches")
local Roles = require("cart.runtime.learnsets.Roles")
local EarlyMoves = require("cart.runtime.EarlyMoves")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function rows(list)
  local out = {}
  for i = 1, #list, 2 do out[#out + 1] = { level = list[i], move = list[i + 1] } end
  return out
end
local function text(list)
  local out = {}
  for _, r in ipairs(list) do out[#out + 1] = r.level .. ":" .. r.move end
  return table.concat(out, " ")
end
local function codes(problems)
  local out = {}
  for _, p in ipairs(problems) do out[#out + 1] = p.code end
  return table.concat(out, " ")
end

-- 1. The table: lines into per-stage lists, forms, the cap, a key twice.
eq(Learnsets.MAX_LEVEL, 65, "the cap is 65 for every list")
local built, keys = Learnsets.build({
  T = {
    LINES = { { species = { "A1", "A2" }, rows = { { "EVO", nil, 1 }, { "TACKLE", 1, 1 }, { "EMBER", 10, 12 } } } },
    FORMS = { ["A2/ALT"] = { { 1, "TACKLE" }, { 30, "FLAMETHROWER" } } },
  },
}, { "T" })
eq(text(built.A1), "1:TACKLE 10:EMBER", "the first stage: its own rows")
eq(text(built.A2), "1:EVO 1:TACKLE 12:EMBER", "the second: the evolution move first, its own levels")
eq(text(built["A2/ALT"]), "1:TACKLE 30:FLAMETHROWER", "a form written whole")
eq(#keys, 3, "three keys")
eq(keys[3].form, "ALT", "the form's key")
eq(keys[1].source, "T", "the source")
local ok, err = pcall(Learnsets.build, {
  T = { LINES = { { species = { "A1" }, rows = { { "TACKLE", 1 } } } } },
  U = { LINES = { { species = { "A1" }, rows = { { "TACKLE", 1 } } } } },
}, { "T", "U" })
check(not ok and tostring(err):find("A1 is written twice"), "a learnset written twice stops the build")

-- The real table: the starters, each list sorted and under the cap.
local real = Learnsets.keys()
check(#real >= 19, "the starters' 19 lists are in the table (" .. #real .. ")")
eq(Learnsets.sourceOf("TYPHLOSION"), "Starters", "Typhlosion's list is the starters'")
eq(Learnsets.sourceOf("BELLSPROUT"), "BatchA", "Bellsprout's list is batch A's")
eq(Learnsets.sourceOf("DITTO"), nil, "Ditto keeps the ROM's")
for _, k in ipairs(real) do
  local label = k.species .. (k.form and ("/" .. k.form) or "")
  eq(codes(Checks.hard(Learnsets.listFor(k.species, k.form))), "", label .. ": sorted, nothing above 65")
end

-- Foul Play counts on both sides (it hits with the foe's Attack).
check(Checks.onSide({ id = "FOUL_PLAY", category = "PHYSICAL" }, "special"), "Foul Play serves a special attacker")
check(not Checks.onSide({ id = "CRUNCH", category = "PHYSICAL" }, "special"), "Crunch does not")
eq(Learnsets.sourceOf("PERSIAN", "ALOLAN_FORM"), "BatchB1", "Alolan Persian's list is batch B1's")

-- 2. The cart's own moves.
eq(table.concat(NewMoves.ids(), " "),
  "DISCHARGE DRACO_METEOR DUAL_CHOP FIRE_FANG FOUL_PLAY ICE_FANG LAVA_PLUME LEAF_BLADE LIQUIDATION MIRROR_SHOT MUD_SHOT "
    .. "PHANTOM_FORCE PIXIE_SLAP POISON_FANG PSYCHO_CUT SHADOW_SNEAK SIGNAL_BEAM SNARL SPIRIT_BREAK STRUGGLE_BUG "
    .. "THUNDER_FANG TRIPLE_AXEL VACUUM_WAVE WAVE_CRASH",
  "the moves the cart adds")
local wave = NewMoves.record("WAVE_CRASH")
eq(wave.type .. " " .. wave.category .. " " .. wave.power .. " " .. wave.accuracy .. " " .. wave.pp,
  "WATER PHYSICAL 120 100 10", "Wave Crash: Water, physical, 120, 100%, 10 PP")
eq(wave.effect, "EFFECT_RECOIL_HIT", "with the recoil effect the game has")
for line in wave.description:gmatch("[^\n]+") do check(#line <= 19, "a description line fits (" .. line .. ")") end
-- PR 2's seven, each on an effect the game has (plan, decision 9).
local SEVEN = {
  LIQUIDATION = "WATER PHYSICAL 85 100 EFFECT_DEFENSE_DOWN_HIT 20 0",
  LAVA_PLUME = "FIRE SPECIAL 80 100 EFFECT_BURN_HIT 30 0",
  MUD_SHOT = "GROUND SPECIAL 55 95 EFFECT_SPEED_DOWN_HIT 100 0",
  POISON_FANG = "POISON PHYSICAL 50 100 EFFECT_POISON_HIT 50 0",
  DISCHARGE = "ELECTRIC SPECIAL 80 100 EFFECT_PARALYZE_HIT 30 0",
  LEAF_BLADE = "GRASS PHYSICAL 90 100 EFFECT_NORMAL_HIT 0 0",
  SHADOW_SNEAK = "GHOST PHYSICAL 40 100 EFFECT_PRIORITY_HIT 0 1",
  -- The second wave's PR 1 (docs/dev/new-moves-wave2-plan.md).
  DUAL_CHOP = "DRAGON PHYSICAL 40 90 EFFECT_DOUBLE_HIT 0 0",
  STRUGGLE_BUG = "BUG SPECIAL 50 100 EFFECT_SP_ATK_DOWN_HIT 100 0",
  SIGNAL_BEAM = "BUG SPECIAL 75 100 EFFECT_CONFUSE_HIT 10 0",
  SNARL = "DARK SPECIAL 55 95 EFFECT_SP_ATK_DOWN_HIT 100 0",
  MIRROR_SHOT = "STEEL SPECIAL 65 85 EFFECT_ACCURACY_DOWN_HIT 30 0",
  SPIRIT_BREAK = "FAIRY PHYSICAL 75 100 EFFECT_SP_ATK_DOWN_HIT 100 0",
  PIXIE_SLAP = "FAIRY PHYSICAL 40 100 EFFECT_NORMAL_HIT 0 0",
  PSYCHO_CUT = "PSYCHIC PHYSICAL 70 100 EFFECT_NORMAL_HIT 0 0",
  VACUUM_WAVE = "FIGHTING SPECIAL 40 100 EFFECT_PRIORITY_HIT 0 1",
  -- And its PR 2.
  FIRE_FANG = "FIRE PHYSICAL 65 95 EFFECT_BURN_HIT 10 0",
  ICE_FANG = "ICE PHYSICAL 65 95 EFFECT_FREEZE_HIT 10 0",
  THUNDER_FANG = "ELECTRIC PHYSICAL 65 95 EFFECT_PARALYZE_HIT 10 0",
  DRACO_METEOR = "DRAGON SPECIAL 130 90 EFFECT_NORMAL_HIT 0 0",
  PHANTOM_FORCE = "GHOST PHYSICAL 90 100 EFFECT_FLY 0 0",
  FOUL_PLAY = "DARK PHYSICAL 95 100 EFFECT_NORMAL_HIT 0 0",
  TRIPLE_AXEL = "ICE PHYSICAL 20 90 EFFECT_TRIPLE_KICK 0 0",
}
local Play = require("cart.runtime.battle.anims.Play")
local ALIASES = require("cart.runtime.battle.MoveAnims").ALIASES
for id, want in pairs(SEVEN) do
  local m = NewMoves.record(id)
  eq(("%s %s %d %d %s %d %d"):format(m.type, m.category, m.power, m.accuracy, m.effect, m.effectChance, m.priority),
    want, id .. ": type, side, power, accuracy, effect, chance, priority")
  check(m.name and #m.name <= 12, id .. ": a name that fits (" .. tostring(m.name) .. ")")
  local lines = 0
  for line in m.description:gmatch("[^\n]+") do
    lines = lines + 1
    check(#line <= 18, id .. ": a description line fits (" .. line .. ")")
  end
  eq(lines, 2, id .. ": two description lines")
  check(Play.COMPOSED[id] ~= nil, id .. ": its animation is the cart's")
  check(ALIASES[id] ~= nil, id .. ": a Crystal fallback")
end
eq(require("cart.runtime.battle.Damage").HIGH_CRITICAL.LEAF_BLADE, true, "Leaf Blade: a high critical rate")
eq(require("cart.runtime.battle.Abilities").SLICING_MOVES.LEAF_BLADE, true, "Leaf Blade: a slicing move (Sharpness)")
do
  local Ab = require("cart.runtime.battle.Abilities")
  eq(require("cart.runtime.battle.Damage").HIGH_CRITICAL.PSYCHO_CUT, true, "Psycho Cut: a high critical rate")
  eq(Ab.SLICING_MOVES.PSYCHO_CUT, true, "Psycho Cut: a slicing move (Sharpness)")
  eq(Ab.ABNORMAL_CONTACT.PSYCHO_CUT, true, "Psycho Cut: physical, no contact")
  eq(Ab.SOUND_MOVES.SNARL, true, "Snarl: a sound move (Soundproof)")
  eq(Ab.PUNCHING_MOVES.PIXIE_SLAP, nil, "Pixie Slap is not a punch")
  -- The rules' tables name only moves the cart has.
  local BattleMoves = require("cart.runtime.battle.Moves")
  for id in pairs(BattleMoves.MOVE_FLINCH) do check(NewMoves.MOVES[id] ~= nil, id .. ": a flinch for a move there is") end
  for id in pairs(BattleMoves.SELF_DROP_MOVES) do check(NewMoves.MOVES[id] ~= nil, id .. ": a self drop for a move there is") end
  eq(BattleMoves.MOVE_FLINCH.FIRE_FANG .. BattleMoves.MOVE_FLINCH.ICE_FANG .. BattleMoves.MOVE_FLINCH.THUNDER_FANG,
    "101010", "the three fangs flinch at 10%")
  eq(require("cart.runtime.battle.challenge.Sets").SELF_DROP.DRACO_METEOR, true,
    "the set pickers weigh Draco Meteor's drop")
  eq(NewMoves.CHARGE_LABELS.PHANTOM_FORCE, NewMoves.VANISH_LABEL, "Phantom Force says its own charge line")
end
local table1 = { TACKLE = { type = "NORMAL" } }
eq(#NewMoves.extend(table1), 24, "extend adds all twenty-four")
check(table1.WAVE_CRASH and table1.WAVE_CRASH.id == "WAVE_CRASH", "under its id")
local mine = { WAVE_CRASH = { type = "WATER", power = 1 } }
check(not table.concat(NewMoves.extend(mine), " "):find("WAVE_CRASH"), "a move the table has is left alone")
eq(mine.WAVE_CRASH.power, 1, "untouched")
check(require("cart.runtime.battle.Rules").THIRD_RECOIL.WAVE_CRASH, "Wave Crash takes a third back")
eq(require("cart.runtime.battle.MoveAnims").ALIASES.WAVE_CRASH, "WATERFALL", "its Crystal fallback: Waterfall")
check(require("cart.runtime.battle.anims.Play").COMPOSED.WAVE_CRASH ~= nil, "its animation is the cart's")

-- 3. The checks, on a small move table.
local M = {
  TACKLE = { type = "NORMAL", category = "PHYSICAL", power = 40, accuracy = 100, effect = "EFFECT_NORMAL_HIT" },
  GROWL = { type = "NORMAL", category = "STATUS", power = 0, effect = "EFFECT_ATTACK_DOWN" },
  EMBER = { type = "FIRE", category = "SPECIAL", power = 40, accuracy = 100, effect = "EFFECT_BURN_HIT" },
  FLAME_CHARGE = { type = "FIRE", category = "PHYSICAL", power = 50, accuracy = 100, effect = "EFFECT_SPEED_UP_HIT" },
  LAVA = { type = "FIRE", category = "SPECIAL", power = 80, accuracy = 100, effect = "EFFECT_BURN_HIT" },
  FLAMETHROWER = { type = "FIRE", category = "SPECIAL", power = 90, accuracy = 100, effect = "EFFECT_BURN_HIT" },
  FIRE_BLAST = { type = "FIRE", category = "SPECIAL", power = 110, accuracy = 85, effect = "EFFECT_BURN_HIT" },
  EARTH_POWER = { type = "GROUND", category = "SPECIAL", power = 90, accuracy = 100,
    effect = "EFFECT_SP_DEF_DOWN_HIT" },
  WILL_O_WISP = { type = "FIRE", category = "STATUS", power = 0, effect = "EFFECT_BURN" },
  RECOVER = { type = "NORMAL", category = "STATUS", power = 0, effect = "EFFECT_HEAL" },
  CALM_MIND = { type = "PSYCHIC", category = "STATUS", power = 0, effect = "EFFECT_CALM_MIND" },
}
local good = rows({ 1, "TACKLE", 1, "GROWL", 10, "EMBER", 15, "WILL_O_WISP", 28, "LAVA", 40, "CALM_MIND",
  42, "EARTH_POWER", 50, "FLAMETHROWER", 60, "FIRE_BLAST" })
local special = { "attacker", "special" }
eq(codes(Checks.role(good, special, { "FIRE" }, M)), "", "a special Fire attacker that passes")
eq(codes(Checks.role(good, { "attacker", "physical" }, { "FIRE" }, M)),
  "STAB_EARLY STAB_MID STAB_STRONG COVERAGE", "the same list read as physical fails the side's checks")
eq(codes(Checks.role(good, { "setup", "special", "CALM_MIND" }, { "FIRE" }, M)), "", "Calm Mind by 45")
eq(codes(Checks.role(good, { "setup", "special", "NASTY_PLOT" }, { "FIRE" }, M)), "SETUP", "no Nasty Plot")
eq(codes(Checks.role(good, { "defensive", "special" }, { "FIRE" }, M)), "RECOVERY",
  "a defensive Pokemon needs recovery")
eq(codes(Checks.role(rows({ 1, "TACKLE", 5, "RECOVER", 9, "WILL_O_WISP", 30, "FLAMETHROWER" }),
  { "defensive", "special" }, { "FIRE" }, M)), "", "recovery, a status move and a reliable attack")
eq(codes(Checks.role(rows({ 1, "EMBER", 25, "WILL_O_WISP" }), { "support", "special" }, { "FIRE" }, M)),
  "SUPPORT_EARLY", "a support move after 20")
eq(codes(Checks.role(good, { "fixed", "mixed" }, { "FIRE" }, M)), "", "a fixed Pokemon is not checked")
local curve = rows({ 1, "FIRE_BLAST", 12, "LAVA", 25, "FLAMETHROWER", 40, "FIRE_BLAST", 45, "FIRE_BLAST" })
eq(codes(Checks.curve(curve, M)),
  "CURVE CURVE", "Lava 80 at 12 and Fire Blast at 40 break the curve; level 1 and 45 do not")
eq(codes(Checks.hard(rows({ 1, "TACKLE", 66, "EMBER", 30, "NOPE" }), M)), "CAP SORT MOVE",
  "above 65, out of order, unknown")
eq(codes(Checks.size(good)), "SIZE", "seven rows after level 1 are too few")
eq(table.concat(Checks.lastFour(good, 30), " "), "GROWL EMBER WILL_O_WISP LAVA",
  "the last four at 30 (Tackle drops off)")
eq(table.concat(Checks.lastFour(good, 65), " "), "CALM_MIND EARTH_POWER FLAMETHROWER FIRE_BLAST", "in the rows' order")
local weak = rows({ 1, "TACKLE", 5, "GROWL", 9, "EMBER", 20, "FLAME_CHARGE" })
check(codes(Checks.sets(weak, special, M)):find("SET_WEAK"), "four weak moves at 30 for an attacker")
eq(codes(Checks.stages(rows({ 10, "EMBER", 30, "LAVA" }), rows({ 12, "EMBER", 28, "LAVA" }))), "STAGES",
  "a later stage learning Lava earlier")

-- 4. The batches.
eq(Batches.letter(0) .. Batches.letter(1) .. Batches.letter(2) .. Batches.letter(4) .. Batches.letter(5)
  .. Batches.letter(8) .. Batches.letter(9) .. Batches.letter(10) .. Batches.letter(11) .. Batches.letter(nil),
  "AABBCCDDEE", "the stages into batches")
eq(Batches.stageOf({ id = "ROUTE_29", index = 2 }), 0, "Route 29: no badge")
eq(Batches.stageOf({ id = "ROUTE_1", index = 69 }), Batches.KANTO, "Route 1: Kanto")
eq(Batches.stageOf({ id = "SHAMOUTI_ISLAND", index = 130 }), Batches.ISLANDS, "Shamouti: the islands")
local P = {
  A1 = { index = 1, baseStats = {}, evolutions = { { into = "A2" } } },
  A2 = { index = 2, baseStats = {}, evolutions = { { into = "A3" }, { into = "A4" } } },
  A3 = { index = 3, baseStats = {} }, A4 = { index = 4, baseStats = {} },
  B1 = { index = 5, baseStats = {}, forms = { ALT = { evolutions = { { into = "B2" } } } } },
  B2 = { index = 6, baseStats = {} },
}
local lines = Batches.lines(P)
eq(#lines, 2, "two lines")
eq(table.concat(lines[1].species, " "), "A1 A2 A3 A4", "the first line, branches included")
eq(lines[1].parent.A4, "A2", "a branch's parent")
eq(table.concat(lines[2].species, " "), "B1 B2", "a form's evolution joins its line")
local seen = Batches.firstSeen({
  grass = { R29 = { map = "R29", slots = { DAY = { { species = "A2", level = 3 } } } } },
  water = { R1 = { map = "R1", slots = { { species = "B1", level = 3 } } } },
}, { R29 = { landmark = 2 }, R1 = { landmark = 2 } }, { landmarks = { ROUTE_29 = { id = "ROUTE_29", index = 2 } } })
eq(seen.A2.stage, 0, "grass on Route 29: no badge")
eq(seen.B1.stage, Batches.NEEDS.water, "water needs Surf")
local assigned = Batches.assign(lines, seen)
eq(assigned[1].batch .. assigned[2].batch, "AB", "each line in the batch of its earliest species")

-- 5. The roles' shape.
local ROLES = { attacker = true, defensive = true, support = true, setup = true, fixed = true }
local SIDES = { physical = true, special = true, mixed = true }
local nRoles = 0
for k, info in pairs(Roles) do
  nRoles = nRoles + 1
  check(ROLES[info[1]] and SIDES[info[2]], k .. ": a known role and side")
  if info[1] == "setup" then check(type(info[3]) == "string", k .. ": names its set-up move") end
end
check(nRoles >= 170, "a role for each fully evolved Pokemon (" .. nRoles .. ")")

-- 6. With a Polished cache.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local dir
if root then
  for _, d in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(d .. "/moves.lua", "r")
    if f then f:close() dir = d break end
  end
end
if dir then
  local moves, pokemon = dofile(dir .. "/moves.lua"), dofile(dir .. "/pokemon.lua")
  check(moves.WAVE_CRASH == nil, "the ROM has no Wave Crash")
  NewMoves.extend(moves)
  for _, k in ipairs(real) do
    local label = k.species .. (k.form and ("/" .. k.form) or "")
    eq(codes(Checks.hard(Learnsets.listFor(k.species, k.form), moves)), "", label .. ": every move is in the game")
  end
  -- Every role is a fully evolved Pokemon's (or its form's), and every one has a role.
  for k in pairs(Roles) do
    local species, form = k:match("^(.-)/(.+)$")
    species = species or k
    local mon = pokemon[species]
    check(mon and #(mon.evolutions or {}) == 0, k .. ": a fully evolved Pokemon")
    if form then check(mon and mon.forms and mon.forms[form], k .. ": a form the game has") end
  end
  for id, mon in pairs(pokemon) do
    if type(mon) == "table" and mon.baseStats and id ~= "EGG" and #(mon.evolutions or {}) == 0 then
      check(Roles[id] ~= nil, id .. ": has a role")
    end
  end
  -- The batches cover every line.
  local function load(name) return dofile(dir .. "/" .. name .. ".lua") end
  local seenAll = Batches.firstSeen(load("encounters"), load("maps"), load("landmarks"))
  local all = Batches.assign(Batches.lines(pokemon), seenAll)
  local count, inLines = {}, 0
  for _, line in ipairs(all) do
    count[line.batch] = (count[line.batch] or 0) + 1
    inLines = inLines + #line.species
  end
  local species = 0
  for id, mon in pairs(pokemon) do
    if type(mon) == "table" and mon.baseStats and id ~= "EGG" then species = species + 1 end
  end
  eq(inLines, species, "every species is in one line")
  print(("learnsets: batches A %d, B %d, C %d, D %d, E %d"):format(count.A or 0, count.B or 0, count.C or 0,
    count.D or 0, count.E or 0))
  check((count.A or 0) > 0 and (count.B or 0) > 0 and (count.E or 0) > 0, "lines in the batches")
  for _, l in ipairs(all) do
    if l.root == "CYNDAQUIL" or l.root == "MEWTWO" then eq(l.batch, "E", l.root .. ": batch E") end
    if l.root == "PIDGEY" then eq(l.batch, "A", "Pidgey: batch A") end
  end
  -- The GLEAMING list of a written species is ours; of another, the early rule's.
  local typh = EarlyMoves.gleamingRows(pokemon.TYPHLOSION.levelMoves, moves, "TYPHLOSION")
  eq(text(typh), text(Learnsets.listFor("TYPHLOSION")), "Typhlosion: the written list")
  -- Wave Crash's animation, built from Polished's pieces.
  local f = io.open(dir .. "/polished_battle_anims.lua", "r")
  if f then
    f:close()
    local Play2 = require("cart.runtime.battle.anims.Play")
    local data = dofile(dir .. "/polished_battle_anims.lua")
    local map = Play2.moveScripts(data)
    eq(map.WAVE_CRASH, Play2.composedKey("WAVE_CRASH"), "Wave Crash plays the cart's script")
    local script = data.scripts[Play2.composedKey("WAVE_CRASH")]
    check(script and #script > 20 and script[#script][1] == "ret", "a whole script, ending in ret")
    -- And the seven of PR 2: each one built (a name the dataset lacks
    -- would leave it out) and played from the cart's script.  That they
    -- play to the end in the game is the driver's (drivers/newmoves.lua).
    for id in pairs(SEVEN) do
      eq(map[id], Play2.composedKey(id), id .. " plays the cart's script")
      local rows2 = data.scripts[Play2.composedKey(id)]
      check(rows2 and #rows2 > 10 and rows2[#rows2][1] == "ret", id .. ": a whole script, ending in ret")
      check(data.scripts[Play2.composedKey3d(id)] ~= nil, id .. ": a 3D version")
    end
  end
else
  print("No POKEPORT_POLISHED_CACHE: the real data was not checked")
end

print(("learnsets: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
