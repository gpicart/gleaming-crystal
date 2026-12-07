-- The item's icon in the text box (cart/runtime/ui/ItemIcon.lua) on stand-in
-- scripts and records: the load-time fold of the icon specials into their
-- text, the icon each kind of item draws, the engine's pickup lists, and
-- the box the armed command opens.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ItemIcon = dofile("cart/runtime/ui/ItemIcon.lua")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- The fold: a vending machine's list and a grotto's.
local vending = {
  { op = "giveitem", item = 4, args = { 4, 1 } },
  { op = "writetext", text = "18:62e9" },
  { op = "special", special = "ShowItemIcon", id = 153 },
  { op = "playsound", id = 154 },
}
local key = {
  { op = "farwritetext", text = "35:4feb" },
  { op = "special", special = "ShowKeyItemIcon" },
  { op = "playsound" },
}
local other = {
  { op = "special", special = "ShowItemIcon" }, -- no text before it: kept
  { op = "special", special = "HealParty" },
}
local scripts = { ["18:60de"] = vending, ["35:4fcb"] = key, x = other, movements = { 1, 2 } }
eq(ItemIcon.foldSpecials(scripts), 2, "two specials folded")
eq(#vending, 3, "the vending list lost its special row")
eq(vending[2].cartItemIcon, "ShowItemIcon", "the text row carries it")
eq(vending[3].op, "playsound", "the sound follows the text, so the box stays")
eq(key[1].cartItemIcon, "ShowKeyItemIcon", "farwritetext carries the key item form")
eq(#other, 2, "a special with no text before it stays")

-- The icon each record draws.
local ui = {
  itemIcons = { POTION = "HyperPotionIcon", ORAN_BERRY = "OranBerryIcon" },
  itemColors = { POTION = { { 1, 2, 3 }, { 4, 5, 6 } }, ORAN_BERRY = { { 7, 7, 7 }, { 8, 8, 8 } } },
  keyItemIcons = { BICYCLE = "BicycleIcon" },
  keyItemColors = { BICYCLE = { { 9, 9, 9 }, { 10, 10, 10 } } },
  tmIcon = "TMHMIcon",
  tmColors = { FIGHTING = { { 11, 11, 11 }, { 12, 12, 12 } } },
}
local moves = { DYNAMICPUNCH = { type = "FIGHTING" } }
local potion = ItemIcon.lookup(ui, moves, { id = "POTION", polishedId = "POTION", pocket = "ITEM" })
eq(potion and potion.label, "HyperPotionIcon", "Potion's icon")
eq(potion and potion.colors[2][1], 1, "colour 1 is the item's first")
eq(potion and potion.colors[3][1], 4, "colour 2 is the item's second")
eq(potion and potion.colors[1][1], 255, "colour 0 is white")
eq(potion and potion.colors[4][1], 0, "colour 3 is black")
local berry = ItemIcon.lookup(ui, moves, { id = "BERRY", polishedId = "ORAN_BERRY", pocket = "ITEM" })
eq(berry and berry.label, "OranBerryIcon", "a renamed item finds its icon by Polished's id")
local bike = ItemIcon.lookup(ui, moves, { id = "BICYCLE", polishedId = "BICYCLE", pocket = "KEY_ITEM" })
eq(bike and bike.label, "BicycleIcon", "a key item's icon")
eq(bike and bike.colors[2][1], 9, "a key item's colours")
local tm = ItemIcon.lookup(ui, moves, { id = "TM_DYNAMICPUNCH", pocket = "TM_HM", teaches = "DYNAMICPUNCH" })
eq(tm and tm.label, "TMHMIcon", "a TM draws the TM icon")
eq(tm and tm.colors[2][1], 11, "in its move's type colours")
eq(ItemIcon.lookup(ui, moves, { id = "MYSTERY", pocket = "ITEM" }), nil, "no icon, no box change")
eq(ItemIcon.lookup(ui, moves, nil), nil, "no record, no icon")

-- Records by index.
local items = { POTION = { index = 18, polishedId = "POTION", pocket = "ITEM" }, BICYCLE = { index = 7, pocket = "KEY_ITEM" } }
eq(ItemIcon.recordAt(items, 18), items.POTION, "the record at an index")
eq(ItemIcon.recordAt(items, 7).id, "BICYCLE", "a record without an id gets its key")

-- The engine's pickup lists (src/world/gen2/HiddenItems.lua's shapes).
local ball = {
  { op = "getitemname", item = 18 }, { op = "giveitem", item = 18 }, { op = "iffalse" },
  { op = "disappear" }, { op = "opentext" }, { op = "playsound" },
  { op = "rawtext", text = "found", stay = true, hold = 60 }, { op = "itemnotify" },
}
eq(ItemIcon.pickupItem(ball, 7), 18, "the ball's found line shows the item it names")
local noRoom = { { op = "opentext" }, { op = "rawtext" }, { op = "waitbutton" }, { op = "rawtext" } }
eq(ItemIcon.pickupItem(noRoom, 2), nil, "the no-room arm (no pocket line) shows none")

-- The patch: the armed command's first box takes the icon, the next does not.
local TextBox = { new = function() return { isTextBox = true, done = true } end, draw = function() end }
local ctx = { mod = { game = { data = { items = items } } }, ui = ui, moves = moves, graphics = {} }
ItemIcon.patch(ctx, TextBox)
ItemIcon.armed = { vm = { curItem = 18 } }
local first, second = TextBox.new(), TextBox.new()
eq(first.cartItemIcon and first.cartItemIcon.label, "HyperPotionIcon", "the received box shows the icon")
eq(second.cartItemIcon, nil, "the pocket line's box does not")
ItemIcon.armed = { vm = { curItem = 0 }, item = 7 }
eq(TextBox.new().cartItemIcon.label, "BicycleIcon", "a named item wins over wCurItem")
ItemIcon.armed = nil
eq(TextBox.new().cartItemIcon, nil, "an unarmed box has none")

print(("polished cart item icon: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
