-- The decorating mode lists everything owned (playtest 2026-11-27: the
-- trophy case went missing from Furniture on the wall's row, where only
-- what fit was listed).  HouseDecor.offers, ui/HouseDecorMode.lua.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/decorgrey.lua
--
--   1. On the wall's row, before a free wall slot: Furniture lists the TV
--      and the trophy case, neither greyed (2026-11-30: the case stands
--      against the north wall too); A sets the case up there.
--   2. Put away again (a stand-in), on a free floor block: the case not
--      greyed, set up.  (The greyed rows: tests/polished_cart_furniture_test.)
--
-- Stand-ins, all logged: the house owned, the furniture owned, a bookcase
-- and a fridge set up.  Shots in SHOT_DIR: decorgrey-<name>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "decorgrey")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local CASE = "cart_trophy_case"

return function(game)
  L.open("decorgrey")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "offers")
  local F = module("runtime.HouseFurniture", "opensAt")
  L.check(House and HD and F, "the cart's modules are loaded")
  game.world.checkTrainerBattle = function() return false end
  local furniture = {}
  for _, p in ipairs(F.PIECES) do if not p.free then furniture[p.id] = true end end
  save.gleamingHouse = { owned = true, plots = {}, furniture = furniture }
  L.say("stand-in: the house and every piece of furniture owned")
  local layout = House.decor(save)
  HD.place(layout, HD.attrOf, "cart_bookcase", 8, 0)
  HD.place(layout, HD.attrOf, "cart_fridge", 10, 0)
  L.say("stand-in: a bookcase and a fridge set up")

  local function mode()
    local t = game.stack:top()
    return t and t.screenId == "GleamingHouseDecor" and t or nil
  end
  local function key(k)
    L.U.tap(game, k)
    L.U.wait(3)
  end
  local T = House.TABLE[1]
  game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  do
    local input, stop = P.input, P.stop
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    P.talkAt(game, T[1], T[2], "the table")
    P.input, P.stop = input, stop
  end
  L.U.wait(15)
  local m = mode()
  L.check(m, "the decorating mode")
  local function goTo(x, y)
    for _ = 1, 40 do
      if m.x == x and m.y == y then return end
      if m.x < x then key("right") elseif m.x > x then key("left")
      elseif m.y < y then key("down") else key("up") end
    end
  end
  local function to(label)
    for _ = 1, 16 do
      if not m.menu then return false end
      if m.menu.labels[m.menu.index] == label then return true end
      key("down")
    end
    return false
  end

  -- ------------------------------------------------ 1: the wall's row
  goTo(5, 1)
  key("a")
  L.say("categories: %s", m.menu and table.concat(m.menu.labels, ",") or "none")
  L.check(to("Furniture"), "Furniture among the categories")
  key("a")
  local rows = m.menu and table.concat(m.menu.labels, ",") or ""
  L.check(rows:find("TV", 1, true) and rows:find("Trophy Case", 1, true), "the TV and the case listed (%s)", rows)
  L.check(to("Trophy Case"), "the cursor on the case")
  L.check(not (m.menu.notes and m.menu.notes[m.menu.index]), "not greyed on the wall slot")
  L.U.wait(6)
  P.shot(game, "wall-row")
  key("a")
  if m.message then key("a") end
  local wallPiece
  for _, p in ipairs(HD.pieces(layout)) do if p.id == CASE then wallPiece = p end end
  L.check(wallPiece and wallPiece.x == 4 and wallPiece.y == 0, "the case set up against the wall, on the slot (4, 0)")
  L.U.wait(6)
  P.shot(game, "wall-row-set")
  for i, p in ipairs(HD.pieces(layout)) do
    if p.id == CASE then table.remove(layout.pieces, i) break end
  end
  L.say("stand-in: the case put away again")

  -- ------------------------------------------------ 2: a free floor block
  goTo(4, 3)
  key("a")
  L.check(to("Furniture"), "Furniture on the floor")
  key("a")
  L.check(to("Trophy Case"), "the case")
  L.check(not (m.menu.notes and m.menu.notes[m.menu.index]), "not greyed on the floor")
  L.U.wait(6)
  P.shot(game, "floor")
  key("a")
  if m.message then key("a") end
  L.check(HD.standing(layout, CASE), "the case set up")
  key("b")
  P.settle(game)
  L.U.wait(30)
  P.shot(game, "room")
  L.pass("the decorating mode lists everything owned; the case set up against the wall, and on the floor")
end
