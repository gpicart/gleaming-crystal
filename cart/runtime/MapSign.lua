-- Which maps show their name on entry, by Polished's rules.
--
-- engine/events/map_name_sign.asm, InitMapNameSign: no sign in a gate or on
-- the excluded maps (the two National Park gates, the Olivine and Vermilion
-- ports), none within the same landmark, none on leaving a SPECIAL_MAP, and
-- none on the landmarks of .CheckSpecialMap.  The engine's MapNameSign keeps
-- Crystal's list under Crystal's names (LANDMARK_SPECIAL and kin), which no
-- Polished landmark matches, so every SPECIAL_MAP map (a grotto, a house)
-- showed a "?" sign.  The cart answers the question after the engine's
-- init and takes the sign back when Polished would show none.
--
-- Not here: the sign's look (Polished slides a banner, the engine draws
-- Crystal's board), Lucky Island's and Vermilion City's own conditions
-- (Kanto, a later phase).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MapSign = {}

-- .CheckSpecialMap, and -1 (an excluded map or a gate).
MapSign.NO_SIGN = {
  SPECIAL_MAP = true, RADIO_TOWER = true, LAV_RADIO_TOWER = true, UNDERGROUND_PATH = true,
  POWER_PLANT = true, SOUL_HOUSE = true, CINNABAR_LAB = true,
}
-- .CheckExcludedMap.
MapSign.EXCLUDED = {
  ROUTE_35_NATIONAL_PARK_GATE = true, ROUTE_36_NATIONAL_PARK_GATE = true,
  OLIVINE_PORT = true, VERMILION_PORT = true,
}

-- The landmark InitMapNameSign keeps in wCurLandmark: false for -1.
function MapSign.landmark(mapId, environment, landmark)
  if MapSign.EXCLUDED[mapId] or environment == "GATE" then return false end
  return landmark or false
end

-- Whether a sign shows, moving from `prev` to `cur` (landmark names, false
-- for -1, nil for none yet).
function MapSign.shows(cur, prev)
  if cur == prev or prev == "SPECIAL_MAP" then return false end
  if cur == false or cur == nil or MapSign.NO_SIGN[cur] then return false end
  return true
end

function MapSign.apply(Log)
  local MapNameSign = require("src.world.gen2.MapNameSign")
  local init = Patch.original(MapNameSign, "init")
  Patch.wrap(MapNameSign, "init", function(world, via, ...)
    local st = MapNameSign.state(world)
    local prev = st and st.prev
    local results = { init(world, via, ...) }
    local def = world and world.map and world.map.def
    if def and world.mapSign then
      local cur = MapSign.landmark(world.map.id, def.environment, world:currentLandmarkId())
      if not MapSign.shows(cur, prev) then world.mapSign = nil end
    end
    return unpack(results)
  end)
  if Log then Log.say("map signs: Polished's rules (no sign on a SPECIAL_MAP)") end
end

return MapSign
