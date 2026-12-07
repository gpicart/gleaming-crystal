-- The TM Radar (docs/dev/tm-finder-plan.md, PR 2; cart/runtime/TmRadar.lua).
--
-- 1. Bugsy's script carries the gift: the TM Radar after TM69.
-- 2. No TM Radar: the TM/HM pocket's START offers View and Quit only.
-- 3. The grant: Bugsy's TM event set, a map entered, the TM Radar in the bag.
-- 4. START > Need: the missing list, number order, Kanto's places hidden;
--    A on a row opens the box of every source, B closes it; the grid.
-- 4b. The TM Radar used from Key Items: the TM/HM pocket, on the list.
-- 5. A TM picked up: its row leaves the list.
-- 6. A Kanto map entered: the places are told.
-- Stand-ins, all logged: a level 30 party, three TMs in the bag, the
-- event set by hand, the warps.
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/tmradar.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "tmradar")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("tmradar")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local InfoUnlocks = runtimeModule("runtime.InfoUnlocks")
  local TmRadar = runtimeModule("runtime.TmRadar")
  local PackSort = runtimeModule("runtime.ui.PackSort")
  L.check(InfoUnlocks and TmRadar and PackSort, "the cart's TM Radar is loaded")
  local Screens = require("src.ui.Screens")
  local PackMenu = require("src.ui.gen2.PackMenu")
  local function tap(key, frames) L.U.tap(game, key) L.U.wait(frames or 8) end

  save.party = { Mon.new(data, "QUILAVA", 30) }
  save.inventory = save.inventory or {}
  save.inventory.TM_RADAR = nil
  for _, id in ipairs({ "TM_DYNAMICPUNCH", "TM_ROAR", "TM_U_TURN" }) do save.inventory[id] = 1 end
  L.say("stand-in: a level 30 Quilava; TM01, TM05 and TM69 in the bag; no TM Radar")

  -- 1. Bugsy's script.
  local placed
  for _, list in pairs(data.gen2Scripts or {}) do
    for i, row in ipairs(type(list) == "table" and list or {}) do
      if row.op == InfoUnlocks.GIVE_OP and row.unlock == "TM_RADAR" then
        local before = list[i - 3]
        placed = true
        L.say("the gift's rows sit after %s", tostring(before and before.op))
      end
    end
  end
  L.check(placed, "Bugsy's script hands the TM Radar")

  local function openTms()
    L.check(pcall(Screens.push, game, "Gen2PackMenu", {}), "the bag opens")
    L.U.wait(12)
    local pack = game.stack:top()
    L.check(pack and getmetatable(pack) and pack.rebuild, "the bag is on top")
    for i, p in ipairs(PackMenu.POCKETS) do
      if p.id == "TM_HM" then pack.pocketIndex = i end
    end
    pack:restoreCursor()
    pack:rebuild()
    L.U.wait(6)
    return pack
  end
  local function close(pack)
    for _ = 1, 6 do
      if game.stack:top() ~= pack then break end
      tap("b")
    end
    P.settle(game)
  end
  local function startRows(pack)
    tap("start")
    local rows = pack.submenu and pack.submenu.rows or {}
    return table.concat(rows, ","), rows
  end

  -- 2. No TM Radar.
  local pack = openTms()
  local rows = startRows(pack)
  L.check(rows == "View,quit", "no TM Radar: START has View and Quit (%s)", rows)
  L.U.still(game, L.out .. "/tmradar-start-without.png")
  tap("b")
  close(pack)

  -- 3. The grant.
  world.events:set(9, true)  -- EVENT_GOT_TM69_U_TURN
  L.say("stand-in: Bugsy's TM event set")
  world:warpToMapId("AZALEA_TOWN", 10, 10, "down"); P.settle(game)
  L.check(InfoUnlocks.owned(save, "TM_RADAR"), "the TM Radar granted on the next map")

  -- 4. The missing list.
  pack = openTms()
  local labels
  rows, labels = startRows(pack)
  L.check(rows == "Need,View,quit", "the TM Radar: Need first (%s)", rows)
  L.U.still(game, L.out .. "/tmradar-start.png")
  pack.submenu.index = 1
  tap("a", 12)
  L.check(pack.cartMissing and labels[1] == "Need", "Need opens the missing list")
  local missing = #pack.rows
  local newTms = #runtimeModule("runtime.Teachables").machines()
  L.check(missing == 72 + newTms, "72 TMs missing out of 75, and the cart's %d new ones (%d)", newTms, missing)
  local first = pack.rows[1]
  L.check(first and first.id == "TM_DRAGON_CLAW", "TM02 first, TM01 held (%s)", tostring(first and first.id))
  local kantoHidden = 0
  for _, r in ipairs(pack.rows) do
    if r.source:find("^In Kanto") then kantoHidden = kantoHidden + 1 end
  end
  L.say("rows: %s | %s | %s", pack.rows[1].source, pack.rows[2].source, pack.rows[3].source)
  L.check(kantoHidden > 0, "Kanto's places hidden (%d rows)", kantoHidden)
  L.U.still(game, L.out .. "/tmradar-missing.png")
  tap("a", 10)
  local box = pack.cartSourcesBox
  L.check(box and #box.entries >= 1, "A: the box of every source (%d)", box and #box.entries or 0)
  for _, e in ipairs(box and box.entries or {}) do L.say("  %s / %s", e.place, e.kind) end
  L.U.still(game, L.out .. "/tmradar-box.png")
  tap("b", 10)
  L.check(pack.cartSourcesBox == nil and game.stack:top() == pack, "B closes the box, the bag stays")
  for _ = 1, 4 do tap("down", 4) end
  tap("a", 10)
  L.U.still(game, L.out .. "/tmradar-box-toxic.png")
  tap("b", 10)
  save.gleamingBagView = "grid"
  L.U.wait(8)
  L.U.still(game, L.out .. "/tmradar-missing-grid.png")
  save.gleamingBagView = "cards"
  tap("start")
  L.check(pack.submenu and pack.submenu.rows[1] == "Have", "on the list START offers Have")
  pack.submenu.index = 1
  tap("a", 10)
  L.check(not pack.cartMissing and #pack.rows == 3, "Have: back to the three held (%d)", #pack.rows)
  close(pack)

  -- 4b. The TM Radar used from the Key Items pocket.
  pack = openTms()
  for i, p in ipairs(PackMenu.POCKETS) do
    if p.id == "KEY_ITEM" then pack.pocketIndex = i end
  end
  pack:restoreCursor()
  pack:rebuild()
  for i, r in ipairs(pack.rows) do
    if r.id == "TM_RADAR" then pack.index = i end
  end
  pack.scroll = 0
  if pack.ensureVisible then pack:ensureVisible() end
  L.U.wait(6)
  L.check(pack.rows[pack.index] and pack.rows[pack.index].id == "TM_RADAR", "the cursor on the TM Radar")
  L.U.still(game, L.out .. "/tmradar-keyitem.png")
  pack:useSelected()
  L.U.wait(12)
  L.check(game.stack:top() == pack and pack:pocket().id == "TM_HM" and pack.cartMissing,
    "using it turns to the TM/HM pocket on the missing list")
  L.check(#pack.rows == missing, "the same %d missing (%d)", missing, #pack.rows)
  L.U.still(game, L.out .. "/tmradar-keyitem-used.png")
  tap("left", 8)
  L.check(not pack.cartMissing, "leaving the pocket closes the list")
  close(pack)

  -- 5. A TM picked up (the engine's item ball path is untouched).
  local got = "TM_HONE_CLAWS"
  require("src.inventory.Bag").add(save, got, 1, data)
  L.say("stand-in: %s put in the bag, as Route 35's ball gives it", got)
  pack = openTms()
  startRows(pack)
  pack.submenu.index = 1
  tap("a", 12)
  local still = false
  for _, r in ipairs(pack.rows) do if r.id == got then still = true end end
  L.check(not still and #pack.rows == missing - 1, "its row left the list (%d)", #pack.rows)
  close(pack)

  -- 6. Kanto.
  world:warpToMapId("VERMILION_CITY", 10, 10, "down"); P.settle(game)
  L.say("stand-in: the warp to Vermilion City")
  pack = openTms()
  startRows(pack)
  pack.submenu.index = 1
  tap("a", 12)
  local hidden = 0
  for _, r in ipairs(pack.rows) do if r.source:find("^In Kanto") then hidden = hidden + 1 end end
  L.check(hidden == 0, "Kanto reached: every place told (%d hidden)", hidden)
  L.U.still(game, L.out .. "/tmradar-missing-kanto.png")
  close(pack)
  L.pass("the TM Radar: Bugsy's gift, the grant, the missing list, the box, a ball picked up, Kanto")
end
