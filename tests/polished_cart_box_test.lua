-- Polished's storage system (cart/runtime/Storage.lua, ui/BillsPC.lua),
-- phase 12, PR 6a, without the ROM: 20 boxes and Polished's names, the
-- grid over the engine's lists (a mon's cell, the first free cell), every
-- rule of SwapStorageBoxSlots (party holes, a full party or box, Mail, the
-- last healthy mon, healing in and out), release, the themes in the save,
-- the cursor's positions and wraps (ManageBoxes, BillsPC_CursorPosValid),
-- the screen's model (menus, deposit, withdraw, switch, across boxes,
-- release, the bag) and its tilemap.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Storage = require("cart.runtime.Storage")
local BillsPC = require("cart.runtime.ui.BillsPC")
-- The ROM's lines, as stand-ins with their slots (RomLines reads the cache).
require("cart.runtime.RomLines").bind({
  BillsPC_MovedToPackText = "Bagged: {STRBUF}{PROMPT}",
  ["BillsPC_Release.WasReleasedOutside"] = "{STRBUF}\nleft\vBye, {STRBUF}{PROMPT}",
}, nil)
local Boxes = require("src.core.gen2.Boxes")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local data = { moves = {}, items = { BERRY = { name = "Oran Berry" }, BICYCLE = { name = "Bicycle", pocket = "KEY_ITEM" } },
  pokemon = {} }
local function mon(species, hp, extra)
  local m = { species = species, level = 5, hp = hp or 20, maxHp = 20, moves = {} }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

-- ------------------------------------------------------------ 20 boxes
local numBoxes, defaultName = Boxes.NUM_BOXES, Boxes.defaultName
Storage.apply({})
eq(Boxes.NUM_BOXES, 20, "Boxes.NUM_BOXES is 20")
eq(Boxes.name({}, 15), "Box 15", "Polished's default name")
eq(Boxes.name({ boxNames = { [3] = "Fire" } }, 3), "Fire", "a given name")
check(#Boxes.box({}, 20) == 0 and Boxes.setCurrent({}, 20), "box 20 is a box")

-- ------------------------------------------------------------ the grid
local save = { party = {}, boxes = {} }
local a, b, c = mon("A"), mon("B"), mon("C")
save.boxes[1] = { a, b, c }
local cells = Storage.grid(save, 1)
check(cells[1] == a and cells[2] == b and cells[3] == c, "cells in list order without boxSlot")
eq(a.boxSlot, 1, "the cell written")
b.boxSlot, c.boxSlot = 7, 7
cells = Storage.grid(save, 1)
check(cells[7] == b and cells[2] == c, "a taken cell: the first free one")
eq(Storage.firstFree(save, 1), 3, "first free cell")
local full = {}
for i = 1, 20 do full[i] = mon("F" .. i) end
save.boxes[2] = full
eq(Storage.firstFree(save, 2), nil, "a full box has no free cell")
check(Storage.get(save, { box = 1, slot = 7 }) == b, "get by cell")

-- ------------------------------------------------------------ the rules
local function fresh()
  local s = { party = { mon("P1"), mon("P2"), mon("P3") }, boxes = { [1] = {}, [2] = {} } }
  s.boxes[1][1] = mon("B1", 0, { boxSlot = 5, status = "psn" })
  return s
end
local s = fresh()
local st, to = Storage.swap(s, { box = 0, slot = 2 }, { box = 1, slot = 0 }, data)
eq(st, Storage.OK, "deposit")
eq(#s.party, 2, "the party has no hole")
eq(s.party[2].species, "P3", "P3 moved up")
eq(to.slot, 1, "deposited to the first free cell")
st = Storage.swap(s, { box = 1, slot = 5 }, { box = 0, slot = 0 }, data)
eq(st, Storage.OK, "withdraw")
eq(s.party[3].species, "B1", "withdrawn to the party's end")
eq(s.party[3].hp, 20, "healed on the way out")
eq(s.party[3].status, nil, "status cleared")
eq(s.party[3].boxSlot, nil, "no cell in the party")
-- Party full.
s = fresh()
for i = 4, 6 do s.party[i] = mon("P" .. i) end
eq(Storage.swap(s, { box = 1, slot = 5 }, { box = 0, slot = 0 }, data), Storage.PARTY_FULL, "the party is full")
-- A box mon onto a party mon: they swap.
st = Storage.swap(s, { box = 1, slot = 5 }, { box = 0, slot = 2 }, data)
eq(st, Storage.OK, "box onto party")
check(s.party[2].species == "B1" and Storage.get(s, { box = 1, slot = 5 }).species == "P2", "swapped in place")
-- Box full.
s = fresh()
s.boxes[2] = {}
for i = 1, 20 do s.boxes[2][i] = mon("F" .. i) end
eq(Storage.swap(s, { box = 0, slot = 1 }, { box = 2, slot = 0 }, data), Storage.BOX_FULL, "the box is full")
-- Mail.
s = fresh()
s.party[1].item = "FLOWER_MAIL"
eq(Storage.swap(s, { box = 0, slot = 1 }, { box = 1, slot = 0 }, data), Storage.HOLDING_MAIL, "held Mail")
-- The last healthy mon.
s = fresh()
s.party[2].hp, s.party[3].hp = 0, 0
eq(Storage.swap(s, { box = 0, slot = 1 }, { box = 1, slot = 0 }, data), Storage.LAST_HEALTHY, "the last healthy mon")
st = Storage.swap(s, { box = 0, slot = 1 }, { box = 1, slot = 5 }, data)
eq(st, Storage.OK, "swapped for a box mon that can fight")
s = fresh()
s.party[2].hp, s.party[3].hp = 0, 0
s.boxes[1][1].isEgg = true
eq(Storage.swap(s, { box = 0, slot = 1 }, { box = 1, slot = 5 }, data), Storage.LAST_HEALTHY, "not for an egg")
st = Storage.swap(s, { box = 0, slot = 2 }, { box = 1, slot = 0 }, data)
eq(st, Storage.OK, "a fainted mon may go while a healthy one stays")
eq(s.boxes[1][#s.boxes[1]].hp, 20, "healed going in")
-- Within a box and across boxes.
s = fresh()
st, to = Storage.swap(s, { box = 1, slot = 5 }, { box = 1, slot = 20 }, data)
check(st == Storage.OK and Storage.get(s, { box = 1, slot = 20 }).species == "B1" and to.slot == 20, "within the box")
st, to = Storage.swap(s, { box = 1, slot = 20 }, { box = 2, slot = 0 }, data)
check(st == Storage.OK and #s.boxes[1] == 0 and s.boxes[2][1].species == "B1" and to.slot == 1, "to another box's name")
-- Party with party.
s = fresh()
st = Storage.swap(s, { box = 0, slot = 1 }, { box = 0, slot = 3 }, data)
check(st == Storage.OK and s.party[1].species == "P3" and s.party[3].species == "P1", "party slots swap")

-- ------------------------------------------------------------ release
s = fresh()
eq(Storage.canRelease(s, { box = 1, slot = 5 }), "ok", "a box mon can go")
eq(Storage.canRelease(s, { box = 1, slot = 6 }), "empty", "an empty cell")
s.boxes[1][1].isEgg, s.boxes[1][1].nickname = true, "Egg"
eq(Storage.canRelease(s, { box = 1, slot = 5 }), "egg", "not an egg")
s.boxes[1][1].nickname = "Bad Egg"
eq(Storage.canRelease(s, { box = 1, slot = 5 }), "ok", "a Bad Egg can go")
s.party[2].hp, s.party[3].hp = 0, 0
eq(Storage.canRelease(s, { box = 0, slot = 1 }), Storage.LAST_HEALTHY, "not the last healthy mon")
local gone = Storage.release(s, { box = 1, slot = 5 })
check(gone and #s.boxes[1] == 0, "released")

-- ------------------------------------------------------------ themes
local ui = { defaultThemes = { 27, 25 } }
eq(Storage.theme({}, 1, ui), 27, "box 1's default theme (Grass)")
local ts = {}
Storage.setTheme(ts, 1, 5)
eq(Storage.theme(ts, 1, ui), 5, "a chosen theme")
eq(Storage.theme(ts, 2, ui), 25, "the others keep theirs")

-- ------------------------------------------------------------ the cursor
-- docs/dev/pc-boxes-plan.md: row 0 the name and the pack, rows 1-4 the
-- 5x4 grid, row 5 the party strip.
check(BillsPC.valid(0x10) and BillsPC.valid(0x44) and BillsPC.valid(0x02) and BillsPC.valid(0x55),
  "box cells, the name, the party")
check(not BillsPC.valid(0x15) and not BillsPC.valid(0x45) and not BillsPC.valid(0x56) and not BillsPC.valid(0x60),
  "five columns in the grid, six in the party, no row 6")
-- Every cell reachable from the first with the arrows.
local seen, queue = { [0x10] = true }, { 0x10 }
while #queue > 0 do
  local p = table.remove(queue)
  for _, k in ipairs({ "up", "down", "left", "right" }) do
    local q = BillsPC.step(p, k, true)
    if q and not seen[q] then seen[q] = true; queue[#queue + 1] = q end
  end
end
local cellsSeen, partySeen = 0, 0
for p in pairs(seen) do
  local l = BillsPC.locate(p, 1, true)
  if l.box == 1 and l.slot > 0 then cellsSeen = cellsSeen + 1 elseif l.box == 0 then partySeen = partySeen + 1 end
end
eq(cellsSeen, 20, "every cell of the grid reachable")
eq(partySeen, 6, "every party slot reachable")
eq(BillsPC.step(0x14, "right"), 0x10, "right wraps in a grid row")
eq(BillsPC.step(0x10, "left"), 0x14, "left wraps in a grid row")
eq(BillsPC.step(0x55, "right"), 0x50, "right wraps in the party")
eq(BillsPC.step(0x50, "left"), 0x55, "left wraps in the party")
eq(BillsPC.step(0x12, "up"), 0x02, "up from the top row: the name")
eq(BillsPC.step(0x02, "down"), 0x12, "down from the name: its column")
eq(BillsPC.step(0x02, "up"), 0x52, "up from the name: the party")
for col, slot in pairs({ [0] = 1, 2, 3, 5, 6 }) do
  eq(BillsPC.locate(BillsPC.step(0x40 + col, "down"), 1).slot, slot,
    ("down from column %d: party %d"):format(col, slot))
end
for x, col in pairs({ [0] = 0, 1, 2, 3, 4, 4 }) do
  eq(BillsPC.step(0x50 + x, "up"), 0x40 + col, ("up from party %d: column %d"):format(x + 1, col))
end
eq(BillsPC.step(0x53, "down"), 0x03, "down from the party wraps to the top")
eq(BillsPC.step(0x13, "up"), 0x03, "up from column 3")
check(BillsPC.locate(0x03, 1, true).bag, "column 3 of row 0 is the pack while shown")
check(BillsPC.locate(0x04, 1, false).name, "and the name otherwise")
eq(BillsPC.step(0x03, "left", true), 0x02, "left from the pack: the name")
local _, what, delta = BillsPC.step(0x03, "left", false)
check(what == "box" and delta == -1, "left on the name changes box")
_, what, delta = BillsPC.step(0x01, "right", true)
check(what == "box" and delta == 1, "right on the name changes box")
eq(BillsPC.step(0x44, "start"), 0x02, "START: the name, at most column 2")
eq(BillsPC.step(0x51, "start"), 0x01, "START from the party keeps the column")
local l = BillsPC.locate(0x10, 3)
check(l.box == 3 and l.slot == 1, "$10 is cell 1")
l = BillsPC.locate(0x14, 3)
check(l.box == 3 and l.slot == 5, "$14 is cell 5, the first row's end")
l = BillsPC.locate(0x44, 3)
check(l.box == 3 and l.slot == 20, "$44 is cell 20")
l = BillsPC.locate(0x50, 3)
check(l.box == 0 and l.slot == 1, "$50 is party slot 1")
l = BillsPC.locate(0x55, 3)
check(l.box == 0 and l.slot == 6, "$55 is party slot 6")
for _, pos in ipairs({ 0x10, 0x23, 0x44, 0x50, 0x53, 0x55 }) do
  eq(BillsPC.position(BillsPC.locate(pos, 1)), pos, ("position of %02x"):format(pos))
end

-- ------------------------------------------------------------ the screen
local charmap = {
  { code = 0x6e, seq = "<LV>" }, { code = 0x7f, seq = " " }, { code = 0xef, seq = "<MALE>" },
  { code = 0xf5, seq = "<FEMALE>" }, { code = 0xed, seq = "▶" }, { code = 0xec, seq = "◀" },
  { code = 0xee, seq = "▼" }, { code = 0xe7, seq = "/" }, { code = 0xe8, seq = "." },
  { code = 0xe6, seq = "?" }, { code = 0xe9, seq = "!" }, { code = 0xea, seq = "★" },
  { code = 0xeb, seq = "'" }, { code = 0xe5, seq = "\xe2\x80\xa6" },
}
for i = 0, 9 do charmap[#charmap + 1] = { code = 0xf6 + i, seq = tostring(i) } end
for i = 0, 25 do
  charmap[#charmap + 1] = { code = 0x80 + i, seq = string.char(65 + i) }
  charmap[#charmap + 1] = { code = 0xa0 + i, seq = string.char(97 + i) }
end
local themes = {}
for t = 1, 33 do themes[t] = { name = "T" .. t, background = { 1, 2, 3 }, border = { 4, 5, 6 }, window = { 7, 8, 9 },
  text = { 255, 255, 255 } } end
themes[27].name = "Grass"
local ctx = { pcUi = { themes = themes, defaultThemes = { 27, 25, 26, 28, 17, 29, 16, 18, 22, 19, 20, 21, 30, 23, 31,
  32, 24, 33, 8, 9 }, cursorModes = {} },
  font = { charmap = charmap }, graphics = {}, icons = {} }
local bag = {}
local game = { data = data, save = { party = { mon("P1"), mon("P2", 20, { item = "BERRY" }) },
  boxes = { [1] = { mon("B1") } }, currentBox = 1, inventory = bag } }
package.loaded["src.inventory.Bag"] = {
  add = function(sv, id, n) sv.inventory[id] = (sv.inventory[id] or 0) + n return true end,
  remove = function(sv, id, n) sv.inventory[id] = (sv.inventory[id] or 0) - n return true end,
}
local pc = BillsPC.new(ctx, game, {})
eq(pc.pos, 0x10, "the cursor starts on cell 1")
eq(pc:view().name, "Box 1", "box 1's name")
eq(pc:view().info.nickname, "B1", "the cell's mon at the top")
pc:pressA()
eq(pc.menu and pc.menu.items[1], "WITHDRAW", "the storage menu")
pc:choose("WITHDRAW")
check(#game.save.party == 3 and #game.save.boxes[1] == 0, "Withdraw")
pc.pos = 0x50
pc:pressA()
eq(pc.menu.items[1], "DEPOSIT", "the party menu")
pc:choose("DEPOSIT")
check(#game.save.party == 2 and Storage.get(game.save, { box = 1, slot = 1 }).species == "P1", "Deposit")
pc.pos = 0x50
pc:pressA(); pc:choose("SWITCH")
check(pc.held and pc.held.box == 0 and pc.held.slot == 1, "Switch holds the mon")
pc:changeBox(1)
eq(pc.box, 2, "box 2")
eq(game.save.currentBox, 2, "the current box follows")
pc.pos = 0x02
pc:place()
check(pc.held == nil and Storage.get(game.save, { box = 2, slot = 1 }).species == "P2", "placed on box 2's name")
pc:changeBox(-2)
eq(pc.box, 20, "box 20 from box 2 back two")
pc:changeBox(1)
pc.pos = 0x44
pc:pressA()
eq(pc.menu, nil, "no menu on an empty cell")
pc.pos = 0x50
pc:pressA(); pc:choose("RELEASE")
eq(pc.text and pc.text.pages[1], BillsPC.TEXT.lastHealthy, "the last mon stays")
pc.text = nil
-- The item: P2 in box 2 holds a Berry.
pc.box, pc.pos = 2, 0x10
pc:item()
eq(pc.menu.items[2], "BAG", "a held item: Move, Bag")
pc.menu.onChoose("BAG")
check(bag.BERRY == 1 and Storage.get(game.save, { box = 2, slot = 1 }).item == nil, "the Berry to the bag")
eq(pc.text.pages[1], "Bagged: Oran Berry", "MovedToPackText")
pc.text = nil
pc:item()
eq(pc.menu.items[1], "GIVE", "nothing held: Give")
pc.text, pc.menu = nil, nil
-- Release with No first.
pc:release()
check(pc.yesno and pc.yesno.choice == 2, "NoYesBox")
pc.yesno.onYes()
check(#game.save.boxes[2] == 0, "released")
eq(#pc.text.pages, 2, "two pages of goodbye")
-- B: continue?
pc.text = nil
local closed = false
pc.onClose = function() closed = true end
pc:pressB()
check(pc.yesno and pc.yesno.onNo, "B asks")
pc.yesno.onNo()
check(closed, "No closes")

-- ------------------------------------------------------------ 6b: the items
local function ib()
  local sv = { party = { mon("P1", 20, { item = "BERRY" }), mon("P2", 20, { item = "FLOWER_MAIL" }), mon("P3") },
    boxes = { [1] = { mon("B1", 20, { boxSlot = 1 }), mon("B2", 20, { boxSlot = 2, item = "LEFTOVERS" }),
      mon("E", 0, { boxSlot = 3, isEgg = true }) } }, inventory = {} }
  return sv
end
s = ib()
st = Storage.moveItem(s, { box = 0, slot = 1 }, { box = 1, slot = 1 }, data)
check(st == Storage.OK and s.boxes[1][1].item == "BERRY" and s.party[1].item == nil, "an item to an itemless mon")
st = Storage.moveItem(s, { box = 1, slot = 1 }, { box = 1, slot = 2 }, data)
check(st == Storage.OK and s.boxes[1][2].item == "BERRY" and s.boxes[1][1].item == "LEFTOVERS", "two items swap")
eq(Storage.moveItem(s, { box = 1, slot = 1 }, { box = 1, slot = 3 }, data), Storage.EGG_ITEM, "an egg holds nothing")
eq(Storage.moveItem(s, { box = 0, slot = 2 }, { box = 1, slot = 1 }, data), Storage.CANT_STORE_MAIL,
  "Mail into storage")
eq(Storage.moveItem(s, { box = 1, slot = 1 }, { box = 0, slot = 2 }, data), Storage.CANT_STORE_MAIL,
  "a swap that sends Mail into storage")
st = Storage.moveItem(s, { box = 0, slot = 2 }, { box = 0, slot = 3 }, data)
check(st == Storage.OK and s.party[3].item == "FLOWER_MAIL", "Mail between party mons")
eq(Storage.moveItem(s, { box = 1, slot = 1 }, { name = true, box = 1, slot = 0 }, data), Storage.ABORT,
  "the name: nothing")
eq(Storage.moveItem(s, { box = 1, slot = 1 }, { box = 1, slot = 9 }, data), Storage.ABORT, "an empty cell: nothing")
st = Storage.moveItem(s, { box = 1, slot = 1 }, { bag = true }, data)
check(st == Storage.OK and s.inventory.LEFTOVERS == 1 and s.boxes[1][1].item == nil, "to the pack")
eq(Storage.moveItem(s, { box = 0, slot = 3 }, { bag = true }, data), Storage.CANT_POCKET_MAIL, "Mail not to the pack")
s.inventory.LEFTOVERS = 1
st = Storage.moveItem(s, { bag = true, item = "LEFTOVERS" }, { box = 1, slot = 2 }, data)
check(st == Storage.OK and s.boxes[1][2].item == "LEFTOVERS" and s.inventory.BERRY == 1 and s.inventory.LEFTOVERS == 0,
  "from the pack onto a mon with an item: the old one to the pack")
eq(Storage.moveItem(s, { bag = true, item = "FLOWER_MAIL" }, { box = 1, slot = 1 }, data), Storage.CANT_STORE_MAIL,
  "the pack's Mail not to a box mon")
eq(Storage.moveItem(s, { bag = true, item = "BERRY" }, { box = 0, slot = 3 }, data), Storage.CANT_POCKET_MAIL,
  "not onto a mon's Mail")
local _, compose = Storage.moveItem(s, { bag = true, item = "FLOWER_MAIL" }, { box = 0, slot = 1 }, data)
check(compose == true and s.party[1].item == "FLOWER_MAIL", "the pack's Mail to a party mon: the letter")

-- The modes.
game.save = { party = { mon("P1", 20, { item = "BERRY" }), mon("P2") }, boxes = { [1] = { mon("B1") } },
  currentBox = 1, inventory = {} }
pc = BillsPC.new(ctx, game, {})
eq(pc.mode, BillsPC.MENU, "the menu mode first")
pc:nextMode()
eq(pc.mode, BillsPC.SWAP, "SELECT: swap")
pc:pressA()
check(pc:holdingMon() and pc.menu == nil, "swap: A picks up at once")
pc:nextMode()
eq(pc.mode, BillsPC.MENU, "holding a mon: swap back to menu")
pc:nextMode()
eq(pc.mode, BillsPC.SWAP, "and to swap, never item")
pc.pos = 0x51
pc:pressA()
check(pc.held == nil and game.save.party[2].species == "B1" and Storage.get(game.save, { box = 1, slot = 1 }).species == "P2",
  "placed onto a party mon: they swap")
pc:nextMode()
eq(pc.mode, BillsPC.ITEM, "SELECT: item")
check(pc:bagShown() and pc:here().bag == nil and BillsPC.locate(0x03, 1, pc:bagShown()).bag,
  "the pack's cell in the item mode")
pc.pos = 0x51
pc:pressA()
eq(pc.held, nil, "item mode: a mon with nothing is not picked")
pc.pos = 0x50
pc:pressA()
check(pc:holdingItem() and pc:view().heldItem == "Oran Berry", "item mode: the Berry in hand")
eq(pc:view().info.item, nil, "its mon shows no item while it is held")
pc:nextMode()
eq(pc.mode, BillsPC.ITEM, "no mode change with an item in hand")
pc.pos = 0x10
pc:pressA()
check(pc.held == nil and Storage.get(game.save, { box = 1, slot = 1 }).item == "BERRY", "the Berry to the box mon")
pc.pos = 0x10
pc:pressA()
pc.pos = 0x03
pc:pressA()
check(pc.held == nil and game.save.inventory.BERRY == 1, "then to the pack")
pc:nextMode()
eq(pc.mode, BillsPC.ITEM, "no mode change on the pack")
pc.pos = 0x50
pc:nextMode()
eq(pc.mode, BillsPC.MENU, "around to the menu mode")
eq(pc.pos, 0x50, "")
pc.mode, pc.pos = BillsPC.ITEM, 0x03
pc:nextMode()
pc.mode = BillsPC.MENU
pc:maybeMoveCursor()
eq(pc.pos, 0x02, "off the pack when it goes away: the name")

-- The box's menu.
pc.pos = 0x02
pc:pressA()
eq(pc.menu and pc.menu.items[1], "CHANGE", "A on the name: Change, Rename, Theme, Cancel")
eq(#pc.menu.items, 4, "no Release all")
pc.menu.onChoose("CHANGE"); pc.menu = nil
check(pc.list and pc.list.kind == "change" and #pc.list.labels == 21, "20 boxes and Cancel")
eq(pc.list.index, 1, "on the current box")
for _ = 1, 6 do pc.list.index = pc.list.index + 1; pc:listMoved() end
eq(pc.list.offset, 2, "the list scrolls (five rows)")
pc:chooseList()
check(pc.box == 7 and game.save.currentBox == 7, "Change: box 7")
pc.pos = 0x02
pc:openTheme()
eq(pc.list.index, 16, "Theme opens on box 7's (Normal, 16)")
pc.list.index = 27; pc:listMoved()
eq(pc.preview, 27, "the theme under the cursor is previewed")
eq(pc:theme().name, "Grass", "previewed")
pc:closeList()
eq(pc.preview, nil, "B: back to the box's own")
pc:openTheme(); pc.list.index = 27; pc:listMoved(); pc:chooseList()
eq(game.save.gleamingBoxThemes[7], 27, "Theme saved")
-- Rename through the naming screen.
local pushed
package.loaded["src.ui.Screens"] = { push = function(_, id, opts) pushed = { id = id, opts = opts } return {} end }
game.stack = { pop = function() end }
pc:rename()
eq(pushed and pushed.id, "Gen2NamingScreen", "Rename: the naming screen")
eq(pushed.opts.type, "box", "for a box")
pushed.opts.onDone("Fire")
eq(Boxes.name(game.save, 7), "Fire", "renamed")
pc:rename(); pushed.opts.onDone("")
eq(Boxes.name(game.save, 7), "Fire", "an empty name keeps it")

-- BOX in START.
check(not Storage.boxOffered({ save = {} }), "no BOX without the Pokedex")
check(Storage.boxOffered({ save = { pokedexReceived = true } }), "BOX from the Pokedex on")
local function rows(...) local t = {} for i, v in ipairs({ ... }) do t[i] = { value = v } end return t end
check(Storage.rowAt(rows("pokedex", "pokemon", "pack", "pokegear", "player")) == 5, "BOX goes under POKEGEAR")
check(Storage.rowAt(rows("pokedex", "pokemon", "pack", "player")) == 3, "before the Pokegear, under POKEMON")
local row = Storage.startRow()
eq(row.label, "Box", "the row")
pushed = nil
row.onSelect({ save = game.save, stack = game.stack })
check(pushed and pushed.id == "Gen2PcMenu" and pushed.opts.bills, "BOX opens what BILL's PC opens")
package.loaded["src.ui.Screens"] = nil

-- The view BoxView draws: the item mode dims mons with nothing to pick,
-- the card's Pokérus, the box's name card.
game.save = { party = { mon("P1", 20, { item = "BERRY" }), mon("P2", 20, { pokerus = 0x13 }) },
  boxes = { [1] = { mon("B1") } }, currentBox = 1, inventory = {} }
pc = BillsPC.new(ctx, game, {})
local v = pc:view()
check(not v.cells[1].dim and not v.party[2].dim, "the menu mode dims nothing")
pc.mode = BillsPC.ITEM
v = pc:view()
check(v.cells[1].dim and v.party[2].dim and not v.party[1].dim, "the item mode dims the itemless")
pc.pos = 0x50; pc:pressA()
v = pc:view()
check(pc:holdingItem() and not v.cells[1].dim, "holding an item: none dimmed")
pc.held, pc.mode, pc.pos = nil, BillsPC.MENU, 0x51
eq(pc:view().card.pokerus, "infected", "Pokerus on the card")
pc.pos = 0x02
v = pc:view()
check(v.card.box == "Box 1" and v.card.count == "1/20", "the name's card: name and count")
pc.pos = 0x11
check(pc:view().card.empty, "an empty cell's card")
check(type(v.tileColour) == "table", "the bar tile's colour")

Boxes.NUM_BOXES, Boxes.defaultName = numBoxes, defaultName
print(("box: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
