-- Phase 10, PR 2: the Ice Path and Blackthorn.  The stone tables
-- (ScriptLink.lua: MAPCALLBACK_STONETABLE's `usestonetable` read as the
-- engine reads `writecmdqueue`, with the cart's object ids), a TM or HM
-- ball's line and sound (Items.lua: FindTMHMInBallScript) and the Move
-- Deleter's lines (Specials.lua: Polished's words through the `strings`
-- registry).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ScriptLink = dofile("cart/runtime/ScriptLink.lua")
local Items = dofile("cart/runtime/Items.lua")
local Specials = dofile("cart/runtime/Specials.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- 1. usestonetable's rows: Polished's objects (from 1) as the cart's (from 2).
local cmd = { op = "usestonetable", stones = {
  { warp = 1, object = 1, scriptKey = "IcePathB1F_BoulderFell1" },
  { warp = 2, object = 4, scriptKey = "IcePathB1F_BoulderFell4" },
  { warp = 3, scriptKey = "no object" },
} }
local rows = ScriptLink.stoneRows(cmd)
eq(#rows, 2, "the rows with a warp, an object and a script")
eq(rows[1].object, 2, "Polished's object 1 is the cart's 2")
eq(rows[2].object, 5, "and 4 is 5")
eq(rows[2].warp, 2, "the warp stays")
eq(rows[1].script, "IcePathB1F_BoulderFell1", "the script by key")
eq(#ScriptLink.stoneRows(nil), 0, "no command, no rows")

-- 2. The queue entry from the map's MAPCALLBACK_STONETABLE.
local world = {
  map = { id = "ICE_PATH_B1F" },
  scripts = { IcePathB1F_Callback = { { op = "checkevent" }, cmd, { op = "endcallback" } } },
  mapCallbackScript = function(_, kind)
    if kind == "MAPCALLBACK_STONETABLE" then return "IcePathB1F_Callback" end
  end,
}
local entry = ScriptLink.stoneTableEntry(world, 2)
eq(entry and entry.kind, 2, "the engine's STONETABLE kind")
eq(entry and #entry.rows, 2, "with the table's rows")
eq(entry and entry.mapId, "ICE_PATH_B1F", "for this map")
eq(entry and entry.extracted, true, "marked as read from the map")
world.mapCallbackScript = function() return nil end
eq(ScriptLink.stoneTableEntry(world, 2), nil, "no stone table callback, no entry")

-- 3. A TM or HM ball: "found HM06 Waterfall!" and SFX_GET_TM.
local data = {
  items = { HM_WATERFALL = { index = 0xf8, tmLabel = "HM06", name = "HM06", teaches = "WATERFALL", pocket = "TM_HM" },
    POTION = { index = 18, name = "Potion" } },
  moves = { WATERFALL = { name = "Waterfall" } },
}
eq(Items.machineName(data)("HM_WATERFALL"), "HM06 Waterfall", "the machine's name, a space, its move's")
eq(Items.machineName(data)("POTION"), "Potion", "no move: the name alone")
local maps = { ICE_PATH_1F = { objects = {
  { typeId = 1, item = 0x50, quantity = 0 },
  { typeId = 1, item = 0x12, quantity = 1 },
} } }
local numbering = { regular = { [0x12] = "POTION" }, key = {}, machine = { [0x50] = "HM_WATERFALL" } }
Items.placeOnMaps(maps, Items.indexOf(data), numbering, Items.machineName(data))
eq(maps.ICE_PATH_1F.objects[1].itemball.item, 0xf8, "the HM's ball holds its engine index")
eq(Items.machineBalls[0xf8], "HM06 Waterfall", "and its line")
eq(Items.machineBalls[18], nil, "a plain item ball has none")

local engineScript = function(item)
  return { { op = "getitemname", item = item }, { op = "giveitem", item = item },
    { op = "playsound", id = 1 }, { op = "rawtext", text = "found" }, { op = "itemnotify" } }
end
local HiddenItems = { ballPickupScript = function(item) return engineScript(item) end }
local Vm = { pocketName = function() end }
Items.patchEngine({
  Bag = { capacity = function() return 20 end }, Game2 = { consumeItem = function() end },
  PackMenu = { POCKETS = {}, rebuild = function() end }, PackGfx = { draw = function() end },
  Chrome = {}, Vm = Vm, HiddenItems = HiddenItems,
})
local tm = HiddenItems.ballPickupScript(0xf8, 1, 3, function(label, id) return label == "Sfx_GetTm" and 0x77 or id end)
eq(tm[1].op, "getstring", "the HM's ball names it by the line")
eq(tm[1].string, "HM06 Waterfall", "\"HM06 Waterfall\"")
eq(tm[2].op, "giveitem", "and gives it as before")
eq(tm[3].id, 0x77, "with SFX_GET_TM, by this cache's label")
eq(tm[3].drainSfx, true, "draining the effect still going first")
eq(tm[5].op, "itemnotify", "and the pocket line")
local plain = HiddenItems.ballPickupScript(18, 1, 3)
eq(plain[1].op, "getitemname", "a plain ball is the engine's")
eq(plain[3].id, 1, "with its own sound")
eq(plain[3].drainSfx, nil, "and no drain")

-- 4. The Move Deleter's lines: gen1recomp v0.4.7 prints them from the ROM's
-- text by Polished's own label names (_DeleterIntroText ...), so the routing's
-- rom_text merge gives Polished's wording with no override (phase 35, PR 3).
local src = io.open(".upstream/src/script/gen2/Specials.lua"):read("*a")
for _, label in ipairs({ "_DeleterIntroText", "_DeleterNoComeAgainText", "_DeleterAskWhichMonText",
    "_DeleterEggText", "_MoveKnowsOneText", "_DeleterAskWhichMoveText", "_AskDeleteMoveText",
    "_DeleterForgotMoveText" }) do
  eq(src:find('"' .. label .. '"', 1, true) ~= nil, true, "the engine prints " .. label)
end

print(("polished_cart_icepath_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
