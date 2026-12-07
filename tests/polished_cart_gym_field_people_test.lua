-- The trainers on the gym battlefield in 3D (docs/dev/gym-battlefield-v2-plan.md,
-- PR 1; cart/runtime/compat/VoxelFieldPeople.lua): their places from the
-- arena, the facings, who the foe is, and the wraps of the mod's draw:
-- drawn after the first Pokemon card on a battlefield, never elsewhere,
-- nothing installed when the mod's functions are missing.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local People = dofile("cart/runtime/compat/VoxelFieldPeople.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The court faces north: foe at z 40, player at z 88 (cells 2 and 5).
local arena = { enemy = { 24, 40 }, player = { 24, 88 } }
local at = People.places(arena, 16, 0)
eq(at.foe[1] .. "," .. at.foe[2], "24,24", "the foe a cell behind their Pokemon")
eq(at.player[1] .. "," .. at.player[2], "24,104", "the player a cell behind theirs")
at = People.places(arena, 16, 1)
eq(at.player[1] .. "," .. at.player[2], "40,88", "beside, to the right of the line to the foe (east)")
at = People.places(arena, 16, -1)
eq(at.player[1] .. "," .. at.player[2], "8,88", "or to its left (west)")
local turned = { enemy = { 88, 40 }, player = { 40, 40 } }
at = People.places(turned, 16, 0)
eq(at.foe[1] .. "," .. at.player[1], "104,24", "a court turned east-west")
eq(People.places({ enemy = { 1, 1 }, player = { 1, 1 } }), nil, "no line, no places")
eq(People.places({}), nil, "no arena, no places")

local foeF, playerF = People.facings(arena)
eq(foeF .. "," .. playerF, "down,up", "the foe faces the player, the player faces the foe")
foeF, playerF = People.facings(turned)
eq(foeF .. "," .. playerF, "left,right", "east-west")

-- The foe: the person in the faced cell, else the nearest within two.
local npc = { cellX = 5, cellY = 1 }
local player = { cellX = 5, cellY = 2, facing = "up" }
local world = { player = player, entities = { player, npc },
  npcAt = function(_, x, y) return (x == 5 and y == 1) and npc or nil end }
eq(People.foeOf(world), npc, "the faced person")
player.facing = "down"
eq(People.foeOf(world), npc, "else the nearest")
npc.cellY = -5
eq(People.foeOf(world), nil, "nobody near")
eq(People.foeOf({}), nil, "no player")

-- The matrix: feet at the place, mirrored for a right-facing frame.
-- Gmarc's mod is only there after tools/voxel_mod.sh (not in CI).
local loadMat4 = loadfile(".upstream/mods/gmarcs_gen2_voxel_mod/lib/Mat4.lua")
local Mat4 = loadMat4 and loadMat4()
if type(Mat4) == "table" and Mat4.translate then
  local m = People.matrix(Mat4, 100, 5, 200, 0, false, 1)
  eq(m[4] .. "," .. m[8] .. "," .. m[12], "92,5,200", "the card's middle on x, its feet on y")
  local mm = People.matrix(Mat4, 100, 5, 200, 0, true, 1)
  eq(mm[1], -1, "mirrored")
else
  print("no voxel mod in .upstream/mods: the matrix checks skipped")
end

-- The wraps, over stand-ins of the mod's modules.
local draws = {}
local cardMesh = { "card" }
local Voxel3D = { eye = { 0, 0, 500 }, draw = function(mesh, tex) draws[#draws + 1] = { mesh, tex } end }
local Scene = { groundY = function() return 0 end }
Scene.render = function(_, _, textures)
  Voxel3D.draw(cardMesh, textures.enemy.canvas)
  Voxel3D.draw(cardMesh, textures.player.canvas)
  return "shot"
end
local sprite = { def = { id = "SPRITE_FALKNER" }, image = "falkner.png" }
local mods = {
  BattleScene = Scene, Voxel3D = Voxel3D, Mat4 = { mul = function() return {} end,
    translate = function() return {} end, rotateY = function() return {} end, scale = function() return {} end },
  SpriteBillboards = { pose = function() return { "spriteMesh" }, false end },
  BattleBillboard = { yawToward = function() return 0 end, PULL = 1.5 },
  Gen2 = { poseFor = function() return function() return sprite end end },
}
local V = { require = function(name) return mods[name] end }
eq(People.PLAYER, false, "the player is not drawn by default")
eq(People.FOE, false, "nor the foe")
People.PLAYER, People.FOE = true, true
eq(People.install(V, function(id) return id == "CART_GYM_FIELD" end), true, "installed")
eq(People.install(V, function() return true end), false, "once")

local fieldMap = { id = "CART_GYM_FIELD" }
local npc2 = { cellX = 5, cellY = 1 }
local pl = { cellX = 5, cellY = 2, facing = "up" }
local w = { map = { id = "VIOLET_GYM" }, player = pl, entities = { pl, npc2 },
  npcAt = function(_, x, y) return (x == 5 and y == 1) and npc2 or nil end }
local textures = { enemy = { canvas = "enemyPic" }, player = { canvas = "playerPic" } }
local battleArena = { map = fieldMap, enemy = { 24, 40 }, player = { 24, 88 } }
eq(Scene.render(w, battleArena, textures), "shot", "the mod's render answers as before")
local order = {}
for _, d in ipairs(draws) do order[#order + 1] = type(d[1]) == "table" and d[1][1] or "?" end
eq(table.concat(order, ","), "card,spriteMesh,spriteMesh,card", "the two trainers right after the first card")
eq(People.state.drawn.foe and People.state.drawn.player, true, "both drawn")
eq(People.state.frames, 1, "one frame")
People.PLAYER = false
draws = {}
Scene.render(w, battleArena, textures)
eq(#draws, 3, "PLAYER off: the foe alone")
eq(People.state.drawn.player, false, "the player not drawn")

draws = {}
battleArena.map = { id = "VIOLET_GYM" }
Scene.render(w, battleArena, textures)
eq(#draws, 2, "on the gym's own floor: only the Pokemon")
draws = {}
Voxel3D.draw(cardMesh, "enemyPic")
eq(#draws, 1, "a card drawn outside a battle frame: nobody added")

-- A failing draw is logged once and the battle goes on.
draws = {}
battleArena.map = fieldMap
mods.Gen2.poseFor = function() error("no pose") end
eq(Scene.render(w, battleArena, textures), "shot", "the battle frame still drawn")
eq(#draws, 2, "the Pokemon still drawn")
eq(People.state.error ~= nil, true, "the error noted")
mods.Gen2.poseFor = function() return function() return sprite end end

-- Nothing installed without the mod's draw.
local said = {}
local Log = { say = function(fmt, ...) said[#said + 1] = fmt:format(...) end }
eq(People.install({ require = function() error("not there") end }, function() return true end, Log), false,
  "not installed without the mod's modules")
eq(said[1] ~= nil and said[1]:find("nobody", 1, true) ~= nil, true, "said why")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
