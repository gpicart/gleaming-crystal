-- Phase 24, PR 4: the garden in the running game
-- (docs/dev/phase24-plan.md, cart/runtime/Garden.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/garden.lua
--
--   1. The house owned: eight plots in front of it, empty.
--   2. A Berry planted from the bag's Berries pocket, an Apricorn from the
--      box; the small tree on both; the AGENDA's "Garden: 2 growing".
--   3. The Squirtbottle waters the Berry once.
--   4. The next day: ripe, the fruit on the tree, "Garden: 2 ripe"; a full
--      Berries pocket leaves the fruit; then picked, 4 to 6 (watered) and 3
--      to 5, the plots empty again.
--   5. EXTRAS Off: no plots.
--   6. Phase 27, PR 3: the GARDEN upgrade: twelve plots, the ninth to
--      twelfth on the new ground east of the eighth, one planted.
--   7. The honey tree: Sweet Honey spread for the garden pen's next
--      arrival (GardenPen.lua), still there when asked again.
--
-- Stand-ins, all logged: the house owned, the bag, the box, the warps, the
-- day moved.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "garden")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("garden")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Garden = module("runtime.Garden", "yield")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local ApricornBox = module("runtime.ApricornBox", "list")
  local Options = module("runtime.Options", "extrasOn")
  local Items = module("runtime.Items", "engineId")
  L.check(House and Garden and DailyObjects and ApricornBox and Options and Items, "the cart's modules are loaded")
  local PackMenu = require("src.ui.gen2.PackMenu")
  -- The answers: yes, the first row of a menu (BERRY), the bag's row; for
  -- the apricorn, `menuDown` rows down first.
  local menuDown = 0
  P.input = function(top)
    if top and getmetatable(top) == PackMenu then return "a" end
    if game.world.choicebox then return "a" end
    if top and top.header and top.header.items then
      if menuDown > 0 then menuDown = menuDown - 1 return "down" end
      return "a"
    end
  end

  save.gleamingHouse = { owned = true, plots = {} }
  local oran = Items.engineId("ORAN_BERRY")
  local data = game.data
  for id, n in pairs(save.inventory or {}) do
    local def = data.items and data.items[id]
    if def and def.pocket == "BERRIES" and n > 0 then save.inventory[id] = nil end
  end
  save.inventory = save.inventory or {}
  save.inventory[oran] = 3
  save.inventory[Items.engineId("SQUIRTBOTTLE")] = 1
  save.polishedApricorns = { 0, 0, 2, 0, 0, 0, 0 }
  L.say("stand-in: the house owned, 3 Oran Berries, the Squirtbottle, 2 Yellow Apricorns")

  local real = DailyObjects.today
  local day = real()
  DailyObjects.today = function() return day end

  local function cell(i) return Garden.cell(i) end
  -- house-yard-plan.md: the plots are the yard's, each picked from the
  -- cell north of it.
  local function goTown()
    local x, y = cell(1)
    game.world:warpToMapId(House.YARD, x, y - 1, "down")
    P.settle(game)
  end
  local function plotNpc(i)
    local x, y = cell(i)
    return P.npcAt(game.world, x, y)
  end
  local function shown(i)
    local npc = plotNpc(i)
    return npc and npc.cartGardenShown
  end
  local function talk(i, label)
    local x, y = cell(i)
    local face = "down"
    game.world:warpToMapId(House.YARD, x, y - 1, face)
    P.settle(game)
    game.world.player.facing = face
    local since = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(10)
    local pages = P.through(game, label, since)
    P.settle(game)
    return P.joined(pages)
  end

  -- ------------------------------------------------ 1: the plots
  goTown()
  L.check(game.world.map.id == House.YARD, "in the yard (%s)", tostring(game.world.map.id))
  L.say("stand-in: warped onto the garden's walkway")
  local n = 0
  for i = 1, Garden.PLOTS do if plotNpc(i) then n = n + 1 end end
  L.check(n == Garden.PLOTS, "eight plots (%d)", n)
  L.check(shown(1) == "SPRITE_CART_FRUIT_SOIL", "an empty plot shows its soft soil (%s)", tostring(shown(1)))
  P.shot(game, "empty")

  -- ------------------------------------------------ 2: planting
  local text = talk(1, "plot 1")
  L.check(text:find("planted", 1, true) and text:find("Oran", 1, true), "an Oran Berry planted: %s", text:sub(-40))
  L.check(save.inventory[oran] == 2, "one taken from the bag (%s)", tostring(save.inventory[oran]))
  L.check(Garden.plot(save, 1) and Garden.plot(save, 1).item == oran, "plot 1 holds it")
  L.check(shown(1) == "SPRITE_CART_FRUIT_GROWING", "the small tree (%s)", tostring(shown(1)))
  menuDown = 1
  text = talk(2, "plot 2")
  menuDown = 0
  L.check(text:find("Apricorn", 1, true), "an Apricorn planted: %s", text:sub(-40))
  L.check(ApricornBox.box(save)[3] == 1, "one taken from the box")
  L.check(Garden.plot(save, 2) and Garden.plot(save, 2).apricorn, "plot 2 holds an Apricorn")
  L.check(L.agendaText(Garden.agendaRow(save, day)) == "Garden: 2 growing", "the AGENDA: %s",
    L.agendaText(Garden.agendaRow(save, day)))
  P.shot(game, "growing")

  -- ------------------------------------------------ 3: watering
  text = talk(1, "plot 1, water")
  L.check(text:find("watered", 1, true), "watered: %s", text:sub(-40))
  L.check(Garden.plot(save, 1).watered, "plot 1 watered")
  text = talk(1, "plot 1, again")
  L.check(text:find("growing", 1, true) and not text:find("Water it", 1, true), "once per planting: %s", text)

  -- ------------------------------------------------ 4: the next day
  day = day + 1
  L.say("stand-in: the clock moved a day")
  goTown()
  L.check(shown(1) == "SPRITE_CART_FRUIT_GARDEN_BERRY", "ripe: the berry on the tree (%s)", tostring(shown(1)))
  L.check(shown(2) == "SPRITE_CART_FRUIT_GARDEN_APRICORN", "ripe: the apricorn on the tree (%s)", tostring(shown(2)))
  L.check(L.agendaText(Garden.agendaRow(save, day)) == "Garden: 2 ripe", "the AGENDA: %s",
    L.agendaText(Garden.agendaRow(save, day)))
  P.shot(game, "ripe")
  -- A full Berries pocket.
  local saved = {}
  for k, v in pairs(save.inventory) do saved[k] = v end
  local filler = 0
  for id, def in pairs(data.items or {}) do
    if type(def) == "table" and def.pocket == "BERRIES" and id ~= oran and filler < 40 then
      save.inventory[id] = 99
      filler = filler + 1
    end
  end
  save.inventory[oran] = 99
  L.say("stand-in: the Berries pocket full")
  text = talk(1, "plot 1, full")
  L.check(text:find("no room", 1, true), "a full bag: %s", text:sub(-50))
  L.check(Garden.plot(save, 1) ~= nil, "the fruit stays on the tree")
  save.inventory = saved
  local want1 = Garden.yield(Garden.plot(save, 1), 1, DailyObjects.trainerId(save))
  text = talk(1, "plot 1, pick")
  L.check(text:find("picked", 1, true), "picked: %s", text:sub(-40))
  L.check(save.inventory[oran] == 2 + want1, "%d Oran Berries (watered)", want1)
  L.check(want1 >= 4 and want1 <= 6, "4 to 6 watered (%d)", want1)
  local want2 = Garden.yield(Garden.plot(save, 2), 2, DailyObjects.trainerId(save))
  text = talk(2, "plot 2, pick")
  L.check(ApricornBox.box(save)[3] == 1 + want2, "%d Yellow Apricorns into the box", want2)
  L.check(not Garden.plot(save, 1) and not Garden.plot(save, 2), "the plots empty again")
  L.check(shown(1) == "SPRITE_CART_FRUIT_SOIL", "plot 1 back to soft soil (%s)", tostring(shown(1)))
  L.check(Garden.agendaRow(save, day) == nil, "the AGENDA: no row")

  -- ------------------------------------------------ 5: EXTRAS
  Options.set(save, "extras", false)
  goTown()
  L.check(not plotNpc(1), "EXTRAS Off: no plots")
  Options.set(save, "extras", true)

  -- ------------------------------------------------ 6: twelve plots
  save.gleamingHouse.upgrades = { garden = true }
  L.say("stand-in: the GARDEN upgrade bought")
  goTown()
  n = 0
  for i = 1, Garden.MAX_PLOTS do if plotNpc(i) then n = n + 1 end end
  L.check(n == 12, "twelve plots (%d)", n)
  local x12, y12 = cell(12)
  L.check(game.world.map:isWalkableCell(x12, y12 - 1), "plot 12 is picked from its north")
  save.inventory[oran] = 3
  text = talk(12, "plot 12")
  L.check(text:find("planted", 1, true), "plot 12 planted: %s", text:sub(-40))
  L.check(Garden.plot(save, 12) ~= nil, "plot 12 holds it")
  P.shot(game, "twelve")

  -- ------------------------------------------------ 7: the honey tree
  -- garden-honey-plan.md: A opens the tree's menu; honey lasts the pen's
  -- next three arrivals; group honeys cost money.
  local Honey = module("runtime.HoneyTree", "spread")
  local Pen = module("runtime.GardenPen", "spreadHoney")
  L.check(Honey ~= nil and Pen ~= nil, "the honey tree's module")
  save.inventory[Items.engineId("SWEET_HONEY")] = 1
  game.world:setMoney(0, 48200)
  L.say("stand-in: one Sweet Honey, ¥48,200")
  local hx, hy = Honey.CELL[1], Honey.CELL[2]
  local pick, menus = nil, {}
  local function tree(label, want, shot)
    game.world:warpToMapId(House.YARD, hx, hy + 1, "up")
    P.settle(game)
    game.world.player.facing = "up"
    pick = want
    local shotTaken = false
    P.input = function(top)
      if top and top.screenId == "GleamingHoneyMenu" then
        if not shotTaken then
          shotTaken = true
          menus[#menus + 1] = top
          L.U.wait(6)
          if shot then P.shot(game, shot) end
        end
        if not pick then return "b" end
        local rows = top:rows()
        local r
        for i, row in ipairs(rows) do if row.key == pick then r = i end end
        if top.index < r then return "down" end
        if top.index > r then return "up" end
        pick = nil
        return "a"
      end
      if game.world.choicebox then return "a" end
    end
    local since = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(10)
    local pages = P.through(game, label, since)
    P.settle(game)
    P.input = nil
    return P.joined(pages)
  end
  L.check(P.npcAt(game.world, hx, hy) or (goTown() or P.npcAt(game.world, hx, hy)), "the tree at (%d,%d)", hx, hy)
  text = tree("the tree, Sweet Honey", "sweet", "honey-menu")
  L.check(#menus == 1, "A opens the tree's menu")
  L.check(text:find("spread", 1, true) and text:find("next three", 1, true), "the honey spread: %s", text)
  L.check(not save.inventory[Items.engineId("SWEET_HONEY")] or save.inventory[Items.engineId("SWEET_HONEY")] == 0,
    "the Sweet Honey used")
  local on = Pen.honey(save)
  L.check(on and on.kind == "sweet" and on.left == 3, "Sweet Honey for three arrivals")
  goTown()
  P.shot(game, "honey")
  text = tree("the tree, Baby Honey", "baby", "honey-menu-on")
  L.check(text:find("Sweet Honey", 1, true) and text:find("takes", 1, true), "asks before replacing: %s", text)
  on = Pen.honey(save)
  L.check(on and on.kind == "baby" and on.left == 3, "the Baby Honey in its place (%s)", on and on.kind or "none")
  L.check(game.world:money(0) == 47700, "¥500 paid (%d)", game.world:money(0))
  tree("the tree, B", nil)
  L.check(#menus == 3 and Pen.honey(save).kind == "baby", "B leaves it as it was")
  DailyObjects.today = real

  L.pass("the garden: a Berry and an Apricorn planted, watered, ripe the next day, a full bag, picked; "
    .. "twelve plots; the honey tree's menu, Sweet Honey then the Baby Honey in its place")
end
