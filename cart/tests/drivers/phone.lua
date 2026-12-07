-- The START menu as a phone (docs/dev/phone-menu-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/phone.lua
--
-- 1. START opens the phone (ui/PhoneMenu.lua): three icons a row, nine in
--    view, the cursor where it was left, Pokedex, Pokemon and DexNav first
--    (screenshot).
--    1b. The bar's sun or moon: 21:07, 9:07 and 12:59 (screenshots).
-- 2. The arrows: right, down, up from the top wraps and scrolls (screenshot).
-- 3. L.startPick opens the party by name; B comes back to the phone, B again
--    closes it.
-- 4. Quit asks first; B keeps the game (screenshot).
-- 5. The Bug Contest: two rows of icons under its status (screenshot).
-- 6. A mod's rows: the grey tile with its letter, or its own drawing; every
--    other row has its icon (ui/PhoneIcons.lua) (screenshot).
-- 7. SELECT moves an icon, the order is saved and comes back after a reload;
--    B while moving puts it back (screenshot).
-- 8. START MENU: LIST is the engine's menu, every row fits the box's seven
--    tiles, "Pokégear" with Polished's ligature (screenshot).
--
-- Stand-ins, all logged: the party, the Pokedex and Pokegear flags, the
-- warp, the contest flag, the option.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "phone")
local Mon = require("src.battle.gen2.Mon")

local function modRows(game, StartMenu)
  -- 6. Rows a mod adds: one with nothing (the grey tile and its letter),
  -- one with its own drawing.
  local visibleItems = StartMenu.visibleItems
  local star = {}
  for y = 1, 16 do
    local d = math.abs(y - 8.5)
    star[y] = ("."):rep(math.floor(d)) .. ("#"):rep(16 - 2 * math.floor(d)) .. ("."):rep(math.floor(d))
  end
  StartMenu.visibleItems = function(self)
    local out = visibleItems(self)
    out[#out + 1] = { label = "Follower", onSelect = function() end }
    out[#out + 1] = { label = "Gem", icon = { rows = star, colour = { 200, 40, 160 } }, onSelect = function() end }
    return out
  end
  L.say("stand-in: two rows a mod would add")
  StartMenu.lastIndex = 99
  local modded = L.startMenu(game)
  local Icons
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"ui.PhoneIcons") == "ui.PhoneIcons" then Icons = value end
  end
  L.check(Icons ~= nil, "the icons are loaded")
  if modded and Icons then
    local follower = modded.items[L.startRow(modded, "Follower")]
    local gem = modded.items[L.startRow(modded, "Gem")]
    L.check(Icons.lookup(follower).rows == nil, "a mod row with no icon: the default tile")
    L.check(Icons.lookup(gem).rows == star, "a mod row with its own drawing")
    for _, item in ipairs(modded.items) do
      if item ~= follower and item ~= gem then
        L.check(Icons.lookup(item).rows ~= nil, "%s has its drawing", tostring(item.label))
      end
    end
  end
  L.U.still(game, L.out .. "/phone-mods.png")
  L.U.tap(game, "b"); L.U.wait(10)
  StartMenu.visibleItems = visibleItems
  StartMenu.lastIndex = 1
  L.startMenu(game)
  L.U.still(game, L.out .. "/phone-icons.png")
  L.U.tap(game, "b"); L.U.wait(10)
end

local function reorder(game)
  local save = game.save
  save.gleamingPhoneOrder = nil
  local StartMenu = require("src.ui.gen2.StartMenu")
  StartMenu.lastIndex = 1
  local menu = L.startMenu(game)
  if not menu then return L.fail("no START menu to reorder") end
  local first = menu.items[1]
  L.U.tap(game, "select"); L.U.wait(4)
  L.check(menu.moving ~= nil, "SELECT picks the icon up")
  L.U.tap(game, "right"); L.U.wait(4); L.U.tap(game, "right"); L.U.wait(4)
  L.check(menu.items[3] == first and menu.list.index == 3, "the arrows carry it (third now)")
  L.U.still(game, L.out .. "/phone-move.png")
  L.U.tap(game, "select"); L.U.wait(4)
  L.check(menu.moving == nil, "SELECT puts it down")
  local saved = save.gleamingPhoneOrder or {}
  L.check(saved[3] == first.value, "the order is in the save (%s)", table.concat(saved, ","))
  L.U.tap(game, "select"); L.U.wait(4); L.U.tap(game, "left"); L.U.wait(4)
  L.U.tap(game, "b"); L.U.wait(4)
  L.check(menu.moving == nil and menu.items[3] == first and menu.list.index == 3, "B puts it back")
  L.check(L.isStartMenu(game.stack:top()), "and the phone stays open")
  L.U.tap(game, "b"); L.U.wait(10)
  local again = L.startMenu(game)
  L.check(again and again.items[3].value == first.value and again.list.index == 3,
    "reopened: the new order, the cursor on the moved icon")
  L.U.tap(game, "b"); L.U.wait(10)
  L.saveCheckpoint(game, "phone-order")
  save.gleamingPhoneOrder = nil
  L.check(L.loadCheckpoint(game, "phone-order"), "saved and loaded")
  local loaded = L.startMenu(game)
  L.check(loaded and loaded.items[3].value == first.value, "after a reload: the order kept")
  L.U.tap(game, "b"); L.U.wait(10)
  game.save.gleamingPhoneOrder = nil
end

return function(game)
  L.open("phone")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local StartMenu = require("src.ui.gen2.StartMenu")
  local Font = require("src.render.Font")

  save.party = { Mon.new(data, "QUILAVA", 30), Mon.new(data, "PIDGEOTTO", 25) }
  save.pokedexReceived = true
  save.pokegearReceived = true
  save.gleamingOptions = save.gleamingOptions or {}
  save.gleamingOptions.startMenu = nil
  L.say("stand-in: a party of two, the Pokedex and the Pokegear")
  game.world:warpToMapId("NEW_BARK_TOWN", 9, 8, "down")
  P.settle(game)
  L.say("stand-in: the warp to New Bark Town")
  local function top() return game.stack:top() end

  -- 1. The phone.
  StartMenu.lastIndex = 1
  local menu = L.startMenu(game)
  L.check(menu and menu.isPhoneMenu, "START opens the phone (%s)", tostring(menu and menu.screenId))
  if not menu then L.fail("no START menu") end
  local labels = {}
  for i, item in ipairs(menu.items) do labels[i] = tostring(item.label) end
  L.say("rows: %s", table.concat(labels, ", "))
  local first = {}
  for i = 1, 3 do first[i] = tostring(menu.items[i] and (menu.items[i].value or menu.items[i].label)) end
  L.check(first[1] == "pokedex" and first[2] == "pokemon" and first[3] == "DexNav",
    "the default order starts Pokedex, Pokemon, DexNav (%s)", table.concat(first, ", "))
  L.check(menu.cols == 3, "three icons a row")
  L.check(#menu.list:visible() == math.min(9, #menu.items), "nine in view (%d)", #menu.list:visible())
  L.check(#menu.items >= 10, "ten or more rows here, so it scrolls (%d)", #menu.items)
  L.U.still(game, L.out .. "/phone-open.png")
  -- 1b. The bar's 24-hour clock (gpicart 2026-11-27): no AM/PM icon.
  local Clock = require("src.core.gen2.Clock")
  local PhoneMenu = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.ui.PhoneMenu")
  local pinned = game.world.clockHour
  game.world.clockHour = nil
  for _, t in ipairs({ { 21, 7, 4, "21:07", "phone-bar-night.png" }, { 13, 7, 4, "13:07", "phone-bar-afternoon.png" },
      { 0, 59, 3, "0:59", "phone-bar-midnight.png" } }) do
    Clock.setTime(game.save, t[1], t[2])
    if game.save.gameClock then game.save.gameClock.day = t[3] end
    L.U.wait(4)
    local _, clock, extra = PhoneMenu.clockText(menu:clockParts())
    L.check(clock == t[4] and extra == nil, "%02d:%02d: %s on the bar, no icon (%s)", t[1], t[2], t[4], tostring(clock))
    L.U.still(game, L.out .. "/" .. t[5])
  end
  game.world.clockHour = pinned

  -- 2. The arrows.
  L.U.tap(game, "right"); L.U.wait(4)
  L.check(menu.list.index == 2, "RIGHT: the second icon")
  L.U.tap(game, "down"); L.U.wait(4)
  L.check(menu.list.index == 5, "DOWN: the icon under it")
  L.U.tap(game, "left"); L.U.wait(4); L.U.tap(game, "up"); L.U.wait(4)
  L.check(menu.list.index == 1, "LEFT, UP: back on the first")
  L.U.tap(game, "up"); L.U.wait(4)
  L.check(menu.list:rowOf(menu.list.index) == menu.list:rowCount() - 1, "UP on top: the last row")
  L.check(menu.list.scroll == menu.list:rowCount() - 3, "and the view scrolled (%d)", menu.list.scroll)
  L.U.still(game, L.out .. "/phone-scrolled.png")

  -- 3. A row by name.
  L.U.tap(game, "b"); L.U.wait(10)
  L.check(top() == nil, "B closes the phone")
  local opened, at = L.startPick(game, "Pokémon", 30)
  L.check(at ~= nil and top() ~= opened, "Pokémon opens the party")
  for _ = 1, 8 do
    if L.isStartMenu(top()) then break end
    L.U.tap(game, "b"); L.U.wait(12)
  end
  L.check(L.isStartMenu(top()) and top().list.index == at, "B: back on the phone, on Pokémon")
  L.U.tap(game, "start"); L.U.wait(10)
  L.check(top() == nil, "START closes the phone")

  -- 4. Quit asks first.
  local quitMenu = L.startPick(game, "quit", 20)
  L.check(quitMenu and quitMenu.phase == "confirm", "Quit asks first")
  L.waitFor("the question typed", function() return quitMenu and not quitMenu:promptTyping() end, 400)
  L.U.wait(4)
  L.U.still(game, L.out .. "/phone-quit.png")
  L.U.tap(game, "b"); L.U.wait(8)
  L.check(L.isStartMenu(top()) and top().phase == nil, "B: no, still in the game")
  L.U.tap(game, "b"); L.U.wait(10)

  -- 5. The Bug Contest.
  local BugContest = require("src.core.gen2.BugContest")
  local isActive = BugContest.isActive
  BugContest.isActive = function() return true end
  L.say("stand-in: the contest flag")
  local contest = L.startMenu(game)
  L.check(contest and contest.isPhoneMenu and contest.list.rows == 2, "the contest: two rows of icons")
  L.check(contest and L.startRow(contest, "quitContest") ~= nil, "the contest's Quit")
  L.U.still(game, L.out .. "/phone-contest.png")
  L.U.tap(game, "b"); L.U.wait(10)
  BugContest.isActive = isActive

  modRows(game, StartMenu)

  -- 7. SELECT moves an icon.
  reorder(game)
  save = game.save
  save.gleamingOptions = save.gleamingOptions or {}

  -- 8. LIST.
  save.gleamingOptions.startMenu = "list"
  L.say("stand-in: START MENU: LIST")
  local list = L.startMenu(game)
  L.check(list and getmetatable(list) == StartMenu, "LIST: the engine's menu")
  local gear = list and L.startRow(list, "pokegear")
  L.check(gear and list.items[gear].label == "<PO><KE>gear", "LIST: Pokégear with the ligature")
  for _, item in ipairs(list and list.items or {}) do
    local w = Font.width(tostring(item.label))
    L.check(w <= 7 * 8, "LIST: %s fits seven tiles (%d px)", tostring(item.label), w)
  end
  if gear then L.startMoveTo(game, list, gear) end
  L.U.still(game, L.out .. "/phone-list.png")
  L.U.tap(game, "b"); L.U.wait(10)
  save.gleamingOptions.startMenu = nil
  L.pass("the phone: the grid, the arrows, a row by name, Quit, the contest, the icons, moving, LIST")
end
