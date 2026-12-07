-- Phase 7, PR 6: Polished's Wonder Trade with Teala in Goldenrod's PokeCom
-- Center (docs/dev/phase7-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/wondertrade.lua
--
-- 1. A Pidgey at level 9 and an egg.  Teala from her counter: the intro,
--    her name the first time, yes, the Pidgey, yes: the search, the trade
--    animation, "Wonder Trade complete" and goodbye.  The new mon is on the
--    end of the party at level 9 with a trainer from Polished's lists.
-- 2. Again with the egg: an Egg back, named Egg.
-- 3. No at the first question: nothing changes.
--
-- Stand-ins, all logged: the warp and the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "wondertrade")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(suffix)
  for name, value in pairs(package.loaded) do
    if type(name) == "string" and name:sub(-#suffix) == suffix and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("wondertrade")
  L.U.wait(30)
  local WT = cartModule("runtime.WonderTrade")
  L.check(WT and WT.state, "the cart's Wonder Trade is on")
  local ui = WT.state.ui
  L.check(#ui.levels == 291 and #ui.otNames[1] == 256 and #ui.otNames[2] == 256,
    "the ROM's tables: %d species rows, %d + %d names", #ui.levels, #ui.otNames[1], #ui.otNames[2])
  L.check(ui.otNames[1][1] == "Red" and ui.baseItems[6] == "ORAN_BERRY" and ui.rareItems[1] == "ABILITY_CAP",
    "Red first, an Oran Berry and an Ability Cap (%s, %s, %s)", tostring(ui.otNames[1][1]),
    tostring(ui.baseItems[6]), tostring(ui.rareItems[1]))

  game.world:warpToMapId("GOLDENROD_POKECOM_CENTER_1F", 16, 12, "up")
  L.U.wait(80)
  local save = game.save
  local pidgey = Mon.new(game.data, "PIDGEY", 9)
  local egg = Mon.new(game.data, "TOGEPI", 1)
  egg.isEgg, egg.eggSteps, egg.nickname = true, 10, "Egg"
  local lead = Mon.new(game.data, "CYNDAQUIL", 12)
  save.party = { lead, pidgey, egg }
  L.say("stand-in: warped into the PokeCom Center with a Cyndaquil, a Pidgey at 9 and an egg")

  -- Picks `slot` in the party menu, and shoots the trade animation once.
  local animShot, cardShot
  local function trade(slot, label, answers)
    local asked = 0
    P.input = function(top)
      if top and top.give and top.get and top.beat ~= nil then
        if top.cartCardView then
          if not cardShot then
            cardShot = top.cartCardView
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
      if top and top.party and top.onChoose and not top.cartWonderPicked then
        top.cartWonderPicked = true
        -- The menu keeps its cursor between openings.
        for _ = 1, 8 do
          if top.index == slot then break end
          L.U.tap(game, "down"); L.U.wait(4)
        end
        P.shot(game, "party-" .. label)
        return "a"
      end
      local world = game.world
      if world.choicebox and answers then
        local text = world.lastText or ""
        if not answers.seen[text] then
          answers.seen[text] = true
          asked = asked + 1
          return answers[asked] or "a"
        end
      end
      return nil
    end
    local pages = P.talkFacing(game, 16, 8, "up", "Teala (" .. label .. ")") or {}
    P.input = nil
    return P.joined(pages)
  end

  -- 1. The Pidgey.
  local text = trade(2, "pidgey", { seen = {} })
  local last = WT.last or {}
  L.check(text:find("Teala", 1, true) ~= nil, "she says her name the first time")
  L.check(last.given == pidgey, "the Pidgey went")
  local got = save.party[3]
  L.check(got and got == last.received and save.party[1] == lead and save.party[2] == egg,
    "the party closes up and the new mon is on the end")
  L.check(got.level == 9 and got.species ~= "PIDGEY", "a %s at 9", tostring(got and got.species))
  local def = WT.state.ctx.species(got.species) or {}
  local row
  for _, r in ipairs(ui.levels) do if r.species == got.species then row = r end end
  L.check(row and row.min <= 9 and 9 <= row.max, "inside its ValidPokemonLevels row (%s-%s)",
    tostring(row and row.min), tostring(row and row.max))
  local named = false
  for _, list in ipairs(ui.otNames) do for _, n in ipairs(list) do if n == got.otName then named = true end end end
  L.check(named, "the trainer %s is on Polished's lists", tostring(got.otName))
  L.check(got.caught and got.caught.level == 0 and got.caught.ball ~= "MASTER_BALL", "met in a trade, in a %s",
    tostring(got.caught and got.caught.ball))
  L.check(text:find("partner", 1, true) ~= nil, "the search and the partner lines")
  L.check(animShot, "the trade animation ran")
  L.check(cardShot and cardShot.label == "Wonder Trade" and cardShot.received.name ~= nil,
    "the closing card, under the Wonder Trade's label")
  L.say("got %s (%s), OT %s/%05d, %s, item %s, %s%s", got.species, def.name or "?", got.otName, got.otId,
    got.dvs.nature, tostring(got.item), got.dvs.shiny and "shiny" or "not shiny",
    got.pokerus and ", Pokerus" or "")
  P.shot(game, "after-pidgey")

  -- 2. The egg.
  text = trade(2, "egg", { seen = {} })
  last = WT.last or {}
  L.check(last.given == egg, "the egg went")
  got = save.party[3]
  L.check(got and got.isEgg and got.nickname == "Egg" and got.hp == 0, "an Egg back (%s inside)",
    tostring(got and got.species))
  L.check(text:find("Teala", 1, true) == nil, "she does not say her name again")

  -- 3. No.
  local before = { save.party[1], save.party[2], save.party[3] }
  WT.last = nil
  trade(2, "no", { seen = {}, "b" })
  L.check(WT.last == nil and save.party[2] == before[2] and save.party[3] == before[3], "no: nothing changes")
  L.pass("Wonder Trade: Teala, a Pidgey for a mon of its level, an Egg for an Egg, no")
end
