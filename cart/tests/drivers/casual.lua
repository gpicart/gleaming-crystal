-- Phase 30: CASUAL in the running game (docs/dev/phase30-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/casual.lua
--
-- 1. The GLEAMING page's MODES: the CASUAL row (shot).
-- 2. CASUAL on, four badges, no money: the agent gives the house, the
--    trainer with it (PR 3).
-- 3. An upgrade at half price (the dummy, ¥10,000 for ¥20,000) (PR 2).
-- 4. A trainer's prize through the engine's own Prize.award: double with
--    CASUAL, the ROM's without (PR 2).
-- 5. CASUAL off again: the house and the trainer stay.
--
-- Stand-ins, all logged: the badges, the money, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "casual")

return function(game)
  L.open("casual")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = require("mods.gleaming_crystal.runtime.House")
  local Services = require("mods.gleaming_crystal.runtime.HouseServices")
  local Options = require("mods.gleaming_crystal.runtime.Options")
  P.input = function() if game.world.choicebox then return "a" end end

  -- 1. The row.
  local group = Options.groupRows(game, "modes")
  L.check(group[1] and group[1].id == "gleaming.casual", "CASUAL first on MODES (%s)",
    tostring(group[1] and group[1].id))
  Options.openGroup(game, "modes")
  L.U.wait(20)
  P.shot(game, "casual-modes")
  game.stack:pop()
  P.settle(game)

  -- 2. The house, given.
  Options.set(save, "extras", true)
  Options.set(save, "casual", true)
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true }
  save.gleamingHouse = nil
  game.world:setMoney(0, 0)
  L.say("stand-in: CASUAL on, four badges, no house, ¥0")
  local a = House.AGENT
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  local said = P.joined(P.across(game, a.x, a.y, "the agent, CASUAL"))
  P.settle(game)
  L.say("the agent: %s", said:gsub("\n", " "):sub(1, 300))
  L.check(House.owned(save), "the house given")
  L.check(said:find("on the house", 1, true) ~= nil, "her line")
  L.check(Services.has(save, "trainer"), "the trainer with it")
  L.check(game.world:money(0) == 0, "nothing taken")
  P.shot(game, "casual-agent")

  -- 3. The dummy at half price.
  Services.record(save).record = true
  L.say("stand-in: the record player bought (the agent's first row)")
  save.player.badges.STORM = true
  game.world:setMoney(0, 2500)
  L.say("stand-in: five badges, ¥2,500")
  P.input = function(top)
    if game.world.choicebox then return "a" end
    if top and top.screenId == "Gen2ScriptMenu" then return "a" end
  end
  said = P.joined(P.across(game, a.x, a.y, "the agent, an upgrade"))
  P.settle(game)
  L.check(Services.has(save, "dummy"), "the dummy bought")
  L.check(said:find("2,500", 1, true) ~= nil, "she says ¥2,500")
  L.check(game.world:money(0) == 0, "¥2,500 paid (%d left)", game.world:money(0))
  P.input = function() if game.world.choicebox then return "a" end end

  -- 4. The prize.
  local Prize = require("src.battle.gen2.Prize")
  local test = { player = { money = 0 }, gleamingOptions = { casual = true } }
  Prize.award(test, { baseMoney = 40, level = 30 })
  local on = test.player.money
  test.player.money, test.gleamingOptions.casual = 0, false
  Prize.award(test, { baseMoney = 40, level = 30 })
  L.check(on == 2 * test.player.money and on == 9600, "a prize: ¥%d with CASUAL, ¥%d without", on, test.player.money)

  -- 5. Off again.
  Options.set(save, "casual", false)
  L.check(House.owned(save) and Services.has(save, "trainer"), "CASUAL off: the house and the trainer stay")

  P.input = nil
  L.pass("CASUAL: the row, the house given with its trainer, half prices, double pay")
end
