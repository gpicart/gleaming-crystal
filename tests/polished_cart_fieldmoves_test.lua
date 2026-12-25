-- Phase 8, PR 2: Polished's field moves (cart/runtime/FieldMoveRules.lua):
-- CheckPartyMove with a TM or HM in the bag, the party menu's rows, the
-- steps (measured on the ROM in PyBoy: 16, 8, 4 and 8) and the lines.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local R = dofile("cart/runtime/FieldMoveRules.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function mv(id) return { id = id } end
local species = {
  TYPHLOSION = { tmhm = { "CUT", "STRENGTH", "ROCK_SMASH", "FLASH" } },
  FERALIGATR = { tmhm = { "CUT", "SURF", "STRENGTH", "WHIRLPOOL", "WATERFALL", "ROCK_SMASH" } },
  PIDGEOT = { tmhm = { "FLY" } },
}
local canLearn = R.learner(species)
local bag = {}
local function has(item) return bag[item] == true end

local lead = { species = "TYPHLOSION", moves = { mv("FLAMETHROWER") } }
local gator = { species = "FERALIGATR", moves = { mv("CRUNCH") } }
local egg = { species = "FERALIGATR", egg = true, moves = { mv("SURF") } }
local party = { lead, egg, gator }

-- CheckPartyMove: a mon that knows the move first, then a learner with the
-- machine in the bag; never an egg.
eq(R.partyMove(party, "SURF", has, canLearn), nil, "no Surf without the HM (the egg knows it)")
bag.HM_SURF = true
local mon, slot = R.partyMove(party, "SURF", has, canLearn)
eq(mon, gator, "HM Surf in the bag: the Feraligatr can learn it")
eq(slot, 3, "in slot 3")
eq(R.partyMove(party, "STRENGTH", has, canLearn), nil, "no Strength without the HM")
bag.HM_STRENGTH = true
eq(R.partyMove(party, "STRENGTH", has, canLearn), lead, "the first learner goes")
local knower = { species = "PIDGEOT", moves = { mv("STRENGTH") } }
eq(R.partyMove({ lead, knower }, "STRENGTH", has, canLearn), knower, "one that knows it goes before a learner")
eq(R.partyMove(party, "HEADBUTT", function() return true end, canLearn), nil, "Headbutt has no machine")
bag.TM_ROCK_SMASH = true
eq(R.partyMove(party, "ROCK_SMASH", has, canLearn), lead, "TM Rock Smash")
eq(R.MACHINE.FLASH, "TM_FLASH", "Flash is a TM")

-- FREE HMS: after CheckPartyMove finds nobody, the first non-egg mon,
-- when the option is on and the machine is in the bag.
do
  local magikarp = { species = "MAGIKARP", moves = { mv("SPLASH") } }
  local free = { magikarp }
  local cbag = { HM_CUT = true, HM_FLY = true, TM_FLASH = true }
  local function chas(item) return cbag[item] == true end
  eq(R.partyMove(free, "CUT", chas, canLearn), nil, "a Magikarp cannot learn Cut")
  eq(R.freeUser(free, "CUT", chas, false), nil, "FREE HMS off: nobody cuts")
  local user, at = R.freeUser(free, "CUT", chas, true)
  eq(user, magikarp, "FREE HMS on: the lead cuts")
  eq(at, 1, "from slot 1")
  eq(R.freeUser(free, "FLASH", chas, true), magikarp, "Flash with the TM alone")
  eq(R.freeUser(free, "SURF", chas, true), nil, "no HM Surf in the bag: nobody")
  eq(R.freeUser(free, "HEADBUTT", function() return true end, true), nil, "Headbutt never")
  eq(R.freeUser(free, "DIG", function() return true end, true), nil, "nor Dig")
  local hatchling = { species = "TOGEPI", egg = true, moves = {} }
  user, at = R.freeUser({ hatchling, magikarp }, "FLY", chas, true)
  eq(user, magikarp, "an egg in slot 1 is skipped")
  eq(at, 2, "the lead is in slot 2")
  eq(R.freeUser({ hatchling }, "FLY", chas, true), nil, "a party of eggs: nobody")
end

-- The badges.
eq(R.BADGE.FLASH, false, "Flash needs no badge")
eq(R.BADGE.ROCK_SMASH, nil, "nor Rock Smash")
eq(R.BADGE.SURF, "FOG", "Surf: the Fog Badge")
eq(R.BADGE.STRENGTH, "PLAIN", "Strength: the Plain Badge")

-- The menu's rows: the known field moves in slot order, then the rest.
local engineRows = {
  { id = "SURF", fieldMove = true }, { id = "STATS" }, { id = "SWITCH" }, { id = "CANCEL" },
}
local probe = { species = "FERALIGATR", moves = { mv("ROCK_SMASH"), mv("CRUNCH"), mv("SURF"), mv("HEADBUTT") } }
local rows = R.submenu(engineRows, probe, function(id) return id:lower() end)
local ids = {}
for _, r in ipairs(rows) do ids[#ids + 1] = r.id end
eq(table.concat(ids, ","), "ROCK_SMASH,SURF,HEADBUTT,STATS,SWITCH,CANCEL", "slot order, then the rest")
eq(rows[1].label, "rock_smash", "the row's label")
rows = R.submenu(engineRows, gator, tostring)
eq(rows[1].id, "STATS", "a learner gets no row")
eq(R.submenu(engineRows, egg, tostring), engineRows, "an egg's rows stay the engine's")

-- The steps.
eq(R.step({ playerState = "normal" }, 16, false, false), nil, "walking keeps the engine's 16")
eq(R.step({ playerState = "normal" }, 16, true, false), 8, "B held: running, 8")
eq(R.step({ playerState = "normal" }, 16, false, true), 8, "the Running Shoes option inverts B")
eq(R.step({ playerState = "normal" }, 16, true, true), nil, "and B then walks")
eq(R.step({ onBike = true }, 8, false, false), 4, "the Bicycle: 4")
eq(R.step({ onBike = true, downhill = true }, 16, false, false), 16, "walking speed off a slope's downhill")
eq(R.step({ surfing = true }, 16, false, false), 8, "surfing: 8")
eq(R.step({ surfing = true }, 16, true, false), 8, "B does not run on the water")

-- The lines.
eq(R.line("The water is calm.\nWant to Surf?{DONE}"), "The water is calm.\nWant to Surf?", "the endings go")
eq(R.line("{STRBUF} used\nCut!{PROMPT}"), "{STRBUF} used\nCut!", "the slots stay")
local labels = 0
local listed = {}
for _, label in ipairs(R.TEXT) do
  labels = labels + 1
  listed[label] = true
  eq(label:match("^_%u") ~= nil, true, "a ROM label: " .. label)
end
eq(labels >= 20, true, "every field move's line has a label")

-- TryFlashOW: only on a dark map, only with a mon for Flash.
local function users(m) return function() return m end end
eq(R.flashOW({ dark = false }, users(lead), "ask"), nil, "no Flash question on a lit map")
eq(R.flashOW({ dark = true }, users(nil), "ask"), nil, "nor without a mon for it")
local flash = R.flashOW({ dark = true, party = party }, users(lead), "_AskFlashText")
eq(flash and flash.action, "flash", "a dark map with a mon asks")
eq(flash and flash.ask, "_AskFlashText", "with Polished's question, by its label")
eq(flash and flash.text, "_BlindingFlashText", "and Polished's line, by its label")
eq(flash and flash.took and flash.ok, true, "and takes the press")

-- Darkness (MapPalettes): IN_DARKNESS is dark until Flash.
local MapPalettes = dofile("cart/runtime/MapPalettes.lua")
eq(MapPalettes.darkness({ inDarkness = true }, false), "DARK", "an IN_DARKNESS map is dark")
eq(MapPalettes.darkness({ inDarkness = true }, true), nil, "until Flash")
eq(MapPalettes.darkness({ palette = "PALETTE_NITE" }, false), nil, "a plain cave is not")
local pal = {
  special = { { selector = "darkness", type = "single", first = 1, count = 7, source = "dark" } },
  specialSources = { dark = { { { 1, 1, 2 } }, {}, {}, {}, {}, {}, {} } },
  environments = { CAVE = { DAY = { 1, 1, 1, 1, 1, 1, 1 } } },
  bg = { { { 9, 9, 9 } }, [8] = { { 0, 0, 0 } } },
  objects = { NITE = { "nite" } }, singleObjects = { "single" },
  darknessObjects = { "dark1", "dark2" },
}
eq(MapPalettes.specialRule(pal, { environment = "CAVE" }, "DARK") ~= nil, true, "the darkness rule matches in the dark")
eq(MapPalettes.specialRule(pal, { environment = "CAVE" }, "NITE"), nil, "and not after Flash")
eq(MapPalettes.bgSet(pal, { environment = "CAVE" }, "DARK")[1][1][3], 2, "the dark BG palettes")
local objs = MapPalettes.objectSet(pal, "DARK")
eq(objs[1] .. objs[2], "dark1dark2", "DarknessOBPalette for the sprites")
eq(objs[3], "single", "then the single ones, the same in the dark")
eq(objs[4], pal.currentBg[1], "and the COPY_BG ones")

-- The questions skipped after the first use.
for _, a in ipairs({ "surf", "cut", "rocksmash", "headbutt", "whirlpool", "waterfall" }) do
  eq(R.AUTO[a], true, a .. " skips its question the second time")
end
eq(R.AUTO.strength, nil, "Strength asks every time")

-- The waterfall arm: a down current is Surf's, not Waterfall's.
eq(R.claimsWaterfall(0x33), true, "COLL_WATERFALL is the waterfall arm's")
eq(R.claimsWaterfall(0x3b), false, "COLL_CURRENT_DOWN falls through to TrySurfOW")

-- ResetOWMapState's auto flags, by Polished's engine flag order.
local ids2 = R.flagIds({ "ENGINE_STRENGTH_ACTIVE", "ENGINE_ALWAYS_ON_BIKE", "ENGINE_DOWNHILL",
  "ENGINE_AUTOSURF_ACTIVE", "ENGINE_ROCK_SMASH_ACTIVE", "ENGINE_HEADBUTT_ACTIVE",
  "ENGINE_AUTOWHIRLPOOL_ACTIVE", "ENGINE_AUTOWATERFALL_ACTIVE", "ENGINE_AUTOCUT_ACTIVE" })
eq(table.concat(ids2, ","), "3,4,5,6,7,8", "the six auto flags, from 0; not Strength or the forced bike")
eq(#R.flagIds(nil), 0, "no order, no ids")

-- The Tree Mallet: the last fallback, for HEADBUTT only.
do
  local magikarp = { species = "MAGIKARP", moves = { mv("SPLASH") } }
  local heracross = { species = "HERACROSS", moves = { mv("HEADBUTT") } }
  local eggFirst = { egg, magikarp }
  local mallet = { TREE_MALLET = true }
  local function mhas(item) return mallet[item] == true end
  local function none() return false end
  eq(R.malletUser({ magikarp }, "HEADBUTT", none), nil, "no mallet and no Headbutt: nobody")
  local user, at = R.malletUser({ magikarp }, "HEADBUTT", mhas)
  eq(user, magikarp, "the mallet alone: the lead")
  eq(at, 1, "from slot 1")
  eq(R.malletUse(user), true, "a lead that does not know Headbutt is the mallet's use")
  eq(R.malletUser(eggFirst, "HEADBUTT", mhas), magikarp, "an egg in slot 1 is skipped")
  eq(R.malletUser({ egg }, "HEADBUTT", mhas), nil, "eggs alone: nobody")
  eq(R.partyMove({ magikarp, heracross }, "HEADBUTT", mhas, canLearn), heracross,
    "a Pokemon that knows Headbutt is found before the mallet")
  eq(R.malletUse(heracross), false, "and its use is the move's")
  eq(R.malletUse(nil), false, "no mon, no mallet use")
  for _, move in ipairs({ "ROCK_SMASH", "CUT", "SURF", "DIG" }) do
    eq(R.malletUser({ magikarp }, move, mhas), nil, "the mallet never answers " .. move)
  end
  -- FREE HMS on or off: Headbutt has no machine, so only the mallet answers.
  eq(R.freeUser({ magikarp }, "HEADBUTT", mhas, true), nil, "FREE HMS on: still not Headbutt")
  eq(R.MALLET, "TREE_MALLET", "the mallet's id")
end

-- RockSmashFromMenuScript's target: the `iftrue` after the `yesorno`
-- (RockSmashScript), not the ENGINE_ROCK_SMASH_ACTIVE jump before it.
do
  local ask = {
    { op = "callasm" }, { op = "ifequalfwd", script = "no" }, { op = "checkflag" },
    { op = "iftrue", script = "auto" }, { op = "opentext" }, { op = "farwritetext" },
    { op = "yesorno" }, { op = "iftrue", script = "smash" }, { op = "endtext" },
  }
  eq(R.askedScript(ask), "smash", "the menu's rock runs RockSmashScript")
  eq(R.askedScript({ { op = "iftrue", script = "x" } }), nil, "no question, no answer")
  eq(R.askedScript(nil), nil, "no script")
end

print(("field moves: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
