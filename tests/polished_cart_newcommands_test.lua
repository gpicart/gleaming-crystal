-- Polished 3.3.0's new script commands, routines, specials and engine
-- bytes: NewCommands.lua, NewSpecials.lua, EngineMemory.lua, Addresses.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Addresses = require("cart.runtime.Addresses")
local NewCommands = require("cart.runtime.NewCommands")
local NewSpecials = require("cart.runtime.NewSpecials")
local EngineMemory = require("cart.runtime.EngineMemory")
local ScriptLink = require("cart.runtime.ScriptLink")
local Specials = require("cart.runtime.Specials")
local Events = require("src.world.gen2.Events")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A link on a small world, and the engine's side of the hook.
local world, noted, warp = nil, nil, 1
local link = ScriptLink.new({ world = function() return world end, period = function() return "DAY" end,
  note = function(fmt, ...) noted = fmt:format(...) end, prevWarp = function() return warp end, specials = Specials })
local events = Events.new()
local vm = { scriptVar = 9 }
local passed = {}
local function engine(ctx, op, _args, cmd)
  passed[#passed + 1] = op
  if op == "checkevent" then ctx.vm.scriptVar = events:get(cmd.event) and 1 or 0 end
  if op == "setevent" then events:set(cmd.event, true) end
  if op == "clearevent" then events:set(cmd.event, false) end
end
local function run(cmd) return link.call(engine, { vm = vm }, cmd.op, cmd.args, cmd) end
local function callasm(label)
  run({ op = "callasm", args = Addresses.operands(Addresses.routines[label]) })
end

-- Addresses: a label that is not there stops the load; every routine the
-- cart lists is one ScriptLink knows.
check(not pcall(function() return Addresses.ram.wNothing end), "an unknown label is an error")
eq(Addresses.word({ args = { 0xe2, 0xd9 } }), Addresses.ram.wFollowInSync, "readmem's operands, low byte first")
eq(Addresses.far({ 0x03, 0x97, 0x52 }), Addresses.routines.HasCutAvailable, "callasm's bank and address")

-- toggleevent.
run({ op = "toggleevent", event = 700, args = { 188, 2 } })
check(events:get(700) and vm.scriptVar == 1, "a clear flag is set: TRUE")
run({ op = "toggleevent", event = 700, args = { 188, 2 } })
check(not events:get(700) and vm.scriptVar == 0, "a set one is cleared: FALSE")

-- nooryes.
local rows = { ["52:4000"] = { { op = "writetext" }, { op = "nooryes" }, { op = "end" } },
  movements = { a = { 1, 2 } } }
eq(NewCommands.translate(rows), 1, "one nooryes")
local ask = rows["52:4000"][2]
eq(ask.op, "yesorno", "read as a yesorno, so its question stays on screen")
world = { stayedTextBox = {} }
run(ask)
check(world.stayedTextBox.defaultNo, "the cursor starts on NO")
world = { stayedTextBox = {} }
run({ op = "yesorno" })
eq(world.stayedTextBox.defaultNo, nil, "a plain yesorno is left alone")

-- digmod.
local out
world = { maps = { SINJOH_RUINS = { warps = { { x = 9, y = 5 } } } },
  rememberOutdoor = function(_, id, x, y) out = ("%s %d,%d"):format(id, x, y) end }
run({ op = "digmod", warp = 1, mapName = "SINJOH_RUINS", args = { 1, 2, 3 } })
eq(out, "SINJOH_RUINS 9,5", "Dig comes out at the warp named")
run({ op = "digmod", warp = 4, mapName = "SINJOH_RUINS", args = { 4, 2, 3 } })
check(noted and noted:find("SINJOH_RUINS"), "no such warp: a note, and the old way out stays")

-- memcall: the script three loadmems pointed at (bank, low, high).
vm.scripts, vm.mem = { ["52:54a8"] = {} }, { [0xd194] = 0x52, [0xd195] = 0xa8, [0xd196] = 0x54 }
local called
local function calls(_, op, _, cmd) called = op .. " " .. tostring(cmd.script) end
local function memcall(low)
  local args = { low, 0xd1 }
  link.call(calls, { vm = vm }, "memcall", args, { op = "memcall", args = args })
end
memcall(0x94)
eq(called, "scall 52:54a8", "memcall runs the script left there")
memcall(0x20)
eq(called, "memcall nil", "no pointer: the engine's own")

-- The routines.
world = { mapScenes = {}, game = { save = { player = { gender = "female" } } } }
callasm("CeruleanCityPrepareRoute24BridgeUnderfoot.thisasm")
eq(world.mapScenes.ROUTE_24, 1, "on Route 24's bridge")
callasm("CeruleanCityPrepareRoute24BridgeOverhead.thisasm")
eq(world.mapScenes.ROUTE_24, 0, "under it")
callasm("DragonShrineTakeTestScene.CheckUsedBackDoor")
check(vm.scriptVar ~= 0, "warp 1 is not the shrine's front door")
warp = 2
callasm("DragonShrineTakeTestScene.CheckUsedBackDoor")
eq(vm.scriptVar, 0, "warp 2 is")
local put = {}
local TextBuffers = require("cart.runtime.TextBuffers")
local realPut = TextBuffers.put
TextBuffers.put = function(_, address, value) put[address] = value end
callasm("DayCare_MeetGrandma.GetPlayerPronouns")
eq(put[Addresses.ram.wStringBuffer3] .. put[Addresses.ram.wStringBuffer4], "girlshe", "Kris's words")
world.game.save.player.gender = "male"
callasm("DayCare_MeetGrandma.GetPlayerPronouns")
eq(put[Addresses.ram.wStringBuffer3] .. put[Addresses.ram.wStringBuffer4], "boyhe", "Chris's words")
TextBuffers.put = realPut

-- The warp the player took, by its number in the map it left.
local maps = { DRAGONS_DEN_B1F = { warps = { { x = 20, y = 3 }, { x = 19, y = 29 } } } }
eq(NewCommands.warpNumber(maps, { fromMap = "DRAGONS_DEN_B1F", warp = { x = 19, y = 29 } }), 2, "the second warp")
eq(NewCommands.warpNumber(maps, { fromMap = "NOWHERE" }), nil, "an unknown map")

-- The bytes the engine owns.
local RAM = Addresses.ram
local place = { variableSprites = { [4] = 0x1c }, playerState = "bike" }
local function read(address) return EngineMemory.read(place, address, function() return "EVE" end) end
eq(read(RAM.wVariableSprites + 4), 0x1c, "a variable sprite's slot")
eq(read(RAM.wVariableSprites + 11), nil, "past the last slot: the script's own byte")
eq(read(RAM.wPlayerState), 2, "on the bike")
eq(read(RAM.wTimeOfDay), 3, "the evening")
place.map, place.mapScenes = { id = "TOP" }, { TOP = 1, BOTTOM = 0 }
eq(read(RAM.wCableCarGatesSceneID), 1, "the scene of the cable car station the player is in")
place.map = { id = "BOTTOM" }
eq(read(RAM.wCableCarGatesSceneID), 0, "each station has its own")
eq(read(RAM.wJackFightCount), nil, "a script's byte is the VM's")

local World = require("src.world.gen2.World")
EngineMemory.install(World, function() return "MORN" end)
eq(World.scriptReadMem(place, RAM.wTimeOfDay), 0, "installed on the engine's World")

-- Eusine.
local E = NewSpecials.EVENT
local function eusine()
  local who = { specials = { world = { events = events } } }
  Specials.HANDLERS.UpdateEusineVisibility(who)
  return ("%d %s %s"):format(who.scriptVar, tostring(not events:get(E.EUSINES_HOUSE_EUSINE)),
    tostring(not events:get(E.TIN_TOWER_1F_EUSINE)))
end
eq(eusine(), "0 false false", "searching: in neither place")
events:set(E.FOUGHT_SUICUNE, true)
eq(eusine(), "1 true false", "after Suicune: at home")
events:set(E.EUSINE_LEFT_CELADON, true)
eq(eusine(), "2 false false", "left Celadon")
events:set(E.EUSINE_HO_OH_ENCOUNTER, true)
eq(eusine(), "3 false true", "at the Tin Tower")
events:set(E.EUSINE_HO_OH_FAREWELL, true)
eq(eusine(), "4 false false", "travelling")

-- An item maniac buys several.
local shown, taken, money
local bag = { NUGGET = 120 }
local shop = { specials = { world = { game = { save = { inventory = bag } }, money = function() return money end,
  setMoney = function(_, _, v) money = v end, takeItem = function(_, index, n) taken = index .. "x" .. n end } },
  showRaw = function(_, text) shown = text end }
local state = Specials.state
state.itemManiacs = require("cart.runtime.ItemManiacs")
local H = Specials.HANDLERS
local realAsk, most = NewSpecials.askQuantity, nil
NewSpecials.askQuantity = function(_, max) most = max return 3 end
state.chosenItem = { id = "NUGGET", index = 36 }
H.GetOreManiacPrice(shop)
H.ItemManiac_SelectQuantity(shop)
check(shop.scriptVar == 1 and most == 99 and shown ~= nil, "asked how many, up to 99")
H.MultiplyMoneyByQuantity(shop)
eq(shop.cartNum, 30000, "the offer is for the three")
H.TakeItemFromMemWithQuantity(shop)
eq(taken, "36x3", "three taken")
money = 5
H.Give_hMoneyTemp(shop)
eq(money, 30005, "and paid")
state.chosenItem, state.chosenQuantity, state.moneyTemp = { id = "NUGGET", index = 36 }, 99, 20000
H.MultiplyMoneyByQuantity(shop)
eq(shop.cartNum, 999999, "MAX_MONEY caps the offer")
NewSpecials.askQuantity = function() return nil end
H.ItemManiac_SelectQuantity(shop)
eq(shop.scriptVar, 0, "B: FALSE")
bag.NUGGET = nil
shown = nil
H.ItemManiac_SelectQuantity(shop)
check(shop.scriptVar == 0 and shown == nil, "none in the bag: FALSE, nothing asked")
NewSpecials.askQuantity = realAsk

-- The happiness rater.
local buffer
local rated = { cartMintTeaMon = { species = "MAREEP", happiness = 220 },
  setStringBuffer = function(_, v) buffer = v end,
  specials = { world = { game = { data = { pokemon = { MAREEP = { name = "Mareep" } } } } } } }
H.GetSelectedPokemonHappiness(rated)
check(rated.scriptVar == 220 and buffer == "Mareep", "the chosen mon's happiness and species")

print(("polished_cart_newcommands_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
