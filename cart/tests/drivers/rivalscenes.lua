-- Cap and Laser's scenes on the road (cart/runtime/rivals/Scenes.lua):
-- Azalea's, Ecruteak's west gate and Saffron's, played on their maps.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rivalscenes.lua
--
-- Each is checked in its window of the story: the two are there, the
-- player's step starts the scene, the lines are read to the end, both walk
-- off and it is seen once.  Saffron is entered every way there is: the
-- four gates, the station, the doors beside them and out of the blue
-- (Fly), since the two walk in to the player from off screen.
--
-- Stand-ins, all logged: the story's events and the rivals' battles won,
-- the warps to each way in.  Lavender's scene is finale.lua's.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rivalscenes")

-- { label, the cell warped to, facing, the cell walked to }.
local SAFFRON = {
  { "south-gate", { 17, 34 }, "up", { 17, 32 } },
  { "east-gate", { 38, 19 }, "left", { 36, 19 } },
  { "west-gate", { 1, 18 }, "right", { 3, 18 } },
  { "north-gate", { 18, 2 }, "down", { 18, 4 } },
  { "station", { 6, 4 }, "down", { 6, 6 } },
  { "fly", { 9, 30 }, "down", { 10, 30 } },
  { "silph", { 19, 22 }, "down", { 19, 23 } },
  { "pokecenter-corner", { 37, 31 }, "up", { 37, 30 } },
}

local function rivalsModule()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Rivals") == "runtime.Rivals"
        and type(value) == "table" and value.byKey then
      return value
    end
  end
end

-- How many of the scene's two are on the map.
local function present(game, Rivals, scene)
  local n = 0
  for _, actor in ipairs(scene.actors) do
    local obj = (Rivals.state.objects or {})[Rivals.sceneObjectId(scene, actor.who)]
    local npc = obj and game.world:objectEntity(obj + 1)
    if npc and not npc.hidden then n = n + 1 end
  end
  return n
end

-- Warps in, walks to `goal` and reads the scene to its end.
local function play(game, Rivals, scene, way)
  local label, at, facing, goal = way[1], way[2], way[3], way[4]
  game.world:warpToMapId(scene.map, at[1], at[2], facing)
  P.settle(game)
  L.check(present(game, Rivals, scene) == 2, "%s, %s: the two are there", scene.key, label)
  local shot
  P.input = function(top)
    if shot or not (top and (top.lines or top.pages or top.text)) then return end
    shot = true
    P.shot(game, scene.key .. "-" .. label)
  end
  local m = P.mark()
  P.walkTo(game, goal[1], goal[2])
  P.through(game, label)
  P.settle(game)
  P.input = nil
  local said, from = P.joined(P.since(m)):gsub("[\n\v\f]", " "), 1
  for i, line in ipairs(Rivals.sceneLines(scene)) do
    local first = line[2]:gsub("{PLAYER}.*", ""):match("^[^\n\v\f]*")
    local found = said:find(first, from, true)
    L.check(found, "%s, %s: line %d (%s)", scene.key, label, i, first)
    from = found or from
  end
  L.check(Rivals.sceneSeen(game.save, scene), "%s, %s: seen", scene.key, label)
  L.check(present(game, Rivals, scene) == 0, "%s, %s: both walked off", scene.key, label)
  L.check(game.world.map.id == scene.map, "%s, %s: still on the map", scene.key, label)
end

local function roadScenes(game, Rivals)
  local events = game.world.events
  events:set(740, true)
  L.say("stand-in: Falkner beaten")
  play(game, Rivals, Rivals.sceneByKey("azalea"), { "road", { 31, 13 }, "up", { 31, 11 } })
  events:set(743, true)
  L.say("stand-in: Morty beaten")
  local gate = Rivals.sceneByKey("ecruteak")
  play(game, Rivals, gate, { "east-door", { 9, 4 }, "left", { 7, 4 } })
  game.save.gleamingRivals.scenes = {}
  play(game, Rivals, gate, { "west-door", { 0, 5 }, "right", { 2, 5 } })
end

local function saffron(game, Rivals)
  local scene = Rivals.sceneByKey("saffron")
  for _, key in ipairs({ "cap", "laser" }) do
    local rival = Rivals.byKey(key)
    Rivals.setWon(game.save, rival, #rival.battles)
  end
  L.say("stand-in: Cap's and Laser's last battles won")
  for _, way in ipairs(SAFFRON) do
    game.save.gleamingRivals.scenes = {}
    play(game, Rivals, scene, way)
  end
  game.world:warpToMapId(scene.map, 9, 30, "down"); P.settle(game)
  L.check(present(game, Rivals, scene) == 0, "saffron: not there a second time")
end

return function(game)
  L.open("rivalscenes")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local Rivals = rivalsModule()
  L.check(Rivals, "Rivals")
  Rivals.state.off = false
  game.save.gleamingRivals = {}
  roadScenes(game, Rivals)
  saffron(game, Rivals)
  L.pass("Cap and Laser's scenes in Azalea, Ecruteak and Saffron")
end
