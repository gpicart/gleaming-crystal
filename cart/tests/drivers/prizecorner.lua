-- The Game Corners' prize counters (runtime/PrizeCorner.lua,
-- docs/dev/prize-corner-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/prizecorner.lua
--
-- Goldenrod: the TM vendor opens the screen on the TMs; Flamethrower bought
-- (the coins paid, the TM in the bag, "Owned" after); A on it again is the
-- vendor's "already have" line; Thunderbolt's price is red with the coins
-- left; right goes to the Pokemon, left back; an Abra with a full party
-- goes to the PC box; too few coins is the vendor's line; B leaves with
-- the vendor's goodbye.  Celadon: the Pokemon vendor opens the screen on
-- the Pokemon; an Eevee into the party; left goes to the TMs.  Shots go to
-- SHOT_DIR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "prizecorner")

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("prizecorner")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local Items = runtimeModule("Items")
  local PC = runtimeModule("PrizeCorner")
  L.check(Items and PC, "the cart's Items and PrizeCorner modules")
  if not (Items and PC) then return L.fail("no modules") end
  save.inventory = save.inventory or {}
  save.inventory[Items.engineId("COIN_CASE")] = 1
  PC.setCoins(save, 5200)
  L.say("stand-in: the Coin Case and 5200 coins")

  local function screen()
    local t = game.stack:top()
    return t and t.cartPrize and t or nil
  end
  local function line(box) return box and table.concat((box.pages or {})[box.page] or {}, " ") or "" end
  -- Until `pred(menu)`, pressing A on lines (and on the question when
  -- `yes`), B on the question when `yes == false`.
  local function until_(pred, yes)
    for _ = 1, 400 do
      local m = screen()
      if pred(m) then return m end
      if m and m.confirm then
        if m:yesNoVisible() and yes ~= nil then L.U.tap(game, yes and "a" or "b") end
      elseif m and m.message then
        L.U.tap(game, "a")
      end
      L.U.wait(4)
    end
    return screen()
  end
  local function idle(m) return m and m.phase == "buy" and not m.message and not m.confirm end
  local function tap(key) L.U.tap(game, key); L.U.wait(6) end
  local function names(m)
    local out = {}
    for _, e in ipairs(m.entries or {}) do out[#out + 1] = e.name .. " " .. e.price end
    return table.concat(out, ", ")
  end

  -- The vendor in column x: across the counter (two cells under), or
  -- beside it.
  P.stop = function() return screen() ~= nil end
  local function talk(map, x, label, door)
    game.world:warpToMapId(map, door[1], door[2], "up")
    P.settle(game)
    L.check(game.world.map.id == map, "in %s (%s)", map, game.world.map.id)
    local y
    for yy = 0, 8 do if game.world:npcAt(x, yy) then y = yy break end end
    L.check(y ~= nil, "%s at (%d,%s)", label, x, tostring(y))
    if not y then return nil end
    P.talkFacing(game, x, y + 1, "up", label)
    if not screen() then P.talkAt(game, x, y, label) end
    return until_(idle)
  end

  -- ---------------------------------------------------------- Goldenrod
  local m = talk("GOLDENROD_GAME_CORNER", 16, "the TM vendor", { 3, 12 })
  L.check(m ~= nil, "the TM vendor opens the prize screen")
  if not m then return L.fail("no prize screen") end
  L.check(m.cartPrize.corner == "GOLDENROD_GAME_CORNER" and m.cartPrize.shelf == "tm",
    "Goldenrod's, on the TMs (%s %s)", tostring(m.cartPrize.corner), tostring(m.cartPrize.shelf))
  L.say("TMs: %s", names(m))
  L.check(#m.entries == 3 and m.entries[1].name == "Flamethrower" and m.entries[1].price == 4000,
    "Flamethrower, Thunderbolt, Ice Beam at 4000")
  L.check(m:money() == 5200, "the coins on the bar (%d)", m:money())
  P.shot(game, "1-goldenrod-tms")

  local flame = m.entries[1].id
  tap("a")
  m = until_(function(s) return s and s.confirm and s:yesNoVisible() end)
  L.say("question: %s", line(m.confirm))
  L.check(line(m.confirm):find("Is that right", 1, true) ~= nil, "the vendor's question")
  P.shot(game, "2-goldenrod-confirm")
  m = until_(idle, true)
  L.check((save.inventory[flame] or 0) == 1, "Flamethrower in the bag")
  L.check(PC.coins(save) == 1200, "4000 coins paid (%d left)", PC.coins(save))
  P.shot(game, "3-goldenrod-owned")
  tap("a")
  local said
  for _ = 1, 100 do
    m = screen()
    if m and m.message then said = line(m.message) break end
    L.U.wait(3)
  end
  L.say("again: %s", tostring(said))
  L.check(said and said:find("already", 1, true), "the vendor's \"already have that TM\"")
  m = until_(idle)

  tap("left")
  L.check(m.cartPrize.shelf == "tm", "left on the first shelf does nothing")
  tap("right")
  L.check(m.cartPrize.shelf == "mon", "right: the Pokemon (%s)", tostring(m.cartPrize.shelf))
  L.say("Pokemon: %s", names(m))
  L.check(PC.badges(save) == 0, "no badges yet (%d)", PC.badges(save))
  L.check(m.entries[1].species == "ABRA" and m.entries[1].level == 5 and m.entries[1].price == 200,
    "Abra Lv5 at 200 with no badges (the ROM's level)")
  P.shot(game, "4-goldenrod-pokemon")

  -- A full party: the Abra goes to the box.
  local Mon = require("src.battle.gen2.Mon")
  local Boxes = require("src.core.gen2.Boxes")
  save.party = save.party or {}
  local added = 0
  while #save.party < 6 do
    save.party[#save.party + 1] = Mon.new(game.data, "RATTATA", 5)
    added = added + 1
  end
  L.say("stand-in: %d Rattata to fill the party", added)
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.caught.ABRA, save.pokedex.seen.ABRA = nil, nil
  local box = Boxes.box(save, save.currentBox or 1)
  local inBox = #box
  tap("a")
  m = until_(function(s) return s and s.confirm and s:yesNoVisible() end)
  L.U.tap(game, "a")
  L.U.wait(10)
  P.stop = function() return screen() ~= nil end
  local pages = P.settle(game)
  L.say("the give: %s", P.joined(pages))
  m = until_(idle)
  L.check(m ~= nil and m.cartPrize.shelf == "mon", "the screen comes back on the Pokemon")
  L.check(#Boxes.box(save, save.currentBox or 1) == inBox + 1 and Boxes.box(save, save.currentBox or 1)[1].species == "ABRA",
    "the Abra in the box")
  L.check(PC.coins(save) == 1000, "200 coins paid (%d left)", PC.coins(save))
  L.check(save.pokedex.caught.ABRA == true, "Abra caught in the Pokedex")
  P.shot(game, "5-goldenrod-caught")

  PC.setCoins(save, 100)
  L.say("stand-in: 100 coins")
  tap("down")
  tap("a")
  said = nil
  for _ = 1, 100 do
    m = screen()
    if m and m.message then said = line(m.message) break end
    L.U.wait(3)
  end
  L.say("short: %s", tostring(said))
  L.check(said and said:find("coins", 1, true), "the vendor's \"need more coins\"")
  m = until_(idle)
  L.check(PC.coins(save) == 100, "nothing paid")

  -- The items (PR 2): three Rare Candies on the quantity panel.
  PC.setCoins(save, 5000)
  L.say("stand-in: 5000 coins")
  tap("right")
  L.check(m.cartPrize.shelf == "item", "right: the items (%s)", tostring(m.cartPrize.shelf))
  L.say("items: %s", names(m))
  L.check(#m.entries == 6 and m.entries[1].name == "Rare Candy" and m.entries[1].price == 500,
    "six items, a Rare Candy at 500")
  tap("right")
  L.check(m.cartPrize.shelf == "item", "right on the last shelf does nothing")
  P.shot(game, "5b-goldenrod-items")
  local candy = m.entries[1].id
  local candies = save.inventory[candy] or 0
  tap("a")
  L.check(m.phase == "buyQuantity", "an item asks how many")
  L.check(m.qtyMax == 10, "the ceiling is what 5000 coins pay (%s)", tostring(m.qtyMax))
  tap("up"); tap("up")
  L.check(m.qty == 3, "three (%s)", tostring(m.qty))
  P.shot(game, "5c-goldenrod-quantity")
  tap("a")
  m = until_(function(s) return s and s.confirm and s:yesNoVisible() end)
  L.say("question: %s", line(m.confirm))
  L.check(line(m.confirm):find("3 Rare Candy", 1, true) ~= nil, "the question names three Rare Candy")
  m = until_(idle, true)
  L.check((save.inventory[candy] or 0) == candies + 3, "three Rare Candies in the bag")
  L.check(PC.coins(save) == 3500, "1500 coins paid (%d left)", PC.coins(save))
  P.shot(game, "5d-goldenrod-bought")
  P.stop = nil
  local since = game.world.lastText or false
  tap("b")
  L.U.wait(10)
  pages = P.settle(game, since)
  L.check(not screen(), "B closes the screen")
  L.say("goodbye: %s", P.joined(pages))
  L.check(P.joined(pages):find("come again", 1, true), "the vendor's goodbye")
  for i = #save.party, #save.party - added + 1, -1 do table.remove(save.party, i) end

  -- ---------------------------------------------------------- Celadon
  PC.setCoins(save, 9999)
  L.say("stand-in: 9999 coins")
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }) do
    save.player.badges[b] = true
  end
  L.say("stand-in: Johto's eight badges")
  P.stop = function() return screen() ~= nil end
  m = talk("CELADON_GAME_CORNER_PRIZE_ROOM", 5, "the Pokemon vendor", { 4, 6 })
  L.check(m ~= nil, "the Pokemon vendor opens the prize screen")
  if not m then return L.fail("no prize screen in Celadon") end
  L.check(m.cartPrize.corner == "CELADON_GAME_CORNER_PRIZE_ROOM" and m.cartPrize.shelf == "mon",
    "Celadon's, on the Pokemon (%s %s)", tostring(m.cartPrize.corner), tostring(m.cartPrize.shelf))
  L.say("Pokemon: %s", names(m))
  local levels = {}
  for _, e in ipairs(m.entries) do levels[#levels + 1] = e.species .. " " .. e.level end
  L.say("levels at 8 badges: %s", table.concat(levels, ", "))
  L.check(m.entries[1].level == PC.level(10, 8, PC.state.baseLevels) and m.entries[1].level > 10,
    "Mr. Mime at the wild level for eight badges (%d)", m.entries[1].level)
  L.check(m.entries[3].level >= 30, "Porygon never below the ROM's 30 (%d)", m.entries[3].level)
  P.shot(game, "6-celadon-pokemon")
  local party0 = #save.party
  tap("down")
  tap("a")
  m = until_(function(s) return s and s.confirm and s:yesNoVisible() end)
  L.say("question: %s", line(m.confirm))
  L.check(line(m.confirm):find("an Eevee", 1, true) ~= nil, "\"an Eevee\", not the ROM's \"a Eevee\"")
  L.U.tap(game, "a")
  L.U.wait(10)
  pages = P.settle(game)
  L.say("the give: %s", P.joined(pages))
  m = until_(idle)
  local got = save.party[#save.party]
  L.check(#save.party == party0 + 1 and got and got.species == "EEVEE", "an Eevee in the party (%s)",
    tostring(got and got.species))
  L.check(got and got.level == PC.level(20, 8, PC.state.baseLevels), "at its card's level (%s)",
    tostring(got and got.level))
  L.check(PC.coins(save) == 9999 - 6666, "6666 coins paid (%d left)", PC.coins(save))
  L.check(m.cartPrize.shelf == "mon", "back on the Pokemon, the middle shelf")
  tap("right")
  L.check(m.cartPrize.shelf == "item", "right: the items")
  L.say("items: %s", names(m))
  L.check(#m.entries == 5 and m.entries[5].name == "Lucky Egg", "five items, the Lucky Egg last")
  P.shot(game, "8-celadon-items")
  tap("left"); tap("left")
  L.check(m.cartPrize.shelf == "tm", "left twice: the TMs")
  L.say("TMs: %s", names(m))
  P.shot(game, "7-celadon-tms")
  P.stop = nil
  since = game.world.lastText or false
  tap("b")
  L.U.wait(10)
  P.settle(game, since)
  L.check(not screen(), "B closes the screen")
  L.pass("the Game Corners' prize screen: both corners, TMs and Pokemon")
end
