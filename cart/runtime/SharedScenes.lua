-- Maps that share one scene byte (Polished 3.3.0's data/maps/scenes.asm).
--
-- Route 23 is two maps with one count of the badges checked,
-- wRoute23SceneID: the south's five guards leave it at 5 and the north's
-- three go on from there.  The engine keeps a scene for each map
-- (World.mapScenes), so the north's stayed at 0 and its guards, who stand
-- at 5, 6 and 7, let everybody by.
--
-- The scene of the maps below is kept under the first one's name.  The
-- other shared bytes of 3.3.0 need nothing: each of those maps reads only
-- the scene that a script gave to that map by name (the cable car, the
-- ferry's gates, Route 24's bridge), or never has one but 0.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SharedScenes = {}

-- [map] = the map whose scene it uses.
SharedScenes.OWNER = { ROUTE_23_NORTH = "ROUTE_23_SOUTH" }

local SHARED = {
  __index = function(scenes, mapId)
    local owner = SharedScenes.OWNER[mapId]
    return owner and rawget(scenes, owner)
  end,
  __newindex = function(scenes, mapId, scene)
    rawset(scenes, SharedScenes.OWNER[mapId] or mapId, scene)
  end,
}

-- One scene for the maps of each group: the furthest of the two in a save
-- that kept both.
function SharedScenes.share(scenes)
  for mapId, owner in pairs(SharedScenes.OWNER) do
    local own = rawget(scenes, mapId)
    if own then
      rawset(scenes, owner, math.max(own, rawget(scenes, owner) or 0))
      rawset(scenes, mapId, nil)
    end
  end
  return setmetatable(scenes, SHARED)
end

function SharedScenes.install(World)
  local load = Patch.original(World, "loadPlayerData")
  Patch.wrap(World, "loadPlayerData", function(self, ...)
    local result = load(self, ...)
    SharedScenes.share(self.mapScenes)
    return result
  end)
end

return SharedScenes
