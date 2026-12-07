-- Phase 12, PR 6a: Polished's box (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/box.lua
--
-- 1. Cherrygrove's Pokemon Center: the PC, BILL's PC opens Polished's box
--    (screenshot against PyBoy's: the party of six and box 1 with Totodile,
--    Magikarp and Hoothoot).
-- 2. Deposit (Pikachu to box 1), withdraw (Totodile to the party).
-- 3. Switch within the box (Magikarp to the last cell) and across boxes
--    (Hoothoot onto box 2's name).
-- 4. The rules: the last healthy mon stays; a held item to the bag; release.
-- 5. (6b) SELECT's modes: swap picks up at once; item moves a Berry to
--    Magikarp and to the pack.
-- 6. (6b) The box's menu: Change to box 3, a Theme previewed and saved,
--    Rename.
-- 7. B: "Continue Box operations?", No closes the box.
-- 8. (6b) BOX in START.
--
-- Stand-ins, all logged: the party and box 1, the warp into the Center.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "box")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("box")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local BillsPC = runtimeModule("ui.BillsPC")
  local Storage = runtimeModule("runtime.Storage")
  L.check(BillsPC and Storage, "the cart's box is loaded")
  local Boxes = require("src.core.gen2.Boxes")
  L.check(Boxes.NUM_BOXES == 20, "20 boxes (%s)", tostring(Boxes.NUM_BOXES))

  -- The ROM's screenshot's party and box.
  local party = {}
  for i, entry in ipairs({ { "CYNDAQUIL", 14 }, { "PIDGEY", 6 }, { "HOOTHOOT", 5 }, { "GEODUDE", 7 },
    { "EEVEE", 10 }, { "PIKACHU", 9 } }) do
    party[i] = Mon.new(data, entry[1], entry[2])
  end
  save.party = party
  save.boxes = save.boxes or {}
  for i = 1, 20 do save.boxes[i] = {} end
  local toto = Mon.new(data, "TOTODILE", 8)
  toto.gender = "male"
  save.boxes[1] = { toto, Mon.new(data, "MAGIKARP", 20), Mon.new(data, "HOOTHOOT", 3) }
  save.currentBox = 1
  save.pokedexReceived = true
  L.say("stand-in: the party of six and box 1 of the ROM's screenshot")

  local world = game.world
  world:warpToMapId("CHERRYGROVE_POKECENTER_1F", 5, 4, "up")
  P.settle(game)
  L.say("stand-in: the warp into Cherrygrove's Pokemon Center")

  local function top() return game.stack:top() end
  local function isBox(t) return t and getmetatable(t) == BillsPC end
  local CenterPcMenu = require("src.ui.gen2.CenterPcMenu")
  local function isCenterPc(t) return t and getmetatable(t) == CenterPcMenu end

  -- 1. The PC: the cell whose collision is COLL_PC ($93), from below.
  local pc
  local map = world.map
  for y = 0, (map.def.height or 8) * 2 - 1 do
    for x = 0, (map.def.width or 10) * 2 - 1 do
      if not pc and world:cellCollisionAcross(map, x, y) == 0x93 then pc = { x, y } end
    end
  end
  L.check(pc ~= nil, "the PC's cell (%s)", pc and (pc[1] .. "," .. pc[2]) or "none")
  if not pc then return L.fail("no PC") end
  P.walkTo(game, pc[1], pc[2] + 1)
  world.player.facing = "up"
  W.step(game, "up", true)
  L.U.tap(game, "a")
  for _ = 1, 40 do
    if isCenterPc(top()) then break end
    L.U.wait(6)
    if not isCenterPc(top()) then L.U.tap(game, "a") end
  end
  L.check(isCenterPc(top()), "the whose-PC menu")
  local screen
  for _ = 1, 20 do
    if isBox(top()) then break end
    L.U.tap(game, "a")
    L.U.wait(12)
  end
  screen = isBox(top()) and top() or nil
  L.check(screen ~= nil, "BILL's PC opens Polished's box")
  if not screen then return L.fail("no box") end
  L.U.wait(20)
  L.U.still(game, L.out .. "/box-open.png")
  L.check(screen.box == 1 and screen.pos == 0x10, "on box 1, the cursor on its first cell")

  local function at(pos) screen.pos = pos; screen.dirty = true end
  local function a() L.U.tap(game, "a") L.U.wait(6) end
  local function key(k) L.U.tap(game, k) L.U.wait(6) end
  local function pick(label)
    for _ = 1, 8 do
      local menu = screen.menu
      if not menu then return false end
      if BillsPC.LABELS[menu.items[menu.index]] == label then break end
      key("down")
    end
    a()
    return true
  end
  local function dismiss()
    for _ = 1, 4 do
      if not screen.text then break end
      a()
    end
  end

  -- Moving the cursor: right from the box's last column wraps to its first,
  -- up from the box's top row is the name, START goes to the name.
  at(0x14); key("right")
  L.check(screen.pos == 0x10, "right wraps in the row (%02x)", screen.pos)
  key("up")
  L.check(screen.pos == 0x00, "up from the top row: the name (%02x)", screen.pos)
  L.U.still(game, L.out .. "/box-name.png")
  key("left")
  L.check(screen.box == 20, "left on the name: box 20 (%d)", screen.box)
  key("right")
  L.check(screen.box == 1, "right: box 1 again")
  at(0x55); key("up")
  L.check(screen.pos == 0x44, "up from party 6: the grid's last column (%02x)", screen.pos)
  key("down")
  L.check(screen.pos == 0x55, "and down again: party 6 (%02x)", screen.pos)

  -- 2. Deposit Pikachu (party slot 6 at $55).
  at(0x55); a()
  L.check(screen.menu and screen.menu.items[1] == "DEPOSIT", "a party mon's menu: Deposit first")
  L.U.still(game, L.out .. "/box-party-menu.png")
  pick("Deposit")
  L.check(#save.party == 5 and Storage.grid(save, 1)[4] and Storage.grid(save, 1)[4].species == "PIKACHU",
    "Pikachu deposited to box 1's fourth cell")
  -- Withdraw Totodile (box cell 1).
  at(0x10); a()
  L.check(screen.menu and screen.menu.items[1] == "WITHDRAW", "a box mon's menu: Withdraw first")
  L.U.still(game, L.out .. "/box-storage-menu.png")
  pick("Withdraw")
  L.check(#save.party == 6 and save.party[6].species == "TOTODILE", "Totodile withdrawn to the party's end")
  L.check(Storage.grid(save, 1)[1] == nil, "its cell is empty")

  -- 3. Switch Magikarp (cell 2) to the last cell.
  at(0x11); a(); pick("Switch")
  L.check(screen.held ~= nil, "Switch picks Magikarp up")
  L.U.wait(4)
  L.U.still(game, L.out .. "/box-held.png")
  at(0x44); a()
  L.check(screen.held == nil and Storage.grid(save, 1)[20] and Storage.grid(save, 1)[20].species == "MAGIKARP",
    "placed in the last cell")
  -- Hoothoot (cell 3) to box 2: on the name, right, A.
  at(0x12); a(); pick("Switch")
  key("start")
  L.check(screen.pos < 0x10, "START: the name")
  key("right")
  L.check(screen.box == 2, "box 2 with Hoothoot in hand")
  a()
  local two = Storage.grid(save, 2)
  L.check(two[1] and two[1].species == "HOOTHOOT" and Storage.grid(save, 1)[3] == nil,
    "Hoothoot in box 2's first cell")
  L.check(save.currentBox == 2, "box 2 is the current box")
  L.U.still(game, L.out .. "/box-two.png")
  key("left")

  -- 4. The rules.  The last healthy mon: everyone but Cyndaquil fainted.
  for i = 2, #save.party do save.party[i].hp = 0 end
  at(0x50); a(); pick("Deposit")
  L.check(screen.text and screen.text.pages[1] == BillsPC.TEXT.lastHealthy, "the last healthy mon stays")
  L.U.still(game, L.out .. "/box-last.png")
  dismiss()
  for i = 2, #save.party do save.party[i].hp = save.party[i].maxHp end
  -- A held item to the bag: Pikachu (box 1, cell 4) holds a Berry.
  local pika = Storage.grid(save, 1)[4]
  pika.item = "BERRY"
  local before = (save.inventory and save.inventory.BERRY) or 0
  at(0x13); a(); pick("Item")
  L.check(screen.menu and screen.menu.items[2] == "BAG", "a held item: Bag")
  pick("Bag")
  L.check(pika.item == nil, "the Berry left Pikachu")
  L.U.still(game, L.out .. "/box-bag.png")
  dismiss()
  local after = 0
  local Bag = require("src.inventory.Bag")
  if Bag.count then after = Bag.count(save, "BERRY") else after = (save.inventory and save.inventory.BERRY) or 0 end
  L.say("berries: %s -> %s", tostring(before), tostring(after))
  -- Release Pikachu: No first, then Yes.
  at(0x13); a(); pick("Release")
  L.check(screen.yesno and screen.yesno.choice == 2, "Really release? starts on No")
  L.U.still(game, L.out .. "/box-release.png")
  key("up"); a()
  L.check(Storage.grid(save, 1)[4] == nil, "Pikachu released")
  dismiss()

  -- 5 (6b). The modes: SELECT to swap, A picks up at once; to item, a
  -- Berry moved from Cyndaquil to Magikarp, then to the pack's cell.
  key("select")
  L.check(screen.mode == BillsPC.SWAP, "SELECT: the swap mode")
  at(0x50); a()
  L.check(screen:holdingMon(), "swap: A picks Cyndaquil up")
  L.U.still(game, L.out .. "/box-swap.png")
  a()
  L.check(screen.held == nil and save.party[1].species == "CYNDAQUIL", "and puts it back")
  key("select")
  L.check(screen.mode == BillsPC.ITEM and screen:bagShown(), "SELECT: the item mode, the pack's cell")
  save.party[1].item = "BERRY"
  L.say("stand-in: Cyndaquil holds a Berry")
  at(0x50); a()
  L.check(screen:holdingItem(), "item: A takes the Berry")
  L.U.still(game, L.out .. "/box-item.png")
  at(0x44); a()
  local karp = Storage.grid(save, 1)[20]
  L.check(karp and karp.item == "BERRY" and save.party[1].item == nil, "onto Magikarp")
  a()
  at(0x03); a()
  L.check(karp.item == nil and screen.held == nil, "then to the pack")
  key("select")
  L.check(screen.mode == BillsPC.ITEM, "no mode change on the pack")
  at(0x51); key("select")
  L.check(screen.mode == BillsPC.MENU, "back to the menu mode")

  -- 6 (6b). The box's menu: Change, Theme, Rename.
  key("start"); a()
  L.check(screen.menu and screen.menu.items[1] == "CHANGE", "A on the name: the box's menu")
  L.U.still(game, L.out .. "/box-menu.png")
  pick("Change")
  L.check(screen.list and screen.list.kind == "change", "Change: the list of boxes")
  key("down"); key("down")
  L.U.still(game, L.out .. "/box-change.png")
  a()
  L.check(screen.box == 3 and save.currentBox == 3, "Change: box 3")
  key("start"); a(); pick("Theme")
  L.check(screen.list and screen.list.kind == "theme", "Theme: the list of themes")
  local first = screen.list.index
  key("down")
  L.check(screen.preview == first + 1, "the theme under the cursor is previewed (%s)", tostring(screen.preview))
  L.U.still(game, L.out .. "/box-theme.png")
  a()
  L.check(save.gleamingBoxThemes and save.gleamingBoxThemes[3] == first + 1, "Theme saved for box 3")
  key("start"); a(); pick("Rename")
  L.U.wait(10)
  local naming = top()
  L.check(naming ~= screen and naming.onDone ~= nil, "Rename: the naming screen")
  if naming ~= screen and naming.onDone then
    L.U.still(game, L.out .. "/box-rename.png")
    naming.onDone("Fire")
    L.say("stand-in: the name typed (\"Fire\")")
    L.U.wait(6)
  end
  L.check(Boxes.name(save, 3) == "Fire" and top() == screen, "box 3 is Fire")
  L.U.still(game, L.out .. "/box-renamed.png")

  -- 7. B: "Continue Box operations?" No.
  key("b")
  L.check(screen.yesno ~= nil, "B asks to continue")
  key("down"); a()
  L.check(not isBox(top()), "No closes the box")
  for _ = 1, 10 do
    if not isCenterPc(top()) then break end
    L.U.tap(game, "b")
    L.U.wait(10)
  end
  -- 8 (6b). BOX in START opens the same box.
  local menu, at2 = L.startPick(game, "Box")
  L.check(at2 ~= nil, "BOX in START")
  if menu and at2 then
    L.check(isBox(top()), "BOX opens the box")
    L.check(isBox(top()) and top().box == 3, "on the current box")
    L.U.still(game, L.out .. "/box-start.png")
    key("b"); L.U.tap(game, "down"); L.U.wait(6); L.U.tap(game, "a"); L.U.wait(10)
    L.check(not isBox(top()), "and closes")
    for _ = 1, 3 do
      if not L.isStartMenu(top()) then break end
      L.U.tap(game, "b"); L.U.wait(8)
    end
  end
  L.pass("Polished's box: the screen, deposit, withdraw, switch, across boxes, the rules, release, "
    .. "the modes, Change, Theme, Rename, BOX in START")
end
