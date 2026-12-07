-- The five new move tutors (docs/dev/tutor-sprite-and-places-plan.md,
-- PR 3; cart/runtime/NewTutors.lua).
--
--   tools/drivers.sh newtutors
--
--   1. Each of the five stands on its cell in the tutors' sprite, in
--      purple, on a floor cell, with a floor cell below it to talk from.
--      Shots in 2D and, with Gmarc's Gen 2 Voxel Mod, in 3D.
--   2. Azalea's tutor: NO, and he says goodbye; YES, the engine's tutor
--      screen, and a Pokémon that can learn Signal Beam learns it.
--   3. Blackthorn's Draco Meteor tutor teaches a Dragon.
--
-- Stand-ins, all logged: the warps, the party.
-- Shots in SHOT_DIR: newtutors-<map>-<who>-<2d|3d>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "newtutors")
local Mon = require("src.battle.gen2.Mon")
local MoveTutor = require("src.ui.gen2.MoveTutor")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end
local function knows(mon, id)
  for _, m in ipairs(mon.moves or {}) do if m.id == id then return true end end
  return false
end
local function names(mon)
  local out = {}
  for _, m in ipairs(mon.moves or {}) do out[#out + 1] = m.id end
  return table.concat(out, ",")
end

return function(game)
  L.open("newtutors")
  L.game = game
  L.U.wait(30)
  local world = game.world
  world.checkTrainerBattle = function() return false end
  local data, save = game.data, game.save
  local N = require("mods.gleaming_crystal.runtime.NewTutors")
  local T = require("mods.gleaming_crystal.runtime.TutorSprite")
  local Options = module("runtime.Options", "CHANGED")
  L.check(N and T and Options, "the cart's modules are loaded")
  Options.set(save, "movesets", "gleaming")
  L.say("stand-in: MOVESETS GLEAMING")

  -- ------------------------------------------------ 1: the five
  local Pipelines = require("src.render.Pipelines")
  local Voxel = module("compat.Voxel", "state")
  local has3d = Voxel and Voxel.state and Voxel.state.api
  L.say("3D: %s", has3d and "yes" or ("no (" .. tostring(Voxel and Voxel.state and Voxel.state.reason) .. ")"))
  local function npcAt(x, y)
    for _, npc in ipairs(world.npcs or {}) do
      if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
    end
  end
  for _, who in ipairs(N.ORDER) do
    local n = N.NPCS[who]
    local found
    for _, obj in ipairs(world.maps[n.map].objects or {}) do
      if obj.cartNewTutor == who then found = obj end
    end
    L.check(found and found.x == n.x and found.y == n.y, "%s: on %s (%d,%d)", who, n.map, n.x, n.y)
    L.check(found and found.sprite == T.NAME and found.palette == T.PALETTE, "%s: the tutors' sprite, purple", who)
    for _, mode in ipairs(has3d and { "2d", "3d" } or { "2d" }) do
      Pipelines.setLevel("voxel", mode == "3d" and 1 or 0)
      world:warpToMapId(n.map, n.x, n.y + 1, "up")
      P.settle(game)
      L.U.wait(mode == "3d" and 120 or 20)
      if mode == "2d" then
        L.check(world.map:isWalkableCell(n.x, n.y + 1), "%s: a floor cell to talk from", who)
      end
      L.check(npcAt(n.x, n.y) ~= nil, "%s (%s): standing at (%d,%d)", who, mode, n.x, n.y)
      L.U.shot(game, L.out .. "/newtutors-" .. n.map:lower() .. "-" .. who:lower() .. "-" .. mode .. ".png")
    end
  end
  Pipelines.setLevel("voxel", 0)

  -- ------------------------------------------------ 2: Azalea's tutor
  local function learner(move)
    for _, id in ipairs({ "SCYTHER", "BUTTERFREE", "BEEDRILL", "LEDIAN", "ARIADOS", "DRAGONITE", "KINGDRA",
      "GARCHOMP", "FLYGON", "SALAMENCE" }) do
      local def = data.pokemon[id]
      if def and MoveTutor.canLearn(def, move) then return id end
    end
  end
  local bug = learner("SIGNAL_BEAM")
  L.check(bug ~= nil, "someone learns Signal Beam (%s)", tostring(bug))
  local mon = Mon.new(data, bug, 30)
  mon.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
  save.party = { mon }
  L.say("stand-in: a level 30 %s knowing only Tackle", bug)
  local az = N.NPCS.signalBeam
  world:warpToMapId(az.map, az.x, az.y + 2, "up")
  P.settle(game)
  P.input = function() if world.choicebox then return "b" end end
  local m = P.mark()
  P.talkAt(game, az.x, az.y, "Azalea's tutor, NO")
  local said = P.joined(P.since(m))
  L.say("NO: %s", said:sub(1, 300))
  L.check(said:find("Signal", 1, true) and said:find("Come back", 1, true), "NO: his offer, then goodbye")
  L.check(not knows(mon, "SIGNAL_BEAM") and N.state.last == "no", "nothing learned (%s)", tostring(N.state.last))

  local shot = false
  P.input = function(top)
    if world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2MoveTutor" or id == "Gen2PartyMenu" then
      if not shot then
        shot = true
        L.U.wait(20)
        L.U.still(game, L.out .. "/newtutors-azalea-party.png")
      end
      return "a"
    end
  end
  m = P.mark()
  P.talkAt(game, az.x, az.y, "Azalea's tutor, YES")
  P.input = nil
  said = P.joined(P.since(m))
  L.say("YES: %s", said:sub(1, 300))
  L.check(knows(mon, "SIGNAL_BEAM"), "%s learned Signal Beam (%s)", bug, names(mon))
  L.check(N.state.last == "taught" and said:find("There!", 1, true), "his line after (%s)", tostring(N.state.last))

  -- ------------------------------------------------ 3: Draco Meteor
  local dragon = learner("DRACO_METEOR")
  L.check(dragon ~= nil, "a Dragon learns Draco Meteor (%s)", tostring(dragon))
  local dmon = Mon.new(data, dragon, 50)
  dmon.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
  save.party = { dmon }
  L.say("stand-in: a level 50 %s knowing only Tackle", dragon)
  local bt = N.NPCS.dracoMeteor
  world:warpToMapId(bt.map, bt.x, bt.y + 2, "up")
  P.settle(game)
  P.input = function(top)
    if world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2MoveTutor" or id == "Gen2PartyMenu" then return "a" end
  end
  P.talkAt(game, bt.x, bt.y, "Blackthorn's Draco Meteor tutor")
  P.input = nil
  L.check(knows(dmon, "DRACO_METEOR"), "%s learned Draco Meteor (%s)", dragon, names(dmon))

  L.pass("the five new tutors: on their cells in purple, NO and YES in Azalea, Draco Meteor in Blackthorn")
end
