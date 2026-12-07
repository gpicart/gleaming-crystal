-- Red's, Yellow's and Spark's Pikachu (cart/runtime/TrainerPikachu.lua,
-- docs/dev/trainer-pikachu-plan.md, PR 1): the rows, the gift's moves and
-- personality, the scene (given, to the box, no room, EXTRAS Off, once),
-- the rows placed in the trainers' scripts as Polished 3.2.3 decodes them,
-- no evolution and no Wonder Trade.
--   luajit tests/polished_cart_trainer_pikachu_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart trainer pikachu")
local check, eq = S.check, S.eq

local TP = require("cart.runtime.TrainerPikachu")

-- ------------------------------------------------------------ the rows
eq(#TP.ROWS, 3, "three trainers")
eq(TP.BY_ID.RED.slot, 3, "Red's has the hidden ability (Lightning Rod)")
eq(TP.BY_ID.RED.nature, "NAIVE", "Red's: Speed up, Sp. Def down")
eq(TP.BY_ID.YELLOW.nature, "HASTY", "Yellow's: Speed up, Defense down")
eq(TP.BY_ID.SPARK.nature, "HARDY", "Spark's row has no nature: the neutral one")
eq(TP.BY_ID.YELLOW.female, true, "Yellow's is female")
eq(table.concat(TP.BY_ID.YELLOW.moves, " "), "SURF FLY", "Yellow's knows Surf and Fly")
eq(table.concat(TP.BY_ID.RED.moves, " "), "SURF", "Red's knows Surf")
eq(table.concat(TP.BY_ID.SPARK.moves, " "), "SURF", "Spark's knows Surf")

-- Every line fits the box (18 characters).
local function fits(label, text)
  for line in text:gsub("{PLAYER}", "PLAYERXX"):gsub("{MON}", "PIKACHUXXX"):gsub("{%u+}", "")
      :gmatch("[^\n\11\12]+") do
    check(#line:gsub("[\128-\191]", "") <= 18, label .. " line fits: " .. line)
  end
end
for _, row in ipairs(TP.ROWS) do
  fits(row.id .. " intro", row.intro)
  fits(row.id .. " after", row.after)
  fits(row.id .. " no room", row.noRoom)
end
for k, text in pairs(TP.TEXT) do fits(k, text) end

-- ------------------------------------------------------------ the rule
local function pika(form) return { species = "PIKACHU", form = form, dvs = { form = form } } end
check(TP.isForm(pika("PIKACHU_RED_FORM")), "Red's form is one")
check(TP.isForm({ species = "PIKACHU", dvs = { form = "PIKACHU_YELLOW_FORM" } }), "by the DVs' copy too")
check(not TP.isForm(pika("PIKACHU_SURF_FORM")), "the surfer is not")
check(not TP.isForm(pika(nil)), "a plain Pikachu is not")
check(not TP.isForm({ species = "RAICHU", form = "PIKACHU_RED_FORM" }), "another species is not")

local save = {}
check(not TP.given(save, "YELLOW"), "nothing given yet")
TP.markGiven(save, "YELLOW")
check(TP.given(save, "YELLOW"), "Yellow's given")
check(not TP.given(save, "RED"), "Red's still not")

-- The moves: the level set's latest, then the signature moves.
eq(table.concat(TP.giftMoves({ "THUNDERSHOCK", "GROWL", "TAIL_WHIP", "QUICK_ATTACK" }, { "SURF" }), " "),
  "GROWL TAIL_WHIP QUICK_ATTACK SURF", "one signature move: three of the level set")
eq(table.concat(TP.giftMoves({ "THUNDERSHOCK", "GROWL", "TAIL_WHIP", "QUICK_ATTACK" }, { "SURF", "FLY" }), " "),
  "TAIL_WHIP QUICK_ATTACK SURF FLY", "two: two of the level set")
eq(table.concat(TP.giftMoves({ "THUNDERSHOCK", "GROWL" }, { "SURF", "FLY" }), " "),
  "THUNDERSHOCK GROWL SURF FLY", "a short set keeps them all")
eq(table.concat(TP.giftMoves({ "SURF", "GROWL" }, { "SURF" }), " "), "GROWL SURF", "never twice")

-- The personality and the moves on a built mon.
local moves = { SURF = { pp = 15 }, FLY = { pp = 15 }, GROWL = { pp = 40 } }
local mon = { species = "PIKACHU", level = 10, dvs = { nature = "BOLD", abilitySlot = 2, female = false },
  moves = { { id = "THUNDERSHOCK", pp = 30, maxPp = 30 }, { id = "GROWL", pp = 40, maxPp = 40 },
    { id = "TAIL_WHIP", pp = 30, maxPp = 30 }, { id = "QUICK_ATTACK", pp = 30, maxPp = 30 } } }
local restated = false
TP.dress(mon, TP.BY_ID.YELLOW, { moves = moves, restat = function() restated = true end,
  gender = function(m) return m.dvs.female and "female" or "male" end })
eq(mon.form, "PIKACHU_YELLOW_FORM", "the form")
eq(mon.dvs.form, "PIKACHU_YELLOW_FORM", "the DVs' copy")
eq(mon.dvs.nature, "HASTY", "the nature")
eq(mon.dvs.abilitySlot, 1, "the ability slot")
eq(mon.gender, "female", "female")
check(restated, "the stats are worked out again for the nature")
eq(#mon.moves, 4, "four moves")
eq(mon.moves[3].id, "SURF", "Surf")
eq(mon.moves[3].maxPp, 15, "Surf's PP")
eq(mon.moves[4].id, "FLY", "Fly")
eq(mon.moves[1].id, "TAIL_WHIP", "the level set's latest")
eq(mon.moves[1].maxPp, 30, "an old move keeps its PP")

-- ------------------------------------------------------------ the scene
local function fakeVm()
  local vm = { lines = {} }
  function vm:showRaw(text) self.lines[#self.lines + 1] = text end
  function vm.canHoldStayed() return false end
  function vm.holdStayed() return false end
  return vm
end
local function env(opts)
  opts = opts or {}
  local e = { save_ = opts.save or { party = {} }, gave = {}, jingles = 0 }
  e.save = function() return e.save_ end
  e.extrasOn = function() return opts.extras ~= false end
  e.room = function() return opts.room end
  e.player = function() return "GOLD" end
  e.speciesName = function() return "Pikachu" end
  e.name = function(m) return m.nickname or "PIKACHU" end
  e.jingle = function() e.jingles = e.jingles + 1 end
  e.give = function(row, where)
    local m = { species = "PIKACHU", form = row.form, where = where }
    e.gave[#e.gave + 1] = m
    return m
  end
  return e
end

local vm, e = fakeVm(), env({ room = "party" })
eq(TP.scene(vm, e, "YELLOW"), "given", "Yellow gives hers")
eq(#e.gave, 1, "one Pikachu")
eq(e.gave[1].form, "PIKACHU_YELLOW_FORM", "in her form")
eq(e.jingles, 1, "with the jingle")
eq(vm.lines[1], TP.BY_ID.YELLOW.intro, "her line first")
eq(vm.lines[2], "GOLD received\nPIKACHU!", "the received line")
eq(vm.lines[3], TP.BY_ID.YELLOW.after, "her line after")
check(TP.given(e.save_, "YELLOW"), "marked given")
vm = fakeVm()
eq(TP.scene(vm, e, "YELLOW"), nil, "only once")
eq(#vm.lines, 0, "and silent the second time")
eq(#e.gave, 1, "still one Pikachu")

vm, e = fakeVm(), env({ room = "box" })
eq(TP.scene(vm, e, "SPARK"), "box", "a full party: to the box")
eq(vm.lines[3], "PIKACHU was\nsent to the PC.", "the box line")
eq(e.gave[1].where, "box", "built for the box")

vm, e = fakeVm(), env({ room = nil })
eq(TP.scene(vm, e, "RED"), "no room", "no room anywhere")
eq(#e.gave, 0, "nothing given")
eq(vm.lines[2], TP.BY_ID.RED.noRoom, "Red says so")
check(not TP.given(e.save_, "RED"), "the gift waits")
e.room = function() return "party" end
eq(TP.scene(fakeVm(), e, "RED"), "given", "given the next time")

vm, e = fakeVm(), env({ room = "party", extras = false })
eq(TP.scene(vm, e, "YELLOW"), nil, "EXTRAS Off: no gift")
eq(#vm.lines, 0, "and no line")

-- ------------------------------------------------------------ the scripts
-- The lists as the 3.2.3 ROM decodes them (36:4dee, 36:4e21, 36:4e26,
-- 29:78d1, 6c:51b2), the operands that matter only.
local YELLOW_BALL = TP.EVENT_GOT_LIGHT_BALL_FROM_YELLOW
local scripts = {
  ["36:4dee"] = { { op = "faceplayer" }, { op = "opentext" }, { op = "checkevent", event = 1488 },
    { op = "iffalsefwd", script = "36:4dfd" }, { op = "checkevent", event = YELLOW_BALL },
    { op = "iffalsefwd", script = "36:4e21" }, { op = "jumpopenedtext", text = "36:51da" } },
  ["36:4e21"] = { { op = "faceplayer" }, { op = "opentext" }, { op = "writetext", text = "36:519f" },
    { op = "promptbutton" }, { op = "verbosegiveitem", item = 184 }, { op = "iffalsefwd", script = "36:4e33" },
    { op = "setevent", event = YELLOW_BALL }, { op = "writetext", text = "36:51da" }, { op = "waitbutton" },
    { op = "continue", script = "36:4e33" } },
  ["36:4e26"] = { { op = "promptbutton" }, { op = "verbosegiveitem", item = 184 },
    { op = "iffalsefwd", script = "36:4e33" }, { op = "setevent", event = YELLOW_BALL },
    { op = "writetext", text = "36:51da" }, { op = "waitbutton" }, { op = "continue", script = "36:4e33" } },
  ["29:78d1"] = { { op = "faceplayer" }, { op = "checkevent", event = TP.EVENT_BEAT_SPARK },
    { op = "iftrue_jumptext", text = "29:7984" }, { op = "opentext" }, { op = "writetext", text = "29:790a" },
    { op = "startbattle" }, { op = "setevent", event = TP.EVENT_BEAT_SPARK }, { op = "opentext" },
    { op = "writetext", text = "29:796e" }, { op = "waitbutton" }, { op = "verbosegivekeyitem", args = { 35 } },
    { op = "writetext", text = "29:7984" }, { op = "waitbutton" }, { op = "checkevent", event = 1474 },
    { op = "iffalse_endtext" } },
  ["6c:51b2"] = { { op = "closetext" }, { op = "special", id = 38 }, { op = "disappear", object = 1 },
    { op = "setflag", flag = TP.ENGINE_RED_IN_MOUNT_SILVER }, { op = "end" } },
  ["other"] = { { op = "opentext" }, { op = "verbosegivekeyitem", args = { 30 } }, { op = "waitbutton" },
    { op = "closetext" }, { op = "end" } },
}
local link = { keyItem = function(n) return n, n == 35 and "MALIGN_LURE" or "MYSTICTICKET" end }
local placed = TP.patchScripts(scripts, link)
eq(placed.YELLOW, 3, "Yellow's three lists")
eq(placed.SPARK, 1, "Spark's talk")
eq(placed.RED, 1, "Red's way out")
local function at(list, op)
  for i, c in ipairs(list) do if c.op == op then return i, c end end
end
local function opsOf(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = c.op == TP.OP and ("GIFT:" .. c.trainer) or c.op end
  return table.concat(out, " ")
end
eq(opsOf(scripts["36:4dee"]),
  "faceplayer opentext checkevent iffalsefwd checkevent iffalsefwd writetext waitbutton GIFT:YELLOW closetext end",
  "Yellow's talk after the ball: the goodbye, then the gift")
eq(scripts["36:4dee"][7].text, "36:51da", "her goodbye kept")
eq(select(1, at(scripts["36:4e26"], TP.OP)), 7, "after the ball's goodbye")
eq(select(1, at(scripts["36:4e21"], TP.OP)), 10, "and on the talk that gives the ball")
local spark = scripts["29:78d1"]
eq(spark[3].op, "iftrue", "Spark's talk once beaten goes to the cart's")
eq(spark[3].script, TP.SPARK_AFTER, "the cart's script")
eq(opsOf(scripts[TP.SPARK_AFTER]), "opentext writetext waitbutton GIFT:SPARK closetext end", "his line, then the gift")
eq(scripts[TP.SPARK_AFTER][2].text, "29:7984", "his after-text")
eq(select(1, at(spark, TP.OP)), 14, "after the Malign Lure's line")
eq(opsOf(scripts["6c:51b2"]), "GIFT:RED closetext special disappear setflag end", "Red's, before he goes")
eq(opsOf(scripts.other), "opentext verbosegivekeyitem waitbutton closetext end", "another key item's list untouched")
local again = TP.patchScripts(scripts, link)
eq(again.YELLOW + again.SPARK + again.RED, 0, "running it twice changes nothing")

-- ------------------------------------------------------------ no evolution
local Evolutions = require("cart.runtime.Evolutions")
local stone = Evolutions.METHODS.EVOLVE_ITEM
check(stone and stone.requiresForce, "the stone row is the cart's")
local entry = { method = "EVOLVE_ITEM", into = "RAICHU", item = "THUNDERSTONE" }
local ok, why = stone.check(entry, pika("PIKACHU_RED_FORM"), { force = true, item = "THUNDERSTONE" })
check(not ok, "Red's Pikachu: a Thunder Stone is NOT ABLE")
eq(why, "trainer form", "and why")
check(stone.check(entry, pika(nil), { force = true, item = "THUNDERSTONE" }), "a plain Pikachu evolves")
check(stone.check(entry, pika("PIKACHU_SURF_FORM"), { force = true, item = "THUNDERSTONE" }),
  "the surfer evolves, as in Polished")
check(not stone.check(entry, pika(nil), { force = true, item = "FIRE_STONE" }), "the wrong stone")
check(not stone.check(entry, pika(nil), { item = "THUNDERSTONE" }), "never from the sweep")
local data = { pokemon = { PIKACHU = { evolutions = { entry } } } }
local has = function(id) return id == "THUNDERSTONE" end
check(Evolutions.canNow(pika(nil), { data = data, has = has }) ~= nil, "a plain Pikachu can evolve now")
eq(Evolutions.canNow(pika("PIKACHU_YELLOW_FORM"), { data = data, has = has }), nil,
  "Yellow's never shows the mark")

-- ------------------------------------------------------------ no Wonder Trade
local WT = require("cart.runtime.WonderTrade")
local EngineSpecials = require("src.script.gen2.Specials")
local shared = EngineSpecials.shared
local function trade(offered)
  local selectMon, held = shared.selectMon, shared.showRawHeld
  local v = fakeVm()
  shared.showRawHeld = function(vm2, text) vm2:showRaw(text) end
  shared.selectMon = function() return 1, offered end
  local made = false
  local run = coroutine.create(WT.handler({ texts = {
      WonderTradeQuestionText = "q", WonderTradePromptText = "p", WonderTradeConfirmText = "c",
      WonderTradeSetupText = "s", WonderTradeReadyText = "r" },
    name = function() return "PIKACHU" end, make = function() made = true end, animate = function(_, _, d) d() end }))
  local okR, ask = coroutine.resume(run, v)
  while okR and coroutine.status(run) ~= "dead" do okR, ask = coroutine.resume(run, true) end
  shared.selectMon, shared.showRawHeld = selectMon, held
  return made, v.lines, okR, ask
end
local made, lines, okR, err = trade(pika("PIKACHU_SPARK_FORM"))
check(okR, "the handler ran (" .. tostring(err) .. ")")
check(not made, "Spark's Pikachu is not traded")
eq(lines[#lines], TP.TEXT.noTrade, "the line says why")
made = trade(pika(nil))
check(made, "a plain Pikachu is")

-- ------------------------------------------------------------ the wild ones (PR 2)
local function rolls(...)
  local list, i = { ... }, 0
  return function(n)
    i = i + 1
    assert(list[i] and list[i] < n, "roll out of range")
    return list[i]
  end
end
local grass = { kind = "wild", terrain = "grass", mapId = "YELLOW_FOREST" }
local function enc(species, form) return { species = species or "PIKACHU", form = form, slot = 3 } end
local wsave = {}
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(0)), nil, "nothing unlocked: plain")
TP.markGiven(wsave, "YELLOW")
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(0)), "PIKACHU_YELLOW_FORM", "Yellow's unlocked: one value")
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(1)), nil, "the other seven: plain")
TP.markGiven(wsave, "RED")
TP.markGiven(wsave, "SPARK")
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(1)), "PIKACHU_SPARK_FORM", "three unlocked: the second value")
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(2)), "PIKACHU_RED_FORM", "the third")
eq(TP.wildForm(enc(), grass, wsave, true, nil, rolls(3)), nil, "the fourth: plain")
local n = 0
for r = 0, TP.WILD_ODDS - 1 do
  local f = TP.wildForm(enc(), grass, wsave, true, nil, rolls(r))
  if f then n = n + 1 end
end
eq(n, 3, "three in eight with all three unlocked")
eq(TP.wildForm(enc(), grass, wsave, false, nil, rolls(0)), nil, "EXTRAS Off: none")
eq(TP.wildForm(enc(), { kind = "wild", terrain = "water", mapId = "YELLOW_FOREST" }, wsave, true, nil, rolls(0)), nil,
  "not on the water")
eq(TP.wildForm(enc(), { kind = "wild", terrain = "grass", mapId = "VIRIDIAN_FOREST" }, wsave, true, nil, rolls(0)),
  nil, "not in another forest")
eq(TP.wildForm(enc(), { kind = "contest", terrain = "grass", mapId = "YELLOW_FOREST" }, wsave, true, nil, rolls(0)),
  nil, "not a contest's roll")
eq(TP.wildForm(enc(), { kind = "sweet_scent", terrain = "grass", mapId = "YELLOW_FOREST" }, wsave, true, nil,
  rolls(0)), "PIKACHU_YELLOW_FORM", "Sweet Scent's roll too")
eq(TP.wildForm(enc("PICHU"), grass, wsave, true, nil, rolls(0)), nil, "not the Pichu")
eq(TP.wildForm(enc("PIKACHU", "PIKACHU_SURF_FORM"), grass, wsave, true, nil, rolls(0)), nil, "a slot's own form stays")
eq(TP.wildForm(enc(), grass, wsave, true, "PIKACHU_SURF_FORM", rolls(0)), nil, "and one named by the table")

-- WILD SCALING: the draw is inside Forms' link and outside Scaling's, so a
-- Pikachu the scaling evolved is a Raichu and draws nothing, and a form
-- Pikachu is never evolved afterwards.
local HookOrder = require("cart.runtime.HookOrder")
local order = HookOrder.of("encounter.roll", "TrainerPikachu")
check(order < HookOrder.of("encounter.roll", "Forms"), "inside Forms' link, which pends the form")
check(order > HookOrder.of("encounter.roll", "Scaling"), "outside WILD SCALING's")
check(order > HookOrder.of("encounter.roll", "FieldAbilities"), "and the abilities' pull")
eq(TP.wildForm(enc("RAICHU"), grass, wsave, true, nil, rolls(0)), nil, "a Raichu the scaling made: no form")

-- The wild one's moves.
local wild = { species = "PIKACHU", form = "PIKACHU_YELLOW_FORM", dvs = { form = "PIKACHU_YELLOW_FORM" },
  moves = { { id = "THUNDERSHOCK", pp = 30, maxPp = 30 }, { id = "GROWL", pp = 40, maxPp = 40 },
    { id = "QUICK_ATTACK", pp = 30, maxPp = 30 }, { id = "THUNDERBOLT", pp = 15, maxPp = 15 } } }
check(TP.wildMoves(wild, moves), "a wild form Pikachu gets its moves")
eq(table.concat((function() local o = {} for i, m in ipairs(wild.moves) do o[i] = m.id end return o end)(), " "),
  "QUICK_ATTACK THUNDERBOLT SURF FLY", "the level set's latest, Surf and Fly")
check(not TP.wildMoves({ species = "PIKACHU", moves = {} }, moves), "a plain one: not ours")

S.finish()
