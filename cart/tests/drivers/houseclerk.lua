-- The house clerk's new rows in the running game (docs/dev/house-life-plan.md,
-- PR 1; cart/runtime/HouseServices.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/houseclerk.lua
--
--   1. The agent, the clerk bought, seven badges: BOUTIQUE and CANDY on her
--      menu, ¥30,000 each.
--   2. The clerk's menu scrolls (six rows and Cancel): a shot of it.
--   3. CANDY, no jar in the bag: the jar handed over; the day's line; a
--      Rare Candy at ¥4,800 (two already bought today, so the third), then
--      refused; an Exp. Candy S into the jar at ¥800.
--   4. After the Hall of Fame: no day's line, a fourth Rare Candy bought.
--   5. HELD ITEMS at seven badges: Leftovers and King's Rock on sale, no
--      Light Clay yet; Leftovers bought.  STONES: the nine.
--
-- Stand-ins, all logged: the house owned and its upgrades, the badges, the
-- Hall of Fame entry, the money, the day's count, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "houseclerk")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("houseclerk")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Items = module("runtime.Items", "engineId")
  L.check(House and Services and Items, "the cart's modules are loaded")
  save.gleamingHouse = { owned = true, plots = {}, upgrades = { dummy = true, garden = true, daycare = true,
    record = true, shop = true, tms = true, tutor = true, gardener = true } }
  L.say("stand-in: the house owned, the catalogue clerk and the other upgrades but the trainer bought")
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  save.player.badges = {}
  for i = 1, 7 do save.player.badges[NAMES[i]] = true end
  save.player.kantoBadges = {}
  L.say("stand-in: seven badges")
  game.world:setMoney(0, 200000)
  L.say("stand-in: ¥200,000")
  local function money() return game.world:money(0) end
  local function inv(id) return tonumber((save.inventory or {})[Items.engineId(id)]) or 0 end

  local rows, yesno = {}, {}
  local martSeen, buying, bought0, boughtOf = nil, nil, 0, nil
  local scrollShot = false
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    if id == "Gen2ScriptMenu" or id == "GleamingScrollMenu" then
      if id == "GleamingScrollMenu" and not scrollShot then
        scrollShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/houseclerk-menu.png")
      end
      local want = rows[1] or 1
      local at = top.index or top.row or 1
      if at < want then return "down" end
      if at > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    if top and top.martType ~= nil and top.buildEntries then
      if top.phase == "buy" and not martSeen then
        martSeen = {}
        for _, e in ipairs(top.entries or {}) do martSeen[#martSeen + 1] = { id = tostring(e.id), price = e.price } end
        L.U.wait(10)
        L.U.still(game, L.out .. "/houseclerk-mart-" .. #martSeen .. ".png")
      end
      if buying and boughtOf() > bought0 then buying = nil end
      if buying then
        if top.phase == "buy" then
          for i, entry in ipairs(top.entries or {}) do
            if entry.id == buying then
              if top.index ~= i then top.index = i; top.scroll = math.max(0, i - 4) end
            end
          end
        end
        -- Refused (the day's Rare Candies gone): once its line is up, out.
        if top.cartDriverTries and top.cartDriverTries > 40 then buying = nil end
        top.cartDriverTries = (top.cartDriverTries or 0) + 1
        return "a"
      end
      if top.phase == "buy" then return "b" end
      if martSeen then return "b" end
      return "a"
    end
  end
  local function find(list, id)
    for _, e in ipairs(list or {}) do if e.id == id then return e end end
  end

  -- ------------------------------------------------ 1: the agent
  local a = House.AGENT
  local function agent(label)
    game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
    P.settle(game)
    return P.joined(P.across(game, a.x, a.y, label))
  end
  -- Her menu: BOUTIQUE, CANDY, FURNITURE, CANCEL.
  rows, yesno = { 1 }, { true }
  local said = agent("the agent, BOUTIQUE")
  L.check(Services.has(save, "boutique"), "BOUTIQUE bought")
  L.check(money() == 190000, "¥10,000 paid (%d left)", money())
  L.check(said:find("held", 1, true) ~= nil, "she named the held items (%s)", said)
  rows, yesno = { 1 }, { true }
  said = agent("the agent, CANDY")
  L.check(Services.has(save, "candy"), "CANDY bought")
  L.check(money() == 180000, "¥10,000 paid (%d left)", money())

  -- ------------------------------------------------ 2-3: CANDY
  local SP = House.SERVICE_PLACES
  game.world:warpToMapId(House.BASEMENT, 1, 4, "up")
  P.settle(game)
  L.say("stand-in: the warp into the basement")
  save.inventory[Items.engineId("CANDY_JAR")] = nil
  L.say("stand-in: no Candy Jar")
  save.gleamingDaily = save.gleamingDaily or {}
  save.gleamingDaily.rareCandy = 2
  L.say("stand-in: two Rare Candies bought today")
  local candyId = Items.engineId("RARE_CANDY")
  local function clerk(label, pick)
    martSeen = nil
    rows = { pick, 7 }
    local text = P.joined(P.talkAt(game, SP.shop.x, SP.shop.y, label))
    P.settle(game)
    return text, martSeen or {}
  end
  buying, bought0, boughtOf = candyId, inv("RARE_CANDY"), function() return inv("RARE_CANDY") end
  local m0 = money()
  local list
  said, list = clerk("the clerk, CANDY", 4)
  buying = nil
  L.check(scrollShot, "the clerk's menu scrolled")
  L.check(inv("CANDY_JAR") == 1, "the Candy Jar handed over")
  L.check(said:find("CANDY JAR", 1, true) ~= nil, "his jar line (%s)", said)
  L.check(said:find("1", 1, true) ~= nil and said:find("today", 1, true) ~= nil, "one left today, said")
  L.check(find(list, candyId) and find(list, candyId).price == 4800, "Rare Candy at ¥4,800")
  L.check(#list == 6, "six rows: Rare Candy and the five Exp. Candies (%d)", #list)
  L.check(inv("RARE_CANDY") == bought0 + 1, "the third Rare Candy bought")
  L.check(m0 - money() == 4800, "¥4,800 paid (%d)", m0 - money())
  L.check(save.gleamingDaily.rareCandy == 3, "the day's count: 3 (%s)", tostring(save.gleamingDaily.rareCandy))

  said, list = clerk("the clerk, CANDY, none left", 4)
  L.check(said:find("tomorrow", 1, true) ~= nil, "none left today, said (%s)", said)
  L.check(not find(list, candyId), "no Rare Candy on the row")
  local jar = save.polishedCandies or {}
  local s0 = tonumber(jar[2]) or 0
  local expS = Items.engineId("EXP_CANDY_S")
  buying, bought0, boughtOf = expS, s0, function() return tonumber((save.polishedCandies or {})[2]) or 0 end
  m0 = money()
  clerk("the clerk, an Exp. Candy S", 4)
  buying = nil
  L.check((tonumber((save.polishedCandies or {})[2]) or 0) == s0 + 1, "an Exp. Candy S in the jar")
  L.check(m0 - money() == 800, "¥800 paid (%d)", m0 - money())

  -- ------------------------------------------------ 4: after the Hall of Fame
  local HallOfFame = require("src.core.gen2.HallOfFame")
  local hof = HallOfFame.hasEntered
  HallOfFame.hasEntered = function() return true end
  L.say("stand-in: the Hall of Fame entered")
  buying, bought0, boughtOf = candyId, inv("RARE_CANDY"), function() return inv("RARE_CANDY") end
  said, list = clerk("the clerk, CANDY, after the Hall of Fame", 4)
  buying = nil
  L.check(not said:find("today", 1, true), "no day's line (%s)", said)
  L.check(inv("RARE_CANDY") == bought0 + 1, "a fourth Rare Candy bought")
  HallOfFame.hasEntered = hof

  -- ------------------------------------------------ 5: HELD ITEMS, STONES
  local left = Items.engineId("LEFTOVERS")
  buying, bought0, boughtOf = left, inv("LEFTOVERS"), function() return inv("LEFTOVERS") end
  m0 = money()
  said, list = clerk("the clerk, HELD ITEMS", 6)
  buying = nil
  L.check(find(list, left) and find(list, Items.engineId("KINGS_ROCK")), "Leftovers and King's Rock on sale")
  L.check(not find(list, Items.engineId("LIGHT_CLAY")), "no Light Clay at seven badges")
  L.check(inv("LEFTOVERS") == bought0 + 1, "Leftovers bought for %d", m0 - money())
  said, list = clerk("the clerk, STONES", 5)
  L.check(#list == 9, "the nine stones (%d)", #list)

  P.input = nil
  L.pass("the house clerk: BOUTIQUE and CANDY bought, the scrolling menu, the jar, the Rare Candy's day, the " ..
    "Exp. Candies, the held items and the stones")
end
