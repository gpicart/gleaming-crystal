-- Which of Papermon's battle scenes a map of Polished gets (docs/dev/papermon.md).
-- Papermon knows Crystal's maps by name: Johto's and Kanto's gyms, the
-- League, the towers and the caves come out right on their own.  The maps
-- Polished and the cart add fall in its last guess (a cave, a room with
-- books, a meadow); the ones it guesses wrong are listed here.
-- compat/Papermon.lua finds its `venue` function.
local PapermonVenues = {}

-- map id -> { land, water }: a scene of Papermon's; `land` nil keeps its own.
PapermonVenues.MAPS = {}

-- A place on land, and the same place while surfing or fishing.
local function places(land, water, maps)
  for _, id in ipairs(maps) do PapermonVenues.MAPS[id] = { land = land, water = water } end
end

places("beach", "sea", { "BEAUTIFUL_BEACH", "ROCKY_BEACH", "WARM_BEACH", "STORMY_BEACH", "SHAMOUTI_COAST",
  "GOLDENROD_HARBOR", "CHERRYGROVE_BAY" })
places(nil, "sea", { "ROUTE_35_COAST_NORTH", "ROUTE_35_COAST_SOUTH", "URAGA_CHANNEL_EAST", "URAGA_CHANNEL_WEST",
  "SHAMOUTI_ISLAND", "VALENCIA_ISLAND", "LUCKY_ISLAND", "GOLDENROD_CITY", "CERULEAN_CAPE" })
places("forest", "pond", { "VIRIDIAN_FOREST", "YELLOW_FOREST", "NOISY_FOREST", "MURKY_SWAMP", "FARAWAY_JUNGLE",
  "HIDDEN_TREE_GROTTO" })
places("mountain", "pond", { "RUGGED_ROAD_NORTH", "RUGGED_ROAD_SOUTH", "NAVEL_ROCK_ROOF",
  "LIGHTNING_ISLAND_ROOF" })
places("summit", "pond", { "SNOWTOP_MOUNTAIN_INSIDE", "SNOWTOP_MOUNTAIN_OUTSIDE", "SINJOH_RUINS",
  "ICE_ISLAND_ROOF" })
places("volcano", "volcano", { "FIRE_ISLAND_ROOF" })
-- Lava caves.
places("gym.fire", "gym.fire", { "CINNABAR_VOLCANO_1F", "CINNABAR_VOLCANO_B1F", "CINNABAR_VOLCANO_B2F",
  "FIRE_ISLAND" })
places("burned_tower", "burned_tower", { "POKEMON_MANSION_1F", "POKEMON_MANSION_B1F" })
places("works", "works", { "ROCKET_HIDEOUT_B1F", "ROCKET_HIDEOUT_B2F", "ROCKET_HIDEOUT_B3F",
  "ROCKET_HIDEOUT_B4F", "ROCKET_HIDEOUT_ELEVATOR" })
places("ruins", "ruins", { "EMBEDDED_TOWER", "MYSTRI_STAGE" })
places("office", "office", { "CINNABAR_LAB" })
places("gym.water", "gym.water", { "SHAMOUTI_GYM", "CELADON_HOTEL_POOL", "CELADON_UNIVERSITY_POOL" })
places("gym", "gym", { "VALENCIA_GYM", "BATTLE_FACTORY_BATTLE_ROOM", "CART_TRIAL_ISLE_ROOM", "CART_HALL_ROOM",
  "CART_ARCADE_ROOM", "CART_TRIAL_ISLE_ANNEX" })

-- Outdoor maps whose environment does not say so: Papermon's own answer
-- for a route (its tall grass, its trees).
PapermonVenues.OUTDOORS = { FARAWAY_ISLAND_NORTH = true, FARAWAY_ISLAND_SOUTH = true, ROUTE_22_PAST = true }

-- The scene of `id`; `own` is Papermon's function.
function PapermonVenues.venue(own, id, environment, tileset, opts)
  local on = opts or {}
  local listed = PapermonVenues.MAPS[id]
  local scene = listed and listed[(on.surfing or on.fishing) and "water" or "land"]
  if scene then return scene end
  if PapermonVenues.OUTDOORS[id] then environment = "ROUTE" end
  return own(id, environment, tileset, opts)
end

function PapermonVenues.install(venues)
  local own = venues.venue
  venues.venue = function(...) return PapermonVenues.venue(own, ...) end
end

return PapermonVenues
