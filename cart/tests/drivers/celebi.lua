-- Phase 21, PR 6: Celebi at the Ilex Forest shrine, through the GS Ball
-- chain (docs/dev/phase21-plan.md, cart/runtime/Celebi.lua); since the
-- hidden events' hints (docs/dev/hidden-events-hints-plan.md) Kurt has the
-- ball himself (cart/runtime/KurtGsBall.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/celebi.lua
--
--   1. The Elite Four beaten, a full party: Kurt's house sets the ball's
--      events (727, 289, 290) on arrival, and his talk is the shaking ball
--      in the cart's words; he runs out.
--   2. Out in Azalea, Polished's scene: "take this GS Ball!", the ball, and
--      the spiky-eared Pichu at 30 (the player's OT, perfect DVs, QUIRKY,
--      hidden ability) into a box, the forest restless (event 291).
--   3. At the shrine, yes: the GS Ball goes, Celebi floats down for 320
--      frames, and a wild Celebi at 30 is fought.
--
-- Stand-ins, all logged: the warps, the party, the Elite Four's event and
-- Kurt home from the Slowpoke Well.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "celebi")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function boxed(save, species)
  for _, list in pairs(save.boxes or {}) do
    if type(list) == "table" then
      for _, m in pairs(list) do
        if type(m) == "table" and m.species == species then return m end
      end
    end
  end
end

return function(game)
  L.open("celebi")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Kurt = cartModule(game, "KurtGsBall")
  local WT = cartModule(game, "WonderTrade")
  local Celebi = cartModule(game, "Celebi")
  local events = world.events

  local lead = Mon.new(data, "TYPHLOSION", 60, {})
  lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  save.party = { lead }
  for _ = 2, 6 do save.party[#save.party + 1] = Mon.new(data, "PIDGEY", 9, {}) end
  events:set(Kurt.EVENT_BEAT_ELITE_FOUR, true)
  L.check(WT.gsBallDue == nil, "the Wonder Trade has no GS Ball trade")
  L.check(not events:get(727), "the ball not yet shown")
  L.say("stand-in: a Typhlosion at 60 and five Pidgey (a full party); the Elite Four beaten (event 73)")

  -- ------------------------------------------------ 1: Kurt
  events:set(49, true)
  events:set(60, true)
  L.say("stand-in: the Slowpoke Well cleared and Kurt home (events 49 and 60)")
  game.world:warpToMapId("KURTS_HOUSE", 3, 4, "up")
  L.U.wait(60)
  L.check(events:get(727) and events:get(289) and events:get(290), "events 727, 289 and 290 set on arrival")
  P.input = function() if game.world.choicebox then return "a" end end
  local pages = P.talkFacing(game, 3, 2, "up", "Kurt (GS Ball)") or {}
  local text = P.joined(pages)
  L.check(text:find("Pichu with odd", 1, true) ~= nil, "Kurt's line: the Pichu brought the ball")
  L.check(text:find("started", 1, true) ~= nil, "and it shakes")
  L.check(events:get(291), "the forest is restless (event 291)")
  P.shot(game, "1-kurt")

  -- ------------------------------------------------ 2: Azalea
  P.goTo(game, "AZALEA_TOWN")
  L.U.wait(30)
  P.settle(game)
  P.input = nil
  L.check((save.inventory or {}).GS_BALL, "the GS Ball in the bag")
  local got = boxed(save, "PICHU")
  L.check(got ~= nil, "the Pichu in a box (a full party)")
  L.check(got and got.form == "PICHU_SPIKY_EARED_FORM" and got.level == 30,
    "a spiky-eared Pichu at 30 (%s %s)", tostring(got and got.form), tostring(got and got.level))
  local dvs = got and got.dvs or {}
  L.check(dvs.hp == 15 and dvs.attack == 15 and dvs.speed == 15 and dvs.specialDefense == 15, "perfect DVs")
  L.check(dvs.nature == "QUIRKY" and dvs.abilitySlot == 3 and not dvs.shiny, "QUIRKY, its hidden ability, not shiny")
  L.check(got and got.otId == (save.player or {}).id and got.otName == (save.player or {}).name,
    "the player's own (%s/%s)", tostring(got and got.otName), tostring(got and got.otId))
  L.check(Kurt.state.result == "box", "Kurt's op gave it (%s)", tostring(Kurt.state.result))
  L.check(#save.party == 6, "the party unchanged")
  P.shot(game, "2-azalea")

  -- ------------------------------------------------ 3: the shrine
  game.world:warpToMapId("ILEX_FOREST", 10, 26, "up")
  L.U.wait(60)
  local shown, maxT, battled = false, 0, false
  P.input = function(top)
    local c = game.world and game.world.cartCelebi
    if c then
      maxT = math.max(maxT, c.t)
      if not shown and c.t >= 160 then
        shown = true
        P.shot(game, "2-descent")
      end
    end
    if top and top.battle and not battled then
      battled = true
      local e = top.battle.enemy
      L.check(e and e.species == "CELEBI" and e.level == 30, "a wild Celebi at 30 (%s %s)",
        tostring(e and e.species), tostring(e and e.level))
      P.shot(game, "3-battle")
    end
    if game.world.choicebox then return "a" end
    return nil
  end
  local before = Celebi.state.finished or 0
  P.talkFacing(game, 10, 24, "up", "the shrine")
  P.input = nil
  L.check(not (save.inventory or {}).GS_BALL, "the GS Ball is gone")
  L.check((Celebi.state.finished or 0) == before + 1, "Celebi's descent ran once")
  L.check(maxT >= Celebi.FRAMES - 1, "for %d frames (%d)", Celebi.FRAMES, maxT)
  L.check((Celebi.state.drawn or 0) > 0 and not Celebi.drawError, "drawn on the map (%d frames%s)",
    Celebi.state.drawn or 0, Celebi.drawError and (", " .. Celebi.drawError) or "")
  L.check(shown and battled, "the descent, then the battle")
  P.shot(game, "4-after")
  L.pass("Celebi: Kurt's GS Ball and Pichu after the Elite Four, the shrine's descent and the battle")
end
