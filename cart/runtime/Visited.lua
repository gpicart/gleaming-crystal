-- The maps the player has entered.
--
-- The engine keeps the visited fly points (the towns), not the routes.
-- The alpha, the wanderer and the map's completion marks all ask "has the
-- player been here", so the cart keeps `save.gleamingVisited`: a set of map
-- ids (the cache's names), written on `map.entered`.  A save made before
-- this phase starts with an empty set that fills as the player walks.
local Visited = {}

Visited.KEY = "gleamingVisited"

function Visited.set(save)
  if type(save) ~= "table" then return {} end
  local t = save[Visited.KEY]
  if type(t) ~= "table" then
    t = {}
    save[Visited.KEY] = t
  end
  return t
end

function Visited.note(save, mapId)
  if type(save) ~= "table" or type(mapId) ~= "string" then return false end
  local t = Visited.set(save)
  if t[mapId] then return false end
  t[mapId] = true
  return true
end

function Visited.has(save, mapId)
  local t = type(save) == "table" and save[Visited.KEY]
  return type(t) == "table" and t[mapId] == true
end

function Visited.apply(mod, Log)
  local function note()
    local game = mod.game
    local map = game and game.world and game.world.map
    if game and game.save and map then Visited.note(game.save, map.id) end
  end
  mod.events:on("map.entered", note)
  mod.events:on("game.ready", note)
  if Log then Log.say("visited: save.gleamingVisited, the maps the player has entered") end
  return true
end

return Visited
