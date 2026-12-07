-- Phase 8, PR 5: Jasmine and the Mineral Badge (docs/dev/phase8-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/jasmine.lua
--
-- 1. Fly from Cianwood to Olivine: the party menu's Fly (World:openFlyMap,
--    Polished's flypoints), Olivine's row, the landing.
-- 2. The Lighthouse's six floors to Jasmine; the Secret Potion handed over
--    (takekeyitem), Amphy cured, Jasmine back to her gym
--    (EVENT_JASMINE_RETURNED_TO_GYM).
-- 3. The gym: its two trainers on the way, Jasmine, the Mineral Badge, TM
--    Iron Tail, and the Goldenrod takeover that follows it in Polished
--    (EVENT_GOLDENROD_CITY_ROCKET_TAKEOVER cleared, Route 42's scene).
--
-- Stand-ins, all logged: the party (L60, a Pidgeot with Fly), the first
-- five badges, HM Fly and the Secret Potion in the bag, Jasmine's ask, the
-- Olivine and Cianwood flypoints, the warp to Cianwood (cianwood.lua drives
-- the way there).
--
-- Chain mode (phase 31, tools/longrun.sh): from cianwood.lua's save in the
-- Yellow Forest, walked back to Cianwood; a Pidgeot that knows Fly is an
-- assist (the story party has no Fly user).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "jasmine")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  GOT_IRON_TAIL = 13, JASMINE_RETURNED = 38, GOT_SECRETPOTION = 41, JASMINE_EXPLAINED = 62,
  BEAT_JASMINE = 744, GOLDENROD_TAKEOVER = 1691,
}

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function objectAt(game, pred)
  for _, obj in ipairs(game.world.map.def.objects or {}) do
    if pred(obj) then return obj end
  end
end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

local function event(game, id) return game.world.events:get(id) end

return function(game)
  L.open("jasmine")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local bird
  local chained = L.start(game, "jasmine", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM" }, party = 1, level = 50, partyLevel = 42, settle = W.settle,
    items = { "HM_FLY", "SECRETPOTION" }, events = { EV.JASMINE_EXPLAINED, EV.GOT_SECRETPOTION },
    set = function() bird = nil end,
    chain = function()
      game.save.repelSteps = 99999
      bird = L.assistMon(game, "PIDGEOT", 50, { "FLY", "RETURN" }, "Fly")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if not chained then
  local lead = Mon.new(data, "TYPHLOSION", 60)
  lead.moves = { mv("FLAMETHROWER"), mv("EARTHQUAKE", 10), mv("CRUNCH") }
  local second = Mon.new(data, "FERALIGATR", 60)
  second.moves = { mv("SURF"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
  bird = Mon.new(data, "PIDGEOT", 58)
  bird.moves = { mv("FLY"), mv("RETURN", 20) }
  save.party = { lead, second, bird }
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM" }) do save.player.badges[b] = true end
  save.inventory = save.inventory or {}
  save.inventory.HM_FLY = 1
  save.inventory.SECRETPOTION = 1
  world.events:set(EV.JASMINE_EXPLAINED, true)
  world.events:set(EV.GOT_SECRETPOTION, true)
  save.pokegearFlags = { map = true, phone = true, radio = true }
  save.engineFlags = save.engineFlags or {}
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if row.spawn == "SPAWN_OLIVINE" or row.spawn == "SPAWN_CIANWOOD" then save.engineFlags[row.flag] = true end
  end
  L.say("stand-in: Typhlosion and Feraligatr L60, Pidgeot L58 (Fly); HM Fly, the Secret Potion; Jasmine's ask; Olivine and Cianwood visited")
  end

  -- 1. Fly from Cianwood.
  P.reach(game, "CIANWOOD_CITY", 23, 44, "down", "Cianwood (cianwood.lua drives the way there)")
  world = game.world
  L.check(world:openFlyMap(bird), "the Fly screen opens")
  L.U.wait(30)
  local fly = game.stack:top()
  L.check(fly and fly.flyRow, "the Fly screen is up")
  L.cursorTo(fly, "OLIVINE_CITY"); L.U.wait(6)
  local found = fly:flyRow() ~= nil and fly:flyRow().spawn == "SPAWN_OLIVINE"
  L.check(found, "Olivine's row on the Fly screen")
  P.shot(game, "fly-olivine")
  L.U.tap(game, "a"); L.U.wait(30)
  P.settle(game)
  L.U.wait(120)
  P.settle(game)
  L.check(game.world.map.id == "OLIVINE_CITY", "flown to Olivine (%s)", game.world.map.id)
  P.shot(game, "olivine")

  -- 2. The Lighthouse.
  heal(game)
  P.goTo(game, "OLIVINE_LIGHTHOUSE_1F")
  local floors = {}
  for _, f in ipairs({ "1F", "2F", "3F", "4F", "5F", "6F" }) do floors["OLIVINE_LIGHTHOUSE_" .. f] = true end
  -- The climb is a search over the floors' warps, and the trainers on the
  -- way change what is reachable as they are beaten (5F's Bird Keeper flies
  -- off): a search that ends back on a lower floor starts again from there,
  -- with the beaten trainers out of the way.
  for _ = 1, 3 do
    if P.climb(game, "OLIVINE_LIGHTHOUSE_6F", floors) then break end
    L.say("the climb ended on %s; again", game.world.map.id)
  end
  L.check(game.world.map.id == "OLIVINE_LIGHTHOUSE_6F", "the Lighthouse's top (%s)", game.world.map.id)
  heal(game)
  local jasmine = objectAt(game, function(o) return o.sprite == "SPRITE_JASMINE" end)
  L.check(jasmine ~= nil, "Jasmine is on 6F")
  P.input = function()
    if game.world.choicebox then return "a" end
  end
  local cure = P.talkAt(game, jasmine.x, jasmine.y, "Jasmine")
  P.input = nil
  L.say("Jasmine: %s", P.joined(cure):sub(1, 400))
  L.check(not P.has(game, "SECRETPOTION"), "the Secret Potion is handed over")
  L.check(event(game, EV.JASMINE_RETURNED), "Jasmine goes back to her gym")
  P.settle(game)
  L.check(P.npcAt(game.world, jasmine.x, jasmine.y) == nil, "and leaves the Lighthouse's top")
  P.shot(game, "amphy-cured")

  -- 3. The gym.
  local down = {}
  for _, f in ipairs({ "1F", "2F", "3F", "4F", "5F", "6F" }) do down["OLIVINE_LIGHTHOUSE_" .. f] = true end
  down.OLIVINE_CITY = true
  P.climb(game, "OLIVINE_CITY", down)
  L.check(game.world.map.id == "OLIVINE_CITY", "down to Olivine City (%s)", game.world.map.id)
  heal(game)
  P.goTo(game, "OLIVINE_GYM")
  L.check(game.world.map.id == "OLIVINE_GYM", "the gym (%s)", game.world.map.id)
  local leader = objectAt(game, function(o) return o.sprite == "SPRITE_JASMINE" end)
  L.check(leader ~= nil and P.npcAt(game.world, leader.x, leader.y) ~= nil, "Jasmine is in her gym")
  local fight = P.talkAt(game, leader.x, leader.y, "Jasmine")
  L.say("Jasmine: %s", P.joined(fight):sub(1, 400))
  L.check(event(game, EV.BEAT_JASMINE), "Jasmine is beaten")
  L.check(game.save.player.badges.MINERAL, "the Mineral Badge")
  if not event(game, EV.GOT_IRON_TAIL) then
    P.talkAt(game, leader.x, leader.y, "Jasmine again")
  end
  L.check(event(game, EV.GOT_IRON_TAIL) and P.has(game, "TM_IRON_TAIL"), "TM Iron Tail")
  L.check(not event(game, EV.GOLDENROD_TAKEOVER), "Goldenrod's takeover event is cleared, as Polished's script does")
  P.shot(game, "mineral")
  L.pass("Jasmine: Fly to Olivine, the Secret Potion, the Mineral Badge and TM Iron Tail")
end
