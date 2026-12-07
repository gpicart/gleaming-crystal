-- Phase 23: the cart beside Gmarc's Gen 2 Voxel Mod (docs/dev/phase23-plan.md).
--
--   tools/voxel_mod.sh                      # the mod, pinned, into .upstream/mods/
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxel.lua
--   tools/voxel_mod.sh --remove             # back to the cart alone
--
-- Without the mod (the battery): the cart says so in the log, and every
-- tileset record keeps the id the cart built it with.  With it: every record
-- is named GLEAMING_*, no record keeps a Crystal name, the keys the maps use
-- are untouched, and the 3D mode draws a fixed list of places, one shot each
-- (voxel-<place>.png), so runs can be compared shot for shot.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- The places, by the tileset they show first.  Later PRs add to it as the
-- tilesets get their shapes.
local PLACES = {
  { "newbark", "NEW_BARK_TOWN", 13, 6, "down" },
  { "players-house-1f", "PLAYERS_HOUSE_1F", 7, 4, "down" },
  -- Playtest (2026-11-16): the bedroom, its bed, table, PC, radio and TV.
  { "players-house-2f", "PLAYERS_HOUSE_2F", 3, 3, "down" },
  -- Playtest (2026-11-16): the trees beside Elm's lab.
  { "newbark-lab-side", "NEW_BARK_TOWN", 10, 4, "down" },
  { "elms-lab", "ELMS_LAB", 5, 6, "up" },
  { "route29", "ROUTE_29", 50, 8, "left" },
  { "cherrygrove", "CHERRYGROVE_CITY", 17, 7, "down" },
  { "cherrygrove-pokecenter", "CHERRYGROVE_POKECENTER_1F", 5, 4, "up" },
  { "violet", "VIOLET_CITY", 18, 18, "down" },
  { "goldenrod", "GOLDENROD_CITY", 10, 18, "up" },
  -- PR 3: one place per tileset with shapes (the map's middle when no
  -- cell is given).
  { "route33", "ROUTE_33" },
  { "olivine", "OLIVINE_CITY" },
  { "ecruteak-shrine", "ECRUTEAK_SHRINE_OUTSIDE" },
  { "battle-tower-outside", "BATTLE_TOWER_OUTSIDE" },
  { "celadon", "CELADON_CITY" },
  { "indigo", "INDIGO_PLATEAU" },
  { "ilex", "ILEX_FOREST" },
  { "park", "NATIONAL_PARK" },
  { "shamouti", "SHAMOUTI_ISLAND" },
  { "safari", "SAFARI_ZONE_EAST" },
  { "mart", "AZALEA_MART" },
  { "kanto-house", "MR_FUJIS_HOUSE" },
  { "gate", "ROUTE_32_RUINS_OF_ALPH_GATE" },
  { "traditional-house", "WISE_TRIOS_ROOM" },
  -- PR 6: places where Gmarc's own models are reused.
  { "sprout-tower", "SPROUT_TOWER_1F" },
  { "radio-tower", "RADIO_TOWER_1F" },
  { "alph", "RUINS_OF_ALPH_OUTSIDE" },
  { "route32", "ROUTE_32" },
  -- Phase 24: the house's room (a map of the cart's) and the house with its
  -- garden on Cherrygrove's field.
  { "cart-house", "CART_HOUSE_1F", 3, 5, "up" },
  { "cherrygrove-house", "CHERRYGROVE_CITY", 22, 14, "down" },
  -- Phase 26: the basement with its three people, and the room again with
  -- a visitor by the table.
  { "cart-basement", "CART_HOUSE_B1F", 2, 4, "up" },
  { "cart-visitor", "CART_HOUSE_1F", 10, 4, "left" },
  -- Phase 27: the lot with four boxed Pokemon, the honey tree shaking and
  -- the twelve plots; the basement with the practice dummy.
  { "cherrygrove-lot", "CHERRYGROVE_CITY", 30, 14, "up" },
  { "cart-dummy", "CART_HOUSE_B1F", 2, 3, "left" },
  -- Phase 28: the big buildings, from the street in front of each door,
  -- the camera pulled out (the sixth field: survey zoom steps out) and the
  -- map's banner waited out, so the whole body is in the shot.
  { "goldenrod-dept-store", "GOLDENROD_CITY", 28, 30, "up", 2 },
  { "goldenrod-radio-tower", "GOLDENROD_CITY", 10, 22, "up", 4 },
  { "vermilion-big", "VERMILION_CITY", 29, 12, "up", 3 },
  { "olivine-lighthouse", "OLIVINE_CITY", 33, 24, "up", 4 },
  { "national-park-big", "NATIONAL_PARK", 10, 56, "up", 3 },
  { "celadon-dept-store", "CELADON_CITY", 9, 15, "up", 3 },
  { "celadon-mansion", "CELADON_CITY", 20, 12, "up", 2 },
  -- Phase 29: the second pass, in gpicart's order (the League, Silph Co.,
  -- Lavender's Radio Tower), from the street in front of each.
  { "indigo-plateau", "INDIGO_PLATEAU", 11, 7, "up", 3 },
  { "saffron-silph", "SAFFRON_CITY", 19, 22, "up", 4 },
  { "lavender-tower", "LAVENDER_TOWN", 14, 8, "up", 3 },
  -- Phase 32, PR 11: the two kinds of tree phase 29 left as boxes, from the
  -- map's middle with the camera pulled out.
  { "viridian-forest-trees", "VIRIDIAN_FOREST", nil, nil, nil, 3 },
  { "shamouti-trees", "SHAMOUTI_ISLAND", 28, 18, "up", 3 },
  { "shamouti-close", "SHAMOUTI_ISLAND", 24, 21, "up" },
  -- Playtest (2026-11-16, the voxel audit): the places gpicart reported.
  { "route29-ledges", "ROUTE_29", 13, 9, "up", 2 },
  { "route29-fruit-tree", "ROUTE_29", 12, 4, "up" },
  { "route29-house", "ROUTE_29", 28, 4, "up", 1 },
  { "cherrygrove-trees", "CHERRYGROVE_CITY", 33, 10, "up", 2 },
  { "elms-desk", "ELMS_LAB", 4, 6, "up" },
  { "house-table", "CHERRYGROVE_EVOLUTION_SPEECH_HOUSE", 2, 6, "up" },
  -- Playtest (2026-11-17): Ecruteak's torii (no Snorlax behind it), the
  -- shrine's gate and cherry trees, a cave's stairs with the player on
  -- them, the healing machine.
  { "ecruteak-torii", "ECRUTEAK_CITY", 17, 13, "up" },
  { "shrine-gate", "ECRUTEAK_SHRINE_OUTSIDE", 5, 15, "up" },
  { "shrine-cherry", "ECRUTEAK_SHRINE_OUTSIDE", 5, 9, "up" },
  { "mortar-stairs", "MOUNT_MORTAR_1F_INSIDE", 23, 5, "up" },
  -- Gatehouses split across a map seam: the flat roof stood on the ground.
  { "goldenrod-gate", "GOLDENROD_CITY", 23, 5, "up" },
  { "route38-gate", "ROUTE_38", 38, 4, "down" },
  -- Ecruteak's Dance Theatre: its front elevation, one building.
  { "dance-theatre", "ECRUTEAK_CITY", 23, 16, "down" },
  { "burned-tower", "ECRUTEAK_CITY", 5, 8, "up" },
  -- Playtest (2026-11-17): fruit trees on every tileset, people sitting
  -- on seats and cushions, flowers and carpets.
  { "kanto-fruit-tree", "ROUTE_1", 5, 9, "up", 0 },
  { "lucky-fruit-tree", "ROUTE_14", 5, 22, "up", 0 },
  { "apricorn-tree", "ROUTE_37", 14, 9, "up", 0 },
  { "center-seats", "AZALEA_POKECENTER_1F", 7, 6, "up", 0 },
  { "kiln-cushions", "CHARCOAL_KILN", 2, 6, "up", 0 },
  { "celadon-gym-flowers", "CELADON_CITY", 10, 31, "up", 0 },
  { "pallet-flowers", "PALLET_TOWN", 6, 10, "up", 0 },
  { "players-house-carpet", "PLAYERS_HOUSE_1F", 5, 5, "down", 0 },
  { "cafe-chairs", "CELADON_CAFE", 6, 6, "up", 0 },
  { "power-plant-chairs", "POWER_PLANT", 4, 11, "up", 0 },
  { "gate-stool", "ROUTE_35_NATIONAL_PARK_GATE", 4, 4, "up", 0 },
  -- Playtest (2026-11-18): the Dance Theatre's roof from the street in
  -- front of it (a gable, not its front pushed back).
  { "dance-theatre-front", "ECRUTEAK_CITY", 23, 23, "up", 1 },
  -- and Ecruteak's south torii, over the grass.
  { "ecruteak-south-torii", "ECRUTEAK_CITY", 17, 33, "up", 0 },
  -- Playtest (2026-11-18): the low table of Ecruteak's houses stood as
  -- one table on another, the radio on the shelf as a box.
  { "ecruteak-house-table", "ECRUTEAK_ITEMFINDER_HOUSE", 2, 4, "right", 0 },
  { "kurts-workbench", "KURTS_HOUSE", 11, 6, "up", 0 },
  -- Playtest (2026-11-18): the gyms' Pokemon statues stood as tall boxes.
  { "ecruteak-gym-statues", "ECRUTEAK_GYM", 5, 3, "up", 0 },
  -- Playtest (2026-11-18): the Ruins of Alph's Pokemon statues stood as
  -- two boxes, one on the other, with the head's picture on top.
  { "alph-entrance-statue", "RUINS_OF_ALPH_ENTRANCE_CHAMBER", 1, 3, "right", 0 },
  { "alph-kabuto-statues", "RUINS_OF_ALPH_KABUTO_CHAMBER", 4, 5, "up", 0 },
  -- Playtest (2026-11-18): Goldenrod's Pokemon Center kept the old
  -- healing machine (a flat front), its glass tables and potted palms
  -- stood as boxes; the Battle Tower's and Battle Factory's machines as
  -- boxes too.  `heal`: the machine's six ball slots are found there.
  { "goldenrod-center-healer", "GOLDENROD_POKECOM_CENTER_1F", 7, 7, "up", 0, heal = true },
  { "goldenrod-center-tables", "GOLDENROD_POKECOM_CENTER_1F", 16, 12, "up", 0 },
  { "goldenrod-center-palms", "GOLDENROD_POKECOM_CENTER_1F", 24, 13, "down", 0 },
  -- The tables where the Judge Machine stood (pokecom-tables-plan.md).
  { "goldenrod-center-corner", "GOLDENROD_POKECOM_CENTER_1F", 27, 11, "up", 0 },
  { "battle-tower-healer", "BATTLE_TOWER_1F", 5, 11, "up", 0, heal = true },
  { "battle-factory-healer", "BATTLE_FACTORY_1F", 5, 9, "up", 0, heal = true },
  { "cherrygrove-healer", "CHERRYGROVE_POKECENTER_1F", 5, 4, "up", 0, heal = true },
  -- Playtest (2026-11-18): the Battle Tower's and Battle Factory's lobbies
  -- (counters' ends stood as pillars), the hotels' palms and tables.
  { "battle-tower-lobby", "BATTLE_TOWER_1F", 10, 12, "up", 1 },
  { "battle-factory-lobby", "BATTLE_FACTORY_1F", 12, 9, "up", 1 },
  { "celadon-hotel-palms", "CELADON_HOTEL_1F", 9, 6, "down", 0 },
  { "shamouti-hotel-lobby", "SHAMOUTI_HOTEL_1F", 9, 6, "down", 1 },
  -- Playtest (2026-11-18): the cafes' tables (checked cloth, plates) and
  -- booths.
  { "olivine-cafe", "OLIVINE_CAFE", 4, 6, "up", 0 },
  { "celadon-cafe", "CELADON_CAFE", 6, 6, "up", 0 },
  -- Playtest (2026-11-18): the top of Olivine's lighthouse, Jasmine's
  -- table with the medicine and the bed by the stairs.
  { "lighthouse-top", "OLIVINE_LIGHTHOUSE_6F", 9, 11, "up", 0 },
  { "lighthouse-bed", "OLIVINE_LIGHTHOUSE_6F", 11, 9, "up", 1 },
  { "lighthouse-table", "OLIVINE_LIGHTHOUSE_6F", 8, 11, "left", 1 },
  -- Playtest (2026-11-18): counters drawn with the low table's wood stood
  -- as tall boxes: Cianwood Pharmacy's U, the Charcoal Kiln's bench, the L
  -- at the left of Kurt's house.
  { "cianwood-pharmacy", "CIANWOOD_PHARMACY", 3, 6, "up", 0 },
  { "cianwood-pharmacy-near", "CIANWOOD_PHARMACY", 4, 6, "up", 1 },
  { "kiln-bench", "CHARCOAL_KILN", 3, 4, "up", 0 },
  { "kurts-counter", "KURTS_HOUSE", 2, 5, "up", 0 },
  -- Playtest (2026-11-23): the boardwalk benches lay flat (Olivine,
  -- Goldenrod Harbor); people sit on two of Olivine's.
  { "olivine-benches", "OLIVINE_CITY", 11, 22, "up", 1 },
  { "harbor-benches", "GOLDENROD_HARBOR", 19, 20, "up", 1 },
  -- The house's yard (house-yard-plan.md): the yard from in front of the
  -- house's back door, and the room's back door from inside.
  { "cart-yard", "CART_HOUSE_YARD", 13, 13, "up", 3 },
  { "cart-yard-door", "CART_HOUSE_YARD", 13, 9, "up", 1 },
  { "cart-backdoor", "CART_HOUSE_1F", 6, 3, "up", 0 },
}


-- Waits the warp out; a scene that starts on arrival (Elm calling the
-- player out of the house on a new game) is talked through.
local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

return function(game)
  L.open("voxel")
  L.game = game
  L.U.wait(30)
  local data, world = game.data, game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local Voxel = cartModule(game, "compat.Voxel")
  local tilesets = data.gen2Tilesets

  if not Voxel.state.api then
    L.say("no voxel mod: %s", tostring(Voxel.state.reason))
    local kept, total = 0, 0
    for key, def in pairs(tilesets) do
      if type(def) == "table" then
        total = total + 1
        if def.id == key then kept = kept + 1 end
      end
    end
    L.check(total > 0 and kept == total, "every tileset record keeps its own id (%d of %d)", kept, total)
    L.check(world.map.tileset.id == world.map.def.tileset, "the map's tileset is %s", tostring(world.map.tileset.id))
    return L.pass("the cart alone, as before")
  end

  L.say("voxel mod %s, profileExtensions %d", tostring(Voxel.state.version), Voxel.API_VERSION)
  local named, crystal, total = 0, 0, 0
  for key, def in pairs(tilesets) do
    if type(def) == "table" then
      total = total + 1
      if def.id == Voxel.recordId(key) and def.id:sub(1, #Voxel.PREFIX) == Voxel.PREFIX then named = named + 1 end
      if def.id:find("^TILESET_") then crystal = crystal + 1 end
    end
  end
  L.check(total > 0 and named == total, "every record is named %s* (%d of %d)", Voxel.PREFIX, named, total)
  L.check(crystal == 0, "no record keeps a Crystal tileset name (%d)", crystal)
  local keyed, lost = 0, {}
  for id, def in pairs(data.gen2Maps) do
    if type(def) == "table" and def.tileset then
      keyed = keyed + 1
      if tilesets[def.tileset] == nil then lost[#lost + 1] = tostring(id) end
    end
  end
  L.check(#lost == 0, "the %d maps still find their tileset by its key (lost: %s)", keyed, table.concat(lost, " "))

  -- PR 2: the cart's shapes, registered in one go, and every pinned tile
  -- under 256 in its record.
  local report = Voxel.state.report or {}
  L.check(Voxel.state.registered == true, "the mod took the cart's shapes (%d records, %d tiles)",
    report.tilesets or 0, report.pins or 0)
  -- The mod takes pins for tiles 0-255 only.  A record with more shaped
  -- tiles than that numbers the ones its maps lay out first
  -- (Tilesets.plan), so what is left over 255 is tiles none of its maps
  -- draw (Johto traditional: 116 of them across its roof copies, blocks the
  -- other towns' maps use).  The check is on what is drawn: every pinned
  -- tile of a block a map of the record lays out (its border block too) is
  -- under 256, or past it with its class kept by compat/VoxelHighTiles.lua
  -- (playtest 2026-12-01: Olivine's variant draws 74 tiles past 255).
  local drawnBlocks = {}
  for _, def in pairs(data.gen2Maps) do
    if type(def) == "table" and def.tileset then
      local set = drawnBlocks[def.tileset] or {}
      drawnBlocks[def.tileset] = set
      for _, b in ipairs(def.blocks or {}) do set[b] = true end
      if def.borderBlock then set[def.borderBlock] = true end
    end
  end
  local Shapes = cartModule(game, "compat.VoxelShapes")
  local drawnOver = {}
  for key, def in pairs(tilesets) do
    local shape = type(def) == "table" and def.blocks and Shapes.load(def.base or key)
    if shape then
      local pinned = {}
      for _, list in pairs(shape.pins or {}) do
        for _, source in ipairs(list) do pinned[source] = true end
      end
      local seen = {}
      for b in pairs(drawnBlocks[key] or {}) do
        for _, id in ipairs(def.blocks[b + 1] or {}) do
          local kept = report.high and report.high[def.id] and report.high[def.id][id]
          if id > 255 and pinned[def.sources[id + 1]] and not kept and not seen[id] then
            seen[id] = true
            drawnOver[#drawnOver + 1] = ("%s:%x"):format(key, def.sources[id + 1])
          end
        end
      end
    end
  end
  table.sort(drawnOver)
  L.check(#drawnOver == 0, "every pinned tile a map draws is under 256 or kept past it (%d over 255, none lost: %s)",
    report.over or 0, #drawnOver == 0 and "ok" or table.concat(drawnOver, " "))
  local current = Voxel.state.api:current()
  for key, def in pairs(tilesets) do
    if type(def) == "table" and def.base and cartModule(game, "compat.VoxelShapes").FILES[def.base] then
      L.check(current.tilesets[def.id] ~= nil, "%s has its shapes in the mod's profile", def.id)
    end
  end
  L.check(#Voxel.state.api:list() == 1, "one registration: %s", table.concat(Voxel.state.api:list(), " "))

  local Pipelines = require("src.render.Pipelines")
  L.check(Pipelines.get("voxel") ~= nil, "the voxel pipeline is registered")
  Pipelines.setLevel("voxel", 1)
  L.check(Pipelines.level("voxel") == 1, "the 3D mode is on")

  -- The new game's scenes would follow the player from map to map.
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  L.say("stand-in: the lab, Mom and New Bark's scenes past the starter")
  do
    local DailyObjects = cartModule(game, "DailyObjects")
    local save = game.save
    save.gleamingHouse = save.gleamingHouse or { plots = {} }
    save.gleamingHouse.owned = true
    save.gleamingHouse.upgrades = { shop = true, tms = true, trainer = true, dummy = true, garden = true }
    local day = DailyObjects.today()
    DailyObjects.daily(save).visitor = { key = "lyra", day = day }
    save.gleamingHouse.lastVisitor = { key = "lyra", day = day }
    cartModule(game, "HoneyTree").spread(save)
    -- The yard's garden: three plots ripe, two growing.
    for i = 1, 5 do
      save.gleamingHouse.plots[i] = { item = "ORAN_BERRY", apricorn = false, day = i <= 3 and day - 1 or day }
    end
    local Mon = require("src.battle.gen2.Mon")
    save.boxes = save.boxes or {}
    save.boxes[1] = save.boxes[1] or {}
    for _, sp in ipairs({ "PIDGEY", "SENTRET", "HOOTHOOT", "MAREEP" }) do
      table.insert(save.boxes[1], Mon.new(data, sp, 10, {}))
    end
    L.say("stand-in: the house owned, its five upgrades, Lyra visiting today, honey spread yesterday, five plots " ..
      "planted, four Pokemon boxed")
  end
  local only = os.getenv("VOXEL_PLACES") -- e.g. "newbark celadon"
  for _, place in ipairs(PLACES) do
    local name, map, x, y, facing = place[1], place[2], place[3], place[4], place[5]
    if not only or (" " .. only .. " "):find(" " .. name .. " ", 1, true) then
      if not x then
        local def = data.gen2Maps[map]
        x, y, facing = def.width or 10, def.height or 9, "down"
      end
      world:warpToMapId(map, x, y, facing)
      settle(game)
      L.U.wait(20)
      for _ = 1, place[6] or 0 do game:zoomStep(-1) end
      if place[6] then L.U.wait(240) end
      L.check(world.map.id == map, "in %s", map)
      L.say("%s: tileset %s drawn as %s", map, world.map.def.tileset, world.map.tileset.id)
      L.U.shot(game, L.out .. "/voxel-" .. name .. ".png")
      if place.heal then
        local slots = cartModule(game, "compat.VoxelHeal").slots(world.map)
        L.check(slots ~= nil and #slots == 6, "%s: the healing machine's six ball slots (%s)", map,
          tostring(slots and #slots))
      end
      for _ = 1, place[6] or 0 do game:zoomStep(1) end
    end
  end
  -- PR 4: the map's banner and the rain over the 3D frame.
  local before = Voxel.state.overlayFrames or 0
  world:warpToMapId("ROUTE_30", 10, 10, "down")
  local sawSign = false
  for _ = 1, 120 do
    L.U.wait(1)
    local sgn = world.cartMapSign
    if sgn and sgn.current and sgn.wy and sgn.wy < 144 then sawSign = true break end
  end
  L.check(sawSign, "Route 30's banner comes up")
  L.U.wait(20)
  L.U.shot(game, L.out .. "/voxel-sign.png")
  L.check((Voxel.state.overlayFrames or 0) > before, "the cart drew its overlays over %d 3D frames",
    (Voxel.state.overlayFrames or 0) - before)
  local Weather = cartModule(game, "Weather")
  L.check(Weather.drawScreen ~= nil, "the rain has a screen-space drawer")
  Weather.set(Weather.state, true)
  L.say("stand-in: rain switched on over Route 30")
  L.U.wait(120)
  L.check(Weather.active(), "it is raining")
  L.U.shot(game, L.out .. "/voxel-rain.png")
  L.check(Voxel.state.rainError == nil, "the rain drew without error (%s)", tostring(Voxel.state.rainError))
  Weather.set(Weather.state, false)

  -- Playtest (2026-11-16): 3 walks the mod's angle ladder on Crystal too,
  -- not the engine's TILT.
  L.U.wait(20)
  Pipelines.setLevel("voxel", 0)
  local options = game.options or {}
  local seen = {}
  for _ = 1, 3 do
    game:keypressed("3")
    L.U.wait(5)
    seen[#seen + 1] = Pipelines.level("voxel")
  end
  L.say("3 pressed three times: voxel levels %s, tilt %s", table.concat(seen, " "), tostring(options.tilt))
  L.check(seen[1] > 0 and seen[2] ~= seen[1] and seen[3] ~= seen[2], "3 steps the VOXEL ladder (%s)", table.concat(seen,
    " "))
  L.check((options.tilt or 0) == 0, "TILT stays off (%s)", tostring(options.tilt))

  Pipelines.setLevel("voxel", 0)
  L.pass("the cart's tilesets under their own names, %d places drawn in 3D, the banner, the rain and the 3 key",
    #PLACES)
end
