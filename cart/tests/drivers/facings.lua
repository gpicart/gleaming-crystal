-- The objects that are not one 16x16 frame (FacingCells.lua), and the others
-- 3.3.0 moved to new sheets, each photographed where it stands.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/facings.lua
--
-- Pictures to look at: facings-<n>-<map>.png.  Stand-ins: the player put
-- beside each object, its event flag ignored where it hides it, the clock.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

-- { map, player x, y, facing, the movement to find there, night }
local PLACES = {
  { "ECRUTEAK_CITY", 18, 8, "up", "ARCH_TREE_LEFT" },
  { "ECRUTEAK_CITY", 23, 20, "up", "PAGODA_LEFT" },
  { "ECRUTEAK_SHRINE_OUTSIDE", 6, 17, "up", "ARCH_TREE_LEFT" },
  { "ECRUTEAK_SHRINE_OUTSIDE", 6, 5, "up", "ARCH_TREE_RIGHT" },
  { "SILVER_CAVE_ROOM_3", 8, 9, "up", "ARCH_TREE_LEFT" },
  { "VERMILION_CITY", 28, 3, "up", "ARCH_TREE_LEFT" },
  { "TIN_TOWER_ROOF", 8, 6, "up", "BIG_HO_OH" },
  { "WHIRL_ISLAND_LUGIA_CHAMBER", 9, 9, "up", "BIG_LUGIA" },
  { "LAKE_OF_RAGE", 18, 25, "up", "BIG_GYARADOS" },
  { "OLIVINE_CITY", 8, 24, "down", "SAILBOAT_TOP" },
  { "GOLDENROD_HARBOR", 8, 24, "down", "SAILBOAT_TOP" },
  { "CERULEAN_CAPE", 20, 18, "right", "SAILBOAT_TOP" },
  { "SNOWTOP_MOUNTAIN_OUTSIDE", 9, 10, "up", "TINY_WINDOWS", true },
  { "SNOWTOP_MOUNTAIN_OUTSIDE", 17, 12, "up", "TINY_WINDOWS", true },
  { "GOLDENROD_MUSEUM_1F", 2, 4, "up", "MUSEUM_DRILL_DOWN" },
  { "CELADON_HOME_DECOR_STORE_4F", 4, 6, "up", "STANDING_DOWN_FLIP" },
  { "GOLDENROD_POKECOM_CENTER_1F", 23, 5, "up", "POKECOM_NEWS" },
  { "GOLDENROD_POKECOM_CENTER_OFFICE", 4, 3, "up", "ADMIN_MEOWTH" },
  { "FUCHSIA_AQUARIUM_1F", 14, 6, "up", "AQUARIUM_BOTTOM" },
  { "FUCHSIA_AQUARIUM_2F", 14, 6, "up", "AQUARIUM_BOTTOM" },
  { "ROUTE_30", 6, 26, "up", "RATTATA_BACK" },
  { "LAVENDER_TOWN", 14, 4, "up", "RADIO_DISH" },
  { "ROUTE_10_SOUTH", 14, 21, "up", "RADIO_DISH" },
  { "YELLOW_FOREST", 31, 35, "down", "LILYPAD" },
  { "GOLDENROD_UNDERGROUND", 13, 30, "up", "MICROPHONE" },
  { "SHAMOUTI_ISLAND", 16, 10, "up", "ALOLAN_EXEGGUTOR" },
}

-- An object an event keeps off the map stands there for its picture.
local function reveal(world, map, movement)
  for _, obj in ipairs(world.maps[map].objects or {}) do
    if obj.polishedMovement == "SPRITEMOVEDATA_" .. movement then obj.eventFlag = nil end
  end
end

-- The first map by name with such an object, so every run takes the same pictures.
local function objectWith(world, key, value)
  local ids = {}
  for id in pairs(world.maps) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local def = world.maps[id]
    for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
      if value(obj[key]) and def.environment ~= "INDOOR" then return id, obj end
    end
  end
end

local function onMap(world, map, movement)
  for _, obj in ipairs(world.maps[map].objects) do
    if obj.polishedMovement == "SPRITEMOVEDATA_" .. movement then return obj end
  end
end

-- A scene the arrival started would put its text over the picture.
local function cut(world)
  local vm = world.vm
  if vm then vm.busy, vm.co, vm.pending, vm.waitLeft = false, nil, nil, nil end
  world.textbox, world.choicebox, world.moveState = nil, nil, nil
end

local function photograph(game, n, place)
  local world = game.world
  local map, x, y, facing, movement, night = unpack(place)
  L.check(world.maps[map] ~= nil, "%s is a map", map)
  reveal(world, map, movement)
  world.clockHour = night and 22 or 12
  world.flashUsed = true
  cut(world)
  world:setMap(map, x, y, facing)
  L.U.wait(20)
  cut(world)
  L.U.wait(4)
  local found
  for _, npc in ipairs(world.npcs) do
    if npc.def.polishedMovement == "SPRITEMOVEDATA_" .. movement then found = npc end
  end
  if not found then
    for _, obj in ipairs(world.maps[map].objects) do
      if obj.polishedMovement == "SPRITEMOVEDATA_" .. movement then
        L.say("  its object: %s at %d,%d hours %s,%s flag %s", tostring(obj.sprite), obj.x, obj.y,
          tostring(obj.hours and obj.hours[1]), tostring(obj.hours and obj.hours[2]), tostring(obj.eventFlag))
      end
    end
  end
  L.say("%d %s: %s %s", n, map, movement, found and found.def.sprite or "NOT THERE")
  L.U.shot(game, ("%s/facings-%02d-%s.png"):format(L.out, n, map))
end

return function(game)
  L.open("facings")
  L.U.wait(30)
  L.start(game, "facings", { party = 1 })
  game.save.repelSteps = 99999
  for n, place in ipairs(PLACES) do photograph(game, n, place) end
  for i, find in ipairs({
    { "cartFruitTree", function(v) return v and v < 8 end }, { "cartFruitTree", function(v) return v and v >= 8 end },
    { "sprite", function(v) return v == "SPRITE_ROCK" end }, { "sprite", function(v) return v == "SPRITE_BOULDER" end },
    { "polishedMovement", function(v) return v == "SPRITEMOVEDATA_CUTTABLE_TREE" end },
  }) do
    local map, obj = objectWith(game.world, find[1], find[2])
    photograph(game, #PLACES + i, { map, obj.x, obj.y + 1, "up", (obj.polishedMovement:gsub("^SPRITEMOVEDATA_", "")) })
  end
  -- After the dark forest: a cut tree wears its own map's greens (MapPalettes.patchCopies).
  for i, map in ipairs({ "ILEX_FOREST", "VIOLET_CITY" }) do
    local obj = onMap(game.world, map, "CUTTABLE_TREE")
    photograph(game, #PLACES + 5 + i, { map, obj.x, obj.y + 1, "up", "CUTTABLE_TREE" })
  end
  L.pass("the pictures are taken")
end
