-- Phase 10, PR 1: the debts.  Polished's Whirlpool (FieldMoveRules.lua:
-- WhirlpoolBlockPointers on the cart's tileset names, the two slow steps
-- through the whirlpool) and the Department Store 5F twin's daily Berry
-- (ScriptLink.lua: `addval FIRST_BERRY` makes an item number the rows after
-- it read as the engine's index).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local FieldMoveRules = dofile("cart/runtime/FieldMoveRules.lua")
local ScriptLink = dofile("cart/runtime/ScriptLink.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- 1. WhirlpoolBlockPointers: each whirlpool block is its own replacement.
eq(FieldMoveRules.whirlpoolBlock("TILESET_JOHTO_MODERN@OLIVINE", 0x83), 0x83,
  "Route 41's modern Johto whirlpool block stays")
eq(FieldMoveRules.whirlpoolBlock("TILESET_JOHTO_MODERN", 0x83), 0x83, "with or without the roof variant")
eq(FieldMoveRules.whirlpoolBlock("TILESET_JOHTO_TRADITIONAL@ECRUTEAK", 0x07), 0x07, "the traditional tileset's $07")
eq(FieldMoveRules.whirlpoolBlock("TILESET_JOHTO_OVERCAST", 0x07), 0x07, "and the overcast one's")
eq(FieldMoveRules.whirlpoolBlock("TILESET_JOHTO_MODERN", 0x07), nil, "$07 is no whirlpool in the modern tileset")
eq(FieldMoveRules.whirlpoolBlock("TILESET_KANTO", 0x07), nil, "Kanto has none")
eq(FieldMoveRules.whirlpoolBlock(nil, 0x07), nil, "no tileset, no whirlpool")

-- 2. Script_AutoWhirlpool's movement: two slow steps, then step_end.
local down = FieldMoveRules.whirlpoolMovement("down")
eq(#down, 3, "two steps and the end")
eq(down[1], 0x08, "slow_step DOWN")
eq(down[2], 0x08, "twice")
eq(down[3], 0x47, "step_end")
eq(FieldMoveRules.whirlpoolMovement("up")[1], 0x09, "slow_step UP")
eq(FieldMoveRules.whirlpoolMovement("left")[1], 0x0a, "slow_step LEFT")
eq(FieldMoveRules.whirlpoolMovement("right")[1], 0x0b, "slow_step RIGHT")
eq(FieldMoveRules.whirlpoolMovement(nil), nil, "no facing, no movement")

-- 3. The twin's Berry: random NUM_BERRIES, addval FIRST_BERRY, getitemname
-- USE_SCRIPT_VAR, verbosegiveitem ITEM_FROM_MEM.  Polished's Cheri Berry is
-- $3e; the engine calls it PRZCUREBERRY.
local ran = {}
local vm = { scriptVar = 0 }
local ctx = { vm = vm }
local function next(_, op, args, cmd)
  ran[#ran + 1] = { op = op, args = args, cmd = cmd }
  if op == "addval" then vm.scriptVar = (vm.scriptVar + args[1]) % 256 end
end
local link = ScriptLink.new({
  period = function() return "DAY" end,
  world = function() return nil end,
  items = { PRZCUREBERRY = { index = 0x9a }, LANSAT_BERRY = { index = 0x1a3 }, POTION = { index = 18 } },
  itemNumbering = { regular = { [0x12] = "POTION", [0x3e] = "PRZCUREBERRY", [0x5b] = "LANSAT_BERRY" }, key = {}, machine = {} },
  note = function() end,
})
vm.scriptVar = 0x5b - 0x3e
link.call(next, ctx, "addval", { 0x3e }, { op = "addval", args = { 0x3e } })
link.call(next, ctx, "getitemname", { 0, 3 }, { op = "getitemname", item = 0, args = { 0, 3 } })
eq(ran[2].args[1], 0x1a3, "getitemname USE_SCRIPT_VAR names the engine's Lansat Berry (past 255)")
eq(ran[2].args[2], 3, "into the buffer the script asked for")
link.call(next, ctx, "verbosegiveitem", { 0xff, 1 }, { op = "verbosegiveitem", item = 0xff, args = { 0xff, 1 } })
eq(ran[3].cmd.item, 0x1a3, "verbosegiveitem ITEM_FROM_MEM gives it")
eq(ran[3].args[2], 1, "one")
ran = {}
vm.scriptVar = 5
link.call(next, ctx, "verbosegiveitem", { 0xff, 1 }, { op = "verbosegiveitem", item = 0xff, args = { 0xff, 1 } })
eq(ran[1].args[1], 0xff, "after the give, ITEM_FROM_MEM is the engine's again (the officer's prize, the fruit trees)")
ran = {}
link.call(next, ctx, "addval", { 2 }, { op = "addval", args = { 2 } })
link.call(next, ctx, "verbosegiveitem", { 0xff, 1 }, { op = "verbosegiveitem", item = 0xff, args = { 0xff, 1 } })
eq(ran[2].args[1], 0xff, "another addval makes no item")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
