-- Phase 13, PR 5c: Route 16 and Psychic Inver (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/inver.lua
--
-- 1. Celadon's west edge to Route 16 (its cut trees), through the gate to
--    Route 16's west end, and across its lake.
-- 2. Psychic Inver's inverse battle: six of his seven mons
--    (PickPsychicInverParty), the inverted chart, the score and the reward
--    the script gives by it; once a day (ENGINE_FOUGHT_PSYCHIC_INVER).
--
-- Stand-ins, all logged: the party, the League beaten, the warp to Celadon.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "inver")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

return function(game)
  L.open("inver")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local Inver = require("mods.gleaming_crystal.runtime.Inver")
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function items()
    local n = 0
    for _, q in pairs(save.inventory or {}) do n = n + (tonumber(q) or 0) end
    return n
  end
  P.input = function() if game.world.choicebox then return "a" end end
  local function leave(dir, to)
    K.cutTrees(game, W, P)
    return P.leave(game, dir, to)
  end

  K.party(game)
  K.afterHallOfFame(game)
  L.say("stand-in: warped into Celadon City")
  world:warpToMapId("CELADON_CITY", 20, 10, "down"); P.settle(game)

  -- 1. To Route 16's west end.
  leave("left", "ROUTE_16_NORTHEAST")
  L.check(game.world.map.id == "ROUTE_16_NORTHEAST", "west to Route 16 (%s)", game.world.map.id)
  K.cutTrees(game, W, P)
  P.goTo(game, "ROUTE_16_GATE")
  P.goTo(game, "ROUTE_16_NORTHWEST")
  leave("left", "ROUTE_16_WEST")
  L.check(game.world.map.id == "ROUTE_16_WEST", "through the gate to Route 16's west end (%s)", game.world.map.id)
  P.shot(game, "route-16")

  -- 2. Inver: his house is across the route's lake (Surf from the
  -- east bank up to the cove under his door).
  K.cutTrees(game, W, P)
  P.voyage(game, 39, 6)
  P.goTo(game, "PSYCHIC_INVERS_HOUSE")
  L.check(game.world.map.id == "PSYCHIC_INVERS_HOUSE", "Inver's house (%s)", game.world.map.id)
  K.heal(game)
  local before = items()
  local m = P.mark()
  P.talkAt(game, 2, 2, "Psychic Inver")
  P.settle(game)
  local said = text(m)
  L.say("Inver: %s", short(said, 700))
  local class = game.data.trainers.classes.INVER
  local party = class and class.trainers and class.trainers[1] and class.trainers[1].party or {}
  local names = {}
  for _, mon in ipairs(party) do names[#names + 1] = tostring(mon.species) end
  L.say("Inver's party: %s; the score %d", table.concat(names, ", "), Inver.state.score or 0)
  L.check(#party == 6, "six of Inver's seven mons (%d)", #party)
  L.check(said:find("Inverse", 1, true) or said:find("opponent like you", 1, true), "the score's line and the reward")
  L.check(items() > before, "the reward in the bag (%d -> %d)", before, items())
  local flag = game.world:engineFlagId("ENGINE_FOUGHT_PSYCHIC_INVER")
  L.check(flag and save.engineFlags and save.engineFlags[flag], "once a day: ENGINE_FOUGHT_PSYCHIC_INVER (%s)",
    tostring(flag))
  P.shot(game, "inver")
  m = P.mark()
  P.talkAt(game, 2, 2, "Psychic Inver again")
  P.settle(game)
  L.say("Inver again: %s", short(text(m), 300))
  P.input = nil

  -- 3. LEVEL SCALING and DIFFICULTY reach his team (gpicart's playtest,
  -- 2026-12-03: it stayed at 65).  His party drawn again and built as the
  -- battle builds it, through the trainer.party hooks, with LEVEL SCALING
  -- All and Hard, the party at 85, 82 and 81: a boss at 82 + 2.
  do
    local Options = require("mods.gleaming_crystal.runtime.Options")
    local Specials = require("mods.gleaming_crystal.runtime.Specials")
    local Runtime = require("src.mods.Runtime")
    local Trainers = require("src.world.gen2.Trainers")
    local kept, levels = {}, { 85, 82, 81 }
    for k in pairs({ difficulty = true, levelScaling = true, scaleFrom = true }) do kept[k] = Options.get(save, k) end
    for i, mon in ipairs(save.party) do mon.cartDriverLevel = mon.level mon.level = levels[i] or mon.level end
    Options.set(save, "difficulty", "hard")
    Options.set(save, "levelScaling", "all")
    Options.set(save, "scaleFrom", "party")
    Specials.HANDLERS.PickPsychicInverParty()
    local record = Trainers.lookup(game.data.trainers, class.index, 1)
    L.check(record ~= nil, "his record (class %s)", tostring(class.index))
    local built = record and Trainers.party(game.data, record) or {}
    local team = Runtime.call("trainer.party", function(_, _, p) return p end, record and record.classId,
      record and record.id, built) or built
    local rows = {}
    local allAt, dressed, legal, porygon = true, true, true, true
    for _, mon in ipairs(team) do
      local total = 0
      for _, v in pairs(mon.statExp or {}) do total = total + (tonumber(v) or 0) end
      rows[#rows + 1] = ("%s L%d EVs %d %s"):format(tostring(mon.species), mon.level or 0, total, tostring(mon.item))
      if mon.level ~= 84 then allAt = false end
      if not mon.cartRow then dressed = false end
      if total > 510 or total == 0 then legal = false end
      if mon.species == "PORYGON_Z" then porygon = false end
    end
    L.say("Inver scaled: %s", table.concat(rows, "; "))
    L.check(#team == 6, "six built (%d)", #team)
    L.check(allAt, "every one at 84: LEVEL SCALING raises him as a boss")
    L.check(dressed, "dressed by Identity (his rows' DVs, EVs, natures)")
    L.check(legal, "Hard toughens him within the 510 EVs")
    L.check(porygon, "the Eviolite Porygon2 stays a Porygon2")
    for k, v in pairs(kept) do Options.set(save, k, v) end
    for _, mon in ipairs(save.party) do mon.level, mon.cartDriverLevel = mon.cartDriverLevel or mon.level, nil end
  end

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == 0, "no stand-in on the way")
  L.pass("Route 16 and Psychic Inver's inverse battle")
end
