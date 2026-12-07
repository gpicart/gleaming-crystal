-- Gym battles on a battlefield, in 3D (docs/dev/gym-battlefield-plan.md,
-- PR 1).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelfield.lua
--
-- With Gmarc's Gen 2 Voxel Mod installed and the 3D mode on: a gym
-- trainer's battle and Falkner's in Violet's gym, Brock's in Pewter's, and
-- one in each of Johto's and Kanto's other gyms (VOXEL_FIELD_ONLY=<label>
-- for one of those alone).  Each battle is started by talking to the trainer, and each
-- checks that the mod stages it on the gym's battlefield, shoots the
-- battle menu, wins, and checks that the player is still on the gym's cell
-- they talked from and that the trainer's lines after the battle run.  With
-- GYM FIELD: OFF a Pewter trainer's battle is staged on the gym's own map,
-- as before.  Without the mod it passes at once.  Shots: voxelfield-*.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "voxelfield")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- Violet's gym: Falkner and his trainers are hidden (EVENT 1688) until he
-- is back from Dark Cave, the guide who says he is away (1683) goes, and
-- the gym's scene 0 (the guide stops the player at the door) is over.
local FALKNER_AWAY, FALKNER_BACK = 1688, 1683

return function(game)
  L.open("voxelfield")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local VoxelField = cartModule(game, "compat.VoxelField")
  L.check(VoxelField.state.people == false, "the trainers' draw is not installed (FOE and PLAYER off)")
  L.check(VoxelField.state.arena == true and VoxelField.state.loader == true,
    "the battlefield is installed (%s)", tostring(VoxelField.state.reason))
  for _, f in ipairs(VoxelField.Data.fields) do
    L.check(game.world.maps[f.id] ~= nil, "%s is a map", f.id)
  end
  local Options = cartModule(game, "Options")
  local save = game.save
  L.check(Options.get(save, "gymField") == true, "GYM FIELD is ON by default")

  local V = Voxel.state.exports.lib
  local BA = V.require("BattleArena")
  local GoldBattle = V.require("GoldBattle")
  -- The arena of each battle, as the mod's search answers it.
  local arenas = {}
  local find = BA.find
  BA.find = function(...)
    local a = find(...)
    arenas[#arenas + 1] = a or false
    return a
  end
  require("src.render.Pipelines").setLevel("voxel", 1)

  local data = game.data
  -- Stand-in: a party that wins every battle here (Kanto's leaders are
  -- strong this early with LEVEL SCALING), so the walk never blacks out.
  local function mon(species, moves)
    local m = Mon.new(data, species, 100)
    m.moves = {}
    for i, id in ipairs(moves) do m.moves[i] = { id = id, pp = 30, maxPp = 30 } end
    m.item = nil
    return m
  end
  -- Built fresh before every battle (full HP and PP), and the move picked
  -- against the foe in front (P.smartMoves): Misty's Lanturn and Blue's
  -- team beat the old three-mon party.
  local function freshParty()
    save.party = {
      mon("MEWTWO", { "PSYCHIC_M", "THUNDERBOLT", "ICE_BEAM", "FLAMETHROWER" }),
      mon("TYRANITAR", { "EARTHQUAKE", "CRUNCH", "ROCK_SLIDE" }),
      mon("FERALIGATR", { "SURF", "ICE_PUNCH" }),
      mon("TYPHLOSION", { "FLAMETHROWER" }),
      mon("MEGANIUM", { "GIGA_DRAIN" }),
    }
  end
  freshParty()
  P.smartMoves = true

  -- `moves`: the battle's own script walks the player afterwards (Morty's).
  local function battle(label, facing, want, moves)
    freshParty()
    local world = game.world
    world.player.facing = facing
    L.U.wait(4)
    local fromMap, fromX, fromY = world.map.id, world.player.cellX, world.player.cellY
    local before = #arenas
    local since = world.lastText or false
    L.U.tap(game, "a")
    local screen
    L.waitFor(label .. ": the battle", function()
      local top = P.inBattle(game)
      if top then screen = top return true end
      L.U.tap(game, "a")
      L.U.wait(4)
      return false
    end, 1500)
    -- The trainer's pic, slid in and before their first Pokemon is sent
    -- out (Clair's white shines, PIC_TINT).
    L.waitFor(label .. ": the trainer slid in", function()
      return (screen.introSlide or 0) <= 0
    end, 600)
    -- The pic stands on the field about 90 frames after the screen's slide
    -- (measured on Clair's, 2026-11-27), under "... wants to battle!".
    L.U.wait(100)
    L.U.shot(game, L.out .. "/voxelfield-" .. label .. "-intro.png")
    L.waitFor(label .. ": the battle menu", function()
      if screen.phase == "menu" then return true end
      L.U.tap(game, "a")
      return false
    end, 3000)
    L.U.wait(30)
    local arena = arenas[before + 1]
    local on = arena and arena.map and arena.map.id
    L.check(on == want, "%s: staged on %s (%s)", label, want, tostring(on))
    L.check(GoldBattle.active() == screen, "%s: the mod draws the battle in 3D", label)
    L.U.shot(game, L.out .. "/voxelfield-" .. label .. ".png")
    -- Nobody stands on the field (gpicart's choice after the v2 plan's
    -- PR 2): the trainers' draw is not installed, so it never drew.
    L.check(not VoxelField.People.state.frames, "%s: nobody on the field", label)
    P.fight(game, label)
    local pages = P.through(game, label, since)
    world = game.world
    L.check(world.map.id == fromMap and (moves or world.player.cellX == fromX and world.player.cellY == fromY),
      "%s: the player is where they were (%s %d,%d; was %s %d,%d)", label, world.map.id,
      world.player.cellX, world.player.cellY, fromMap, fromX, fromY)
    local entry = P.log[#P.log]
    L.check(entry and entry.outcome == "win", "%s: won (%s)", label, tostring(entry and entry.outcome))
    return pages
  end

  local only = os.getenv("VOXEL_FIELD_ONLY")
  -- 1. Violet's gym: a bird keeper, then Falkner.
  if not only then
    game.world.events:set(FALKNER_AWAY, false)
    game.world.events:set(FALKNER_BACK, true)
    game.world.mapScenes.VIOLET_GYM = 1
    game.world:warpToMapId("VIOLET_GYM", 2, 11, "up")
    P.settle(game)
    L.check(game.world:npcAt(2, 10) ~= nil, "a bird keeper at (2,10)")
    battle("trainer", "up", "CART_GYM_FIELD_VIOLET")
    -- Talked to again: his line after the battle.
    local again = P.talkAt(game, 2, 10, "the bird keeper again")
    L.check(#again > 0, "the bird keeper's line after the battle: %s", P.joined(again):sub(1, 80))

    game.world:warpToMapId("VIOLET_GYM", 5, 2, "up")
    P.settle(game)
    local falkner = battle("falkner", "up", "CART_GYM_FIELD_VIOLET")
    L.check(P.joined(falkner):upper():find("ZEPHYR", 1, true) ~= nil,
      "Falkner's lines after the battle (the Zephyr Badge): %s", P.joined(falkner):sub(1, 120))

    -- 2. GYM FIELD OFF: a Pewter trainer fights on the gym's own floor.
    Options.set(save, "gymField", false)
    game.world:warpToMapId("PEWTER_GYM", 2, 8, "up")
    P.settle(game)
    battle("off", "up", "PEWTER_GYM")
    Options.set(save, "gymField", true)

    -- 3. ON again, Brock: the next battle is on the battlefield.
    game.world:warpToMapId("PEWTER_GYM", 5, 2, "up")
    P.settle(game)
    local brock = battle("brock", "up", "CART_GYM_FIELD_PEWTER")
    L.check(#brock > 0, "Brock's lines after the battle: %s", P.joined(brock):sub(1, 120))
  end

  -- 4. The v2 plan, PR 2: one battle in each of Johto's other gyms, on
  -- its own field (a trainer, or the leader where the trainers stand by
  -- Morty's dark gaps, and Jasmine).  Olivine's people are there once she is back
  -- from the lighthouse (EVENT 1700 cleared).
  game.world.events:set(1700, false)
  -- Morty is back from the Burned Tower (EVENT 2141: the elder at the door
  -- who sends the player away is gone).
  game.world.events:set(2141, true)
  -- Each spot is beside the trainer, out of their sight, so the battle
  -- starts when the player talks (the leaders spot nobody).
  local JOHTO = {
    { "azalea", "AZALEA_GYM", 9, 8, "left" }, { "goldenrod", "GOLDENROD_GYM", 1, 2, "left" },
    { "cianwood", "CIANWOOD_GYM", 5, 6, "up" }, { "olivine", "OLIVINE_GYM", 5, 4, "up", true },
    { "mahogany", "MAHOGANY_GYM", 5, 6, "left" }, { "blackthorn", "BLACKTHORN_GYM_1F", 7, 6, "left" },
    { "blackthorn2f", "BLACKTHORN_GYM_2F", 5, 11, "left" },
    { "clair", "BLACKTHORN_GYM_1F", 5, 4, "up", true },
    -- Last: after Morty's battle the gym's elder still has the floor.
    { "ecruteak", "ECRUTEAK_GYM", 5, 2, "up", true },
  }
  -- 5. PR 3: Kanto's leaders, each on their gym's field (Brock's is 3.).
  -- Misty is home from Cerulean Cape (EVENT 2021) and Blue in his gym once
  -- the Cinnabar talk is done (EVENT 2036), both flags cleared.  Each spot
  -- is the cell in front of the leader.
  game.world.events:set(2021, false)
  game.world.events:set(2036, false)
  local KANTO = {
    { "misty", "CERULEAN_GYM", 5, 4, "up", true }, { "surge", "VERMILION_GYM", 5, 3, "up", true },
    { "erika", "CELADON_GYM", 5, 4, "up", true }, { "janine", "FUCHSIA_GYM", 5, 6, "down", true },
    { "sabrina", "SAFFRON_GYM", 9, 9, "up", true }, { "blaine", "SEAFOAM_GYM", 12, 12, "up", true },
    { "blue", "VIRIDIAN_GYM", 7, 3, "up", true },
  }
  -- The Orange Islands' leaders, from below (none of their trainers sees
  -- that cell).  Cissy fights with the other three badges, won just before
  -- (or set, when she runs alone).
  local ORANGE = {
    { "rudy", "SHAMOUTI_GYM", 6, 4, "up" }, { "luana", "VALENCIA_GYM", 5, 2, "up" },
    { "danny", "FIRE_ISLAND_ROOF", 6, 2, "up" }, { "cissy", "LIGHTNING_ISLAND_ROOF", 6, 2, "up" },
    -- Drake's stadium (playtest 2026-12-07): his Skier, from beside her.
    { "frida", "ICE_ISLAND_ROOF", 7, 7, "up" },
  }
  -- Kanto and Orange first: Morty's (last of Johto's) leaves the elder
  -- talking.
  local ALL = {}
  for _, g in ipairs(KANTO) do ALL[#ALL + 1] = g end
  for _, g in ipairs(ORANGE) do ALL[#ALL + 1] = g end
  for _, g in ipairs(JOHTO) do ALL[#ALL + 1] = g end
  for _, g in ipairs(ALL) do
    if not only or only == g[1] then
      if g[1] == "cissy" then
        local badges = cartModule(game, "OrangeGyms").badges(save)
        badges.rudy, badges.luana, badges.danny = true, true, true
      end
      local field
      for _, entry in ipairs(VoxelField.GYMS) do
        if entry.id == g[2] then field = entry.field end
      end
      game.world:warpToMapId(g[2], g[3], g[4], g[5])
      P.settle(game)
      battle(g[1], g[5], field, g[6])
    end
  end

  -- 6. VOXEL_FIELD_ONLY=will or bruno: that Elite on their room's field,
  -- for their pic's gaps (PIC_GAPS "trainers/will", "trainers/bruno",
  -- playtest 2026-11-30).  Scene 1: the door has already shut behind the
  -- player.
  local ELITE = { will = "WILLS_ROOM", bruno = "BRUNOS_ROOM" }
  if only and ELITE[only] then
    local room = ELITE[only]
    game.world.mapScenes[room] = 1
    game.world:warpToMapId(room, 5, 8, "up")
    P.settle(game)
    battle(only, "up", "CART_GYM_FIELD_" .. only:upper(), true)
  end

  -- 7. Trial Isle (docs/dev/trial-isle-entrance-plan.md, decision 4): a
  -- floor's trainer behind the hallway's door, on the tower's own field.
  -- VOXEL_FIELD_ONLY=trial for it alone.
  if not only or only == "trial" then
    local Rogue = cartModule(game, "Rogue")
    local R = Rogue.R
    R.start(save, true, 1234)
    local s = R.state(save)
    s.doors = { "trainer", "trainer", "trainer" }
    L.say("stand-in: a Trial Isle run on floor 1, three trainers' doors")
    game.world:warpToMapId(Rogue.HALL, 5, 1, "up")
    P.settle(game)
    P.input = function() if game.world.choicebox then return "a" end end
    battle("trial", "up", "CART_GYM_FIELD_TRIAL", true)
    P.input = nil
    L.check(R.state(save).floor == 2, "trial: floor 1 cleared (%s)", tostring(R.state(save).floor))
  end

  L.check(#P.standIns == 0, "no stand-in")
  BA.find = find
  L.pass("gym battles on their battlefields in 3D: Violet's trainer and Falkner, Johto's, Kanto's and "
    .. "the Orange Islands' gyms; Trial Isle's room; "
    .. "OFF on the gym's floor")
end
