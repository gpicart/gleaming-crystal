-- Polished's in-game trades (cart/runtime/NpcTrades.lua), auto-audits plan
-- PR 4: the scripts slice of touchall.lua hung on Hari, whose row Crystal's
-- table lacks.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/npctrades.lua
--
-- 1. The cache's nine rows are in, Hari's and Jeeves's among them.
-- 2. Hari in Ecruteak's Destiny Knot house, with a Farfetch'd at 20 in the
--    party: yes, the Farfetch'd, the animation and its card.  A Doduo
--    "Clarence" at 20 comes back, Hari's, in a Fast Ball, Hasty, with its
--    hidden ability and a Gold Leaf.
-- 3. Again: his after line, and the party is as it was.
--
-- Stand-ins, all logged: the warp and the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "npctrades")
local Mon = require("src.battle.gen2.Mon")
local NpcTrade = require("src.core.gen2.NpcTrade")

return function(game)
  L.open("npctrades")
  L.game = game
  L.U.wait(30)
  P.settle(game)

  -- 1. The rows.
  L.check(NpcTrade.NUM_NPC_TRADES == 9, "nine trades (%s)", tostring(NpcTrade.NUM_NPC_TRADES))
  local hari = NpcTrade.row(game.world.eventTables, 7)
  local jeeves = NpcTrade.row(game.world.eventTables, 8)
  L.check(hari and hari.give == "FARFETCH_D" and hari.get == "DODUO", "Hari: a Farfetch'd for a Doduo")
  L.check(jeeves and jeeves.get == "WEEZING" and jeeves.getForm == "GALARIAN_FORM", "Jeeves: a Galarian Weezing")
  local kyle = NpcTrade.row(game.world.eventTables, 1)
  L.check(kyle and kyle.give == "POLIWAG" and kyle.get == "VOLTORB",
    "Kyle: Polished's Poliwag for a Voltorb, not Crystal's")

  -- 2. Hari.
  local save = game.save
  local lead = Mon.new(game.data, "CYNDAQUIL", 20)
  local farfetchd = Mon.new(game.data, "FARFETCH_D", 20)
  save.party = { lead, farfetchd }
  save.tradeFlags = {}
  game.world:warpToMapId("ECRUTEAK_DESTINY_KNOT_HOUSE", 3, 4, "up")
  P.settle(game)
  L.say("stand-in: warped into the Destiny Knot house with a Cyndaquil and a Farfetch'd at 20")

  local animShot, cardShot, picked
  P.input = function(top)
    if top and top.give and top.get and top.beat ~= nil then
      if top.cartCardView then
        if not cardShot then
          cardShot = true
          L.U.wait(10)
          P.shot(game, "card")
        end
        return "a"
      end
      if not animShot then
        L.U.wait(150)
        P.shot(game, "anim")
        animShot = true
      end
      return nil
    end
    if top and top.party and top.onChoose and not picked then
      picked = true
      for _ = 1, 8 do
        if top.index == 2 then break end
        L.U.tap(game, "down"); L.U.wait(4)
      end
      P.shot(game, "party")
      return "a"
    end
    return nil
  end
  -- TradeMenu prints through its own box, not the world's: its lines are
  -- read where it looks them up.
  local TradeMenu = require("src.ui.gen2.TradeMenu")
  local said = {}
  local tradeText = TradeMenu.tradeText
  TradeMenu.tradeText = function(self, label, set, ...)
    local body = tradeText(self, label, set, ...)
    said[#said + 1] = tostring(body)
    return body
  end
  -- Hari at (2,3), from whichever side the room leaves free.
  local function talk(label)
    said = {}
    for _, face in ipairs({ "up", "left", "down", "right" }) do
      if P.talkFacing(game, 2, 3, face, label) then break end
    end
    return (table.concat(said, " / "):gsub("%s+", " "))
  end
  local text = talk("Hari")
  P.input = nil
  L.say("Hari: %s", text)
  local got = save.party[2]
  L.check(save.party[1] == lead and #save.party == 2, "the party closes up")
  L.check(got and got.species == "DODUO" and got.level == 20, "a Doduo at 20 (%s)", tostring(got and got.species))
  L.check(got.nickname == "Clarence", "named Clarence (%s)", tostring(got.nickname))
  L.check(got.otName == "Hari" and got.otId == 43972, "Hari's, ID 43972 (%s/%s)", tostring(got.otName),
    tostring(got.otId))
  L.check(got.caught and got.caught.ball == "FAST_BALL", "in a Fast Ball (%s)",
    tostring(got.caught and got.caught.ball))
  L.check(got.dvs.nature == "HASTY" and got.dvs.abilitySlot == 3, "Hasty, with its hidden ability (%s, %s)",
    tostring(got.dvs.nature), tostring(got.dvs.abilitySlot))
  L.check(got.dvs.attack == 14 and got.dvs.specialDefense == 14, "DVs $EE $EE $EE")
  L.check(got.item == "GOLD_LEAF", "holding a Gold Leaf (%s)", tostring(got.item))
  L.check(animShot and cardShot, "the animation and its card")
  L.check(text:find("I collect Pok", 1, true) ~= nil, "Hari's lines are the collector's, Polished's spelling")

  -- 3. Again.
  local again = talk("Hari again")
  L.say("Hari again: %s", again)
  L.check(again:find("doing", 1, true) ~= nil, "his after line")
  L.check(save.party[2] == got and #save.party == 2, "nothing changes")
  P.shot(game, "after")
  TradeMenu.tradeText = tradeText
  L.pass("Polished's in-game trades: Hari trades his Doduo as Polished does")
end
