-- The Orange Islands' guardians, treasures and Melody's song
-- (docs/dev/orange-treasures-plan.md, PR 1: cart/runtime/OrangeTreasures.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/orangetreasures.lua
--
-- 1. Each roof: the shrine shut, the guardian names his bird; the bird met
--    (its object flag, a stand-in), the guardian gives the treasure and
--    sends you to Melody, once; the shrine stands open.  A 2D shot of the
--    Lightning roof with its guardian (roof-2d.png), and a 3D one when the
--    voxel mod is installed (roof-3d.png).
-- 2. Melody with no treasure: the legend.  With the three: the song, a wild
--    Lugia at level 75 (fought), the song spent for the day.  Lugia caught
--    (a stand-in): the Shell Bell and a Master Ball, once.  A 2D shot of
--    the ruins with Melody (melody-2d.png).
--
-- Stand-ins, all logged: the party, the warps to each roof and to the
-- ruins, the birds' flags, Lugia's caught flag.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "orangetreasures")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("orangetreasures")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local OT = module("runtime.OrangeTreasures", "melodyScene")
  local Beasts = module("runtime.Beasts", "flagOf")
  L.check(OT and Beasts, "the cart's modules are loaded")
  local D = OT.data()
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true
  world.mapScenes = world.mapScenes or {}
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1

  local team = {
    { "TYRANITAR", { "CRUNCH", "STONE_EDGE", "EARTHQUAKE", "FIRE_PUNCH" } },
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    { "MAMOSWINE", { "EARTHQUAKE", "ICICLE_CRASH", "ICE_SHARD", "STONE_EDGE" } },
  }
  save.party = {}
  for i, t in ipairs(team) do
    local m = Mon.new(data, t[1], 90)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
    save.party[i] = m
  end
  save.inventory = save.inventory or {}
  L.say("stand-in: a party at L90")

  local function guardianNpc(r)
    for _, npc in ipairs(world.npcs or {}) do
      local def = npc.def or npc.obj
      if def and def.cartOrangeTreasure == r.key .. ":guardian" then return npc end
    end
  end
  local function has(id) return (tonumber(save.inventory[id]) or 0) > 0 end
  local function readShrine(r)
    local c = r.shrine[1]
    return P.joined(P.talkAt(game, c[1], c[2], r.key .. "'s shrine"))
  end

  -- The roofs' trainers count as beaten: the driver walks past them.
  local OG = module("runtime.OrangeGyms", "trainerEvent")
  for gi, g in ipairs(OG and OG.all() or {}) do
    for t = 1, #g.trainers do world.events:set(OG.trainerEvent(gi, t), true) end
  end
  L.say("stand-in: the Orange trainers beaten")
  local function heal()
    for _, m in ipairs(save.party) do
      if m.maxHp then m.hp = m.maxHp end
      m.status = nil
      for _, x in ipairs(m.moves or {}) do x.pp = x.maxPp or x.pp end
    end
  end

  -- 1. The three roofs.
  for _, r in ipairs(D.roofs) do
    heal()
    world:warpToMapId(r.map, 3, 7, "up")
    P.settle(game)
    L.U.wait(20)
    local npc = guardianNpc(r)
    L.check(npc ~= nil, "%s: the guardian stands there", r.map)
    if npc then
      L.check(npc.cellX == r.guardian[1] and npc.cellY == r.guardian[2], "%s: at (%d,%d)", r.key,
        npc.cellX, npc.cellY)
    end
    world.events:set(r.fought, false)
    local text = readShrine(r)
    L.check(text:find("shut", 1, true), "%s: the shrine is shut (%s)", r.key, text:sub(1, 60))
    text = P.joined(P.talkAt(game, r.guardian[1], r.guardian[2], r.key .. "'s guardian"))
    L.check(text:find("Meet it there", 1, true) and text:find(r.bird:sub(1, 1) .. r.bird:sub(2):lower(), 1, true),
      "%s: he names %s (%s)", r.key, r.bird, text:sub(1, 80))
    L.check(not has(r.item), "%s: no treasure yet", r.key)
    world.events:set(r.fought, true)
    L.say("stand-in: %s fought (event %d)", r.bird, r.fought)
    text = P.joined(P.talkAt(game, r.guardian[1], r.guardian[2], r.key .. "'s guardian"))
    L.check(has(r.item), "%s: the %s in the bag (%s)", r.key, r.item, text:sub(1, 120))
    L.check(text:find("Melody", 1, true), "%s: he sends you to Melody", r.key)
    text = P.joined(P.talkAt(game, r.guardian[1], r.guardian[2], r.key .. "'s guardian"))
    L.check(tonumber(save.inventory[r.item]) == 1, "%s: once (%s)", r.key, tostring(save.inventory[r.item]))
    text = readShrine(r)
    L.check(text:find("stand open", 1, true), "%s: the shrine stands open (%s)", r.key, text:sub(1, 60))
    if r.key == "lightning" then
      local Pipelines = require("src.render.Pipelines")
      world:warpToMapId(r.map, 6, 4, "up")
      P.settle(game)
      L.U.wait(10)
      Pipelines.setLevel("voxel", 0)
      L.U.wait(10)
      L.U.shot(game, L.out .. "/roof-2d.png")
      local Voxel = module("compat.Voxel", "state")
      if Voxel and Voxel.state and Voxel.state.api then
        Pipelines.setLevel("voxel", 1)
        L.U.wait(60)
        L.U.shot(game, L.out .. "/roof-3d.png")
        Pipelines.setLevel("voxel", 0)
      end
    end
  end

  -- 2. Melody.
  local M = D.melody
  local held = {}
  for _, r in ipairs(D.roofs) do held[r.item] = save.inventory[r.item]; save.inventory[r.item] = nil end
  world:warpToMapId(M.map, 7, 13, "up")
  P.settle(game)
  L.U.wait(20)
  local text = P.joined(P.talkAt(game, M.at[1], M.at[2], "Melody"))
  L.check(text:find("beast of the", 1, true) and text:find("You have 0 of", 1, true), "no treasure: the legend (%s)",
    text:sub(1, 80))
  L.U.shot(game, L.out .. "/melody-2d.png")
  for id, n in pairs(held) do save.inventory[id] = n end
  save.gleamingDaily = save.gleamingDaily or {}
  save.gleamingDaily[OT.DAILY] = nil
  heal()
  local enemy
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.wild and b.enemy and b.enemy.species == "LUGIA" then enemy = b.enemy end
    return b
  end
  text = P.joined(P.talkAt(game, M.at[1], M.at[2], "Melody"))
  P.settle(game)
  Battle.new = newBattle
  L.check(text:find("listen", 1, true), "the three: the song (%s)", text:sub(1, 80))
  L.check(enemy ~= nil and enemy.level == 75, "a wild Lugia at level 75 (%s)", tostring(enemy and enemy.level))
  L.check(OT.playedToday(save), "the song is spent for today")
  text = P.joined(P.talkAt(game, M.at[1], M.at[2], "Melody"))
  L.check(text:find("tomorrow", 1, true), "again today: tomorrow (%s)", text:sub(1, 60))

  local flag = Beasts.flagOf(Beasts.order, "LUGIA")
  L.check(flag ~= nil, "Lugia's caught flag")
  if flag then world:setEngineFlag(flag, true) end
  L.say("stand-in: Lugia caught")
  local bells, balls = tonumber(save.inventory.SHELL_BELL) or 0, tonumber(save.inventory.MASTER_BALL) or 0
  text = P.joined(P.talkAt(game, M.at[1], M.at[2], "Melody"))
  L.check((tonumber(save.inventory.SHELL_BELL) or 0) == bells + 1, "the Shell Bell (%s)", text:sub(1, 80))
  L.check((tonumber(save.inventory.MASTER_BALL) or 0) == balls + 1, "and a Master Ball")
  text = P.joined(P.talkAt(game, M.at[1], M.at[2], "Melody"))
  L.check((tonumber(save.inventory.SHELL_BELL) or 0) == bells + 1, "once (%s)", text:sub(1, 60))
  return L.pass("the three guardians, their treasures and Melody's song")
end
