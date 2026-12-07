-- Lyra's, Cap's and Laser's tips: the random calls and Laser's three
-- (docs/dev/rival-tips-plan.md, PR 2; cart/runtime/Tips.lua, Announce.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/tips.lua
--
-- 1. Lyra's number in the book and the Pokegear: she has a tip, so the
--    engine's draw (Phone.availableCallers, wrapped) lists her; a forced
--    random call rings her with a greeting and the tip; told, she leaves
--    the draw.
-- 2. Laser's number in the book and two badges: the wanderer's call rings
--    from Laser, in his words, not Lyra's.
-- 3. EXTRAS Off: no "!" on Lyra's row and she is not in the draw.
--
-- Stand-ins, all logged: the numbers, the badges, the Pokegear's cards,
-- the record of calls told, the forced draw (Phone.checkPhoneCall answers
-- the first of the three in the draw), the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "tips")

local function module(suffix)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" then return value end
  end
end

local function has(list, id)
  for _, v in ipairs(list) do if v == id then return true end end
  return false
end

return function(game)
  L.open("tips")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local Tips = module("runtime.Tips")
  local Announce = module("runtime.Announce")
  local Options = module("runtime.Options")
  local House = module("runtime.House")
  local Phone = require("src.core.gen2.Phone")
  L.check(Tips and Announce and Options and House, "the cart's Tips, Announce, Options and House are loaded")
  P.input = function() if game.world.choicebox then return "b" end end

  Options.set(save, "extras", true)
  save.pokegearFlags = { map = true, phone = true, radio = true }
  Phone.addContact(save, Tips.CONTACT.lyra)
  save[Announce.KEY] = { seeded = true, told = { gear = true, wanderer = true, house = true, radio = true,
    hof = true, red = true }, waiting = {} }
  Phone.clearSpecialCall(save)
  L.say("stand-in: Lyra's number, the Pokegear's cards, EXTRAS on, Lyra's announcements told")
  local D = House.DOOR
  local function town(label)
    Announce.state.queued = nil
    game.world:warpToMapId(House.TOWN, D[1], D[2] + 2, "down")
    P.settle(game)
    L.say("stand-in: the warp into Cherrygrove (%s)", label)
  end
  local function walk()
    local m = P.mark()
    for _, dir in ipairs({ "left", "right", "left", "right", "left", "right" }) do
      W.step(game, dir, true)
      P.settle(game)
    end
    return P.joined(P.since(m))
  end
  local function ctx() return game.world:stepContext().phone end

  -- 1. The draw.
  town("Lyra with a tip")
  local pending = Tips.pending(save, "lyra", Tips.env())
  L.check(pending and pending.key == "gift", "Lyra's first tip: the gift (%s)", tostring(pending and pending.key))
  local callers = Phone.availableCallers(save, ctx())
  L.check(has(callers, Tips.CONTACT.lyra), "the engine's draw lists Lyra (%s)", table.concat(callers, ","))
  local check = Phone.checkPhoneCall
  Phone.checkPhoneCall = function(s, c)
    for _, id in ipairs(Phone.availableCallers(s, c)) do
      if id == Tips.CONTACT.lyra then
        Phone.checkPhoneCall = check
        return Phone.loadCallerScript(id, "incoming", "caller")
      end
    end
    return nil
  end
  L.say("stand-in: the next random call answers Lyra from the draw")
  local said = walk()
  Phone.checkPhoneCall = check
  L.say("her call: %s", said:gsub("\n", " "):sub(1, 300))
  L.check(said:find("Lyra", 1, true) and said:find("GIFT", 1, true), "Lyra rang: a greeting and the gift's tip")
  L.check(Tips.record(save).told.gift, "the tip told")
  P.shot(game, "tips-lyra-call")

  -- 2. Laser's wanderer call.
  Phone.addContact(save, Tips.CONTACT.laser)
  save.player.badges = { ZEPHYR = true, HIVE = true }
  Announce.record(save).told.wanderer = nil
  Announce.state.off = false
  L.say("stand-in: Laser's number, two badges, the wanderer's call not told")
  town("two badges")
  L.check(Announce.state.queued == "wanderer", "the wanderer's call queued (%s)", tostring(Announce.state.queued))
  L.check(Phone.SPECIAL_CALLS[Announce.ID].contact == Announce.LASER, "from Laser's contact (%s)",
    tostring(Phone.SPECIAL_CALLS[Announce.ID].contact))
  Announce.state.last = nil
  said = walk()
  L.say("the call: %s", said:gsub("\n", " "):sub(1, 300))
  L.check(Announce.state.last == "wanderer", "the wanderer's call rang (%s)", tostring(Announce.state.last))
  L.check(said:find("Laser.", 1, true) and said:find("Go.", 1, true), "in Laser's words")
  L.check(not said:find("Lyra here", 1, true), "not Lyra's")

  -- 3. EXTRAS Off.
  Options.set(save, "extras", false)
  L.say("stand-in: EXTRAS Off")
  local marks = Tips.lyraMark(game, {})
  L.check(#marks == 0, "no mark on Lyra's row")
  L.check(not has(Phone.availableCallers(save, ctx()), Tips.CONTACT.lyra), "Lyra not in the draw")
  L.check(not has(Phone.availableCallers(save, ctx()), Tips.CONTACT.laser), "nor Laser")
  Options.set(save, "extras", true)

  P.input = nil
  L.pass("tips: Lyra in the random draw with a tip, Laser's wanderer call, none with EXTRAS Off")
end
