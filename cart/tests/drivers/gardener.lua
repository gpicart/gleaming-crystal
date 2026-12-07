-- The gardener in the running game (docs/dev/house-life-plan.md, PR 2;
-- cart/runtime/Garden.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gardener.lua
--
--   1. The agent, five badges: GARDENER on her menu, ¥20,000.
--   2. The yard: the gardener at his cell; a shot.
--   3. Three plots ripe (two Oran Berries, a Yellow Apricorn), one growing:
--      talking to him picks the three at once (the Berries into the bag,
--      the Apricorns into the box), shows them in a window with their icons
--      (a shot) and plants them again with YES, one
--      fruit each; the growing plot untouched.
--   4. The same day: nothing ripe.  The next day: the replanted plots give
--      one more each (his watering), picked again.
--
-- Stand-ins, all logged: the house owned and its other upgrades, the
-- badges, the money, the day, the plots, the bag, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "gardener")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("gardener")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Garden = module("runtime.Garden", "yield")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local ApricornBox = module("runtime.ApricornBox", "list")
  local Items = module("runtime.Items", "engineId")
  L.check(House and Services and Garden and DailyObjects and ApricornBox and Items, "the cart's modules are loaded")

  save.gleamingHouse = { owned = true, plots = {}, upgrades = { record = true, dummy = true, daycare = true,
    garden = true, tms = true, tutor = true } }
  L.say("stand-in: the house owned with every upgrade open at five badges but the gardener")
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true }
  save.player.kantoBadges = {}
  L.say("stand-in: five badges")
  game.world:setMoney(0, 50000)
  L.say("stand-in: ¥50,000")
  local oran = Items.engineId("ORAN_BERRY")
  save.inventory = save.inventory or {}
  save.inventory[oran] = 0
  save.polishedApricorns = { 0, 0, 0, 0, 0, 0, 0 }
  L.say("stand-in: no Oran Berries, an empty Apricorn Box")
  local real = DailyObjects.today
  local day = real()
  DailyObjects.today = function() return day end

  local listed, listShot = nil, false
  P.input = function(top)
    if game.world.choicebox then return "a" end
    -- The harvest's window (ui/HarvestList.lua): its rows, a shot, A.
    if top and top.screenId == "GleamingHarvestList" then
      listed = {}
      for _, row in ipairs(top.rows or {}) do listed[#listed + 1] = ("%s x%d"):format(row.name, row.count) end
      if not listShot then
        listShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/gardener-harvest.png")
      end
      return "a"
    end
    if top and top.screenId == "Gen2ScriptMenu" then return "a" end
  end

  -- ------------------------------------------------ 1: the agent
  local a = House.AGENT
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  local said = P.joined(P.across(game, a.x, a.y, "the agent, GARDENER"))
  L.check(Services.has(save, "gardener"), "the gardener bought")
  L.check(game.world:money(0) == 45000, "¥5,000 paid (%d left)", game.world:money(0))
  L.check(said:find("gardener", 1, true) ~= nil, "she named him (%s)", said)

  -- ------------------------------------------------ 2-3: the yard
  Garden.plant(save, 1, oran, false, day - 1)
  Garden.plant(save, 2, oran, false, day - 1)
  Garden.plant(save, 3, "YLW_APRICORN", true, day - 1)
  Garden.plant(save, 4, oran, false, day)
  L.say("stand-in: plots 1-3 planted yesterday (two Oran Berries, a Yellow Apricorn), plot 4 today")
  local G = Garden.GARDENER
  game.world:warpToMapId(House.YARD, G.x, G.y - 1, "down")
  P.settle(game)
  L.say("stand-in: the warp into the yard")
  L.check(P.npcAt(game.world, G.x, G.y), "the gardener at (%d,%d)", G.x, G.y)
  L.check(Garden.gardenerDay(save) == day, "his rounds from today (%s)", tostring(Garden.gardenerDay(save)))
  L.check(Garden.watered(save, Garden.plot(save, 4)), "plot 4, planted today, watered by his round")
  P.shot(game, "yard")
  local y1 = Garden.yield(Garden.plot(save, 1), 1, DailyObjects.trainerId(save), save)
  local y2 = Garden.yield(Garden.plot(save, 2), 2, DailyObjects.trainerId(save), save)
  local y3 = Garden.yield(Garden.plot(save, 3), 3, DailyObjects.trainerId(save), save)
  said = P.joined(P.talkAt(game, G.x, G.y, "the gardener, three ripe"))
  L.check(Garden.state.last == "replanted", "picked and planted again (%s)", tostring(Garden.state.last))
  local shown = table.concat(listed or {}, ", ")
  L.check(listed and #listed == 2, "the harvest's window: a row a kind (%s)", shown)
  L.check(shown:find(("x%d"):format(y1 + y2), 1, true) and shown:find("Apricorn", 1, true),
    "the Oran Berries and the Yellow Apricorns, counted (%s)", shown)
  L.check(said:find("ripe for you", 1, true) ~= nil, "his line over it (%s)", said)
  L.check((save.inventory[oran] or 0) == y1 + y2 - 2, "%d Oran Berries in the bag (%s)", y1 + y2 - 2,
    tostring(save.inventory[oran]))
  L.check(ApricornBox.box(save)[3] == y3 - 1, "%d Yellow Apricorns in the box (%d)", y3 - 1, ApricornBox.box(save)[3])
  for i = 1, 3 do
    local p = Garden.plot(save, i)
    L.check(p and p.day == day, "plot %d planted again today", i)
  end
  L.check(Garden.plot(save, 4).day == day, "plot 4 untouched")
  P.shot(game, "replanted")

  -- ------------------------------------------------ 4: the next days
  said = P.joined(P.talkAt(game, G.x, G.y, "the gardener, the same day"))
  L.check(Garden.state.last == "none", "the same day: nothing ripe (%s)", tostring(Garden.state.last))
  day = day + 1
  L.say("stand-in: the next day")
  local before = save.inventory[oran] or 0
  local want = 0
  for i = 1, 2 do
    local p = Garden.plot(save, i)
    want = want + Garden.yield(p, i, DailyObjects.trainerId(save), save)
    L.check(Garden.yield(p, i, DailyObjects.trainerId(save), save) ==
      Garden.yield(p, i, DailyObjects.trainerId(save)) + 1, "plot %d: one more for his watering", i)
  end
  said = P.joined(P.talkAt(game, G.x, G.y, "the gardener, the next day"))
  L.check((save.inventory[oran] or 0) >= before + want - 3, "the Oran Berries picked again (%d -> %d)", before,
    save.inventory[oran] or 0)

  DailyObjects.today = real
  P.input = nil
  L.pass("the gardener: bought, in the yard, every ripe plot picked at once and planted again, his watering")
end
