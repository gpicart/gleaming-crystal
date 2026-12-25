-- Phase 21, PR 6: INVERSE and Celebi (cart/runtime/challenge/Runs.lua,
-- Inver.lua, Records.lua, Celebi.lua and WonderTrade.lua's GS Ball Pichu),
-- without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local SHAKES, HANDED = PLACE["KurtsHouseKurtThisBallStartedToShakeText"], PLACE["AzaleaTown_CelebiTrigger#2"]

local Runs = require("cart.runtime.challenge.Runs")
local Records = require("cart.runtime.Records")
local Celebi = require("cart.runtime.Celebi")
local WonderTrade = require("cart.runtime.WonderTrade")
local Kurt = require("cart.runtime.KurtGsBall")
local Stats = require("cart.runtime.battle.Stats")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ INVERSE

eq(Runs.KINDS[#Runs.KINDS], "inverse", "INVERSE is a CHALLENGE value")
eq(Runs.NAMES.inverse, "Inverse", "named Inverse")
local save = { gleamingChallenge = { completed = { inverse = true } } }
eq(Records.compute2(save).inverse, true, "RECORDS 2 reads the INVERSE run")
eq(Records.compute2({}).inverse, false, "and nothing without one")
local hasRow = false
for _, row in ipairs(Records.LIST2 or {}) do if row[1] == "inverse" then hasRow = true end end
check(hasRow, "RECORDS 2 lists INVERSE")

-- ------------------------------------------------------------ Celebi

local x, y = Celebi.place(0)
eq(y, Celebi.FROM_Y, "Celebi starts above the screen")
x, y = Celebi.place(Celebi.FRAMES)
eq(y, Celebi.TO_Y, "and ends a tile above the player")
eq(x, Celebi.X, "still")
local lastY, sways = -100, false
for t = 0, Celebi.FRAMES do
  local px, py = Celebi.place(t)
  check(py >= lastY, "Celebi only goes down (" .. t .. ")")
  lastY = py
  if px ~= Celebi.X then sways = true end
end
check(sways, "swaying on the way")
eq(select(2, Celebi.place(Celebi.FRAMES + 50)), Celebi.TO_Y, "clamped")

-- The special blocks until the frames are done.
do
  local world = {}
  package.loaded["src.script.gen2.Specials"] = { block = function(_, start)
    start(function() end)
    check(world.cartCelebi and world.cartCelebi.t == 0, "the show starts at frame 0")
  end }
  Celebi.handler(function() return world end)({})
  eq(world.cartCelebi, nil, "and is gone after")
  package.loaded["src.script.gen2.Specials"] = nil
end

-- ------------------------------------------------------------ the GS Ball
-- Kurt has it after the Elite Four (KurtGsBall.lua); the Wonder Trade has
-- no fixed trade.

check(WonderTrade.gsBallDue == nil and WonderTrade.gsBallPichu == nil, "no GS Ball in the Wonder Trade")

local function events(set)
  return { get = function(_, n) return set[n] or false end, set = function(_, n, v) set[n] = v end }
end
eq(Kurt.due(events({})), false, "no GS Ball before the Elite Four")
eq(Kurt.due(events({ [73] = true })), true, "after them")
eq(Kurt.due(events({ [73] = true }), true), false, "not while Kurt makes balls")
eq(Kurt.due(events({ [73] = true, [727] = true })), false, "once")
eq(Kurt.due(nil), false, "no world")

-- Arrival in Kurt's house sets the trade's and the hand-over's events.
do
  local set = { [73] = true }
  local making = false
  local world = { events = events(set),
    engineFlagId = function(_, name) return name end,
    engineFlag = function(_, name) return name == Kurt.MAKING_BALLS and making end }
  eq(Kurt.arrive(world, "AZALEA_TOWN"), false, "not elsewhere")
  making = true
  eq(Kurt.arrive(world, "KURTS_HOUSE"), false, "not while he makes balls")
  making = false
  eq(Kurt.arrive(world, "KURTS_HOUSE"), true, "in his house")
  check(set[727] and set[289] and set[290], "events 727, 289 and 290 set")
  eq(Kurt.arrive(world, "KURTS_HOUSE"), false, "once")
end

-- His two lines, while the ROM's open the same way.
do
  local text = {
    [SHAKES] = "{PLAYER}!\012This Ball started\nto shake{DONE}",
    [HANDED] = "{PLAYER}, here's\nyour GS Ball back!{DONE}",
  }
  eq(Kurt.patchTexts(text), 2, "two lines")
  check(text[SHAKES]:find("A Pichu with odd", 1, true) ~= nil, "the Pichu brought the ball")
  check(text[SHAKES]:find("It started", 1, true) ~= nil, "and it shakes")
  eq(text[HANDED], "{PLAYER}, take\nthis GS Ball!{DONE}", "outside: take this GS Ball")
  eq(Kurt.patchTexts({ [SHAKES] = "Something else{DONE}" }), 0, "a moved text is left alone")
  local Audit = dofile("tools/text_audit.lua")
  for _, row in ipairs(Kurt.TEXTS) do
    local errs = Audit.checkBox((row.text:gsub("{DONE}$", "")))
    eq(#errs, 0, row.key .. " fits (" .. tostring(errs[1]) .. ")")
  end
  for _, t in ipairs({ Kurt.PICHU_LINE, Kurt.RECEIVED }) do
    local errs = Audit.checkBox(t)
    eq(#errs, 0, t:sub(1, 12) .. " fits (" .. tostring(errs[1]) .. ")")
  end
end

-- The Pichu's op right after the ball in Azalea's scene.
do
  local scripts = { [Kurt.SCENE] = {
    { op = "writetext" }, { op = "waitbutton" }, { op = "verbosegivekeyitem", args = { 26 } },
    { op = "turnobject" }, { op = "endtext" },
  } }
  eq(Kurt.patchScene(scripts), true, "placed")
  eq(scripts[Kurt.SCENE][4].op, Kurt.OP, "after the GS Ball")
  eq(Kurt.patchScene(scripts), false, "once")
  eq(Kurt.patchScene({}), false, "no scene")
end

-- The Pichu as the trade made it.
do
  local restated = false
  local mon = Kurt.dress({ species = "PICHU", level = 30, dvs = { hp = 3 }, item = "BERRY", maxHp = 70 },
    { name = "KRIS", id = 1234 }, function() restated = true end)
  eq(mon.form, "PICHU_SPIKY_EARED_FORM", "spiky-eared")
  eq(mon.dvs.form, "PICHU_SPIKY_EARED_FORM", "in its DVs too")
  for _, k in ipairs(Stats.ORDER) do eq(mon.dvs[k], 15, "DV " .. k) end
  eq(mon.dvs.nature, "QUIRKY", "QUIRKY")
  eq(mon.dvs.abilitySlot, 3, "its hidden ability")
  eq(mon.dvs.shiny, false, "not shiny")
  eq(mon.otName, "KRIS", "the player's name")
  eq(mon.otId, 1234, "the player's ID")
  eq(mon.caught.ball, "POKE_BALL", "in a Poke Ball")
  eq(mon.item, nil, "no item")
  eq(mon.hp, 70, "full HP")
  check(restated, "its stats built again")
  eq(Kurt.PICHU.level, 30, "at 30")
end

-- The GUIDE's mark for the shrine.
eq(Celebi.caught({ pokedex = { caught = { CELEBI = true } } }), true, "Celebi caught")
eq(Celebi.caught({}), false, "not yet")

-- The past: Giovanni and Silver disappear once they walk out (playtest
-- 2026-12-07: they stood at the map's edges for the rest of the scene).
local function pastRows()
  return {
    { op = "applyonemovement", object = 3, steps = { 10, 71 } },
    { op = "applymovement", object = 4, movement = "g" },
    { op = "pause" },
    { op = "applymovement", object = 3, movement = "r" },
    { op = "applymovement", object = 2, movement = "l" },
    { op = "end" },
  }
end
local pastMaps = { ROUTE_22_PAST = {
  objects = { { index = 1, sprite = "SPRITE_CELEBI" }, { index = 2, sprite = "SPRITE_LYRA" },
    { index = 3, sprite = "SPRITE_RIVAL" }, { index = 4, sprite = "SPRITE_GIOVANNI" } },
  sceneScripts = { [0] = { scriptKey = "d" } },
} }
local pastScripts = { d = { { op = "sdefer", script = "s" }, { op = "end" } }, s = pastRows() }
local pastMoves = { g = { 10, 10, 71 }, r = { 12, 12, 12, 12, 12, 12, 12, 12, 12, 71 }, l = { 12, 71 } }
eq(Celebi.installPast(pastMaps, pastScripts, pastMoves), 2, "two leavers")
local ops = {}
for _, r in ipairs(pastScripts.s) do ops[#ops + 1] = r.op .. (r.object and (":" .. r.object) or "") end
eq(table.concat(ops, " "),
  "applyonemovement:3 applymovement:4 disappear:4 pause applymovement:3 disappear:3 applymovement:2 end",
  "Giovanni gone after his walk, Silver after his run down, Lyra stays")
eq(Celebi.installPast(pastMaps, pastScripts, pastMoves), 0, "added once")
local short = { d = pastScripts.d, s = pastRows() }
eq(Celebi.installPast(pastMaps, short, { g = { 10, 71 }, r = { 12, 71 } }), 0,
  "a step that is not the walk out stays")
eq(Celebi.installPast({}, pastScripts, pastMoves), 0, "no map, nothing")

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local maps = dofile(root .. "/data/generated/maps.lua")
  maps = maps.maps or maps
  local real = dofile(root .. "/data/generated/scripts.lua")
  eq(Celebi.installPast(maps, real, real.movements), 2, "the cache's Route22Past: Giovanni and Silver")
else
  print("no POKEPORT_POLISHED_CACHE: the cache's Route22Past skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
