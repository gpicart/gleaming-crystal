-- The cart's people and scripts (phase 2, PR 5): cart/runtime/Objects.lua,
-- cart/runtime/ScriptLink.lua and cart/runtime/InitialEvents.lua; and its
-- sound effects by label (PR 6, and phase 3): cart/runtime/Audio.lua; and
-- ids by name (phase 3, PR 3).  ROM-free:
-- object_events, script rows and a stand-in VM hand-built in the cache's
-- shapes.
--   luajit tests/polished_cart_scripts_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart scripts")
local check, eq = S.check, S.eq

local Objects = dofile("cart/runtime/Objects.lua")
local ScriptLink = dofile("cart/runtime/ScriptLink.lua")
local Addresses = require("cart.runtime.Addresses")
local InitialEvents = dofile("cart/runtime/InitialEvents.lua")
local Audio = require("cart.runtime.Audio")

-- ---------------------------------------------------------------- objects

local map = {
  objects = {
    { movement = "SPRITEMOVEDATA_STANDING_LEFT", timeOfDay = 255 },
    { movement = "SPRITEMOVEDATA_POKEMON", timeOfDay = 8 },
    { movement = "SPRITEMOVEDATA_STANDING_DOWN_FLIP", timeOfDay = 12 },
    { movement = "SPRITEMOVEDATA_SOMETHING_NEW", timeOfDay = 1 },
  },
}
local counts = Objects.normalize(map)
local o = map.objects
eq(o[1].movement, 0x08, "a name both games share keeps its number")
eq(o[2].movement, 0x16, "POKEMON is $10 in Polished and $16 in Crystal")
eq(o[3].movement, 0x01, "a Polished-only row takes the nearest Crystal one (FacingCells.lua flips it)")
eq(o[4].movement, 0x01, "an unknown name stands still")
eq(counts.same, 2, "counted: same")
eq(counts.nearest, 1, "counted: nearest")
eq(counts.unknown, 1, "counted: unknown")
eq(o[1].hours[1], -1, "always: no hours")
eq(o[1].hours[2], -1, "always: no mask")
eq(o[2].hours[2], 8, "the EVE bit is the mask")
eq(o[3].hours[2], 12, "EVE|NITE")
eq(counts.timed, 3, "three timed objects")
eq(o[2].polishedMovement, "SPRITEMOVEDATA_POKEMON", "the cache's name is kept")
eq(o[2].polishedTimeOfDay, 8, "and its bits")
local again = Objects.normalize(map)
eq(again.same + again.nearest + again.unknown, 0, "a second run changes nothing")
eq(o[2].movement, 0x16, "still Crystal's number")

-- the clock mask, against the engine's own visibility arithmetic
local FakeWorld = { hourNow = 12, clockTimeMask = function() end }
function FakeWorld:hour() return self.hourNow end
local function daytime(h)
  if h < 5 or h >= 21 then return "NITE" end
  if h < 9 then return "MORN" end
  if h < 17 then return "DAY" end
  return "EVE"
end
Objects.patchClock(FakeWorld, daytime)
local function visible(obj, hour)
  FakeWorld.hourNow = hour
  local mask = FakeWorld:clockTimeMask()
  local h2 = obj.hours[2]
  if h2 == -1 then return true end
  return h2 % (mask * 2) >= mask
end
check(visible(o[2], 18), "the EVE object shows at 18:00")
check(not visible(o[2], 12), "and not at noon")
check(visible(o[3], 3), "EVE|NITE shows at 03:00")
check(not visible(o[3], 7), "and not in the morning")
check(visible(o[1], 7), "always is always")

-- Piers' microphone: the third frame's tiles, never turned
local mic = { objects = { { movement = "SPRITEMOVEDATA_MICROPHONE", timeOfDay = 255 } } }
Objects.normalize(mic)
eq(mic.objects[1].movement, 0x08, "the microphone draws the left frame's tiles")
local FakeNPC = { new = function(_, def) return { facing = "down", def = def } end }
Objects.patchMicrophone(FakeNPC)
local micNpc = FakeNPC.new("GOLDENROD_UNDERGROUND", mic.objects[1])
eq(micNpc.facing, "left", "the microphone faces left")
check(micNpc.fixedFacing, "and talking to it does not turn it")
local person = FakeNPC.new("GOLDENROD_UNDERGROUND", o[1])
check(not person.fixedFacing, "other people are left alone")

-- ---------------------------------------------------------------- movement

local list = { 0x5a, 0x5d, 0x46, 0x5c, 0x62, 0x67, 0x47 }
eq(ScriptLink.translateSteps(list), 4, "four Polished steps translated")
eq(list[1], 0x0c, "run_step_down walks down")
eq(list[2], 0x0f, "run_step_right walks right")
eq(list[4], 0x5c, "step_sleep's parameter is not a step")
eq(list[5], 0x0c, "stairs_step_down walks down")
eq(list[6], 0x0f, "paired_step_right walks right")
eq(list[7], 0x47, "step_end stays")
eq(ScriptLink.translateSteps(list), 0, "a second pass changes nothing")

-- ---------------------------------------------------------------- the link

-- A stand-in VM: `next` records what reached the engine's dispatcher.
local ran = {}
local vm = { scriptVar = 0, movements = {}, stringBuffer = "" }
function vm:setStringBuffer(v) self.stringBuffer = v end
function vm:showRaw(body) ran[#ran + 1] = { op = "showRaw", text = body:gsub("{STRBUF}", self.stringBuffer) } end
local ctx = { vm = vm }
local function next(_, op, args, cmd)
  ran[#ran + 1] = { op = op, args = args, cmd = cmd }
  if op == "iftrue" and vm.scriptVar ~= 0 then return "end" end
  if op == "sjump" or op == "end" or op == "jumptext" then return "end" end
end
local function reset() ran = {}; vm.scriptVar = 0 end

local notes = {}
local link = ScriptLink.new({
  period = function() return "EVE" end,
  world = function() return nil end,
  names = { specialItems = { [4] = "GEAR" } },
  romText = { _GotTheItemText = "GOT {STRBUF}!" },
  items = { MYSTERY_EGG = { index = 0x82, name = "MYSTERY EGG" }, POTION = { index = 18 },
    TM_ROOST = { index = 0x150 } },
  itemNumbering = { regular = { [18] = "POTION", [68] = "BERRY" }, key = { [15] = "MYSTERY_EGG", [99] = "ODD_THING" },
    machine = { [50] = "TM_ROOST" } },
  note = function(fmt, ...) notes[#notes + 1] = fmt:format(...) end,
})

-- Object ids: Polished counts a map's objects from 1, Crystal from 2.
reset()
link.call(next, ctx, "applymovement", { 2, 0x10, 0x41 }, { op = "applymovement", object = 2, args = { 2, 0x10, 0x41 } })
eq(ran[1].cmd.object .. ":" .. ran[1].args[1], "3:3", "Polished's object 2 is Crystal's 3")
reset()
link.call(next, ctx, "turnobject", { 0, 1 }, { op = "turnobject", object = 0, args = { 0, 1 } })
eq(ran[1].cmd.object, 0, "the player stays 0")
reset()
link.call(next, ctx, "disappear", { 0xfe }, { op = "disappear", object = 0xfe, args = { 0xfe } })
eq(ran[1].cmd.object, 0xfe, "LAST_TALKED stays")
reset()
link.call(next, ctx, "follow", { 0, 2 }, { op = "follow", a = 0, b = 2, args = { 0, 2 } })
eq(ran[1].cmd.a .. "," .. ran[1].cmd.b, "0,3", "follow renumbers both")
reset()
link.call(next, ctx, "disappear", {}, { op = "disappear", object = 2 })
eq(ran[1].cmd.object, 2, "an engine row (no args) is left alone")

-- gettrainername: class, member, buffer in the bytes, whatever an old cache
-- named them (Anthony's number printed "<PLAYER> registered\n's number.").
reset()
link.call(next, ctx, "gettrainername", { 39, 1, 0 },
  { op = "gettrainername", group = 1, trainer = 39, buffer = 0, args = { 39, 1, 0 } })
eq(ran[1].cmd.group .. ":" .. ran[1].cmd.trainer .. ":" .. ran[1].cmd.buffer, "39:1:0",
  "gettrainername reads HIKER 39, ANTHONY1 1 from the bytes")

-- loadtrainerwithpal: the Kimono Girls' rematches; it runs as loadtrainer
-- (the engine had no arm for it, so no battle loaded).
reset()
link.call(next, ctx, "loadtrainerwithpal", { 62, 8, 160 }, { op = "loadtrainerwithpal", args = { 62, 8, 160 } })
eq(ran[1] and ran[1].op, "loadtrainer", "loadtrainerwithpal reaches the engine as loadtrainer")
eq(ran[1] and (ran[1].cmd.class .. ":" .. ran[1].cmd.member), "62:8", "with the class and the member")

-- Special names: Polished's labels carry Special_.
local DataRouting = require("cart.runtime.DataRouting")
local names = DataRouting.specialNames({ "Special_InitialSetDSTFlag", "SpecialNameRival", "WonderTrade" },
  { InitialSetDSTFlag = true, NameRival = true })
eq(table.concat(names, ","), "InitialSetDSTFlag,NameRival,WonderTrade", "special names reach the engine's handlers")

-- Polished-only commands outside the milestone (phase 3, PR 5).
reset()
link.call(next, ctx, "givebadge", { 0 }, { op = "givebadge", args = { 0 } })
eq(ran[1].op .. ":" .. ran[1].cmd.flag, "setflag:33", "givebadge 0 is ENGINE_ZEPHYRBADGE")
reset()
link.call(next, ctx, "givebadge", { 0x17 }, { op = "givebadge", args = { 0x17 } })
eq(ran[1].cmd.flag, 48, "givebadge $17 is ENGINE_EARTHBADGE")
reset()
vm.scriptVar = 1
link.call(next, ctx, "scalltable", { 1, 2 }, { op = "scalltable", scripts = { "a", "b", "c" }, args = { 1, 2 } })
eq(ran[1].op .. ":" .. ran[1].cmd.script, "scall:b", "scalltable calls the script wScriptVar names")
reset()
link.call(next, ctx, "showcrytext", {}, { op = "showcrytext", text = "t", species = 25 })
eq(ran[1].op .. "," .. ran[2].op .. "," .. ran[3].op, "writetext,cry,waitsfx", "showcrytext: text, cry, wait")
eq(ran[2].cmd.id, 25, "the cry is the species'")
reset()
vm.scriptVar = 3
link.call(next, ctx, "setquantity", {}, { op = "setquantity" })
eq(vm.stringBuffer, "3", "setquantity puts the number in the buffer")
eq(vm.cartNum, 3, "setquantity is the number the next line prints (phase 36)")
reset()
link.call(next, ctx, "checkbp", { 0x10, 0 }, { op = "checkbp", args = { 0x10, 0 } })
eq(vm.scriptVar, 2, "no Battle Points: HAVE_LESS")
reset()
eq(link.call(next, ctx, "trainerpic", { 3 }, { op = "trainerpic", args = { 3 } }), nil, "trainerpic is a no-op")
eq(#ran, 0, "that runs nothing")
check(notes[#notes] and notes[#notes]:find("trainerpic") ~= nil, "and says so")
for i = #notes, 1, -1 do notes[i] = nil end

reset()
local jump = link.call(next, ctx, "iftruefwd", { 4 }, { op = "iftruefwd", script = "k" })
eq(ran[1].op, "iftrue", "a forward jump is a plain jump")
eq(jump, nil, "not taken: falls through")
reset()
eq(link.call(next, ctx, "continue", {}, { op = "continue", script = "k" }), "end", "continue is an sjump")
reset()
link.call(next, ctx, "showtext", {}, { op = "showtext", text = "t" })
eq(#ran, 4, "showtext is four commands")
eq(ran[1].op .. "," .. ran[4].op, "opentext,closetext", "opentext ... closetext")
reset()
eq(link.call(next, ctx, "iftrue_jumptextfaceplayer", {}, { text = "t" }), nil, "a false test runs nothing")
eq(#ran, 0, "nothing")
vm.scriptVar = 1
eq(link.call(next, ctx, "iftrue_jumptextfaceplayer", {}, { text = "t" }), "end", "a true test ends the list")
eq(ran[1].op, "jumptextfaceplayer", "in the text")

-- variables
reset()
link.call(next, ctx, "readvar", { 5 }, { op = "readvar", var = 5, args = { 5 } })
eq(ran[1].cmd.var, 0x07, "Polished's VAR_BADGES ($05) is Crystal's $07")
eq(ran[1].args[1], 0x07, "in the operand bytes too")
reset()
link.call(next, ctx, "loadvar", { 3, 1 }, { op = "loadvar", var = 3, args = { 3, 1 } })
eq(ran[1].cmd.var, 0x03, "VAR_BATTLETYPE is the same number")
eq(ran[1].args[2], 1, "the value rides along")
reset()
link.call(next, ctx, "readvar", { 4 }, { op = "readvar", var = 4 })
eq(#ran, 0, "VAR_TIMEOFDAY is answered by the link")
eq(vm.scriptVar, 3, "with Polished's EVE (3)")
reset()
link.call(next, ctx, "readvar", { 0x18 }, { op = "readvar", var = 0x18 })
eq(vm.scriptVar, 0, "a Polished-only variable not kept yet reads 0")

-- checktime on Polished's bits, at EVE
reset()
link.call(next, ctx, "checktime", { 8 }, { op = "checktime", args = { 8 } })
eq(vm.scriptVar, 1, "checktime EVE is true in the evening")
link.call(next, ctx, "checktime", { 2 }, { op = "checktime", args = { 2 } })
eq(vm.scriptVar, 0, "checktime DAY is not")
link.call(next, ctx, "checktime", { 12 }, { op = "checktime", args = { 12 } })
eq(vm.scriptVar, 1, "EVE|NITE is")

-- applyonemovement: a one-step list, translated
reset()
link.call(next, ctx, "applyonemovement", { 0, 0x5b, 0x47 }, { object = 0, steps = { 0x5b, 0x47 } })
eq(ran[1].op, "applymovement", "applyonemovement is an applymovement")
local steps = vm.movements[ran[1].cmd.movement]
eq(steps and steps[1], 0x0d, "of the translated step")
eq(steps and steps[2], 0x47, "and step_end")

-- the Polished-only commands
reset()
link.call(next, ctx, "givespecialitem", { 4 }, {})
eq(vm.stringBuffer, "GEAR", "givespecialitem names the item from the cache")
eq(ran[1].op, "showRaw", "shows the got-the-item text")
eq(ran[1].text, "GOT GEAR!", "with the name in it")
eq(ran[2].op .. "," .. ran[3].op, "playsound,waitsfx", "then the jingle")
reset()
link.call(next, ctx, "setval16", { 15, 32 }, {})
eq(vm.scriptVar, 15, "setval16's low byte is the script variable")
eq(vm.cartScriptVarHigh, 32, "and the high byte is kept")
reset()
link.call(next, ctx, "checkkeyitem", { 15 }, {})
eq(ran[1].op, "checkitem", "a key item is checked as the engine's item of the same name")
eq(ran[1].cmd.item, 0x82, "by index")
reset()
link.call(next, ctx, "verbosegivekeyitem", { 15 }, {})
eq(ran[1].op .. ":" .. tostring(ran[1].cmd.quantity), "verbosegiveitem:1", "given one")
reset()
vm.scriptVar = 1
link.call(next, ctx, "checkkeyitem", { 99 }, {})
eq(#ran, 0, "a key item the engine does not have runs nothing")
eq(vm.scriptVar, 0, "and reads as not held")
check(#notes == 1, "and says so once")


-- items, TMs and marts by name (phase 3, PR 4)
reset()
link.call(next, ctx, "verbosegiveitem", { 18, 3 }, { op = "verbosegiveitem", item = 18, quantity = 3, args = { 18, 3 } })
eq(ran[1].cmd.item .. "x" .. ran[1].cmd.quantity, "18x3", "verbosegiveitem: Polished's item by name, with its quantity")
reset()
vm.scriptVar = 1
link.call(next, ctx, "checkitem", { 68 }, { op = "checkitem", item = 68, args = { 68 } })
eq(#ran .. "/" .. vm.scriptVar, "0/0", "an item the engine lacks reads as not held")
reset()
link.call(next, ctx, "giveitem", nil, { op = "giveitem", item = 68, quantity = 1 })
eq(ran[1].cmd.item, 68, "the engine's own rows (no operand bytes) are its numbers already")
reset()
link.call(next, ctx, "giveitem", { 0xff, 1 }, { op = "giveitem", item = 0xff, args = { 0xff, 1 } })
eq(ran[1].cmd.item, 0xff, "ITEM_FROM_MEM goes through")
reset()
link.call(next, ctx, "verbosegiveitemvar", { 18, 19 }, { op = "verbosegiveitemvar", args = { 18, 19 } })
eq(ran[1].args[1] .. "," .. ran[1].args[2], "18,22",
  "verbosegiveitemvar renames its variable to Crystal's (VAR_KURT_APRICORNS $13 -> $16)")
reset()
link.call(next, ctx, "verbosegivetmhm", { 50 }, { op = "verbosegivetmhm", args = { 50 } })
eq(ran[1].op .. ":" .. ran[1].cmd.item, "verbosegiveitem:336", "verbosegivetmhm gives the TM item (0-based constant)")
reset()
link.call(next, ctx, "gettmhmname", { 50, 1 }, { op = "gettmhmname", args = { 50, 1 } })
eq(ran[1].op .. ":" .. ran[1].args[1] .. ":" .. ran[1].args[2], "getitemname:336:1", "gettmhmname names the TM")

local martLists = { lists = {} }
local Items = dofile("cart/runtime/Items.lua")
Items.state = { martTypes = { "MARTTYPE_STANDARD", "MARTTYPE_BITTER", "MARTTYPE_BARGAIN", "MARTTYPE_PHARMACY",
  "MARTTYPE_ROOFTOP", "MARTTYPE_SILPH", "MARTTYPE_ADVENTURER", "MARTTYPE_INFORMAL", "MARTTYPE_BAZAAR",
  "MARTTYPE_TM", "MARTTYPE_BLUECARD", "MARTTYPE_BP", "MARTTYPE_EXP_CANDY" },
  lists = { [0] = { "POTION" }, [35] = { "ULTRA_BALL" } }, special = {} }
local martLink = ScriptLink.new({ period = function() return "DAY" end, world = function() return nil end,
  itemsModule = Items, marts = function() return martLists end, note = function() end })
reset()
martLink.call(next, ctx, "pokemart", { 0, 0 }, { op = "pokemart", martType = 0, martId = 0, args = { 0, 0 } })
eq(ran[1].cmd.martType .. "/" .. ran[1].cmd.martId, "0/0", "Cherrygrove's mart is the engine's mart 0")
reset()
martLink.call(next, ctx, "pokemart", { 5, 35 }, { op = "pokemart", martType = 5, martId = 35, args = { 5, 35 } })
eq(ran[1].cmd.martType .. "/" .. ran[1].cmd.martId, "5/33",
  "a later mart is staged in slot 33, Silph as its own dialog")
eq(martLists.lists[34] and martLists.lists[34][1], "ULTRA_BALL", "with its list")
reset()
martLink.call(next, ctx, "pokemart", { 11, 38 }, { op = "pokemart", martType = 11, martId = 38, args = { 11, 38 } })
eq(#ran, 0, "a BP mart does not open")

reset()
link.call(next, ctx, "writetext", {}, { op = "writetext", text = "t" })
eq(ran[1].op, "writetext", "any other command goes straight through")

-- ---------------------------------------------------------------- initial events

local function newEvents()
  local set = {}
  return { set = function(_, id, v) set[id] = v end, get = function(_, id) return set[id] == true end,
    raw = set }
end
local FakeWorld2 = {}
local seededByEngine = 0
function FakeWorld2.loadPlayerData(self, save)
  self.events = newEvents()
  for id, v in pairs(save.events or {}) do self.events:set(id, v) end
  -- the engine's own seed, under Crystal's flag 54
  if not self.events:get(54) then
    for _, id in ipairs(self.initialEvents) do self.events:set(id, true); seededByEngine = seededByEngine + 1 end
  end
  return self.events
end
InitialEvents.patch(FakeWorld2)
eq(InitialEvents.doneFlag({ 10, 20, 61 }), 61, "Polished's flag is the seed list's last")
local w = setmetatable({ initialEvents = { 1681, 61 }, initialEngineFlags = { 13 }, flags = {} },
  { __index = FakeWorld2 })
function w:setEngineFlag(id, v) self.flags[id] = v end
w:loadPlayerData({ events = {} })
eq(seededByEngine, 0, "the engine's own seed sees an empty list")
check(w.events:get(1681) and w.events:get(61), "a new game is seeded")
check(w.flags[13], "with the engine flags")
eq(#w.initialEvents, 2, "the lists are put back")
w.flags = {}
w:loadPlayerData({ events = { [61] = true } })
check(not w.events:get(1681), "a save past the seed is not seeded again")
check(w.flags[13] == nil, "nor its engine flags")

-- ---------------------------------------------------------------- audio

-- Ids by name (phase 3, PR 3): species past Crystal's, givepoke's item and
-- result, special phone calls.
local save = { party = {} }
local enginePokemon = { CYNDAQUIL = { index = 155 }, SYLVEON = { index = 270 } }
local idLink = ScriptLink.new({ period = function() return "DAY" end,
  world = function() return { game = { save = save } } end,
  pokemon = function() return enginePokemon end,
  polishedPokemon = { CYNDAQUIL = { index = 155 }, SYLVEON = { index = 278 }, WYRDEER = { index = 283 } },
  itemNumbering = { regular = { [68] = "BERRY", [18] = "POTION" }, key = {}, machine = {} },
  engineItems = function() return { POTION = { index = 18 }, S_S_TICKET = { index = 68 } } end,
  polishedSpecialCalls = { "SPECIALCALL_NONE", "SPECIALCALL_POKERUS", "SPECIALCALL_ROBBED",
    "SPECIALCALL_ASSISTANT", "SPECIALCALL_WEIRDBROADCAST", "SPECIALCALL_SSTICKET",
    "SPECIALCALL_BIKESHOP", "SPECIALCALL_WORRIED", "SPECIALCALL_MASTERBALL",
    "SPECIALCALL_YELLOWFOREST" },
  engineSpecialCalls = { SPECIALCALL_NONE = 0, SPECIALCALL_ROBBED = 2, SPECIALCALL_MASTERBALL = 8 },
  note = function(fmt, ...) notes[#notes + 1] = fmt:format(...) end })
eq(idLink.species(155), 155, "a Johto species keeps its number")
eq(idLink.species(278), 270, "a new one takes the engine's number, by name")
eq(idLink.species(283), nil, "one the engine lacks is nil")
eq(idLink.item(68), nil, "Oran Berry (the engine's BERRY, absent here) is not Crystal's item 68 (the S.S. Ticket)")
eq(idLink.item(18), 18, "Potion is Potion")
reset()
idLink.call(next, ctx, "getmonname", { 22, 33, 0 }, { op = "getmonname", species = 278, args = { 22, 33, 0 } })
eq(ran[1].cmd.species, 270, "getmonname by name")
reset()
idLink.call(next, ctx, "cry", { 22, 33 }, { op = "cry", id = 278, species = 278, args = { 22, 33 } })
eq(ran[1].cmd.id .. "/" .. ran[1].cmd.species, "270/270", "cry by name")
reset()
idLink.call(next, ctx, "checkpoke", { 27, 33 }, { op = "checkpoke", species = 283, args = { 27, 33 } })
eq(#ran .. "/" .. vm.scriptVar, "0/0", "checkpoke of a species the engine lacks answers no")
reset()
vm.scriptVar = 1
local givenNext = function(c, op, args, cmd)
  next(c, op, args, cmd)
  save.party[#save.party + 1] = { species = cmd.species }
end
idLink.call(givenNext, ctx, "givepoke", {}, { op = "givepoke", species = 155, level = 5, item = 68, trainer = 0 })
eq(ran[1].cmd.item, 0, "givepoke: a held item the engine lacks is dropped")
eq(ran[1].cmd.species, 155, "the species goes through")
eq(vm.scriptVar, 1, "and Polished's result says it went into the party")
reset()
vm.scriptVar = 1
idLink.call(next, ctx, "givepoke", {}, { op = "givepoke", species = 155, level = 5, item = 18, trainer = 0 })
eq(ran[1].cmd.item, 18, "a held item the engine has is kept")
eq(vm.scriptVar, 0, "no room: 0")
reset()
idLink.call(next, ctx, "specialphonecall", { 8, 0 }, { op = "specialphonecall", call = 8, args = { 8, 0 } })
eq(ran[1].cmd.call, 8, "a call both games have keeps its name (Master Ball)")
reset()
idLink.call(next, ctx, "specialphonecall", { 9, 0 }, { op = "specialphonecall", call = 9, args = { 9, 0 } })
eq(#ran, 0, "a Polished-only call is dropped")

-- Song ids pass through since phase 3: audio.musicOrder is Polished's
-- (Audio.lua).  Effect ids are renamed: audio.sfxOrder is Crystal's, with
-- Polished's own effects after it.
local crystalSfx = { "Sfx_DexFanfare50To79", "Sfx_Item", "Sfx_CaughtMon", "Sfx_Save", "Sfx_BallWobble" }
local polishedSfx = { "Sfx_DexFanfare50To79", "Sfx_Item", "Sfx_Save", "Sfx_BallWiggle", "Sfx_PolishedOnly" }
local merged = Audio.sfxOrder(crystalSfx, polishedSfx)
eq(table.concat(merged, ","),
  "Sfx_DexFanfare50To79,Sfx_Item,Sfx_CaughtMon,Sfx_Save,Sfx_BallWobble,Sfx_BallWiggle,Sfx_PolishedOnly",
  "Crystal's effects keep their ids; Polished's own come after")
local engineAudio = { sfxOrder = merged }
local audioLink = ScriptLink.new({ period = function() return "DAY" end, world = function() end,
  note = function() end, polishedSfxOrder = polishedSfx, engineAudio = function() return engineAudio end })
reset()
audioLink.call(next, ctx, "playmusic", { 130 }, { op = "playmusic", id = 130, args = { 130 } })
eq(ran[1].cmd.id, 130, "playmusic keeps Polished's id")
reset()
audioLink.call(next, ctx, "musicfadeout", { 3, 16 }, { op = "musicfadeout", id = 3, fade = 16, args = { 3, 16 } })
eq(ran[1].cmd.id .. "," .. ran[1].cmd.fade, "3,16", "musicfadeout too, with its fade")
reset()
audioLink.call(next, ctx, "playsound", { 2 }, { op = "playsound", id = 2, args = { 2 } })
eq(ran[1].cmd.id .. "," .. ran[1].args[1], "3,3", "playsound: Polished's Sfx_Save (2) is the engine's 3")
reset()
audioLink.call(next, ctx, "playsound", { 4 }, { op = "playsound", id = 4, args = { 4 } })
eq(ran[1].cmd.id, 6, "a Polished-only effect plays from after Crystal's")
reset()
audioLink.call(next, ctx, "playsound", { 40 }, { op = "playsound", id = 40, args = { 40 } })
eq(#ran, 0, "an id with no label is dropped")
reset()
-- A row the engine built (an item ball's pickup): no operand bytes, the
-- engine's id already, kept as it is (playtest: a TM ball's jingle).
audioLink.call(next, ctx, "playsound", {}, { op = "playsound", id = 2 })
eq(ran[1] and ran[1].cmd.id, 2, "an engine-built playsound keeps its id")

-- A TM ball's SFX_GET_TM drains the effect still going first (the engine's
-- PlaySFX drops an effect whose id is above the sounding one's: playtest,
-- the TM balls rang nothing).
do
  local Sound = require("src.core.Sound")
  local drained = 0
  local waitSfxDone = Sound.waitSfxDone
  Sound.waitSfxDone = function() drained = drained + 1 end
  reset()
  audioLink.call(next, ctx, "playsound", {}, { op = "playsound", id = 0x9b, drainSfx = true })
  eq(drained .. ":" .. (ran[1] and ran[1].cmd.id or "-"), "1:155", "a drainSfx row drains, then plays its id")
  reset()
  audioLink.call(next, ctx, "playsound", {}, { op = "playsound", id = 1 })
  eq(drained, 1, "a plain engine row does not")
  -- verbosegivekeyitem: Polished's GiveKeyItemScript rings SFX_KEY_ITEM.
  local named = {}
  local world = { playSfxNamed = function(_, name, id) named[#named + 1] = name .. ":" .. tostring(id) end }
  local keyLink = ScriptLink.new({ period = function() return "DAY" end, world = function() return world end,
    note = function() end, items = { MYSTERY_EGG = { index = 0x82 } },
    itemNumbering = { regular = {}, key = { [15] = "MYSTERY_EGG" }, machine = {} } })
  local during
  local function giveNext(c, op, args, cmd)
    during = c.vm.specialSound
    if c.vm.specialSound then c.vm:specialSound(cmd.item) end
    return next(c, op, args, cmd)
  end
  reset()
  keyLink.call(giveNext, ctx, "verbosegivekeyitem", { 15 }, { op = "verbosegivekeyitem", args = { 15 } })
  eq(ran[1] and ran[1].op, "verbosegiveitem", "the key item is given by the engine's give")
  eq(table.concat(named, ","), "Sfx_KeyItem:" .. ScriptLink.SFX_KEY_ITEM, "with Sfx_KeyItem for its jingle")
  eq(drained, 2, "after a drain, as the engine's specialsound")
  check(during ~= nil and vm.specialSound == nil, "the VM's specialSound is swapped for the row only")
  Sound.waitSfxDone = waitSfxDone
end

-- The cut trees: AskCutTreeScript's `callasm HasCutAvailable` answers 0
-- (can cut) or 1, as Polished's routine would.
local hive = function(save2, name) return name == "HIVE" and save2.hive == true end
local dex = { BELLSPROUT = { tmhm = { "CUT" } }, CYNDAQUIL = { tmhm = { "EMBER" } } }
check(not ScriptLink.canCut({ party = { { species = "CYNDAQUIL", moves = { "CUT" } } } }, dex, hive),
  "no Hive Badge: no Cut")
check(ScriptLink.canCut({ hive = true, party = { { species = "CYNDAQUIL", moves = { { id = "CUT" } } } } }, dex, hive),
  "a mon that knows Cut and the badge: Cut")
check(not ScriptLink.canCut({ hive = true, party = { { species = "BELLSPROUT", moves = {} } } }, dex, hive),
  "a mon that could learn it but no HM: no Cut")
check(ScriptLink.canCut({ hive = true, inventory = { HM_CUT = 1 }, party = { { species = "BELLSPROUT", moves = {} } } }, dex, hive),
  "the HM in the bag and a mon that can learn it: Cut (Polished's rule)")
check(not ScriptLink.canCut({ hive = true, inventory = { HM_CUT = 1 }, party = { { species = "CYNDAQUIL", moves = {} } } }, dex, hive),
  "the HM and no mon that can learn it: no Cut")
local cutSave = { party = { { species = "CYNDAQUIL", moves = { "EMBER" } } } }
local cutLink = ScriptLink.new({ period = function() return "DAY" end, note = function() end,
  world = function() return { game = { save = cutSave } } end, polishedPokemon = dex, hasBadge = hive })
reset()
vm.scriptVar = 0
local hasCut = Addresses.operands(Addresses.routines.HasCutAvailable)
cutLink.call(next, ctx, "callasm", hasCut, { op = "callasm", args = hasCut })
eq(vm.scriptVar, 1, "HasCutAvailable without Cut: 1, the tree says it can be cut")
eq(#ran, 0, "and the engine's no-op does not run")
cutSave.hive, cutSave.party[1].moves = true, { "CUT" }
cutLink.call(next, ctx, "callasm", hasCut, { op = "callasm", args = hasCut })
eq(vm.scriptVar, 0, "with Cut and the badge: 0")
reset()
cutLink.call(next, ctx, "callasm", { 3, 0x63, 0x4f }, { op = "callasm", args = { 3, 0x63, 0x4f } })
eq(#ran, 1, "any other callasm is the engine's")

-- The fruit trees: a sheet per facing, the object on its kind's sheet.
local FruitTrees = dofile("cart/runtime/FruitTrees.lua")
local fx, fy = FruitTrees.tileOrigin(0x05)
eq(fx .. "," .. fy, "8,16", "tile $05 is the second frame's top right")
fx, fy = FruitTrees.tileOrigin(0x07)
eq(fx .. "," .. fy, "8,24", "tile $07 its bottom right")
eq(FruitTrees.kindFor(7) .. "," .. FruitTrees.kindFor(8), "APRICORN,BERRY", "apricorns before FIRST_BERRY_TREE")
local spr = {
  SPRITE_BLANK_FRUIT = { id = "SPRITE_BLANK_FRUIT", image = "assets/generated/sprites/blank_fruit.png", frames = 3 },
  SPRITE_BALL_CUT_TREE = { id = "SPRITE_BALL_CUT_TREE", image = "assets/generated/sprites/ball_cut_tree.png",
    paletteId = 57 } }
local fruitMaps = { ROUTE_29 = { objects = {
  { polishedMovement = "SPRITEMOVEDATA_FRUIT", movement = 1, sprite = "SPRITE_BLANK_FRUIT",
    command = { op = "fruittree", args = { 8, 68 } } },
  { polishedMovement = "SPRITEMOVEDATA_STANDING_DOWN", sprite = "SPRITE_BALL_CUT_TREE" },
} } }
eq(FruitTrees.apply(spr, fruitMaps), 1, "one fruit tree")
local fruitObj = fruitMaps.ROUTE_29.objects[1]
eq(fruitObj.sprite, "SPRITE_CART_FRUIT_BERRY", "on the berry sheet")
eq(spr.SPRITE_CART_FRUIT_PICKED.image, "assets/generated/sprites/cart_fruit_picked.png",
  "the bare sheet beside the source")
eq(fruitMaps.ROUTE_29.objects[2].sprite, "SPRITE_BALL_CUT_TREE", "an item ball keeps the ball")
eq(FruitTrees.wanted(fruitObj, true), "SPRITE_CART_FRUIT_PICKED", "a picked tree is bare")
eq(FruitTrees.apply(spr, fruitMaps), 0, "running it twice changes nothing")
eq(spr.SPRITE_CART_FRUIT_SOIL.paletteId, 4, "the garden's soft soil wears the brown palette")
eq(spr.SPRITE_CART_FRUIT_GROWING.paletteId, 57, "and its trees the cut tree's")
-- The soft soil sheet: the mound in the source's shades, at each frame's bottom.
local function fakeImage(w2, h)
  local px = {}
  return { getWidth = function() return w2 end, getHeight = function() return h end,
    getPixel = function(_, x, y) local p = px[y * w2 + x] or { 1, 1, 1, 1 } return p[1], p[2], p[3], p[4] end,
    setPixel = function(_, x, y, r, g, b, a) px[y * w2 + x] = { r, g, b, a } end,
    mapPixel = function(self, fn) for y = 0, h - 1 do for x = 0, w2 - 1 do self:setPixel(x, y, fn(x, y)) end end end }
end
local fruitSource = fakeImage(16, 48)
fruitSource:setPixel(0, 0, 0.6, 0.6, 0.6, 1)
fruitSource:setPixel(1, 0, 0.3, 0.3, 0.3, 1)
fruitSource:setPixel(2, 0, 0, 0, 0, 1)
local soil = FruitTrees.bake(fakeImage(16, 48), "SOIL", fakeImage, fruitSource)
eq(soil:getPixel(0, 0), 1, "the soil sheet's top is blank")
eq(soil:getPixel(0, 11), 0, "its mound's edge is the darkest shade")
eq(soil:getPixel(1, 11), 0.3, "its fill the middle one")
eq(soil:getPixel(6, 32 + 9), 0.6, "speckled with the lightest, in every frame")

-- RockItemEncounter (data/items/rock_items.asm): a 0-255 roll down the
-- chance column; the weights fill the byte, NO_ITEM's band is 206-255.
do
  local sum = 0
  for _, row in ipairs(ScriptLink.ROCK_ITEMS) do sum = sum + row[1] end
  eq(sum, 256, "the rock items' weights fill the byte")
  eq(ScriptLink.rockItem(0), "HELIX_FOSSIL", "0: Helix Fossil")
  eq(ScriptLink.rockItem(3), "BIG_NUGGET", "3: Big Nugget")
  eq(ScriptLink.rockItem(141), "PEARL", "141: Pearl's top")
  eq(ScriptLink.rockItem(142), "BRICK_PIECE", "142: Brick Piece's first")
  eq(ScriptLink.rockItem(205), "BRICK_PIECE", "205: Brick Piece's last")
  eq(ScriptLink.rockItem(206), nil, "206: nothing")
  eq(ScriptLink.rockItem(255), nil, "255: nothing")
  eq(ScriptLink.ASM[Addresses.routines.RockItemEncounter], "RockItemEncounter", "the callasm is answered")
end

-- The Great Tree's lures (playtest 2026-12-07): CheckForLures' bits and
-- SetUpLureMenu's rows, whose answers the script's ifequal ladder reads
-- (1 Moltres, 2 Articuno, 3 Zapdos).
do
  eq(ScriptLink.ASM[Addresses.routines.CheckForLures], "CheckForLures", "CheckForLures is answered")
  eq(ScriptLink.ASM[Addresses.routines.SetUpLureMenu], "SetUpLureMenu", "SetUpLureMenu is answered")
  local function bag(list2)
    local set = {}
    for _, id in ipairs(list2) do set[id] = true end
    return function(id) return set[id] or false end
  end
  eq(ScriptLink.lureMask(bag({})), 0, "no lure: 0, the tree only says its name")
  eq(ScriptLink.lureMask(bag({ "HARSH_LURE" })), 1, "Harsh: bit 0")
  eq(ScriptLink.lureMask(bag({ "POTENT_LURE", "MALIGN_LURE" })), 6, "Potent and Malign: bits 1 and 2")
  eq(ScriptLink.lureMask(bag({ "HARSH_LURE", "POTENT_LURE", "MALIGN_LURE" })), 7, "all three")
  local rows = ScriptLink.lureRows(6)
  eq(#rows, 2, "the menu lists the two the bag holds")
  eq(rows[1].id, "POTENT_LURE", "Potent first")
  eq(rows[1].n, 2, "Potent answers 2 (Articuno)")
  eq(rows[2].n, 3, "Malign answers 3 (Zapdos)")
  eq(ScriptLink.lureRows(1)[1].n, 1, "Harsh answers 1 (Moltres)")
  eq(#ScriptLink.lureRows(0), 0, "no lure: no rows")
end

S.finish()
