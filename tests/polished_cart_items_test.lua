-- The cart's items, bag, marts and map items (cart/runtime/Items.lua), and
-- the scripts Objects.lua gives command and Pokemon objects.  Stand-in data
-- only; the counts on a real cache are in cart/tests/drivers/items.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Items = dofile("cart/runtime/Items.lua")
local Objects = dofile("cart/runtime/Objects.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ---------------------------------------------------------------- numbering

local polished = {
  POTION = { index = 18, name = "Potion", price = 200, pocket = "MEDICINE", heldEffect = "HELD_NONE" },
  ORAN_BERRY = { index = 68, name = "Oran Berry", price = 20, pocket = "BERRIES",
    heldEffect = "HELD_BERRY", heldParameter = 10 },
  AIR_BALLOON = { index = 166, name = "Air Balloon", price = 4000, pocket = "ITEM" },
  HEAL_BALL = { index = 40, name = "Heal Ball", price = 300, pocket = "BALL" },
  keyItems = {
    BICYCLE = { index = 1, name = "Bicycle", selectable = true },
    SHINY_CHARM = { index = 30, name = "Shiny Charm" },
  },
  machines = {
    { id = "TM_DYNAMICPUNCH", number = 1, label = "TM01", move = "DYNAMICPUNCH" },
    { id = "TM_ROOST", number = 51, label = "TM51", move = "ROOST" },
    { id = "HM_CUT", number = 76, label = "HM01", move = "CUT" },
    { id = "MT_AGILITY", number = 82, label = "MT01", move = "AGILITY" },
  },
  pockets = { "UNUSED_00", "ITEM" }, source = "x", engine = "polished",
}
local numbering = Items.numbering(polished)
eq(numbering.regular[18], "POTION", "an item keeps its id")
eq(numbering.regular[68], "BERRY", "a renamed item is Crystal's id")
eq(numbering.key[30], "SHINY_CHARM", "key items by their own number")
eq(numbering.machine[50], "TM_ROOST", "machines by the 0-based constant (Falkner's TM51)")
eq(numbering.machine[81], nil, "move tutors are not items")

-- ---------------------------------------------------------------- records

local engine = {
  POTION = { index = 18, name = "POTION", price = 300, pocket = "ITEM", propertyRaw = 64 },
  BERRY = { index = 173, name = "BERRY", price = 10, pocket = "ITEM", heldEffect = "HELD_BERRY" },
  BICYCLE = { index = 7, name = "BICYCLE", pocket = "KEY_ITEM" },
  TM_DYNAMICPUNCH = { index = 191, name = "TM01", pocket = "TM_HM", tmNumber = 1, price = 3000 },
}
local marts = { lists = { { id = "MART_GOLDENROD_5F_TM", items = { { item = "TM_ROOST", price = 20000 } } } } }
local records = Items.records(polished, marts, function(id) return engine[id] end)
local byId = {}
for i, entry in ipairs(records) do byId[entry.id] = entry; entry.order = i end
eq(#records, 9 + #require("cart.runtime.Teachables").machines(),
  "four items, two key items, three machines, the cart's new TMs")
local potion = byId.POTION.record
eq(potion.index, 18, "an engine item keeps its index")
eq(potion.name .. "/" .. potion.price, "Potion/200", "with Polished's name and price")
eq(potion.pocket, "MEDICINE", "in Polished's pocket")
eq(potion.propertyRaw, 64, "and the engine's other fields")
local berry = byId.BERRY.record
eq(berry.name .. "/" .. berry.index .. "/" .. berry.pocket, "Oran Berry/173/BERRIES",
  "the Oran Berry is Crystal's BERRY, named and pocketed as Polished's")
eq(berry.polishedId, "ORAN_BERRY", "it remembers Polished's id")
check(byId.AIR_BALLOON.base == nil and byId.AIR_BALLOON.record.index == nil, "a new item takes the engine's next index")
check(byId.POTION.order < byId.HEAL_BALL.order and byId.HEAL_BALL.order < byId.BERRY.order,
  "new items go in in Polished's order")
eq(byId.SHINY_CHARM.record.pocket .. "/" .. tostring(byId.SHINY_CHARM.record.canToss), "KEY_ITEM/false",
  "a key item is not tossable")
eq(byId.BICYCLE.record.canSelect, true, "a selectable key item can be registered")
local roost = byId.TM_ROOST.record
eq(roost.tmNumber .. "/" .. roost.tmLabel .. "/" .. roost.teaches, "51/TM51/ROOST", "a TM carries its number and move")
eq(roost.price, 20000, "priced as its mart sells it")
eq(byId.TM_DYNAMICPUNCH.record.price, 0, "a TM no mart sells is not sold back")
eq(byId.TM_DYNAMICPUNCH.record.index, 191, "Crystal's TM01 keeps its index")
check(byId.MT_AGILITY == nil, "no tutor items")
eq(byId.HM_CUT.record.tmNumber, 176, "an HM sorts after every TM (HM01: 100 + 76)")
eq(byId.HM_CUT.record.tmLabel, "HM01", "and keeps its label")
local liq = byId.TM_LIQUIDATION and byId.TM_LIQUIDATION.record
check(liq ~= nil, "the cart's TM76 is an item")
if liq then
  eq(liq.tmNumber .. "/" .. liq.tmLabel .. "/" .. liq.teaches .. "/" .. liq.pocket, "76/TM76/LIQUIDATION/TM_HM",
    "TM76 Liquidation, in the TM pocket")
  eq(liq.fieldMenu .. "/" .. tostring(liq.canToss), "ITEMMENU_PARTY/false", "used on the party, never tossed")
  eq(liq.polishedMachine .. "/" .. liq.polishedId, "76/TM_LIQUIDATION", "the counter and the radar see it")
  check(byId.TM_LIQUIDATION.order > byId.HM_CUT.order, "registered after Polished's machines (no index moves)")
end

-- ---------------------------------------------------------------- HELD ITEMS

-- The bag plan's pocket (docs/dev/bag-plan.md): Polished's ITEM-pocket
-- items with a held effect, and the nine hold-only ones by Polished's id.
local heldTable = {
  LEFTOVERS = { index = 101, name = "Leftovers", pocket = "ITEM", heldEffect = "HELD_LEFTOVERS" },
  EVERSTONE = { index = 102, name = "Everstone", pocket = "ITEM", heldEffect = "HELD_NONE" },
  LEEK = { index = 103, name = "Leek", pocket = "ITEM", heldEffect = "HELD_NONE" },
  FIRE_STONE = { index = 104, name = "Fire Stone", pocket = "ITEM", heldEffect = "HELD_NONE" },
  DRAGON_SCALE = { index = 105, name = "Dragon Scale", pocket = "ITEM", heldEffect = "HELD_NONE" },
  X_ATTACK = { index = 106, name = "X Attack", pocket = "ITEM", heldEffect = "HELD_NONE" },
  SITRUS_BERRY = { index = 107, name = "Sitrus Berry", pocket = "BERRIES", heldEffect = "HELD_BERRY" },
  NUMBERED = { index = 108, name = "Numbered", pocket = "ITEM", heldEffect = 0 },
}
local heldRecords = {}
for _, entry in ipairs(Items.records(heldTable, nil, function() return nil end)) do
  heldRecords[entry.id] = entry.record.pocket
end
eq(heldRecords.LEFTOVERS, "HELD", "an item with a held effect goes in HELD")
eq(heldRecords.EVERSTONE, "HELD", "a hold-only item with no held effect in the table too")
eq(heldRecords.STICK, "HELD", "by Polished's id: the Leek is Crystal's STICK")
eq(heldRecords.FIRE_STONE .. "/" .. heldRecords.DRAGON_SCALE .. "/" .. heldRecords.X_ATTACK, "ITEM/ITEM/ITEM",
  "stones, items held to evolve and X items stay in ITEM")
eq(heldRecords.GOLD_BERRY, "BERRIES", "a berry keeps its pocket")
eq(heldRecords.NUMBERED, "ITEM", "a held effect of 0 is none")
check(Items.isHeld({ pocket = "HELD" }), "a record already in HELD is held")
check(not Items.isHeld({ pocket = "MEDICINE", heldEffect = "HELD_LEFTOVERS" }), "only Polished's ITEM pocket splits")
check(not Items.isHeld(nil), "no record, not held")
local nine = 0
for _ in pairs(Items.HOLD_ONLY) do nine = nine + 1 end
eq(nine, 9, "nine hold-only items")

-- ---------------------------------------------------------------- marts

local cacheMarts = {
  lists = {
    { id = "MART_CHERRYGROVE", type = "MARTTYPE_STANDARD", items = { { item = "POTION" }, { item = "PARALYZEHEAL" } } },
  },
  bargain = { { item = "NUGGET", price = 4500 } },
  rooftop = { { { item = "POKE_BALL" } }, { { item = "ULTRA_BALL" } } },
  expCandy = { { item = "EXP_CANDY_XS" } },
}
for i = 2, 44 do cacheMarts.lists[i] = { items = { { item = "ITEM_" .. i } } } end
local lists, bargain, special = Items.martLists(cacheMarts)
eq(lists[0][2], "PARLYZ_HEAL", "mart lists by engine id")
eq(lists[43][1], "ITEM_44", "Polished's 44 marts, 0-based")
eq(bargain[1].item .. "/" .. bargain[1].price, "NUGGET/4500", "the bargain shop keeps its prices")
eq(special.MARTTYPE_ROOFTOP[1], "POKE_BALL", "the rooftop sells its first list")
local state = { lists = lists, special = special }
local written = {}
local function write(slot, ids) written[slot] = ids end
local d, slot = Items.martFor(state, "MARTTYPE_STANDARD", 0, write)
eq(d .. "/" .. slot, "0/0", "a standard mart in its own slot")
d, slot = Items.martFor(state, "MARTTYPE_PHARMACY", 14, write)
eq(d .. "/" .. slot, "3/14", "Cianwood's pharmacy")
d, slot = Items.martFor(state, "MARTTYPE_BAZAAR", 36, write)
eq(d .. "/" .. slot, "8/33", "a later mart is staged in slot 33, as the bazaar's dialog")
eq(written[33] and written[33][1], "ITEM_37", "with its own list")
d, slot = Items.martFor(state, "MARTTYPE_ROOFTOP", 0, write)
eq(slot .. "/" .. written[33][1], "33/POKE_BALL", "the rooftop stages its list")
d, slot = Items.martFor(state, "MARTTYPE_BP", 38, write)
eq(d .. "/" .. slot, Items.MART_DIALOG.MARTTYPE_BP .. "/33", "a BP mart opens (phase 14), its list staged")

-- ---------------------------------------------------------------- maps

local maps = {
  ROUTE_29 = {
    objects = {
      { typeId = 1, item = 18, quantity = 2 },
      { typeId = 1, item = 50, quantity = 0 },
      { typeId = 1, item = 200, quantity = 1 },
      { typeId = 0, scriptKey = "k" },
      { typeId = 1, item = 30, quantity = 0, sight = 11 },
    },
    bgEvents = {
      { polishedEvent = "BGEVENT_ITEM", kind = -1, item = 68, eventFlag = 247 },
      { polishedEvent = "BGEVENT_READ", kind = 0 },
    },
  },
}
local indices = { POTION = 18, BERRY = 173, TM_ROOST = 0x150, SHINY_CHARM = 0x1a0 }
local placed = Items.placeOnMaps(maps, function(id) return indices[id] end, numbering)
local objs = maps.ROUTE_29.objects
eq(objs[1].itemball.item .. "x" .. objs[1].itemball.quantity, "18x2", "an item ball by the engine's index")
eq(objs[2].itemball.item .. "x" .. objs[2].itemball.quantity, "336x1", "a TM ball (quantity 0) holds the TM")
check(objs[3].itemball == nil, "an item the engine lacks stays off")
eq(objs[5].itemball and (objs[5].itemball.item .. "x" .. objs[5].itemball.quantity), "416x1",
  "a key item ball (PLAYEREVENT_KEYITEMBALL) holds the key item, not a TM")
local hidden = maps.ROUTE_29.bgEvents[1]
eq(hidden.kind .. "/" .. hidden.hiddenItem.item .. "/" .. hidden.hiddenItem.event, "7/173/247",
  "a hidden item is Crystal's BGEVENT_ITEM with its flag")
eq(placed.balls .. "/" .. placed.hidden .. "/" .. placed.missing, "3/1/1", "counted")

-- ---------------------------------------------------------------- engine patches

local Bag = { capacity = function(_, pocket) return pocket and 9 or 20 end }
local consumed = {}
local Game2 = { consumeItem = function(_, id) consumed[#consumed + 1] = id end }
local POCKETS = { { id = "ITEM", label = "ITEMS" }, { id = "BALL", label = "POKé BALLS" },
  { id = "KEY_ITEM", label = "KEY ITEMS" }, { id = "TM_HM", label = "TM/HM" } }
local opened = {}
local PackMenu = { POCKETS = POCKETS, new = function(_, opts)
  opened[#opened + 1] = opts.pocket or "-"
  return { cursorStore = { pocket = "KEY_ITEM" }, index = 7, scroll = 3 }
end }
function PackMenu.rebuild(self) self.rows = { { id = "POTION", showCount = false } } end
local drawn, printed = {}, {}
local PackGfx = { draw = function(_, id) drawn[#drawn + 1] = id end }
local Chrome = { box = function() end, printThrough = function(text) printed[#printed + 1] = text end,
  DEFAULT_BOX_PALETTE = 0 }
local Vm = { pocketName = function() return "ITEM POCKET" end }
Items.patchEngine({ Bag = Bag, Game2 = Game2, PackMenu = PackMenu, PackGfx = PackGfx, Chrome = Chrome, Vm = Vm })
local roomData = { items = {} }
for i = 1, 30 do roomData.items["I" .. i] = { pocket = "ITEM" } end
for i = 1, 12 do roomData.items["H" .. i] = { pocket = "HELD" } end
roomData.items.TM01 = { pocket = "TM_HM" }
eq(Bag.capacity(roomData, "ITEM") .. "/" .. Bag.capacity(roomData, nil) .. "/" .. Bag.capacity(roomData, "HELD"),
  "30/30/12", "a pocket has room for every item that lives in it (no pocket is ever full)")
eq(Bag.capacity(roomData, "TM_HM"), 9, "never less than the engine's room")
eq(Bag.capacity(roomData, "OTHER"), 9, "a pocket with no items is the engine's")
roomData.items.I31 = { pocket = "ITEM" }
eq(Bag.capacity(roomData, "ITEM"), 30, "counted once per items table")
local ids = {}
for i, p in ipairs(POCKETS) do ids[i] = p.id end
eq(table.concat(ids, ","), "ITEM,HELD,MEDICINE,BALL,TM_HM,BERRIES,KEY_ITEM",
  "Polished's six pockets in its order, HELD ITEMS second")
eq(POCKETS[2].label, "HELD ITEMS", "the held pocket's label")
PackMenu.new(nil, { give = true })
PackMenu.new(nil, { give = true, pocket = "BERRIES" })
PackMenu.new(nil, {})
eq(table.concat(opened, ","), "HELD,BERRIES,-",
  "Give opens on HELD ITEMS; a named pocket and the START bag keep theirs")
check(POCKETS == PackMenu.POCKETS, "in the pack's own table")
eq(Items.tutorialPocket(POCKETS), "MEDICINE", "Lyra's pack opens on the pocket before the balls")
eq(Items.tutorialPocket({ { id = "ITEM" }, { id = "BALL" } }), "ITEM", "Crystal's order: on ITEMS, as TutorialPack")
eq(Items.tutorialPocket({ { id = "BALL" }, { id = "ITEM" } }), "ITEM", "balls first: the press wraps from the last")
for k in pairs(opened) do opened[k] = nil end
local lesson = PackMenu.new(nil, { tutorial = true, battle = true })
local right
for i, p in ipairs(POCKETS) do if p.id == opened[1] then right = POCKETS[i % #POCKETS + 1].id end end
eq(right, "BALL", "the lesson's one RIGHT press lands on the balls (not on an empty HELD ITEMS)")
eq(tostring(lesson.cursorStore) .. "/" .. lesson.index .. "/" .. lesson.scroll, "nil/1/0",
  "and her pack keeps no memory of the player's pocket or row")
PackMenu.new(nil, { tutorial = true, pocket = "ITEM" })
eq(opened[2], "ITEM", "a named pocket is kept")
local game = { data = { items = { TM_ROOST = { pocket = "TM_HM" }, POTION = { pocket = "MEDICINE" } } } }
Game2.consumeItem(game, "TM_ROOST")
Game2.consumeItem(game, "POTION")
eq(table.concat(consumed, ","), "POTION", "a TM is not used up")
local menu = { pocket = function() return { id = "MEDICINE" } end }
PackMenu.rebuild(menu)
eq(menu.rows[1].showCount, true, "the medicine pocket shows counts")
PackGfx.draw({}, "BERRIES")
eq(drawn[1] .. "/" .. printed[1], "ITEM/BERRY", "the berry pocket draws the item bag with its own plaque")
PackGfx.draw({}, "BALL")
eq(drawn[2], "BALL", "the engine's pockets draw as before")
local vm = { getItemPocketFn = function(i) return i == 1 and "MEDICINE" or "ITEM" end }
eq(Vm.pocketName(vm, 1) .. "/" .. Vm.pocketName(vm, 2), "Med.Pocket/Item Pocket",
  "the pocket's name in text (ItemPocketNames)")
eq(Vm.pocketName({ getItemPocketFn = function() return "HELD" end }, 1), "Held Pocket", "and the held pocket's")
PackMenu.rebuild({ pocket = function() return { id = "HELD" } end })
PackGfx.draw({}, "HELD")
eq(drawn[3] .. "/" .. printed[2], "ITEM/HELD", "the held pocket draws the item bag with its plaque")

-- ---------------------------------------------------------------- objects

local scripts = {}
local def = { objects = {
  { typeId = 5, index = 3, command = { op = "jumptextfaceplayer", text = "2e:652c" } },
  { typeId = 5, index = 4, command = { op = "pokemart", martType = 0, martId = 0 } },
  { typeId = 4, index = 6, text = "2e:65b6", monIcon = { species = 16 } },
  { typeId = 0, index = 1, scriptKey = "2e:60d3" },
} }
local counts = Objects.normalize(def, "CHERRYGROVE_CITY", scripts)
eq(counts.scripted, 3, "command and Pokemon objects get a script")
local key = def.objects[1].scriptKey
eq(key, "cart:obj:CHERRYGROVE_CITY:3", "keyed by map and object")
eq(scripts[key][1].op .. "," .. scripts[key][2].op, "jumptextfaceplayer,end", "the command, then end")
eq(scripts[def.objects[2].scriptKey][1].martId, 0, "with its operands")
local cry = scripts[def.objects[3].scriptKey]
eq(cry[2].text .. "/" .. cry[3].op .. "/" .. cry[3].species, "2e:65b6/cry/16", "a Pokemon says its text and cries")
eq(def.objects[4].scriptKey, "2e:60d3", "a scripted object keeps its own")
eq(Objects.normalize(def, "CHERRYGROVE_CITY", scripts).scripted, 0, "a second pass changes nothing")

print(("polished cart items: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
