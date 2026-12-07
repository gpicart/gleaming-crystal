-- The TM Radar (cart/runtime/TmRadar.lua, docs/dev/tm-finder-plan.md,
-- PR 2): the missing list's rows, the Kanto rule both ways, the box, and
-- the pocket's START rows with and without the item.
--   luajit tests/polished_cart_tmradar_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart TM radar")
local check, eq = S.check, S.eq

local TmRadar = require("cart.runtime.TmRadar")
local PackSort = require("cart.runtime.ui.PackSort")

local items = {
  TM_DYNAMICPUNCH = { pocket = "TM_HM", tmNumber = 1, tmLabel = "TM01", name = "TM01", teaches = "DYNAMICPUNCH" },
  TM_DRAGON_CLAW = { pocket = "TM_HM", tmNumber = 2, tmLabel = "TM02", name = "TM02", teaches = "DRAGON_CLAW" },
  TM_TOXIC = { pocket = "TM_HM", tmNumber = 6, tmLabel = "TM06", name = "TM06", teaches = "TOXIC" },
  HM_CUT = { pocket = "TM_HM", tmNumber = 76, tmLabel = "HM01", name = "HM01", teaches = "CUT" },
  POTION = { pocket = "ITEM", name = "Potion" },
}
local sources = {
  TM_DYNAMICPUNCH = { { kind = "Leader", place = "Cianwood Gym", region = "johto" },
    { kind = "Counter", place = "Your TM counter", badges = 12, region = "johto" } },
  TM_TOXIC = { { kind = "Leader", place = "Valencia Island Gym", region = "islands" },
    { kind = "Prize", place = "Celadon Game Corner Prize Room", coins = 5500, region = "kanto" },
    { kind = "Prize", place = "Celadon Game Corner Prize Room", coins = 5500, region = "kanto" },
    { kind = "Counter", place = "Your TM counter", badges = 8, region = "johto" } },
}
local function label(id) return (tostring(id):gsub("_", " ")) end

-- ------------------------------------------------------------ the rows
local save = { inventory = { TM_DRAGON_CLAW = 1 } }
local rows = TmRadar.rows(save, items, sources, false, label)
eq(#rows, 2, "the TMs not held; no HM, no other item")
eq(rows[1].id, "TM_DYNAMICPUNCH", "number order")
eq(rows[2].id, "TM_TOXIC", "then TM06")
check(rows[1].cartMissing and rows[1].showCount == false, "a missing row, no count")
eq(rows[1].teaches, "DYNAMICPUNCH", "its move")
eq(rows[1].source, "Cianwood Gym - Leader", "the best source")
eq(rows[2].source, "In Kanto - Leader", "the islands' place hidden before Kanto")
eq(TmRadar.rows(save, items, sources, true, label)[2].source, "Valencia Island Gym - Leader",
  "and told once Kanto is reached")
save.inventory.TM_TOXIC = 1
eq(#TmRadar.rows(save, items, sources, false, label), 1, "a TM picked up leaves the list")
eq(TmRadar.rows({ inventory = {} }, items, {}, false, label)[2].source, "?", "a TM with no source: ?")

-- ------------------------------------------------------------ Kanto
local maps = { ROUTE_29 = { landmark = 0x02 }, VERMILION_CITY = { landmark = 0x4a }, ROUTE_26 = { landmark = 0x7b } }
eq(TmRadar.kantoOpen({ gleamingVisited = { ROUTE_29 = true } }, maps), false, "Johto only: Kanto hidden")
eq(TmRadar.kantoOpen({ gleamingVisited = { ROUTE_26 = true } }, maps), false, "the road to the League is not Kanto")
eq(TmRadar.kantoOpen({ gleamingVisited = { VERMILION_CITY = true } }, maps), true, "Vermilion entered: Kanto told")
eq(TmRadar.kantoOpen({ gleamingOptions = { info = "all" } }, maps), true, "INFO All: every place")

-- ------------------------------------------------------------ the box
local box = TmRadar.box({ id = "TM_TOXIC", teaches = "Toxic" }, items, sources, false)
eq(box.title, "Toxic", "the box's title: the move")
eq(box.number, "TM06", "and the number")
eq(#box.entries, 3, "every source, a place and kind told once")
eq(box.entries[2].place, "In Kanto", "Kanto's place hidden")
eq(box.entries[2].kind, "Prize 5,500 coins", "its kind still told")
eq(box.entries[3].place, "Your TM counter", "the counter last")
eq(TmRadar.box({ id = "TM_TOXIC" }, items, sources, true).entries[2].place, "Celadon Game Corner Prize Room",
  "with Kanto reached, its name")

-- ------------------------------------------------------------ START
eq(table.concat(PackSort.rowsFor("TM_HM", { save = { inventory = {} } }), ","), "View,quit",
  "no TM Radar: View and Quit")
eq(table.concat(PackSort.rowsFor("TM_HM", { save = { inventory = { TM_RADAR = 1 } } }), ","), "Need,View,quit",
  "the TM Radar: Need first")
eq(table.concat(PackSort.rowsFor("TM_HM", { save = { inventory = { TM_RADAR = 1 } }, cartMissing = true }), ","),
  "Have,View,quit", "on the missing list: Have")
eq(table.concat(PackSort.rowsFor("TM_HM", { save = { gleamingOptions = { info = "all" } } }), ","), "Need,View,quit",
  "INFO All: Need too")

-- ------------------------------------------------------------ the menu
local TmSources = require("cart.runtime.TmSources")
TmSources.state.table = sources
local menu = { save = { inventory = { TM_RADAR = 1 } }, items = items, index = 3, scroll = 0, cartMissing = true,
  game = { data = { gen2Maps = maps } } }
function menu:pocket() return { id = self.pocketId or "TM_HM" } end
menu.moveLabel = function(_, id) return label(id) end
menu.ensureVisible = function() end
eq(#TmRadar.rebuilt(menu), 3, "the pocket's rows are the missing ones")
eq(menu.index, 3, "the cursor kept on a row")
check(TmRadar.openBox(menu) and menu.cartSourcesBox.title == "TOXIC", "A: the box")
menu.save.inventory.TM_RADAR = nil
eq(TmRadar.rebuilt(menu), nil, "without the TM Radar: the owned list")
eq(menu.cartMissing, nil, "and the switch is off")
menu.cartMissing, menu.save.inventory.TM_RADAR, menu.pocketId = true, 1, "ITEM"
eq(TmRadar.rebuilt(menu), nil, "another pocket: its own rows")

-- ------------------------------------------------------------ used from Key Items
local POCKETS = { "ITEM", "MEDICINE", "BALL", "KEY_ITEM", "TM_HM" }
local pack = { pocketIndex = 4, calls = {}, save = { inventory = { TM_RADAR = 1 } }, items = items,
  index = 1, scroll = 0, game = { data = { gen2Maps = maps } } }
function pack:pocket() local id = POCKETS[self.pocketIndex] return id and { id = id } end
function pack:storeCursor() self.calls[#self.calls + 1] = "store" .. self.pocketIndex end
function pack:restoreCursor() self.calls[#self.calls + 1] = "restore" .. self.pocketIndex end
function pack:rebuild() TmRadar.rebuilt(self) end
function pack:playSfx(name) self.sfx = name end
pack.moveLabel = function(_, id) return label(id) end
pack.ensureVisible = function() end
check(TmRadar.openFrom(pack), "used: the TM/HM pocket found")
eq(pack.pocketIndex, 5, "on the TM/HM pocket")
eq(pack.calls[1], "store4", "Key Items' cursor kept")
eq(pack.cartMissing, true, "the missing list open")
eq(#pack.rows, 3, "its rows")
eq(pack.sfx, "Sfx_SwitchPockets", "the pocket sound")
local bare = { pocketIndex = 2, save = {} }
function bare:pocket() return ({ { id = "ITEM" }, { id = "KEY_ITEM" } })[self.pocketIndex] end
function bare:storeCursor() end
check(not TmRadar.openFrom(bare), "no TM/HM pocket: not handled")
eq(bare.pocketIndex, 2, "and the pocket stays")
TmSources.state.table = nil

S.finish()
