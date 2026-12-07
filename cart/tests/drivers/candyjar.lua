-- Phase 9, PR 4b: the Candy Jar and the Exp. Candies
-- (docs/dev/phase9-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/candyjar.lua
--
-- 1. The candy man in the Underground's warehouse entrance: the Candy Jar
--    and one S candy (`writemem wExpCandySAmount`).
-- 2. His shop: the intro, 4 S and 3 XL bought into the jar, 99 S is "no
--    room", the come-again.
-- 3. The jar from the key items: a L100 mon has no effect, an Egg is
--    refused, the candy menu, "You don't have any.", 3 S on a Cyndaquil
--    L12 (to L17: Ember's level passed, Quilava at 14), 3 XL on a Pikachu
--    L98 is "Only 2" (CalcCandies) and L100.
--
-- Stand-ins, all logged: the party, the money, the warp that starts it.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "candyjar")
local Mon = require("src.battle.gen2.Mon")
local PackMenu = require("src.ui.gen2.PackMenu")

local function runtimeModule(suffix)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%." .. suffix .. "$") then return mod end
  end
end

-- The candy man stands behind a counter: from (3,11), facing right across it.
local function talkCandyMan(game, label)
  P.walkTo(game, 3, 11)
  game.world.player.facing = "right"
  W.step(game, "right", true)
  local since = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  return P.through(game, label, since)
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

return function(game)
  L.open("candyjar")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local CandyJar = runtimeModule("CandyJar")
  local Items = runtimeModule("Items")
  L.check(CandyJar and CandyJar.state, "the cart's Candy Jar is on")
  local JAR = Items.engineId("CANDY_JAR")

  local cyndaquil = Mon.new(data, "CYNDAQUIL", 12)
  cyndaquil.moves = { mv("TACKLE", 35), mv("LEER", 30) }
  local pikachu = Mon.new(data, "PIKACHU", 98)
  local typhlosion = Mon.new(data, "TYPHLOSION", 100)
  local egg = Mon.new(data, "TOGEPI", 5)
  egg.isEgg = true
  save.party = { cyndaquil, pikachu, typhlosion, egg }
  save.player.money = 200000
  L.say("stand-in: a Cyndaquil L12 (%d exp), a Pikachu L98 (%d exp), a Typhlosion L100 and an Egg; 200000 money",
    cyndaquil.experience or 0, pikachu.experience or 0)

  -- 1. The candy man.
  world:warpToMapId("WAREHOUSE_ENTRANCE", 3, 11, "right"); P.settle(game)
  L.say("stand-in: warped to the warehouse entrance")
  local jarShot = false
  P.input = function()
    local w = game.world
    if not jarShot and (w.lastText or ""):find("Candy Jar", 1, true) then
      jarShot = true
      L.U.wait(30)
      P.shot(game, "1-jar")
    end
    if w.choicebox then return "a" end
  end
  local pages = talkCandyMan(game, "the candy man")
  L.check(#pages > 0, "the candy man talks")
  L.check((save.inventory[JAR] or 0) > 0, "the Candy Jar is in the key items")
  local candies = CandyJar.amounts(save)
  L.check(candies[2] == 1, "and one S candy in it (%d)", candies[2])

  -- 2. His shop: 4 S, 3 XL, then 99 S (no room).
  local plan = { { index = 2, qty = 4 }, { index = 5, qty = 3 }, { index = 2, qty = 99 } }
  local step, shots, noRoom = 1, {}, false
  local function once(name)
    if shots[name] then return end
    shots[name] = true
    L.U.wait(30)
    P.shot(game, name)
  end
  P.input = function(top)
    if not (top and top.candyShop) then
      if game.world.choicebox then return "a" end
      return nil
    end
    if top.message then
      if top.phase == "intro" then once("2-intro") end
      if top.phase == "outro" then once("6-comeagain") end
      local text = table.concat((top.message.pages or {})[top.message.page] or {}, " ")
      if text:find("carry", 1, true) then noRoom = true once("5-noroom") end
      return "a"
    end
    if top.confirm then
      once("4-confirm")
      return "a"
    end
    local want = plan[step]
    if top.phase == "buy" then
      if not want then return "b" end
      once("3-list")
      if top.index < want.index then return "down" end
      if top.index > want.index then return "up" end
      return "a"
    elseif top.phase == "buyQuantity" then
      if top.qty ~= want.qty then
        if want.qty - top.qty >= 10 then return "right" end
        return "up"
      end
      step = step + 1
      return "a"
    end
  end
  local money = save.player.money
  pages = talkCandyMan(game, "the candy shop")
  L.check(shots["2-intro"], "the shop's intro")
  L.check(candies[2] == 5, "4 S bought: 5 in the jar (%d)", candies[2])
  L.check(candies[5] == 3, "3 XL bought (%d)", candies[5])
  L.check(money - save.player.money == 4 * 800 + 3 * 30000, "paid %d", money - save.player.money)
  L.check(noRoom, "99 more S: no room")
  L.check(shots["6-comeagain"], "the come-again")
  P.input = nil

  -- 3. The jar.
  local pack = PackMenu.new(game, { pocket = "KEY_ITEM" })
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == JAR then pack.index = i end
  end
  L.check((pack.rows[pack.index] or {}).id == JAR, "the Candy Jar is in the key items")
  game.stack:push(pack)
  L.U.wait(10)
  pack:useSelected()
  L.U.wait(20)
  local party = game.stack:top()
  L.check(party ~= pack and party.party ~= nil, "the party is up")
  L.U.shot(game, L.out .. "/candyjar-7-party.png")
  -- The L100 Typhlosion, then the Egg.
  L.U.tap(game, "down"); L.U.wait(4); L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(game.stack:top() == party and party.itemResult and (party.itemResult.text or ""):find("effect", 1, true),
    "a L100 mon: no effect")
  L.U.shot(game, L.out .. "/candyjar-8-noeffect.png")
  L.U.tap(game, "a"); L.U.wait(10)
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(party.itemResult and (party.itemResult.text or ""):find("Egg", 1, true), "an Egg: refused")
  L.U.tap(game, "a"); L.U.wait(10)
  for _ = 1, 3 do L.U.tap(game, "up"); L.U.wait(4) end
  -- Cyndaquil: M (none), then 3 S.
  L.U.tap(game, "a"); L.U.wait(10)
  local screen = game.stack:top()
  L.check(screen ~= party and screen.phase == "menu", "the candy menu is up")
  L.U.shot(game, L.out .. "/candyjar-9-menu.png")
  L.U.tap(game, "down"); L.U.wait(4); L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "none", "no M candies: \"You don't have any.\"")
  L.U.shot(game, L.out .. "/candyjar-10-none.png")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(game.stack:top() == party, "back to the party")
  L.U.tap(game, "a"); L.U.wait(10)
  screen = game.stack:top()
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "qty" and screen.offer == 5, "how many, at most the 5 S")
  L.U.tap(game, "up"); L.U.wait(3); L.U.tap(game, "up"); L.U.wait(3)
  L.check(screen.quantity == 3, "three asked")
  L.U.shot(game, L.out .. "/candyjar-11-howmany.png")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "confirm" and screen.quantity == 3, "all three apply")
  L.U.shot(game, L.out .. "/candyjar-12-confirm.png")
  local exp0 = cyndaquil.experience
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(cyndaquil.experience == exp0 + 2400, "2,400 exp in (%d -> %d)", exp0, cyndaquil.experience)
  L.check(cyndaquil.level == 17, "to level 17 (%d)", cyndaquil.level)
  L.check(candies[2] == 2, "two S left (%d)", candies[2])
  L.U.shot(game, L.out .. "/candyjar-13-grew.png")
  L.U.tap(game, "a"); L.U.wait(10)
  local box = game.stack:top()
  L.check(box and box.rows and box.phase == "diff", "the stats box with what each stat gained")
  L.U.shot(game, L.out .. "/candyjar-13b-gains.png")
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(box.phase == "totals", "then the stats alone")
  L.U.shot(game, L.out .. "/candyjar-13c-stats.png")
  -- The moves passed, then Quilava.
  local evolved = false
  for i = 1, 3000 do
    local top = game.stack:top()
    if top and top ~= party and top.entry and top.update then evolved = true end
    if evolved and top == party and not party.itemResult then break end
    if i % 200 == 0 then L.say("  waiting on %s", tostring(top and (top.phase or top.martType or "?"))) end
    if top and top.choice then L.U.tap(game, "b") else L.U.tap(game, "a") end
    L.U.wait(4)
  end
  local now = save.party[1]
  local known = {}
  for _, m in ipairs(now.moves or {}) do known[#known + 1] = m.id end
  L.say("  %s L%d, moves %s", now.species, now.level, table.concat(known, ","))
  L.check(evolved and now.species == "QUILAVA", "Cyndaquil became Quilava (%s)", tostring(now.species))
  local def = data.pokemon.CYNDAQUIL
  local want = CandyJar.learned(def, 12, 17)
  L.say("  the moves of levels 13 to 17: %s", table.concat(want, ","))
  L.check(#want == 0 or #known > 2, "the moves of the levels passed are offered")

  -- Pikachu L98: 3 XL is "Only 2".
  L.check(game.stack:top() == party, "back to the party after the evolution")
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(10)
  screen = game.stack:top()
  for _ = 1, 4 do L.U.tap(game, "down"); L.U.wait(4) end
  L.U.tap(game, "a"); L.U.wait(6)
  L.U.tap(game, "up"); L.U.wait(3); L.U.tap(game, "up"); L.U.wait(3)
  L.check(screen.phase == "qty" and screen.quantity == 3, "three XL asked")
  L.U.tap(game, "a"); L.U.wait(6)
  L.check(screen.phase == "confirm" and screen.quantity == 2 and (screen.question or ""):find("Only", 1, true),
    "\"Only 2 will be applied\" (%s)", tostring(screen.question))
  L.U.shot(game, L.out .. "/candyjar-14-only.png")
  L.U.tap(game, "a"); L.U.wait(10)
  L.check(pikachu.level == 100 and pikachu.experience == Mon.experienceForLevel(
    Mon.growthFor(data, data.pokemon.PIKACHU.growthRate), 100), "Pikachu to 100, the exp capped")
  L.check(candies[5] == 1, "one XL left (%d)", candies[5])
  L.U.shot(game, L.out .. "/candyjar-15-pikachu.png")
  for _ = 1, 200 do
    if game.stack:top() == party and not party.itemResult then break end
    L.U.tap(game, "a"); L.U.wait(4)
  end
  L.pass("the Candy Jar: the candy man, his shop, the jar on the party")
end
