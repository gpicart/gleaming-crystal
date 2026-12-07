-- Phase 30, PR 3: Lyra's calls (docs/dev/phase30-plan.md,
-- cart/runtime/Announce.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/announce.lua
--
-- 1. Four badges, the house not owned, the other calls told: on entering
--    Cherrygrove the cart's call (the ninth special call) is in the
--    engine's slot; a few steps and Lyra rings with the house's lines; told
--    once, the slot cleared.  Another load: silent.
-- 2. A ROM call first: the bike shop's call (SPECIALCALL_BIKESHOP) in the
--    slot and Red's call waiting: the bike shop rings first, the cart's
--    call on the next map load.
-- 3. EXTRAS Off: nothing queued.
-- 4. The Rainbow Wing: the League beaten and the three beasts' caught
--    flags set (the ones the Tin Tower's sages ask): the call rings with
--    the Tin Tower in it; with the Wing already had, nothing is queued.
-- 5. Kurt's GS Ball: the League beaten and the ball not shown (727): the
--    call rings with Kurt and Azalea in it; with 727 set, nothing.
-- 6. The shrine: Celebi caught (ENGINE_PLAYER_CAUGHT_CELEBI) and the trip
--    not made (730): the call rings with Ilex Forest in it; with 730 set,
--    nothing.
-- 7. The Unown door: the League beaten and the Unown Doll not had (590):
--    the call rings with the Ruins of Alph and Route 47 in it; with 590
--    set, nothing.
--
-- Stand-ins, all logged: the badges, EXTRAS on, the record of calls told,
-- the bike shop's call queued, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "announce")

return function(game)
  L.open("announce")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local Announce = require("mods.gleaming_crystal.runtime.Announce")
  local House = require("mods.gleaming_crystal.runtime.House")
  local Options = require("mods.gleaming_crystal.runtime.Options")
  local Phone = require("src.core.gen2.Phone")
  P.input = function() if game.world.choicebox then return "b" end end

  Options.set(save, "extras", true)
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true }
  save.gleamingHouse = nil
  save[Announce.KEY] = { seeded = true, told = { gear = true, wanderer = true }, waiting = {} }
  Phone.clearSpecialCall(save)
  L.say("stand-in: four badges, EXTRAS on, no house, the Pokegear's and the wanderer's calls told")
  local D = House.DOOR
  local function town(label)
    Announce.state.queued = nil
    game.world:warpToMapId(House.TOWN, D[1], D[2] + 2, "down")
    P.settle(game)
    L.say("stand-in: the warp into Cherrygrove (%s)", label)
  end
  -- A few steps along the field, left and back, so a queued call rings.
  local function walk()
    local m = P.mark()
    local _, x0, y0 = W.where(game.world)
    for _, dir in ipairs({ "left", "right", "left", "right", "left", "right" }) do
      W.step(game, dir, true)
      P.settle(game)
    end
    local _, x1, y1 = W.where(game.world)
    L.say("walked from (%d,%d) to (%d,%d); slot %d, waiting %s", x0, y0, x1, y1, Phone.specialCallVar(save),
      table.concat(Announce.record(save).waiting, ","))
    return P.joined(P.since(m))
  end

  -- 1. The house's call.
  town("four badges")
  L.check(Announce.state.queued == "house", "the house's call queued (%s)", tostring(Announce.state.queued))
  L.check(Phone.specialCallVar(save) == Announce.ID, "the cart's call in the engine's slot (%d)", Phone.specialCallVar(save))
  Announce.state.last = nil
  local said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(Announce.state.last == "house", "Lyra rang about the house (%s)", tostring(Announce.state.last))
  L.check(said:find("CHERRYGROVE", 1, true) ~= nil, "his lines")
  L.check(Announce.record(save).told.house and Phone.specialCallVar(save) == 0, "told, the slot cleared")
  P.shot(game, "announce-after")
  town("again")
  L.check(Announce.state.queued == nil and Phone.specialCallVar(save) == 0, "never twice")

  -- 2. A ROM call goes first.
  save.gleamingRedBeaten = true
  Phone.queueSpecialCall(save, Phone.SPECIALCALL.SPECIALCALL_BIKESHOP)
  L.say("stand-in: Red beaten, the bike shop's call queued")
  town("a ROM call waiting")
  L.check(Phone.specialCallVar(save) == Phone.SPECIALCALL.SPECIALCALL_BIKESHOP, "the ROM's call kept in the slot")
  L.check(Announce.state.queued == nil, "the cart's call waits")
  Announce.state.last = nil
  walk()
  L.check(Announce.state.last == nil, "the bike shop rang, not Lyra")
  L.check(Phone.specialCallVar(save) ~= Phone.SPECIALCALL.SPECIALCALL_BIKESHOP, "the ROM's call taken")
  Phone.clearSpecialCall(save)
  town("after the ROM call")
  L.check(Announce.state.queued == "red", "then Red's call queued (%s)", tostring(Announce.state.queued))
  said = walk()
  L.check(Announce.state.last == "red", "Lyra rang about the rematches (%s)", tostring(Announce.state.last))

  -- 3. EXTRAS Off.
  Options.set(save, "extras", false)
  save.gleamingRedBeaten = nil
  save[Announce.KEY] = { seeded = true, told = {}, waiting = {} }
  L.say("stand-in: EXTRAS Off, nothing told")
  town("EXTRAS Off")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "EXTRAS Off: nothing queued")
  Options.set(save, "extras", true)

  -- 4. The Rainbow Wing.
  local told = {}
  for _, k in ipairs(Announce.ORDER) do if k ~= "rainbow" then told[k] = true end end
  save[Announce.KEY] = { seeded = true, told = told, waiting = {} }
  local function beasts(on)
    for _, b in ipairs(Announce.BEASTS) do
      game.world:setEngineFlag(game.world:engineFlagId("ENGINE_PLAYER_CAUGHT_" .. b), on)
    end
  end
  game.world.events:set(Announce.EVENT_BEAT_ELITE_FOUR, true)
  game.world.events:set(Announce.EVENT_GOT_RAINBOW_WING, true)
  beasts(true)
  L.say("stand-in: the League beaten, Raikou, Entei and Suicune caught, the Wing had, the other calls told")
  town("the Wing had")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "the Wing had: no call")
  game.world.events:set(Announce.EVENT_GOT_RAINBOW_WING, false)
  beasts(false)
  L.say("stand-in: the Wing not had, the beasts not caught")
  town("no beasts")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "no beasts: no call")
  beasts(true)
  L.say("stand-in: the three beasts caught")
  town("the beasts caught")
  L.check(Announce.state.queued == "rainbow", "the Rainbow Wing's call queued (%s)", tostring(Announce.state.queued))
  Announce.state.last = nil
  said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(Announce.state.last == "rainbow", "the call rang (%s)", tostring(Announce.state.last))
  L.check(said:upper():find("TIN TOWER", 1, true) ~= nil, "the Tin Tower named")
  P.shot(game, "announce-rainbow")

  -- 5 and 6. Kurt's GS Ball and the shrine.
  local function only(key)
    local t = {}
    for _, k in ipairs(Announce.ORDER) do if k ~= key then t[k] = true end end
    save[Announce.KEY] = { seeded = true, told = t, waiting = {} }
  end
  local ev = game.world.events
  only("gsball")
  ev:set(Announce.EVENT_GOT_GS_BALL, true)
  L.say("stand-in: the League beaten, Kurt's ball shown (727), the other calls told")
  town("the ball shown")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "the ball shown: no call")
  ev:set(Announce.EVENT_GOT_GS_BALL, false)
  L.say("stand-in: the ball not shown")
  town("the ball not shown")
  L.check(Announce.state.queued == "gsball", "Kurt's call queued (%s)", tostring(Announce.state.queued))
  Announce.state.last = nil
  said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(Announce.state.last == "gsball", "the call rang (%s)", tostring(Announce.state.last))
  L.check(said:upper():find("KURT", 1, true) ~= nil and said:upper():find("AZALEA", 1, true) ~= nil,
    "Kurt and Azalea named")
  P.shot(game, "announce-gsball")

  only("shrine")
  ev:set(Announce.EVENT_GOT_GS_BALL, true)
  local celebi = game.world:engineFlagId(Announce.CELEBI_FLAG)
  game.world:setEngineFlag(celebi, true)
  ev:set(Announce.EVENT_TIME_TRAVEL_FINISHED, true)
  L.say("stand-in: Celebi caught, the trip made (730), the other calls told")
  town("the trip made")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "the trip made: no call")
  ev:set(Announce.EVENT_TIME_TRAVEL_FINISHED, false)
  L.say("stand-in: the trip not made")
  town("the trip not made")
  L.check(Announce.state.queued == "shrine", "the shrine's call queued (%s)", tostring(Announce.state.queued))
  Announce.state.last = nil
  said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(Announce.state.last == "shrine", "the call rang (%s)", tostring(Announce.state.last))
  L.check(said:upper():find("ILEX FOREST", 1, true) ~= nil, "Ilex Forest named")
  P.shot(game, "announce-shrine")

  only("doors")
  ev:set(Announce.EVENT_UNOWN_DOLL, true)
  L.say("stand-in: the League beaten, the Unown Doll had (590), the other calls told")
  town("the doll had")
  L.check(Phone.specialCallVar(save) == 0 and #Announce.record(save).waiting == 0, "the Unown opened it: no call")
  ev:set(Announce.EVENT_UNOWN_DOLL, false)
  L.say("stand-in: no Unown Doll")
  town("no doll")
  L.check(Announce.state.queued == "doors", "the door's call queued (%s)", tostring(Announce.state.queued))
  Announce.state.last = nil
  said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 400))
  L.check(Announce.state.last == "doors", "the call rang (%s)", tostring(Announce.state.last))
  L.check(said:upper():find("RUINS OF ALPH", 1, true) ~= nil and said:upper():find("ROUTE 47", 1, true) ~= nil,
    "the Ruins of Alph and Route 47 named")
  P.shot(game, "announce-doors")

  P.input = nil
  L.pass("Lyra's calls: the house's rings once, a ROM call goes first, none with EXTRAS Off, the Rainbow Wing's after the beasts, Kurt's ball, the shrine and the Unown door")
end
