-- Phase 13, PR 5a: Lavender and the two Snorlax (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/lavender.lua
--
-- 1. Route 10's south end to Lavender Town: the Radio Tower's EXPN Card,
--    the Soul House, the Name Rater, Mr. Fuji's house.
-- 2. Route 8 to Saffron, Route 6 to Vermilion.
-- 3. Vermilion's Snorlax: the Pokegear's Poke Flute channel beside it, the
--    battle; Route 11 and Diglett's Cave's Vermilion mouth behind it.
-- 4. Route 7's Snorlax the same way, and on to Celadon City.
--
-- Stand-ins, all logged: the party, the League beaten, the power restored
-- (PR 4), the warp to Route 10's south end.
--
-- Chain mode (phase 31, tools/longrun.sh): from saffron.lua's save, walked
-- to Route 10's south end.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "lavender")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Screens = require("src.ui.Screens")


return function(game)
  L.open("lavender")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local function has(id) return ((game.save.inventory or {})[id] or 0) > 0 end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "a" end end
  local function leave(dir, to)
    K.cutTrees(game, W, P)
    return P.leave(game, dir, to)
  end

  local chained = L.start(game, "lavender", {
    -- 318: EVENT_RESTORED_POWER_TO_KANTO.
    badges = K.JOHTO, events = { 318 }, party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      K.restorePower(game)
      save.pokegearFlags = save.pokegearFlags or {}
      save.pokegearFlags.radio, save.pokegearFlags.map = true, true
      L.say("stand-in: the Pokegear's radio card")
    end,
  })
  world, save = game.world, game.save
  if chained then
    local radio = game.world:engineFlagId("ENGINE_RADIO_CARD", 0)
    L.check((save.engineFlags or {})[radio] == true or (save.pokegearFlags or {}).radio,
      "chain: the Pokegear has its radio card (the Radio Tower's quiz)")
  end

  -- 1. Lavender.
  P.reach(game, "ROUTE_10_SOUTH", 6, 4, "down", "Route 10's south end, below Rock Tunnel's mouth")
  local standInsBefore = #P.standIns
  leave("down", "LAVENDER_TOWN")
  L.check(game.world.map.id == "LAVENDER_TOWN", "into Lavender Town (%s)", game.world.map.id)
  P.shot(game, "lavender-town")
  P.goTo(game, "LAV_RADIO_TOWER_1F")
  local m = P.mark()
  P.talkAt(game, 9, 1, "the tower's gentleman")
  P.settle(game)
  L.say("the gentleman: %s", short(text(m), 400))
  local expn = game.world:engineFlagId("ENGINE_EXPN_CARD", 3)
  L.check((save.engineFlags or {})[expn] == true, "the EXPN Card (engine flag %s)", tostring(expn))
  P.goTo(game, "LAVENDER_TOWN")
  P.goTo(game, "SOUL_HOUSE")
  L.check(game.world.map.id == "SOUL_HOUSE", "the Soul House (%s)", game.world.map.id)
  P.shot(game, "soul-house")
  -- Mr. Fuji's Silph Scope 2 line (B3F) names Violet Outskirts' ghost
  -- (cart/runtime/NpcHints.lua): the patched line in the game's own text.
  local fuji = ((game.data or {}).gen2Text or {})[L.PLACE.MrFujiUseThisText] or ""
  L.check(fuji:find("north of\11Violet City", 1, true) ~= nil, "Mr. Fuji's scope line names Violet (%s)",
    short(fuji, 200))
  P.goTo(game, "LAVENDER_TOWN")
  P.goTo(game, "LAVENDER_NAME_RATER")
  L.check(game.world.map.id == "LAVENDER_NAME_RATER", "the Name Rater's (%s)", game.world.map.id)
  P.goTo(game, "LAVENDER_TOWN")
  P.goTo(game, "MR_FUJIS_HOUSE")
  L.check(game.world.map.id == "MR_FUJIS_HOUSE", "Mr. Fuji's house (%s)", game.world.map.id)
  P.goTo(game, "LAVENDER_TOWN")

  -- 2. To Vermilion by Route 8, Saffron and Route 6.
  leave("left", "ROUTE_8")
  P.goTo(game, "ROUTE_8_SAFFRON_GATE")
  P.goTo(game, "SAFFRON_CITY")
  L.check(game.world.map.id == "SAFFRON_CITY", "Route 8 to Saffron (%s)", game.world.map.id)
  P.goTo(game, "ROUTE_6_SAFFRON_GATE")
  P.goTo(game, "ROUTE_6")
  leave("down", "VERMILION_CITY")

  -- The Pokegear's radio on the Poke Flute channel (knob 78, 20.0, Kanto
  -- with the EXPN Card), then B: the flute keeps playing on the map.
  local function flute()
    local gear = Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = game.world:currentLandmarkId(),
    })
    L.U.wait(20)
    L.gearOpen(game, gear, "radio")
    for _ = 1, 60 do
      if (gear.tuningKnob or 0) >= 78 then break end
      L.U.tap(game, "up"); L.U.wait(3)
    end
    L.U.wait(60)
    L.say("radio: knob %d, %s", gear.tuningKnob or -1, tostring(gear.polishedView and gear.polishedView.radio.name))
    P.shot(game, "flute-" .. game.world.map.id)
    L.gearClose(game, gear, 30)
    local Music = require("src.core.Music")
    local song = Music.current and Music.current()
    L.say("music after the Pokegear: %s", tostring(song))
    return song
  end

  -- Wakes the Snorlax at (x, y) from the cell (fx, fy), facing `face`.
  local function snorlax(x, y, fx, fy, face, label)
    P.walkTo(game, fx, fy)
    local song = flute()
    L.check(song == "Music_PokeFluteChannel", "the Poke Flute plays beside %s", label)
    local mm = P.mark()
    -- The cell it faces: the Snorlax's own, or one of a big sprite's four.
    local d = ({ left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } })[face]
    P.talkFacing(game, fx + d[1], fy + d[2], face, label)
    P.settle(game)
    L.say("%s: %s", label, short(text(mm), 300))
    L.check(not P.npcAt(game.world, x, y), "%s woke and was fought", label)
  end

  -- 3. Vermilion's Snorlax, a big sprite too, on (37,14) to (38,15) below
  -- Diglett's Cave's mouth, woken from its west side.
  snorlax(37, 14, 36, 14, "right", "Vermilion's Snorlax")
  P.shot(game, "vermilion-snorlax")
  P.goTo(game, "DIGLETTS_CAVE")
  L.check(game.world.map.id == "DIGLETTS_CAVE", "Diglett's Cave's Vermilion mouth (%s)", game.world.map.id)
  P.goTo(game, "VERMILION_CITY")
  leave("right", "ROUTE_11")
  L.check(game.world.map.id == "ROUTE_11", "east to Route 11 (%s)", game.world.map.id)
  P.shot(game, "route-11")
  leave("left", "VERMILION_CITY")

  -- 4. Route 7's Snorlax, by Saffron's west gate: a big sprite, its
  -- cells (1,0) to (2,1), woken from its east side.
  leave("up", "ROUTE_6")
  P.goTo(game, "ROUTE_6_SAFFRON_GATE")
  P.goTo(game, "SAFFRON_CITY")
  P.goTo(game, "ROUTE_7_SAFFRON_GATE")
  P.goTo(game, "ROUTE_7")
  snorlax(1, 0, 3, 0, "left", "Route 7's Snorlax")
  leave("left", "CELADON_CITY")
  L.check(game.world.map.id == "CELADON_CITY", "west to Celadon City (%s)", game.world.map.id)
  P.shot(game, "celadon-city")
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass(chained and "chain: Lavender and the two Snorlax" or "Lavender and the two Snorlax")
end
