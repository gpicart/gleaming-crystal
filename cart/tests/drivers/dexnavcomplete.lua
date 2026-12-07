-- The DexNav's complete area (docs/dev/dexnav-complete-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dexnavcomplete.lua
--
-- 1. Route 29 by day with every species of the area caught but Pidgey: the
--    count is one short, the ball red, no complete line (screenshot).
-- 2. The DexNav calls Pidgey and a Master Ball holds it; back on the field
--    the box says the area is complete (screenshot).
-- 3. The DexNav again: the count gold, the star, the complete line on the
--    footer (screenshot).
-- 4. Another catch on the same map: no second box.
--
-- Stand-ins, all logged: the party, the Pokedex, the clock, the warp, the
-- Nav Antenna, the Master Balls.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "dexnavcomplete")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("dexnavcomplete")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local DexNav = runtimeModule("runtime.DexNav")
  local DexNavMenu = runtimeModule("runtime.ui.DexNavMenu")
  L.check(DexNav and DexNavMenu, "the cart's DexNav is loaded")
  local StartMenu = require("src.ui.gen2.StartMenu")

  local lead = Mon.new(data, "QUILAVA", 40)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lead.item = nil
  save.party = { lead }
  save.pokedexReceived = true
  save.pokedex = { seen = {}, caught = {} }
  save[DexNav.COMPLETE_KEY] = nil
  save.inventory = save.inventory or {}
  save.inventory.MASTER_BALL = 5
  save.inventory.NAV_ANTENNA = 1
  for _, rod in ipairs({ "OLD_ROD", "GOOD_ROD", "SUPER_ROD" }) do save.inventory[rod] = nil end
  L.say("stand-in: a level 40 Quilava, an empty Pokedex, no rods, the Nav Antenna, Master Balls")

  local world = game.world
  world.clockHour = 12
  world:applyPalettes()
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  P.settle(game)
  L.say("stand-in: the clock at 12:00, the warp onto Route 29")

  -- Every species of the area caught but Pidgey.
  local info = DexNav.read(game)
  local forms = save[DexNav.SAVE_KEY] or {}
  save[DexNav.SAVE_KEY] = forms
  for _, pages in pairs(info.byTod) do
    for _, page in ipairs(pages) do
      for _, row in ipairs(page.rows) do
        if row.species ~= "PIDGEY" then
          save.pokedex.seen[row.species], save.pokedex.caught[row.species] = true, true
          if row.form then
            forms[row.species] = forms[row.species] or {}
            forms[row.species][row.form] = true
          end
        end
      end
    end
  end
  info = DexNav.read(game)
  L.check(info.total > 1 and info.caught == info.total - 1, "the area is one short (%d/%d)", info.caught, info.total)
  L.say("stand-in: the Pokedex with the area caught but Pidgey (%s)", info.areaKey)

  local function top() return game.stack:top() end
  local function isMenu(t, mt)
    if mt == StartMenu then return L.isStartMenu(t) end
    return t and getmetatable(t) == mt
  end
  local function openDexNav()
    local menu = L.startMenu(game, 3)
    if not menu then return nil end
    local at = L.startRow(menu, "DexNav")
    if not at then return nil end
    L.startMoveTo(game, menu, at)
    L.U.tap(game, "a")
    L.U.wait(10)
    return isMenu(top(), DexNavMenu) and top() or nil
  end
  local function closeAll()
    for _ = 1, 20 do
      if not (isMenu(top(), DexNavMenu) or L.isStartMenu(top())) then break end
      L.U.tap(game, "b")
      L.U.wait(4)
    end
    P.settle(game)
  end

  -- 1. One short.
  local nav = openDexNav()
  L.check(nav ~= nil, "DEXNAV opens on Route 29")
  if not nav then return end
  L.check(not nav:complete(), "not complete")
  local row = nav:select("GRASS_DAY", function(r) return r.species == "PIDGEY" end)
  L.check(row ~= nil, "the Pidgey row")
  L.U.wait(6)
  local v = nav:view()
  L.check(v.footer and v.footer.stateKind ~= "complete", "no complete line yet")
  L.U.still(game, L.out .. "/dexnavcomplete-short.png")

  -- 2. The call and the catch.
  L.U.tap(game, "a") L.U.wait(6)
  L.check(isMenu(top(), DexNavMenu) and top().card, "A opens the card")
  L.U.tap(game, "a")
  for _ = 1, 600 do
    if P.inBattle(game) then break end
    if world.textbox or world.choicebox then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  L.check(P.inBattle(game) ~= nil, "A calls a battle")
  local screen
  L.waitFor("the battle menu", function()
    local t = top()
    if t and t.battle and t.phase == "menu" then screen = t return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  if not screen then return end
  L.check(screen.battle.enemy and screen.battle.enemy.species == "PIDGEY", "a wild Pidgey")
  screen:useItem("MASTER_BALL")
  local sawBox = false
  for _ = 1, 4000 do
    local t = top()
    if not P.inBattle(game) and world.textbox and world.lastText == DexNav.COMPLETE_TEXT then
      sawBox = true
      L.U.wait(60)
      L.U.still(game, L.out .. "/dexnavcomplete-box.png")
      break
    end
    if t == screen and screen.phase == "naming" then L.U.tap(game, "b") else L.U.tap(game, "a") end
    L.U.wait(2)
  end
  L.check(sawBox, "back on the field, the box says the area is complete")
  for _ = 1, 60 do
    if not world.textbox then break end
    L.U.tap(game, "a") L.U.wait(4)
  end
  P.settle(game)
  L.check(save[DexNav.COMPLETE_KEY] and save[DexNav.COMPLETE_KEY][tostring(world.map.id)] ~= nil, "the save keeps it")

  -- 3. Complete.
  nav = openDexNav()
  L.check(nav ~= nil and nav:complete(), "DEXNAV again: complete")
  if not nav then return end
  nav:select("GRASS_DAY", function(r) return r.species == "PIDGEY" end)
  L.U.wait(6)
  v = nav:view()
  L.check(v.footer and v.footer.stateKind == "complete", "the complete line on the footer (%s)",
    tostring(v.footer and v.footer.state))
  L.U.still(game, L.out .. "/dexnavcomplete-done.png")
  closeAll()

  -- 4. No second box for the same area.
  DexNav.state.pending = { map = world.map.id, key = DexNav.speciesKey("SENTRET") }
  L.U.wait(60)
  L.check(not (world.textbox and world.lastText == DexNav.COMPLETE_TEXT), "no second box for the same area")
  L.pass("a complete area: the box once, the star and the line in the DexNav")
end
