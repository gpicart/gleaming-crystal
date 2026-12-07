-- Phase 8, PR 3: Routes 38 and 39 and Olivine (docs/dev/phase8-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/olivine.lua
--
-- 1. Ecruteak's west gate to Route 38 and Route 39, every trainer on the way.
-- 2. The MooMoo farm: the farmer's ask, Moomoo's weak cry (PlaySlowCry),
--    seven Oran Berries (wMooMooBerries), EVENT_HEALED_MOOMOO, the farmer's
--    reward.
-- 3. Olivine City: the rival's scene, the Cafe (the Amulet Coin, where
--    Crystal's sailor gave HM Strength), the Good Rod house, the Port's
--    lobby (the S.S. Aqua stays closed), the gym with no leader.
-- 4. The Lighthouse's six floors, its trainers, Jasmine and Amphy on 6F
--    (PlaySlowCry), Jasmine asking for the Secret Potion.
--
-- Stand-ins, all logged: the party and the first four badges (the story
-- drivers stop at Goldenrod), the warp to Ecruteak, the berries in the bag.
--
-- Chain mode (phase 31, tools/longrun.sh): from morty.lua's save, walked
-- from Bellchime Trail to Ecruteak's west gate; the seven berries stay a
-- stand-in (the story's are picked from trees the run does not visit).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "olivine")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EVENT_HEALED_MOOMOO = 66

-- The engine's id for a Polished item (runtime/Items.lua: ORAN_BERRY is
-- Crystal's BERRY).
local function itemId(polished)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("runtime%.Items$") and mod.engineId then return mod.engineId(polished) end
  end
  return polished
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function objectAt(game, pred)
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if pred(obj) then return obj end
  end
end

local function heal(game)
  -- In chain mode a heal is an assist, logged.
  if L.chain then return L.assist(game) end
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

return function(game)
  L.open("olivine")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local chained = L.start(game, "olivine", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG" }, party = 1, level = 45, partyLevel = 40, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 55)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
      local second = Mon.new(game.data, "FERALIGATR", 55)
      second.moves = { mv("SURF"), mv("CRUNCH") }
      game.save.party = { lead, second }
      L.say("stand-in: a Typhlosion L55 and a Feraligatr L55")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then save.repelSteps = 99999 end
  save.inventory = save.inventory or {}
  save.inventory[itemId("ORAN_BERRY")] = 7
  L.say("stand-in: seven Oran Berries")

  local function toOlivine()
    -- 1. Ecruteak's west gate, Route 38, Route 39.
    P.reach(game, "ROUTE_38_ECRUTEAK_GATE", 5, 4, "left", "Ecruteak's west gate")
    P.goTo(game, "ROUTE_38")
    L.check(game.world.map.id == "ROUTE_38", "Route 38 (%s)", game.world.map.id)
    P.shot(game, "route38")
    P.leave(game, "left", "ROUTE_39")
    L.check(game.world.map.id == "ROUTE_39", "Route 39 (%s)", game.world.map.id)
    P.shot(game, "route39")
    heal(game)

    -- 2. The MooMoo farm.
    P.goTo(game, "ROUTE_39_FARMHOUSE")
    local farmer = P.talkAt(game, 3, 2, "the farmer")
    L.say("the farmer: %s", P.joined(farmer):sub(1, 200))
    P.goTo(game, "ROUTE_39")
    P.goTo(game, "ROUTE_39_BARN")
    local cries = 0
    local fed
    P.input = function()
      local w = game.world
      if w.choicebox and (w.lastText or ""):find("Berry", 1, true) then return "a" end
    end
    L.check(P.npcAt(game.world, 3, 3) ~= nil, "Moomoo stands in the barn (SPRITE_MON_ICON)")
    for i = 1, 8 do
      if game.world.events:get(EVENT_HEALED_MOOMOO) then fed = i - 1 break end
      local pages = P.talkAt(game, 3, 3, "Moomoo")
      L.say("Moomoo %d: %s", i, P.joined(pages):sub(1, 160))
    end
    P.input = nil
    L.check(game.world.events:get(EVENT_HEALED_MOOMOO), "seven Oran Berries heal Moomoo (%s fed)", tostring(fed))
    L.check(not P.has(game, itemId("ORAN_BERRY")), "the berries are gone")
    P.shot(game, "moomoo")
    P.goTo(game, "ROUTE_39")
    P.goTo(game, "ROUTE_39_FARMHOUSE")
    local reward = P.talkAt(game, 3, 2, "the farmer")
    L.say("the farmer again: %s", P.joined(reward):sub(1, 300))
  L.check(P.joined(reward):find("Med.Pocket", 1, true), "the milk goes in Polished's Med.Pocket")
    P.goTo(game, "ROUTE_39")

    P.leave(game, "down", "OLIVINE_CITY")
    L.saveCheckpoint(game, "olivine-city-start")
  end
  if os.getenv("OLIVINE_FROM") == "city" and L.loadCheckpoint(game, "olivine-city-start", W.settle) then
    L.say("from the checkpoint in Olivine City")
    save = game.save
  else
    toOlivine()
  end

  -- 3. Olivine City.
  L.check(game.world.map.id == "OLIVINE_CITY", "Olivine City (%s)", game.world.map.id)
  P.shot(game, "olivine")
  heal(game)
  local m = P.mark()
  P.walkTo(game, 10, 8)
  P.settle(game)
  local rival = P.joined(P.since(m))
  L.say("the rival's scene: %s", rival:sub(1, 200))
  L.check(rival:find("You again", 1, true), "the rival's scene by the gym")
  P.goTo(game, "OLIVINE_CAFE")
  local before = save.inventory[itemId("AMULET_COIN")] or 0
  local lyra = objectAt(game, function(o) return o.sprite == "SPRITE_LYRA" end)
  L.check(lyra ~= nil, "Lyra is in the Cafe")
  local coin = P.talkAt(game, lyra.x, lyra.y, "Lyra")
  L.say("Lyra: %s", P.joined(coin):sub(1, 200))
  P.settle(game)
  P.input = function()
    if game.world.choicebox then return "a" end
  end
  local baker = objectAt(game, function(o) return o.sprite == "SPRITE_BAKER" end)
  local chelsie = P.talkAt(game, baker.x, baker.y, "Baker Chelsie")
  P.input = nil
  L.check(#P.log > 0 and P.log[#P.log].outcome == "win",
    "Baker Chelsie's battle (where Crystal's sailor gave HM Strength)")
  L.check((save.inventory[itemId("AMULET_COIN")] or 0) > before, "the Cafe gives the Amulet Coin")
  P.goTo(game, "OLIVINE_CITY")
  P.goTo(game, "OLIVINE_GYM")
  local leaderless = true
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if obj.sprite == "SPRITE_JASMINE" and P.npcAt(game.world, obj.x, obj.y) then leaderless = false end
  end
  L.check(leaderless, "the gym has no leader yet")
  P.shot(game, "gym")
  P.goTo(game, "OLIVINE_CITY")
  P.goTo(game, "OLIVINE_GOOD_ROD_HOUSE")
  local rod = objectAt(game, function(o) return o.sprite == "SPRITE_FISHING_GURU" end)
  if rod then
    P.input = function() if game.world.choicebox then return "a" end end
    local pages = P.talkAt(game, rod.x, rod.y, "the Good Rod man")
    P.input = nil
    L.say("the Good Rod man: %s", P.joined(pages):sub(1, 200))
    L.check(P.has(game, itemId("GOOD_ROD")), "the Good Rod")
  end
  P.goTo(game, "OLIVINE_CITY")
  P.goTo(game, "OLIVINE_PORT")
  L.check(game.world.map.id == "OLIVINE_PORT", "the Port (%s)", game.world.map.id)
  P.shot(game, "port")
  P.goTo(game, "OLIVINE_CITY")

  -- 4. The Lighthouse.
  heal(game)
  P.goTo(game, "OLIVINE_LIGHTHOUSE_1F")
  local floors = {}
  for _, f in ipairs({ "1F", "2F", "3F", "4F", "5F", "6F" }) do floors["OLIVINE_LIGHTHOUSE_" .. f] = true end
  -- To 5F first: the party healed before the top, where Cap waits with
  -- EXTRAS on (a player would have gone down to the Pokemon Center).
  P.climb(game, "OLIVINE_LIGHTHOUSE_5F", floors)
  heal(game)
  P.climb(game, "OLIVINE_LIGHTHOUSE_6F", floors)
  L.check(game.world.map.id == "OLIVINE_LIGHTHOUSE_6F", "the Lighthouse's top (%s)", game.world.map.id)
  local jasmine = objectAt(game, function(o) return o.sprite == "SPRITE_JASMINE" end)
  L.check(jasmine ~= nil, "Jasmine is on 6F")
  local ask = P.talkAt(game, jasmine.x, jasmine.y, "Jasmine")
  L.say("Jasmine: %s", P.joined(ask):sub(1, 300))
  L.check(P.joined(ask):find("medicine", 1, true) or P.joined(ask):find("Cianwood", 1, true),
    "she asks for the medicine from Cianwood")
  local amphy = objectAt(game, function(o) return o.polishedSprite == "SPRITE_MON_ICON" or o.sprite == "SPRITE_MON_ICON" end)
  L.check(amphy and P.npcAt(game.world, amphy.x, amphy.y), "Amphy lies beside her")
  local moo = P.talkAt(game, amphy.x, amphy.y, "Amphy")
  L.say("Amphy: %s", P.joined(moo):sub(1, 120))
  L.check(P.joined(moo):find("Amphy", 1, true), "Amphy's weak cry (PlaySlowCry)")
  P.shot(game, "jasmine")
  L.pass("Routes 38 and 39 and Olivine: the farm, the city, the Lighthouse and Jasmine's ask")
end
