-- Phase 14, PR 3: Lawrence, Lugia and Valencia (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/lawrence.lua
--
-- 1. The Shrine Ruins: Lawrence's battle to his own song, the Silver Wing,
--    his goodbye and EVENT_BEAT_LAWRENCE.
-- 2. Shamouti's Pokemon Center: Ivy gives Bulbasaur at L10 with a Sitrus
--    Berry.
-- 3. The Shamouti gate's second crossing, to Valencia Port; Route 49,
--    Valencia Island, Ivy's lab (the Nidorino healed with three Liechi
--    Berries, the Moon Stone, Ivy's battle), Ivy's house, the Valencia
--    house; and the ferry back.
-- 4. The Whirl Islands' chamber: Lugia with the Silver Wing.
-- 5. The Tin Tower: the Rainbow Wing from the sage, up to the roof and
--    Ho-Oh.
--
-- Stand-ins, all logged: the party, the League beaten, the badges, the
-- flights, a repel, Lawrence's last bird (phase 13), Suicune fought (phase 9), the
-- Liechi Berries, the warp to the Whirl Islands' lower floor.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "lawrence")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  BEAT_ELITE_FOUR = 73, LISTENED_TO_IVY_INTRO = 384, GOT_MOON_STONE_FROM_IVY = 390,
  FOUGHT_HO_OH = 671, FOUGHT_LUGIA = 672, FOUGHT_SUICUNE = 717, GOT_RAINBOW_WING = 718,
  GOT_BULBASAUR_FROM_IVY = 734, GOT_A_POKEMON_FROM_IVY = 737,
  BEAT_PROF_IVY = 1456, BEAT_LAWRENCE = 1491, LAWRENCE_SHAMOUTI_SHRINE_RUINS = 2057,
}

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("lawrence")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function set(name, on) game.world.events:set(EV[name], on ~= false) end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function at(id) return game.world.map.id == id end
  local Items = runtimeModule("Items")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local yes = function() if game.world.choicebox then return "a" end end
  P.input = yes
  local S = K.sea(game, W, P)
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return S.goTo(to)
  end
  local function leave(dir, to, opts) return K.leave(game, W, P, dir, to, opts) end
  -- Picks row `n` (1-based) of the next script menu.
  local function menuRow(n)
    local keys
    P.input = function(top)
      if top and getmetatable(top) == ScriptMenu then
        keys = keys or {}
        if #keys == 0 and not keys.done then
          for _ = 2, n do keys[#keys + 1] = "down" end
          keys[#keys + 1] = "a"
          keys.done = true
        end
        return table.remove(keys, 1)
      end
      if game.world.choicebox then return "a" end
    end
  end

  K.party(game)
  -- Lawrence's L66-70 legendaries and pseudo-legendaries beat three mons
  -- that use one move all battle long: five, and each turn's move picked
  -- against the foe in front (P.smartMoves).
  table.insert(save.party, K.mon(game.data, "JYNX", 100, { "ICE_BEAM", "PSYCHIC_M", "LOVELY_KISS", "BODY_SLAM" }))
  table.insert(save.party, K.mon(game.data, "MACHAMP", 100, { "CROSS_CHOP", "EARTHQUAKE", "ROCK_SLIDE", "ICE_PUNCH" }))
  P.smartMoves = true
  L.say("stand-in: a Jynx and a Machamp L100 as well, each turn's move picked")
  K.afterHallOfFame(game)
  K.badges(save, K.KANTO)
  save.player.money = 50000
  save.repelSteps = 99999
  L.say("stand-in: 50000 money, a repel")

  local songs = {}
  local World = require("src.world.gen2.World")
  local playBattleMusic = World.playBattleMusic
  World.playBattleMusic = function(self, opts)
    local song = playBattleMusic(self, opts)
    local who = opts and (opts.trainer and opts.trainer.classId or opts.wild and opts.wild.species) or "?"
    songs[who] = song
    return song
  end
  local m
  do
  -- 1. Lawrence at the Shrine Ruins.
  set("LAWRENCE_SHAMOUTI_SHRINE_RUINS", false)
  L.say("stand-in: Lawrence's last bird fought (phase 13): he waits at the Shrine Ruins")
  L.say("stand-in: flown to Shamouti Island")
  game.world:warpToMapId("SHAMOUTI_ISLAND", 21, 14, "down"); P.settle(game)
  leave("up", "ROCKY_BEACH")
  goTo("NOISY_FOREST")
  P.talkAt(game, 24, 31, "the Pikablu") -- in the way to the ruins
  P.settle(game)
  goTo("SHAMOUTI_SHRINE_RUINS")
  L.check(at("SHAMOUTI_SHRINE_RUINS"), "the Shrine Ruins (%s)", game.world.map.id)
  local lawrence = P.npcAt(game.world, 8, 11)
  L.check(lawrence ~= nil, "Lawrence stands in the ruins")
  P.shot(game, "ruins")
  m = P.mark()
  P.talkAt(game, lawrence and lawrence.cellX or 8, lawrence and lawrence.cellY or 11, "Lawrence")
  P.settle(game)
  L.say("Lawrence: %s", short(text(m), 600))
  L.check(songs.LAWRENCE == "Music_ZinniaBattleORAS", "Lawrence's song (%s)", tostring(songs.LAWRENCE))
  L.check(P.has(game, itemId("SILVER_WING")), "the Silver Wing")
  L.check(ev("BEAT_LAWRENCE"), "EVENT_BEAT_LAWRENCE")
  L.check(not P.npcAt(game.world, 8, 11) and not P.npcAt(game.world, lawrence and lawrence.cellX or 8,
    lawrence and lawrence.cellY or 11), "Lawrence is gone")
  P.shot(game, "lawrence-gone")
  goTo("NOISY_FOREST"); goTo("ROCKY_BEACH")
  leave("down", "SHAMOUTI_ISLAND")

  -- 2. Ivy's starter.
  goTo("SHAMOUTI_POKECENTER_1F")
  L.check(P.npcAt(game.world, 6, 3) ~= nil, "Ivy in Shamouti's Center")
  local count = #save.party
  menuRow(1)
  m = P.mark()
  P.talkAt(game, 6, 3, "Ivy")
  P.settle(game)
  P.input = yes
  L.say("Ivy: %s", short(text(m), 600))
  local new = save.party[count + 1]
  L.check(new and new.species == "BULBASAUR", "Ivy gives Bulbasaur (%s)", tostring(new and new.species))
  L.check(new and new.level == 10, "at L10 (%s)", tostring(new and new.level))
  L.check(new and new.item == itemId("SITRUS_BERRY"), "holding a Sitrus Berry (%s)", tostring(new and new.item))
  L.check(ev("GOT_A_POKEMON_FROM_IVY") and ev("GOT_BULBASAUR_FROM_IVY"), "EVENT_GOT_A_POKEMON_FROM_IVY and _BULBASAUR_")
  L.check(not P.npcAt(game.world, 6, 3) and not P.npcAt(game.world, 5, 3), "Ivy left the Center")
  while #save.party > count do table.remove(save.party) end
  goTo("SHAMOUTI_ISLAND")

  -- 3. To Valencia.
  -- The beach's west strip is fenced off from the gate by buoys: by sea
  -- from the island's south-east instead.
  K.leave(game, W, P, "right", "BEAUTIFUL_BEACH", { sea = true, last = true })
  goTo("SEAGALLOP_FERRY_SHAMOUTI_GATE")
  menuRow(2)
  m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  P.input = yes
  L.say("to Valencia: %s", short(text(m), 300))
  L.check(at("VALENCIA_PORT"), "sailed to Valencia Port (%s)", game.world.map.id)
  P.shot(game, "valencia-port")
  goTo("ROUTE_49")
  L.check(at("ROUTE_49"), "Route 49 (%s)", game.world.map.id)
  P.shot(game, "route-49")
  leave("right", "VALENCIA_ISLAND")
  L.check(at("VALENCIA_ISLAND"), "Valencia Island (%s)", game.world.map.id)
  P.shot(game, "valencia-island")
  for _, id in ipairs({ "IVYS_HOUSE", "VALENCIA_HOUSE" }) do
    goTo(id)
    L.check(at(id), "into %s (%s)", id, game.world.map.id)
    goTo("VALENCIA_ISLAND")
  end
  goTo("IVYS_LAB")
  L.check(at("IVYS_LAB"), "Ivy's lab (%s)", game.world.map.id)
  save.inventory[itemId("LIECHI_BERRY")] = 3
  L.say("stand-in: three Liechi Berries")
  m = P.mark()
  P.talkAt(game, 5, 3, "the Nidorino")
  L.say("the Nidorino: %s", short(text(m), 200))
  -- Through the boss helper (phase 35, PR 1): Ivy wins on some rolls on
  -- Hard.  A try after a loss talks to her again.
  P.boss(game, "Ivy", {
    fight = function()
      m = P.mark()
      P.talkAt(game, 4, 3, "Ivy")
      P.settle(game)
      L.say("Ivy: %s", short(text(m), 800))
    end,
    won = function() return ev("BEAT_PROF_IVY") end,
  })
  L.check((save.inventory[itemId("LIECHI_BERRY")] or 0) == 0, "the three Liechi Berries given")
  L.check(ev("GOT_MOON_STONE_FROM_IVY") and P.has(game, itemId("MOON_STONE")), "the Moon Stone")
  L.check(songs.PROF_IVY ~= nil, "Ivy's battle (%s)", tostring(songs.PROF_IVY))
  L.check(ev("BEAT_PROF_IVY"), "EVENT_BEAT_PROF_IVY")
  P.shot(game, "ivys-lab")
  goTo("VALENCIA_ISLAND")
  leave("left", "ROUTE_49")
  goTo("VALENCIA_PORT")
  m = P.mark()
  P.talkAt(game, 11, 4, "Valencia's sailor")
  P.settle(game)
  L.say("from Valencia: %s", short(text(m), 300))
  L.check(at("SEAGALLOP_FERRY_SHAMOUTI_GATE") or at("SEAGALLOP_FERRY_VERMILION_GATE"),
    "sailed back from Valencia (%s)", game.world.map.id)

  -- 4. Lugia.
  L.say("stand-in: warped to the Whirl Islands' B2F ladder from the south-west island (13,31)")
  game.world:warpToMapId("WHIRL_ISLAND_B2F", 13, 31, "down"); P.settle(game)
  L.check(P.voyage(game, 7, 26), "over B2F's water to the chamber's mouth")
  W.step(game, "up", true)
  P.settle(game)
  L.check(at("WHIRL_ISLAND_LUGIA_CHAMBER"), "into the chamber (%s)", game.world.map.id)
  local lugia = P.npcAt(game.world, 9, 5)
  L.check(lugia ~= nil, "Lugia appears with the Silver Wing")
  P.shot(game, "lugia")
  m = P.mark()
  S.talk(9, 5, "Lugia")
  P.settle(game)
  L.say("Lugia: %s", short(text(m), 200))
  L.check(songs.LUGIA == "Music_LugiaBattleHGSS", "Lugia's song (%s)", tostring(songs.LUGIA))
  L.check(ev("FOUGHT_LUGIA"), "EVENT_FOUGHT_LUGIA")
  L.check(not P.npcAt(game.world, 9, 5), "Lugia is gone")

  end
  -- 5. Ho-Oh.
  -- The sages who give the Rainbow Wing stand only once the three beasts
  -- are caught (TinTower1FNPCsCallback: SpecialBeastsCheck).
  set("FOUGHT_SUICUNE")
  game.world.mapScenes.TIN_TOWER_1F = 1
  for _, b in ipairs({ "RAIKOU", "ENTEI", "SUICUNE" }) do
    game.world:setEngineFlag(game.world:engineFlagId("ENGINE_PLAYER_CAUGHT_" .. b), true)
  end
  L.say("stand-in: Suicune fought in the Tin Tower (phase 9), the three beasts caught; flown to Ecruteak")
  game.world:warpToMapId("TIN_TOWER_1F", 7, 14, "up"); P.settle(game)
  L.check(at("TIN_TOWER_1F"), "the Tin Tower (%s)", game.world.map.id)
  m = P.mark()
  P.talkAt(game, 7, 1, "the sage")
  P.settle(game)
  L.say("the sage: %s", short(text(m), 400))
  L.check(ev("GOT_RAINBOW_WING") and P.has(game, itemId("RAINBOW_WING")), "the Rainbow Wing")
  P.shot(game, "rainbow-wing")
  local within = {}
  for _, id in ipairs({ "TIN_TOWER_1F", "TIN_TOWER_2F", "TIN_TOWER_3F", "TIN_TOWER_4F", "TIN_TOWER_5F",
    "TIN_TOWER_6F", "TIN_TOWER_7F", "TIN_TOWER_8F", "TIN_TOWER_9F", "TIN_TOWER_10F", "TIN_TOWER_ROOF" }) do within[id] = true end
  S.climb("TIN_TOWER_ROOF", within)
  L.check(at("TIN_TOWER_ROOF"), "the Tin Tower's roof (%s)", game.world.map.id)
  local hooh = P.npcAt(game.world, 6, 2)
  L.check(hooh ~= nil, "Ho-Oh on the roof")
  P.shot(game, "ho-oh")
  if hooh then
    m = P.mark()
    P.talkFacing(game, 6, 3, "up", "Ho-Oh") -- it fills two cells by two
    P.settle(game)
    L.say("Ho-Oh: %s", short(text(m), 200))
  end
  L.check(songs.HO_OH == "Music_HoOhBattleHGSS", "Ho-Oh's song (%s)", tostring(songs.HO_OH))
  L.check(ev("FOUGHT_HO_OH"), "EVENT_FOUGHT_HO_OH")
  World.playBattleMusic = playBattleMusic
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == 0, "no stand-in on the way")
  L.pass("Lawrence and the Silver Wing, Ivy's starter, Valencia, Lugia and Ho-Oh")
end
