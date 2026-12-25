-- Phase 10, PR 4: Routes 27 and 26, the Victory Road and the Indigo
-- Plateau (docs/dev/phase10-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/victoryroad.lua
--
-- 1. East of New Bark by Surf onto Route 27, through Tohjo Falls: up its
--    waterfall with Waterfall, down the other with the current.
-- 2. Route 27's east half and its trainers, Route 26 north to the Pokemon
--    League Gate: the officer's line, the way to Route 28 kept shut until
--    Kanto.
-- 3. Route 23 and the Victory Road's three floors, the rival on 2F.
-- 4. The Indigo Plateau and its Pokemon Center.
--
-- Stand-ins, all logged: the party and the eight badges, the warp to New
-- Bark's east shore, any cell the walk cannot reach.
--
-- Chain mode (phase 31, tools/longrun.sh): from blackthorn.lua's save on
-- Route 29, walked to New Bark's shore; Surf, Waterfall and Strength on
-- the party's assists (the Lapras and the Machoke) where the story gave
-- the HMs but no Pokemon to use them.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "victoryroad")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- Into the house whose door is (x, y) on the current map (by Surf if the
-- way is water), then the talk at (tx, ty), then back out.
local function visit(game, x, y, house, tx, ty, label)
  local from = game.world.map.id
  L.check(P.voyage(game, x, y + 1, heal), "to %s's door (%d,%d)", label, game.world.player.cellX,
    game.world.player.cellY)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == house, "into %s (%s)", label, game.world.map.id)
  local text = P.joined(P.talkAt(game, tx, ty, label)):gsub("[%s/]", "")
  P.goTo(game, from)
  return text
end

return function(game)
  L.open("victoryroad")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  L.start(game, "victoryroad", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" },
    items = { "HM_SURF", "HM_WATERFALL", "HM_STRENGTH" }, party = 1, level = 72, partyLevel = 64, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 85)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      local second = Mon.new(game.data, "FERALIGATR", 85)
      second.moves = { mv("SURF"), mv("WATERFALL"), mv("STRENGTH"), mv("ICE_PUNCH") }
      -- Feraligatr leads: the driver picks one move, and a Flamethrower does
      -- nothing to 1F's Flash Fire Arcanine.
      game.save.party = { second, lead }
      game.save.player.money = 30000
      L.say("stand-in: a Typhlosion L85 and a Feraligatr L85 (Surf, Waterfall, Strength), 30000 money")
    end,
    chain = function()
      game.save.repelSteps = 99999
      L.assistMon(game, "LAPRAS", 65, { "SURF", "ICE_BEAM", "STRENGTH", "WHIRLPOOL" }, "Surf")
      L.assistMove(game, "WATERFALL", "LAPRAS", 65, "Tohjo Falls")
      L.assistMove(game, "STRENGTH", "MACHOKE", 55, "the Victory Road's boulders")
    end,
  })
  local world, data, save = game.world, game.data, game.save

  -- 1. Route 27 and Tohjo Falls.
  P.reach(game, "NEW_BARK_TOWN", 17, 7, "right", "New Bark Town's east shore")
  P.input = function() if game.world.choicebox then return "b" end end
  P.sail(game, "right", "ROUTE_27", heal)
  heal(game)
  P.shot(game, "route27-west")
  L.check(P.voyage(game, 22, 6, heal), "over Route 27's water to Tohjo Falls (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "TOHJO_FALLS", "into Tohjo Falls (%s)", game.world.map.id)
  P.shot(game, "tohjo")
  L.check(P.voyage(game, 9, 12, heal), "below the waterfall (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  -- (The press can land while the last swim step still settles: again.)
  local up = ""
  for _ = 1, 3 do
    if game.world.player.cellY <= 7 then break end
    L.U.wait(20)
    up = up .. P.joined(P.waterfall(game, "the waterfall"))
  end
  L.say("the waterfall: %s", up:gsub("\n", " "))
  L.check(game.world.player.cellY <= 7, "up the waterfall (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  L.check(P.voyage(game, 18, 5, heal), "above the other waterfall (%d,%d)", game.world.player.cellX,
    game.world.player.cellY)
  -- (A wild battle can take the first step.)
  for _ = 1, 3 do
    if game.world.player.cellY >= 10 then break end
    W.step(game, "down", true)
    P.settle(game)
  end
  L.check(game.world.player.cellY >= 10, "down the other with the current (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)
  L.check(P.voyage(game, 25, 14, heal), "to the far mouth (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  P.goTo(game, "ROUTE_27")
  L.check(game.world.map.id == "ROUTE_27", "out on Route 27's east half (%s)", game.world.map.id)
  local granny = visit(game, 29, 7, "ROUTE_27_REST_HOUSE", 2, 4, "the rest house")
  L.check(granny:find("Whereareyouoff", 1, true) ~= nil,
    "the rest house's granny: \"Where are you off to with Pokemon?\"")
  P.sail(game, "right", "ROUTE_26", heal)
  heal(game)
  P.shot(game, "route26")
  P.input = nil

  -- 2. Route 26's two houses, north to the Pokemon League Gate.
  P.input = function() if game.world.choicebox then return "a" end end
  local book = visit(game, 5, 71, "ROUTE_26_DAY_OF_WEEK_SIBLINGS_HOUSE", 3, 3, "the siblings' house")
  L.check(book:find("Monday,MonicaRoute40", 1, true) ~= nil and book:find("Sunday,SunnyRoute37", 1, true) ~= nil,
    "the siblings' book: Monday, Monica on Route 40 to Sunday, Sunny on Route 37")
  local tired = game.save.party[1]
  tired.hp = 1
  local rested = visit(game, 15, 57, "ROUTE_26_HEAL_SPEECH_HOUSE", 2, 3, "the heal house")
  L.check(rested:find("lookinggood", 1, true) ~= nil, "the heal house: \"Your Pokemon are looking good!\"")
  L.check(tired.hp == (tired.maxHp or tired.stats.hp), "and the party is healed (%d HP)", tired.hp)
  P.input = function() if game.world.choicebox then return "b" end end
  local m = P.mark()
  L.check(P.voyage(game, 8, 6, heal), "up Route 26 to the gate's door (%d,%d)", game.world.player.cellX,
    game.world.player.cellY)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "POKEMON_LEAGUE_GATE", "up Route 26 to the League's gate (%s)", game.world.map.id)
  heal(game)
  P.walkTo(game, 10, 1)
  local gate = P.joined(P.since(m))
  L.say("the gate: %s", gate:gsub("\n", " "):sub(-400))
  L.check(gate:find("proven them", 1, true) ~= nil,
    "the officer: \"Only trainers who have proven themselves may pass.\"")
  -- Route 28's side: a Black Belt stands in the way until Mt. Silver opens.
  L.check(P.npcAt(game.world, 7, 5) ~= nil, "the way to Route 28 is kept shut")
  P.shot(game, "gate")

  -- 3. Route 23 and the Victory Road.
  P.goTo(game, "ROUTE_23_SOUTH")
  local guards = P.mark()
  -- Route 23's south half is water (the swimmers): by Surf to below 1F's mouth.
  P.sail(game, "up", "ROUTE_23_NORTH", heal)
  L.check(P.voyage(game, 6, 32, heal), "up Route 23 to the Victory Road (%d,%d)", game.world.player.cellX,
    game.world.player.cellY)
  local badges = P.joined(P.since(guards)):gsub("[%s/]", "")
  local passed = 0
  for _, b in ipairs({ "Zephyr", "Hive", "Plain", "Fog", "Storm", "Mineral", "Glacier", "Rising" }) do
    if badges:find("Thatisthe" .. b .. "Badge!", 1, true) then passed = passed + 1 end
  end
  L.check(passed == 8, "Route 23's eight guards check the eight badges (%d)", passed)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "VICTORY_ROAD_1F", "into the Victory Road (%s)", game.world.map.id)
  heal(game)
  P.shot(game, "vr-1f")
  P.goTo(game, "VICTORY_ROAD_2F")
  heal(game)
  m = P.mark()
  -- 2F's way out is the north end of Route 23 (1F's is the south end): up
  -- to 3F by the middle ladder, across 3F to its east ladder, down to 2F's
  -- east ledge, where the rival waits by the mouth.
  local function ladder(x, y, to)
    for _, w in ipairs(game.world.map.def.warps or {}) do
      if w.x == x and w.y == y then return P.takeWarp(game, w, to) end
    end
  end
  ladder(15, 7, "VICTORY_ROAD_3F")
  L.check(game.world.map.id == "VICTORY_ROAD_3F", "up to 3F (%s)", game.world.map.id)
  heal(game)
  ladder(19, 13, "VICTORY_ROAD_2F")
  L.check(game.world.map.id == "VICTORY_ROAD_2F" and game.world.player.cellX >= 18,
    "down to 2F's east ledge (%s %d,%d)", game.world.map.id, game.world.player.cellX, game.world.player.cellY)
  heal(game)
  P.lossLogged = false -- log the rival battle's lines if it is lost
  -- The mouth's carpet (25,9) from above, the d-pad held through the
  -- landing the way a player walks: his coord event fires before the carpet
  -- warps (CarpetCoords; the walk along row 9 never showed it).
  P.walkTo(game, 25, 8)
  L.check(game.world.player.cellX == 25 and game.world.player.cellY == 8,
    "above the mouth's carpet (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  table.insert(game.input.pressQueue, "down")
  for _ = 1, 60 do
    game.input.state.down = true
    coroutine.yield()
    if game.world.map.id ~= "VICTORY_ROAD_2F" or P.busy(game.world) then break end
  end
  game.input.state.down = false
  for i = #game.input.pressQueue, 1, -1 do game.input.pressQueue[i] = nil end
  L.check(game.world.map.id == "VICTORY_ROAD_2F",
    "a held step onto the carpet meets the rival, not Route 23 (%s)", game.world.map.id)
  P.settle(game)
  P.goTo(game, "ROUTE_23_NORTH")
  P.settle(game)
  heal(game)
  local rival = P.joined(P.since(m))
  L.say("the Victory Road: %s", rival:gsub("\n", " "):sub(1, 900))
  L.check(rival:find("Hold it.", 1, true) ~= nil, "the rival stops the player by the mouth")
  L.check(rival:find("haven't given up", 1, true) ~= nil, "and loses: \"...I haven't given up...\"")
  L.check(game.world.map.id == "ROUTE_23_NORTH", "out at Route 23's north end (%s)", game.world.map.id)

  -- 4. The Indigo Plateau.
  P.leave(game, "up", "INDIGO_PLATEAU")
  L.check(game.world.map.id == "INDIGO_PLATEAU", "the Indigo Plateau (%s)", game.world.map.id)
  P.shot(game, "plateau")
  P.goTo(game, "INDIGO_PLATEAU_POKECENTER_1F")
  L.check(game.world.map.id == "INDIGO_PLATEAU_POKECENTER_1F", "its Pokemon Center (%s)", game.world.map.id)
  -- Its nurse stands at (9,7), across the counter from (9,9).
  P.input = nil
  local hurt = game.save.party[1]
  hurt.hp = 1
  local rest = P.joined(P.nurse(game, 9, 9))
  L.say("the nurse: %s", rest:gsub("\n", " "):sub(1, 300))
  L.check(hurt.hp == (hurt.maxHp or hurt.stats.hp), "the nurse heals the party (%d HP)", hurt.hp)
  P.shot(game, "plateau-center")

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("Routes 27 and 26, the Victory Road and the Indigo Plateau")
end
