-- Routes 36 and 37 and Ecruteak (docs/dev/phase7-plan.md, PR 3).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/ecruteak.lua
--
-- 1. The Squirtbottle: Goldenrod's Flower Shop gives it after Whitney.
-- 2. Sudowoodo: the Squirtbottle from the bag on Route 36's weird tree
--    starts Polished's battle; the tree is gone after it, and the Rock
--    Smash guy gives his TM.
-- 3. The move tutor: the Route 35 gate's Pokefan teaches Charm, free
--    (FreeTutors.lua: a Silver Leaf in the bag is kept), through the
--    engine's tutor screen, with Polished's compatibility.
-- 4. Rei's blessing at the Ecruteak shrine: +5 happiness under 100
--    (HAPPINESS_BLESSING), once a day.
-- 5. Polished's happiness: a level's step, the tiers and evolution at 160.
-- 6. Cap and Laser's scene (phase 28, PR 2): with Morty beaten the two
--    argue in the square off the gym; none with EXTRAS Off; walking up
--    the gym's way west plays it, both leave, and it is not there again.
--
-- Stand-ins, all logged: the party and the Plain Badge set by hand (the
-- story drivers stop at Goldenrod), the warps between the scenes, a Silver
-- Leaf put in the bag (to see it kept), Morty's flag, the extra rivals on
-- for part 6.
--
-- Chain mode (phase 31, tools/longrun.sh): from goldenrod.lua's save, the
-- player walks from scene to scene (Goldenrod, Route 35, Route 36, Route
-- 37, Ecruteak) with the party the story gave.  Parts 3, 5 and 6 are left
-- to stand-in mode: the tutor needs a Clefairy the story
-- has not given, part 5 is arithmetic, and part 6 needs Morty beaten,
-- which is morty.lua's.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "ecruteak")
local Mon = require("src.battle.gen2.Mon")
local Happiness = require("src.core.gen2.Happiness")

local function loaded(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function knows(mon, move)
  for _, m in ipairs(mon.moves or {}) do
    if (type(m) == "table" and m.id or m) == move then return true end
  end
  return false
end

return function(game)
  -- The tutor's list and the shrine's party pick: the first mon.
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local MoveTutor = require("src.ui.gen2.MoveTutor")
  local overCount
  P.input = function(top)
    local mt = top and getmetatable(top)
    if mt == MoveTutor or mt == PartyMenu then return "a" end
    -- A line over the tutor's list ("learned Charm!", or "not compatible",
    -- which would come back on every A): on through it, a bounded number
    -- of times.
    if top and not top.battle then
      local below = game.stack.states[#game.stack.states - 1]
      if below and getmetatable(below) == MoveTutor then
        overCount = (overCount or 0) + 1
        if overCount > 600 then error("a line over the tutor's list does not close (an incompatible mon?)") end
        return "a"
      end
    end
  end
  L.open("ecruteak")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local lead, clefairy
  local chained = L.start(game, "ecruteak", {
    badges = { "ZEPHYR", "HIVE", "PLAIN" }, party = 1, level = 30, settle = W.settle,
    set = function()
      lead = Mon.new(game.data, "TYPHLOSION", 40)
      lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
      clefairy = Mon.new(game.data, "CLEFAIRY", 20)
      clefairy.moves = { { id = "POUND", pp = 35, maxPp = 35 } }
      clefairy.happiness = 70
      game.save.party = { lead, clefairy }
      L.say("stand-in: a Typhlosion L40 and a Clefairy L20")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then save.repelSteps = 99999 end

  -- 1. The Squirtbottle.
  P.reach(game, "GOLDENROD_FLOWER_SHOP", 2, 6, "up", "Goldenrod's Flower Shop")
  world = game.world
  local shop = P.talkAt(game, 2, 4, "the flower shop's teacher")
  L.check(P.has(game, "SQUIRTBOTTLE"), "the Squirtbottle after Whitney (%s)", P.joined(shop):sub(1, 160))
  P.shot(game, "flower-shop")

  -- 2. Sudowoodo.
  P.reach(game, "ROUTE_36", 38, 9, "right", "beside Route 36's weird tree")
  local tree = P.npcAt(game.world, 39, 9)
  L.check(tree ~= nil, "the weird tree stands on Route 36")
  game.world.player.facing = "right"
  P.shot(game, "weird-tree")
  local used = game.world:useFieldItem("SQUIRTBOTTLE")
  L.check(used == "squirtbottle", "the Squirtbottle is used from the bag (%s)", tostring(used))
  local battlePages = P.through(game, "the Squirtbottle on the tree")
  local text = P.joined(battlePages)
  L.check(not text:find("nothing", 1, true), "it is not \"nothing happened\" (%s)", text:sub(1, 160))
  local entry = P.log[#P.log]
  L.say("the battle: %s", entry and (tostring(entry.party) .. " -> " .. tostring(entry.outcome)) or "none")
  L.check(entry and tostring(entry.party or ""):find("SUDOWOODO") ~= nil, "a battle with Sudowoodo")
  P.settle(game)
  L.check(P.npcAt(game.world, 39, 9) == nil, "the tree is gone after the battle")
  local smash = P.talkAt(game, 48, 9, "the Rock Smash guy")
  local tm = false
  for id, n in pairs(save.inventory or {}) do
    if tostring(id):find("ROCK_SMASH") and n > 0 then tm = true end
  end
  L.check(tm, "the Rock Smash guy's TM after the tree (%s)", P.joined(smash):sub(1, 160))
  P.shot(game, "route36")

  if chained then
    -- 4. Rei's blessing, with the lead the story gave, then Ecruteak.
    P.journey(game, "ECRUTEAK_CITY")
    P.reach(game, "ECRUTEAK_SHRINE_INSIDE", 7, 9, "up")
    local mon = save.party[1]
    local before = mon.happiness or 0
    local rei = P.talkAt(game, 7, 6, "Rei")
    P.settle(game)
    L.check((mon.happiness or 0) > before or before >= 255, "Rei's blessing raises the lead's happiness (%d to %d; %s)",
      before,
      mon.happiness or 0, P.joined(rei):sub(1, 160))
    P.journey(game, "ECRUTEAK_CITY")
    L.say("stand-ins: %d%s", #P.standIns, #P.standIns > 0 and (": " .. table.concat(P.standIns, "; ")) or "")
    L.pass("chain: Goldenrod to Ecruteak: the Squirtbottle, Sudowoodo, the Rock Smash TM, Rei's blessing")
    return
  end

  -- 3. The move tutor.
  save.party = { clefairy, lead }
  save.inventory.SILVER_LEAF = 1
  L.say("stand-in: a Silver Leaf in the bag (it must be kept), the Clefairy leads")
  game.world:warpToMapId("ROUTE_35_NATIONAL_PARK_GATE", 5, 4, "up"); P.settle(game)
  local before = clefairy.happiness
  local tutor = P.talkAt(game, 5, 2, "the Charm tutor")
  P.settle(game)
  L.check(knows(clefairy, "CHARM"), "the Clefairy learned Charm (%s)", P.joined(tutor):sub(1, 240))
  L.check((save.inventory.SILVER_LEAF or 0) == 1, "free: the Silver Leaf kept (%s)",
    tostring(save.inventory.SILVER_LEAF))
  L.check(not P.joined(tutor):find("Leaf", 1, true), "no leaf named")
  L.check(clefairy.happiness == before + 1, "and a learned move is +1 happiness (%d to %d)", before, clefairy.happiness)
  P.shot(game, "tutor")

  -- 4. Rei's blessing.
  L.say("stand-in: warped into the Ecruteak shrine")
  game.world:warpToMapId("ECRUTEAK_SHRINE_INSIDE", 7, 9, "up"); P.settle(game)
  before = clefairy.happiness
  local rei = P.talkAt(game, 7, 6, "Rei")
  P.settle(game)
  L.check(clefairy.happiness == before + 5, "Rei's blessing: +5 under 100 (%d to %d; %s)", before,
    clefairy.happiness, P.joined(rei):sub(1, 240))
  local again = P.talkAt(game, 7, 6, "Rei again")
  P.settle(game)
  L.check(clefairy.happiness == before + 5, "once a day (%s)", P.joined(again):sub(1, 120))
  P.shot(game, "shrine")

  -- 5. Polished's happiness.
  local test = Mon.new(data, "PICHU", 10)
  test.happiness = 70
  Happiness.change(test, "GAINLEVEL")
  L.check(test.happiness == 73, "a level under 100 is +3 (Crystal +5): %d", test.happiness)
  test.happiness = 160
  local Evolution = require("src.core.gen2.Evolution")
  L.check(Evolution.HAPPINESS_TO_EVOLVE == 160, "evolution by happiness at 160")

  -- 6. Cap and Laser.
  local Rivals = loaded("runtime.Rivals", "sceneByKey")
  local Options = loaded("runtime.Options", "extrasOn")
  L.check(Rivals and Options, "the cart's Rivals and Options are loaded")
  local scene = Rivals.sceneByKey("ecruteak")
  local wasOff = Rivals.state.off
  Rivals.state.off = false
  save.gleamingRivals = save.gleamingRivals or {}
  save.gleamingRivals.scenes = nil
  game.world.events:set(743, true)
  game.world.events:set(745, false)
  L.say("stand-in: Morty's flag (743) set, Chuck's clear, the extra rivals on")
  local function standing()
    local n = 0
    for _, a in ipairs(scene.actors) do
      if P.npcAt(game.world, a.at[1], a.at[2]) then n = n + 1 end
    end
    return n
  end
  -- Inside Ecruteak's west gate (gpicart, 2026-11-18): in from the town's
  -- side, the first step in starts it.
  local function intoGate()
    game.world:warpToMapId("ECRUTEAK_POKECENTER_1F", 5, 6, "up"); P.settle(game)
    game.world:warpToMapId("ROUTE_38_ECRUTEAK_GATE", 9, 4, "left"); P.settle(game)
  end
  Options.set(save, "extras", false)
  intoGate()
  L.check(standing() == 0, "EXTRAS Off: nobody in the gate (%d)", standing())
  Options.set(save, "extras", true)
  intoGate()
  L.check(standing() == 2, "EXTRAS On: Cap and Laser in the gate (%d)", standing())
  P.shot(game, "scene-before")
  local m = P.mark()
  P.walkTo(game, 8, 4)
  P.through(game, "the Ecruteak scene")
  P.settle(game)
  local said = P.joined(P.since(m))
  L.say("the scene: %s", said:sub(1, 400))
  for _, w in ipairs({ "weren't", "forty", "always quit", "walked in", "Olivine", "Not because" }) do
    L.check(said:find(w, 1, true), "the scene has %q", w)
  end
  L.check(Rivals.sceneSeen(save, scene), "the scene is seen")
  L.check(standing() == 0 and game.world.map.id == "ROUTE_38_ECRUTEAK_GATE", "both have gone (%d), still in the gate",
    standing())
  P.shot(game, "scene-after")
  intoGate()
  L.check(standing() == 0, "and they are not there again")
  game.world.events:set(743, false)
  Rivals.state.off = wasOff

  L.pass("Routes 36 and 37 and Ecruteak: the Squirtbottle, Sudowoodo, the move tutor, Rei's blessing and Cap and " ..
    "Laser's scene")
end
