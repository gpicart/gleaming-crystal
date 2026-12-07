-- The house advisor (cart/runtime/HouseAdvisor.lua,
-- docs/dev/house-advisor-plan.md, PR 1) in the running game:
--   1. the desk a cell longer: the bar from (14, 3) to (14, 6), the arms on
--      (15, 3) and (15, 6), the advisor at (15, 4) above the agent;
--   2. four badges, no house: across the desk she says to buy it first;
--   3. the house owned, six badges, the dummy bought: her menu (scrolling,
--      past five rows), DUMMY ("already have it") and BOUTIQUE ("needs the
--      CATALOGUE"), then CANCEL and her goodbye;
--   4. the agent still answers across the desk, a cell south;
--   5. shots of the desk with both of them, in 2D and (with Gmarc's Gen 2
--      Voxel Mod) in 3D, and of her menu.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/houseadvisor.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "houseadvisor")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function npcAt(game, x, y)
  for _, npc in ipairs(game.world.npcs or {}) do
    if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
  end
end

return function(game)
  L.open("houseadvisor")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local Advisor = module("runtime.HouseAdvisor", "rows")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and Advisor and Options, "the cart's modules are loaded")
  Options.set(save, "extras", true)
  world.checkTrainerBattle = function() return false end
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  local function badges(n)
    save.player.badges = {}
    for i = 1, n do save.player.badges[NAMES[i]] = true end
    L.say("stand-in: %d badges", n)
  end
  local a, p = House.AGENT, Advisor.PERSON

  -- The menu: the rows asked for, in turn, by label; a shot of it once.
  local want, menuShot, labelsSeen = {}, false, nil
  P.input = function(top)
    local id = top and top.screenId
    if id ~= "Gen2ScriptMenu" and id ~= "GleamingScrollMenu" then return nil end
    local labels = top.labels or {}
    if not labelsSeen then
      labelsSeen = {}
      for i, l in ipairs(labels) do labelsSeen[i] = tostring(type(l) == "table" and (l.text or l.label) or l) end
      L.say("her menu (%s): %s", id, table.concat(labelsSeen, ", "))
    end
    if not menuShot then
      menuShot = true
      L.U.wait(10)
      L.U.still(game, L.out .. "/houseadvisor-menu.png")
    end
    -- Nothing asked for (the agent's menu): B, her CANCEL.
    if not want[1] then return "b" end
    local target = #labels
    do
      for i, l in ipairs(labelsSeen) do
        if l:upper() == want[1] then target = i end
      end
    end
    local at = top.index or top.row or 1
    if at < target then return "down" end
    if at > target then return "up" end
    table.remove(want, 1)
    return "a"
  end

  -- ------------------------------------------------ 1: the desk
  badges(4)
  save.gleamingHouse = { owned = false, plots = {}, upgrades = {} }
  world:warpToMapId(a.map, Advisor.PERSON.x - 2, Advisor.PERSON.y, "right")
  P.settle(game)
  local m = world.map
  L.check(m.blocks[1 * m.width + 7 + 1] == 0x65 and m.blocks[2 * m.width + 7 + 1] == 0x63
    and m.blocks[3 * m.width + 7 + 1] == 0x64, "the desk on blocks (7,1), (7,2) and (7,3)")
  for y = 3, 6 do L.check(not m:isWalkableCell(14, y), "the bar on (14, %d)", y) end
  L.check(not m:isWalkableCell(15, 3) and not m:isWalkableCell(15, 6), "the arms on (15, 3) and (15, 6)")
  L.check(m:isWalkableCell(15, 2) and m:isWalkableCell(14, 2), "the floor north of the desk is free")
  L.check(npcAt(game, p.x, p.y) ~= nil, "the advisor at (%d,%d)", p.x, p.y)
  L.check(npcAt(game, a.x, a.y) ~= nil, "the agent at (%d,%d)", a.x, a.y)

  -- ------------------------------------------------ 2: no house yet
  local said = P.joined(P.across(game, p.x, p.y, "the advisor, no house"))
  L.check(said:find("Buy the house", 1, true) ~= nil, "no house: she says to buy it first (%s)", said)
  L.check(Advisor.state.last == "nohouse", "no house: no menu (%s)", tostring(Advisor.state.last))

  -- ------------------------------------------------ 3: her menu
  badges(6)
  save.gleamingHouse = { owned = true, plots = {}, upgrades = { dummy = true } }
  L.say("stand-in: the house owned, the dummy bought")
  want = { "DUMMY", "BOUTIQUE", "CANCEL" }
  said = P.joined(P.across(game, p.x, p.y, "the advisor, six badges"))
  L.check(labelsSeen and #labelsSeen == 11, "six badges: ten rows and CANCEL (%d)", labelsSeen and #labelsSeen or 0)
  L.check(said:find("practice dummy", 1, true) ~= nil, "she explains the dummy")
  L.check(said:find("You already have", 1, true) ~= nil, "the dummy is already bought")
  L.check(said:find("evolution stones", 1, true) ~= nil, "she explains BOUTIQUE")
  L.check(said:find("CATALOGUE first", 1, true) ~= nil, "BOUTIQUE needs the catalogue")
  L.check(said:find("Enjoy your home", 1, true) ~= nil, "her goodbye")
  L.check(not said:find("¥", 1, true), "she says no price")
  L.check(table.concat(Advisor.state.seen or {}, ",") == "dummy,boutique", "the two rows explained (%s)",
    table.concat(Advisor.state.seen or {}, ","))

  -- ------------------------------------------------ 4: the agent, a cell south
  -- Her menu answered with CANCEL.
  want, labelsSeen, menuShot = {}, nil, true
  House.state.last = nil
  P.across(game, a.x, a.y, "the agent")
  L.check(House.state.last ~= nil, "the agent still answers across her desk (%s)", tostring(House.state.last))
  P.input = nil

  -- ------------------------------------------------ 5: the shots
  local Pipelines = require("src.render.Pipelines")
  local Voxel = module("compat.Voxel", "state")
  local has3d = Voxel and Voxel.state and Voxel.state.api
  L.say("3D: %s", has3d and "yes" or ("no (" .. tostring(Voxel and Voxel.state and Voxel.state.reason) .. ")"))
  for _, mode in ipairs(has3d and { "2d", "3d" } or { "2d" }) do
    Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
    world:warpToMapId(a.map, a.x - 3, a.y + 1, "up")
    P.settle(game)
    L.U.wait(mode == "3d" and 120 or 20)
    L.U.shot(game, L.out .. "/houseadvisor-desk-" .. mode .. ".png")
  end
  Pipelines.setLevel("voxel", 0)
  L.pass("the house advisor: the longer desk, her lines without a house, her menu and two rows, the agent beside her")
end
