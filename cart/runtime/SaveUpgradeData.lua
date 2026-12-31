-- What changed between Polished Crystal 3.2.3 and 3.3.0 in the parts a save
-- keeps by number or by map name (docs/dev/old-saves-plan.md).
--
-- The event ranges, the scenes and the flags given a value follow the rules
-- of Polished Crystal's Save Patcher (src/patching/PatchVersion10to11.cpp,
-- https://github.com/fellowship-of-the-roms/polished-save-patcher), under
-- this notice:
--
--   MIT License.  Copyright (c) 2026 vulcandth <vulcandth@gmail.com>
--
--   Permission is hereby granted, free of charge, to any person obtaining a
--   copy of this software and associated documentation files (the
--   "Software"), to deal in the Software without restriction, including
--   without limitation the rights to use, copy, modify, merge, publish,
--   distribute, sublicense, and/or sell copies of the Software, and to
--   permit persons to whom the Software is furnished to do so, subject to
--   the following conditions:
--
--   The above copyright notice and this permission notice shall be included
--   in all copies or substantial portions of the Software.
--
--   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
--   OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
--   MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
--   IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
--   CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
--   TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
--   SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
local Data = {}

-- Event flags whose meaning went away or that 3.3.0 gives out anew: first
-- and last, both cleared.  The mod's own flags start past them, at 4096.
Data.CLEARED_EVENTS = {
  { 606, 620 },    -- the Goldenrod Underground's switches and doors
  { 1729, 1730 },  -- Copycat 1 and 2
  { 1860, 1866 },  -- the fairy books
  { 2024, 2024 },  -- the Pokefan before the Underground Path
  { 2184, 2187 },  -- Gym Leader rematches 4 to 6, Copycat 3
  { 2217, 2218 },  -- Route 10's cut trees 3 and 4
  { 2239, 2239 },  -- Vermilion's cut tree
  { 2259, 2303 },  -- 3.3.0's new flags
}

-- Flags with the same number in both, unless the name says otherwise.
Data.EVENT = {
  OLD_EMERGENCY_SWITCH = 609, EMERGENCY_DOOR = 620,
  BEAT_CHUCK = 745, BOULDERS_IN_CIANWOOD_GYM = 2265,
  BETA_IN_NAVEL_ROCK = 2259, CINNABAR_LAB_BETA = 2261, FIREBREATHER_ASHES = 2270,
  BEAT_ELITE_FOUR = 73, ABRA_DOLL = 589, FOUGHT_HO_OH = 671, FOUGHT_SUICUNE = 717, GOT_RAINBOW_WING = 718,
  TOWER_EUSINE_HIDDEN = 2154, HOUSE_EUSINE_HIDDEN = 2156,
  EUSINE_LEFT = 2291, EUSINE_ENCOUNTER = 2292, EUSINE_FAREWELL = 2293,
}

-- Engine flags, by 3.3.0's number: the League's Fly point pushed the ones
-- from it on one place up.
Data.ENGINE = {
  FLY_INDIGO = 71, FLY_LEAGUE = 72,
  CAUGHT_HO_OH = 236, CAUGHT_RAIKOU = 238, CAUGHT_ENTEI = 239, CAUGHT_SUICUNE = 240,
}

-- 3.2.3's maps that 3.3.0 renamed, split or merged, and the ones that stand
-- in their place.  The first is the one a single name turns into.
Data.MAPS = {
  CELADON_DEPT_STORE_6F = { "CELADON_DEPT_STORE_ROOF" },
  FARAWAY_ISLAND = { "FARAWAY_ISLAND_SOUTH", "FARAWAY_ISLAND_NORTH" },
  ROUTE_13_EAST = { "ROUTE_13" },
  ROUTE_13_WEST = { "ROUTE_13" },
  ROUTE_16_NORTHEAST = { "ROUTE_16_EAST" },
  ROUTE_16_NORTHWEST = { "ROUTE_16_NORTH" },
  ROUTE_16_SOUTH = { "ROUTE_17_NORTH" },
  ROUTE_17 = { "ROUTE_17_SOUTH" },
  ROUTE_23 = { "ROUTE_23_SOUTH", "ROUTE_23_NORTH" },
  ROUTE_3_POKECENTER_1F = { "ROUTE_3_CABLE_CAR_GATE" },
  ROUTE_5_UNDERGROUND_ENTRANCE = { "ROUTE_5_UNDERGROUND_PATH_ENTRANCE" },
  ROUTE_6_UNDERGROUND_ENTRANCE = { "ROUTE_6_UNDERGROUND_PATH_ENTRANCE" },
  SAFARI_ZONE_WEST_REST_HOUSE_1 = { "SAFARI_ZONE_WEST_REST_HOUSE" },
  SAFARI_ZONE_WEST_REST_HOUSE_2 = { "SAFARI_ZONE_WEST_SECRET_HOUSE" },
  UNDERGROUND = { "UNDERGROUND_PATH" },
  UNDERGROUND_PATH_SWITCH_ROOM_ENTRANCES = { "GOLDENROD_UNDERGROUND_SWITCH_ROOM", "GOLDENROD_UNDERGROUND_ENTRANCES" },
  UNDERGROUND_WAREHOUSE = { "GOLDENROD_UNDERGROUND_WAREHOUSE" },
  WAREHOUSE_ENTRANCE = { "GOLDENROD_UNDERGROUND" },
}

-- Scenes: [map] = { [3.2.3's scene] = 3.3.0's }.
Data.SCENES = {
  BURNED_TOWER_1F = { [1] = 2, [2] = 3 },
  OLIVINE_CITY = { [1] = 2 },
}

Data.ITEMS = { PINK_BOW = "FAIRYFEATHER" }

-- wVariableSprites' Pokemon icon.
Data.OLD_MON_ICON, Data.MON_ICON = 0xef, 0xee

-- Where a save starts: beside the door of the Pokemon Center of the place
-- the player would wake up in (save.blackoutMap).
local function center(map, x, y) return { map = map, x = x or 5, y = y or 6, facing = "down" } end
Data.CENTERS = {
  AZALEA_TOWN = center("AZALEA_POKECENTER_1F"),
  BLACKTHORN_CITY = center("BLACKTHORN_POKECENTER_1F"),
  CELADON_CITY = center("CELADON_POKECENTER_1F"),
  CERULEAN_CITY = center("CERULEAN_POKECENTER_1F"),
  CHERRYGROVE_CITY = center("CHERRYGROVE_POKECENTER_1F"),
  CIANWOOD_CITY = center("CIANWOOD_POKECENTER_1F"),
  CINNABAR_ISLAND = center("CINNABAR_POKECENTER_1F"),
  ECRUTEAK_CITY = center("ECRUTEAK_POKECENTER_1F"),
  FUCHSIA_CITY = center("FUCHSIA_POKECENTER_1F"),
  GOLDENROD_CITY = center("GOLDENROD_POKECOM_CENTER_1F", 6, 14),
  INDIGO_PLATEAU = center("INDIGO_PLATEAU_POKECENTER_1F", 9, 12),
  LAVENDER_TOWN = center("LAVENDER_POKECENTER_1F"),
  MAHOGANY_TOWN = center("MAHOGANY_POKECENTER_1F"),
  OLIVINE_CITY = center("OLIVINE_POKECENTER_1F"),
  PEWTER_CITY = center("PEWTER_POKECENTER_1F"),
  ROUTE_10_NORTH = center("ROUTE_10_POKECENTER_1F"),
  ROUTE_23 = center("INDIGO_PLATEAU_POKECENTER_1F", 9, 12),
  ROUTE_32 = center("ROUTE_32_POKECENTER_1F"),
  SAFFRON_CITY = center("SAFFRON_POKECENTER_1F"),
  SHAMOUTI_ISLAND = center("SHAMOUTI_POKECENTER_1F"),
  SILVER_CAVE_OUTSIDE = center("SILVER_CAVE_POKECENTER_1F"),
  VERMILION_CITY = center("VERMILION_POKECENTER_1F"),
  VIOLET_CITY = center("VIOLET_POKECENTER_1F"),
  VIRIDIAN_CITY = center("VIRIDIAN_POKECENTER_1F"),
}
-- Anywhere else: the bedroom, which every save has been in (SPAWN_HOME).
Data.HOME = center("PLAYERS_HOUSE_2F", 3, 3)

-- What belongs to the place the player stood in, or to the day's draw on
-- the old maps.
Data.DROPPED = {
  "backupWarp", "warpMod", "mapObjectMasks", "gleamingObjectCells", "gleamingDaily", "gleamingHeist",
  "gleamingDexNavComplete",
}

return Data
