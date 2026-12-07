-- Phase 10, PR 2: Route 44, the Ice Path and Blackthorn City
-- (docs/dev/phase10-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/icepath.lua
--
-- 1. Route 44 from Mahogany Town to the Ice Path, its trainers on the way.
-- 2. The Ice Path's 1F: HM Waterfall's ball.
-- 3. B1F: the four boulders pushed with Strength into their holes
--    (usestonetable, the engine's CmdQueue_StoneTable): each falls through
--    with Polished's line and lands on B2F's Mahogany side, embedded in the
--    ice, where it stops the slides to the ladder down.
-- 4. B2F, B3F (Lorelei's corner) and the Blackthorn side, back up to 1F and
--    out to Blackthorn City, which becomes a Fly point.
-- 5. Blackthorn: the Pokemon Center (the nurse, Oak's aide counting the
--    caught kinds with CountCaught), the mart, the Move Deleter.
--
-- Stand-ins, all logged: the party and the seven badges, the warp to
-- Mahogany Town's east edge, any cell the walk cannot reach.
--
-- Chain mode (phase 31, tools/longrun.sh): from radiotower.lua's save in
-- Goldenrod, walked to Mahogany's east edge; a Machoke that knows Strength
-- is an assist (the story party has no Strength user).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "icepath")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- B1F's stone table (maps/IcePathB1F.asm): boulder -> its hole.
local BOULDERS = {
  { from = { 11, 7 }, hole = { 11, 2 } },
  { from = { 7, 8 }, hole = { 4, 7 } },
  { from = { 8, 9 }, hole = { 5, 12 } },
  { from = { 17, 7 }, hole = { 12, 13 } },
}

return function(game)
  L.open("icepath")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  L.start(game, "icepath", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER" }, items = { "HM_STRENGTH" },
    party = 1, level = 66, partyLevel = 56, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 70)
      lead.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("THUNDERPUNCH") }
      local second = Mon.new(game.data, "FERALIGATR", 70)
      second.moves = { mv("SURF"), mv("STRENGTH"), mv("CRUNCH"), mv("ICE_PUNCH") }
      game.save.party = { lead, second }
      game.save.player.money = 20000
      L.say("stand-in: a Typhlosion L70 and a Feraligatr L70 (Surf, Strength), 20000 money")
    end,
    chain = function()
      game.save.repelSteps = 99999
      L.assistMon(game, "MACHOKE", 55, { "STRENGTH", "CROSS_CHOP" }, "Strength")
    end,
  })
  local world, data, save = game.world, game.data, game.save

  -- 1. Route 44.
  P.reach(game, "MAHOGANY_TOWN", 19, 9, "right", "Mahogany Town's east edge")
  P.leave(game, "right", "ROUTE_44")
  P.input = function() if game.world.choicebox then return "b" end end
  P.goTo(game, "ICE_PATH_1F")
  P.input = nil
  heal(game)
  L.check(game.world.map.id == "ICE_PATH_1F", "into the Ice Path (%s)", game.world.map.id)
  P.shot(game, "1f")

  -- 2. HM Waterfall.
  local got = P.talkAt(game, 31, 7, "HM Waterfall's ball")
  L.say("the ball: %s", P.joined(got):gsub("\n", " "))
  L.check(P.has(game, "HM_WATERFALL"), "HM Waterfall in the bag")
  L.check(P.joined(got):find("HM06 Waterfall!", 1, true) ~= nil, "Polished's line: \"found HM06 Waterfall!\"")

  -- 3. B1F's boulders.
  P.goTo(game, "ICE_PATH_B1F")
  L.check(game.world.map.id == "ICE_PATH_B1F", "B1F (%s)", game.world.map.id)
  local avoid = {}
  for _, b in ipairs(BOULDERS) do avoid[b.hole[1] .. "," .. b.hole[2]] = true end
  for _, w in ipairs(game.world.map.def.warps or {}) do avoid[w.x .. "," .. w.y] = true end
  -- Each boulder to its own hole, in whichever order the room allows.
  local left = {}
  for i, b in ipairs(BOULDERS) do
    local npc = P.npcAt(game.world, b.from[1], b.from[2])
    L.check(npc ~= nil, "boulder %d at (%d,%d)", i, b.from[1], b.from[2])
    left[#left + 1] = { i = i, b = b, npc = npc }
  end
  while #left > 0 do
    local pick
    for k, e in ipairs(left) do
      if P.boulderPlan(game.world, e.npc.cellX, e.npc.cellY, e.b.hole[1], e.b.hole[2], avoid) then pick = k break end
    end
    if not pick then
      local t = {}
      for _, e in ipairs(left) do t[#t + 1] = ("%d at (%d,%d)"):format(e.i, e.npc.cellX, e.npc.cellY) end
      L.fail("no boulder can reach its hole now: %s; player at (%d,%d)", table.concat(t, ", "),
        game.world.player.cellX, game.world.player.cellY)
    end
    local e = table.remove(left, pick)
    local steps, pages = P.pushBoulder(game, e.npc.cellX, e.npc.cellY, e.b.hole[1], e.b.hole[2], avoid, "boulder " .. e.i)
    P.settle(game)
    local words = P.joined(pages)
    L.say("boulder %d: %d moves; %s", e.i, steps, words:gsub("\n", " "))
    L.check(not P.npcAt(game.world, e.b.hole[1], e.b.hole[2]) and not P.npcAt(game.world, e.npc.cellX, e.npc.cellY),
      "boulder %d fell through the hole", e.i)
    L.check(words:find("fell", 1, true) ~= nil, "\"The boulder fell through.\"")
  end
  P.shot(game, "b1f")

  -- 4. Down through B2F's Mahogany side and B3F, up the Blackthorn side.
  P.input = function() if game.world.choicebox then return "b" end end
  P.goTo(game, "ICE_PATH_B2F_MAHOGANY_SIDE")
  local landed = 0
  for _, b in ipairs({ { 11, 3 }, { 4, 7 }, { 3, 12 }, { 12, 13 } }) do
    if P.npcAt(game.world, b[1], b[2]) then landed = landed + 1 end
  end
  L.check(landed == 4, "the four boulders are on B2F (%d)", landed)
  P.shot(game, "b2f")
  -- The ladder down sits in the middle of the ice: the fallen boulders are
  -- what stop the slides there.
  for _, to in ipairs({ "ICE_PATH_B3F", "ICE_PATH_B2F_BLACKTHORN_SIDE", "ICE_PATH_B1F", "ICE_PATH_1F", "BLACKTHORN_CITY" }) do
    P.goTo(game, to)
    heal(game)
    if to == "ICE_PATH_B3F" then P.shot(game, "b3f") end
  end
  L.check(game.world.map.id == "BLACKTHORN_CITY", "out to Blackthorn City")
  P.input = nil
  heal(game)
  P.settle(game)
  P.shot(game, "blackthorn")

  -- 5. Blackthorn.
  P.goTo(game, "BLACKTHORN_POKECENTER_1F")
  P.nurse(game)
  local aide = P.joined(P.talkAt(game, 8, 1, "Oak's aide"))
  L.say("the aide: %s", aide:gsub("\n", " "))
  L.check(aide:find("caught", 1, true) ~= nil, "Oak's aide counts the caught kinds")
  P.goTo(game, "BLACKTHORN_CITY")
  P.goTo(game, "MOVE_DELETERS_HOUSE")
  P.input = function() if game.world.choicebox then return "b" end end
  local deleter = P.joined(P.talkAt(game, 2, 3, "the Move Deleter"))
  P.input = nil
  L.say("the Move Deleter: %s", deleter:gsub("\n", " "))
  L.check(deleter:find("the Move Deleter.", 1, true) ~= nil and deleter:find("Pokémon", 1, true) ~= nil,
    "the Move Deleter in Polished's words")
  P.goTo(game, "BLACKTHORN_CITY")

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("Route 44, the Ice Path's boulders and HM Waterfall, Blackthorn City")
end
