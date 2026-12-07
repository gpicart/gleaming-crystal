-- Fly (gpicart's playtest, 2026-11-18): the flypoints' flags by name, only
-- visited flypoints offered, and the bird and leaves drawn in 3D
-- (cart/runtime/compat/VoxelFly.lua).  The real runs are
-- cart/tests/drivers/pokegear.lua and cart/tests/drivers/voxelfly.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PG = require("cart.runtime.ui.Pokegear")
local VoxelFly = dofile("cart/runtime/compat/VoxelFly.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- data/events/engine_flags.asm: one flag per spawn in spawn order, but
-- SPAWN_FAST_SHIP (30) has none, so Shamouti's flag is one behind.
do
  local order = {}
  for i = 1, 100 do order[i] = "ENGINE_X" .. i end
  local names = { "PLAYERS_HOUSE", "PALLET", "VIRIDIAN", "PEWTER", "MT_MOON", "CERULEAN", "CERULEAN_CAPE",
    "ROCK_TUNNEL", "VERMILION", "LAVENDER", "SAFFRON", "CELADON", "FUCHSIA", "CINNABAR", "INDIGO_PLATEAU",
    "NEW_BARK", "CHERRYGROVE", "VIOLET", "UNION_CAVE", "AZALEA", "CIANWOOD", "GOLDENROD", "OLIVINE",
    "ECRUTEAK", "SNOWTOP_MOUNTAIN", "MAHOGANY", "YELLOW_FOREST", "LAKE_OF_RAGE", "BLACKTHORN", "SILVER_CAVE",
    "SHAMOUTI", "VALENCIA", "NAVEL" }
  for i, name in ipairs(names) do order[57 + i] = "ENGINE_FLYPOINT_" .. name end
  local landmarks = {
    landmarks = { NEW_BARK_TOWN = { index = 1 }, SNOWTOP_MOUNTAIN = { index = 38 }, SILVER_CAVE = { index = 64 },
      INDIGO_PLATEAU = { index = 127 }, SHAMOUTI_ISLAND = { index = 130 }, NAVEL_ROCK = { index = 143 } },
    spawns = { SPAWN_INDIGO = { index = 14 }, SPAWN_NEW_BARK = { index = 15 }, SPAWN_SNOWTOP = { index = 24 },
      SPAWN_MT_SILVER = { index = 29 }, SPAWN_FAST_SHIP = { index = 30 }, SPAWN_SHAMOUTI = { index = 31 },
      SPAWN_NAVEL = { index = 33 } },
  }
  local ui = { flypoints = { { landmark = 1, spawn = 15 }, { landmark = 38, spawn = 24 }, { landmark = 64, spawn = 29 },
    { landmark = 127, spawn = 14 }, { landmark = 130, spawn = 31 }, { landmark = 143, spawn = 33 } } }
  local rows = PG.flypoints(ui, landmarks, order)
  eq(#rows, 6, "six rows")
  local by = {}
  for _, row in ipairs(rows) do by[row.spawn] = row end
  eq(by.SPAWN_NEW_BARK.name, "ENGINE_FLYPOINT_NEW_BARK", "New Bark's flag")
  eq(by.SPAWN_NEW_BARK.flag, 72, "as Polished numbers it")
  eq(by.SPAWN_SNOWTOP.name, "ENGINE_FLYPOINT_SNOWTOP_MOUNTAIN", "Snowtop's flag by its own name")
  eq(by.SPAWN_MT_SILVER.name, "ENGINE_FLYPOINT_SILVER_CAVE", "Mt. Silver's is SILVER_CAVE")
  eq(by.SPAWN_INDIGO.name, "ENGINE_FLYPOINT_INDIGO_PLATEAU", "Indigo's is INDIGO_PLATEAU")
  eq(by.SPAWN_SHAMOUTI.name, "ENGINE_FLYPOINT_SHAMOUTI", "Shamouti's own flag, not Valencia's")
  eq(by.SPAWN_SHAMOUTI.flag, 87, "one behind its spawn (no Fast Ship flag)")
  eq(by.SPAWN_NAVEL.name, "ENGINE_FLYPOINT_NAVEL", "Navel Rock's own flag")
  order[57 + 16] = "ENGINE_SOMETHING_ELSE"
  eq(#PG.flypoints(ui, landmarks, order), 5, "a flypoint with no flag of its name is left out")
end

-- Only a flypoint whose flag is set is visited.  The engine's own answer reads
-- Crystal's registry flag numbers (Crystal's Ecruteak, 72, is Polished's
-- New Bark), so for the cart's rows it is never asked.
do
  local FieldMoves = {
    hasVisitedSpawn = function(save, spawn)
      local crystal = { SPAWN_ECRUTEAK = 72, SPAWN_MAHOGANY = 73 }
      return crystal[spawn] ~= nil and save.engineFlags[crystal[spawn]] == true
    end,
    flyPoints = function() return {} end,
    partyMoveUser = function() return nil end,
    hasBadge = function() return false end,
    BADGE = { FLY = "STORM" },
  }
  local World = { flyPoints = function() return {} end }
  local order = {}
  for i = 1, 100 do order[i] = "ENGINE_X" .. i end
  order[73], order[74], order[81], order[83] = "ENGINE_FLYPOINT_NEW_BARK", "ENGINE_FLYPOINT_CHERRYGROVE",
    "ENGINE_FLYPOINT_ECRUTEAK", "ENGINE_FLYPOINT_MAHOGANY"
  local K = {
    ui = { flypoints = { { landmark = 1, spawn = 15 }, { landmark = 3, spawn = 16 }, { landmark = 31, spawn = 23 },
      { landmark = 54, spawn = 25 } } },
    landmarks = {
      landmarks = { NEW_BARK_TOWN = { index = 1 }, CHERRYGROVE_CITY = { index = 3 }, ECRUTEAK_CITY = { index = 31 },
        MAHOGANY_TOWN = { index = 54 } },
      spawns = { SPAWN_NEW_BARK = { index = 15 }, SPAWN_CHERRYGROVE = { index = 16 }, SPAWN_ECRUTEAK = { index = 23 },
        SPAWN_MAHOGANY = { index = 25 }, SPAWN_FAST_SHIP = { index = 30 } },
    },
    constants = { engineFlagOrder = order }, FieldMoves = FieldMoves, World = World,
    marks = { NEW_BARK_TOWN = 1, PALLET_TOWN = 68, SHAMOUTI_ISLAND = 130 }, state = {},
  }
  PG.applyFly(K)
  local save = { engineFlags = { [72] = true, [73] = true } }
  eq(FieldMoves.hasVisitedSpawn(save, "SPAWN_NEW_BARK"), true, "New Bark visited")
  eq(FieldMoves.hasVisitedSpawn(save, "SPAWN_CHERRYGROVE"), true, "Cherrygrove visited")
  eq(FieldMoves.hasVisitedSpawn(save, "SPAWN_ECRUTEAK"), false, "Ecruteak not, though Crystal's flag 72 is set")
  eq(FieldMoves.hasVisitedSpawn(save, "SPAWN_MAHOGANY"), false, "Mahogany not, though Crystal's flag 73 is set")
  eq(FieldMoves.hasVisitedSpawn({}, "SPAWN_NEW_BARK"), false, "no engine flags: nothing visited")
  local points = FieldMoves.flyPoints(save, K.landmarks, "johto")
  local spawns = {}
  for _, p in ipairs(points) do spawns[#spawns + 1] = p.spawn end
  eq(table.concat(spawns, ","), "SPAWN_NEW_BARK,SPAWN_CHERRYGROVE", "Fly offers only the visited two")
  eq(FieldMoves.hasVisitedSpawn({ engineFlags = {} }, "SPAWN_FAST_SHIP"), false,
    "a spawn the cart has no row for: the engine's answer")
end

-- 3D: the bird's start (its feet on the Game Boy screen) on the player's
-- projected cell.
do
  local seen
  local function ground(_, cx, cy) seen = cx .. "," .. cy return 16 end
  local wx, wz, h = VoxelFly.foot({ px = 32, py = 48 }, ground, {})
  eq(wx .. "," .. wz .. "," .. h, "40,56,16", "the player's cell centre at its ground height")
  eq(seen, "2,3", "the player's cell")
  local tx, ty, s = VoxelFly.transform(500, 300, 2, 10, 20)
  eq(tx + (10 + VoxelFly.ANCHOR_X) * s, 500, "the anchor lands on x")
  eq(ty + (20 + VoxelFly.ANCHOR_Y) * s, 300, "the anchor lands on y")

  local calls = {}
  local G = {
    push = function() calls[#calls + 1] = "push" end,
    pop = function() calls[#calls + 1] = "pop" end,
    translate = function(x, y) calls[#calls + 1] = ("t%g,%g"):format(x, y) end,
    scale = function(x) calls[#calls + 1] = ("s%g"):format(x) end,
    setColor = function() end,
  }
  _G.love = { graphics = G }
  local Gen2 = { worldCtx = function() return { drawFx = function() calls[#calls + 1] = "emote" end } end }
  local V = { require = function(name)
    if name == "Gen2" then return Gen2 end
    if name == "VoxelScene" then return { groundAt = function() return 0 end } end
    error(name)
  end }
  eq(VoxelFly.install(V), true, "installs on Gen2.worldCtx")
  eq(VoxelFly.install(V), true, "once")
  local world = { map = {}, player = { px = 0, py = 0 } }
  world.gbScreenOrigin = function() return 0, 0 end
  world.drawFlyAnim = function(_, size, billboard)
    calls[#calls + 1] = ("fly%g%s"):format(size, billboard and "b" or "")
  end
  local ctx = Gen2.worldCtx(world)
  ctx.drawFx(function() return 100, 50, 2 end, 3)
  eq(table.concat(calls, " "), "emote", "no flight: the mod's effects only")
  calls = {}
  world.flyAnim = { t = 0 }
  ctx.drawFx(function(x, z) return x * 10, z * 10, 1 end, 2)
  -- foot (8, 8) -> (80, 80); size 2; anchor (72, 76) -> translate (80 - 144, 80 - 152)
  eq(table.concat(calls, " "), "emote push t-64,-72 s2 fly1 pop", "then the engine's flight, moved onto the player")
  calls = {}
  ctx.drawFx(function() return nil end, 2)
  eq(table.concat(calls, " "), "emote", "off screen: nothing")
end

-- Kanto's whole map after the Hall of Fame (gpicart, 2026-12-02): the
-- engine's record (save.hallOfFame) says so; save.flags.HALL_OF_FAME is
-- never written by the game, so Fly to a visited Kanto city was off.
do
  eq(PG.hofEntered({}), false, "a new save: no Hall of Fame")
  eq(PG.hofEntered(nil), false, "no save: no Hall of Fame")
  eq(PG.hofEntered({ hallOfFame = { count = 1, entered = true, teams = {} } }), true, "entered once: the Hall of Fame")
  eq(PG.hofEntered({ flags = { HALL_OF_FAME = true } }), true, "the old flag still counts")
  local marks = { ROUTE_27 = 60, ROUTE_28 = 80, PALLET_TOWN = 50 }
  local last, first = PG.limits("kanto", marks, PG.hofEntered({ hallOfFame = { count = 1, entered = true, teams = {} } }))
  eq(first, 50, "after the League Kanto's map starts at Pallet Town")
  eq(last, 80, "and ends at Route 28")
end

print(("polished_cart_fly_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
