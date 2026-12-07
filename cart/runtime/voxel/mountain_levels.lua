-- The maps whose mountain floors stand at their own heights in 3D
-- (voxel/Levels.lua, docs/dev/mountain-levels-plan.md), and each tileset's
-- tiles the solver reads.  Source tiles of Polished's sheets.
-- Cinnabar Volcano's lava (voxel/cave.lua): its pools lie flat at the
-- lowest floor round them (`pools`, compat/VoxelLevels.lua).
local LAVA = { 0x2c, 0x3c, 0x3d, 0x11 }

return {
  tilesets = {
    -- Faces: the rock rows south of a higher floor.  Stairs inside them,
    -- and the cave mouths cut into them.
    TILESET_JOHTO_OVERCAST = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x2c, 0x2d },
      door = { 0x4e, 0x4f, 0x5e, 0x5f },
    },
    -- Polished's other Johto sheets draw the same rock (only the palettes
    -- differ).  No map of theirs is listed: tried on the audit's six
    -- (docs/dev/mountain-levels-plan.md, "Changes while coding"), the mod's
    -- own mountains looked better there.
    TILESET_JOHTO_MODERN = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x2c, 0x2d },
      door = { 0x4e, 0x4f, 0x5e, 0x5f },
    },
    TILESET_JOHTO_TRADITIONAL = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x2c, 0x2d },
      door = { 0x4e, 0x4f, 0x5e, 0x5f },
    },
    TILESET_FOREST = {
      face = { 0x46, 0x47, 0x48 },
      stair = { 0x41, 0x42 },
    },
    -- Playtest (2026-11-23): Mt. Mortar's cliffs.  Polished walks on raised
    -- cave floors and draws cliffs up to five cells tall; the mod stands
    -- all cave rock at 16 px, so the tall faces lay flat on the floor.
    TILESET_CAVE = {
      face = { 0x22, 0x23, 0x24 },
      stair = { 0x34, 0x35 },
      door = { 0x20, 0x21, 0x30, 0x31 },
      -- The cave's ledges jump a rock between two floors at one level (2F's
      -- at 30,24 and B1F's at 20,32: the faces, stairs and shores around
      -- them agree), so they set no drop.
      flatLedges = true,
    },
    -- Playtest (2026-12-07): Quiet Cave.  Polished's sheet keeps the cave
    -- sheet's layout: the raised floor 0x13 ringed by rims, the faces
    -- 0x22-0x24 south of it, the stairs 0x34 0x35.
    TILESET_QUIET_CAVE = {
      face = { 0x22, 0x23, 0x24 },
      stair = { 0x34, 0x35 },
      flatLedges = true,
    },
    -- Playtest (2026-11-30): the Indigo Plateau's stairs between its
    -- terraces lay flat.  Its sheet keeps Kanto's layout, which draws the
    -- rock as Johto's does.
    TILESET_INDIGO_PLATEAU = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x2c, 0x2d },
    },
    -- Playtest (2026-12-03): Cinnabar Island's volcanic terraces, Kanto's
    -- sheet drawing the rock as Johto's does (rims, faces, stairs, the
    -- volcano's mouth).  The mod's own mountain heights stood the rims as
    -- loose steps and holes over one flat floor.
    TILESET_KANTO = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x2c, 0x2d },
      door = { 0x4e, 0x4f, 0x5e, 0x5f },
    },
    -- Playtest (2026-12-02): Rock Tunnel's raised floors.  Polished's tunnel
    -- sheet (Rock Tunnel, Magnet Tunnel, Shamouti Tunnel, Lightning Island)
    -- draws walkable rock floors (0x13 0x14 0x23 0x24) ringed by rims, with
    -- a one-cell face south of them (0x48-0x4d over 0x58-0x5d) and steps
    -- cut into it (0x4e 0x4f).  The mod stood the rims as walls up to 48 px
    -- and left the floors inside them at the ground, so each plateau looked
    -- like a pit between tall walls.
    -- Only the faces south of a plateau carry its height; the rims at its
    -- other sides draw none, so the floors they ring would float: the
    -- sheet's own top tiles say which floor is raised (`top`).
    TILESET_TUNNEL = {
      face = { 0x48, 0x49, 0x4a, 0x4b, 0x4c, 0x4d, 0x58, 0x59, 0x5a, 0x5b, 0x5c, 0x5d },
      stair = { 0x4e, 0x4f },
      top = { 0x13, 0x14, 0x23, 0x24 },
    },
    -- The tileset audit (2026-12-02): the Pokemon Mansion's rubble heaps.
    -- The player walks on them (0x41, its top edge 0x30 0x31), ringed by
    -- rims (0x40 0x42), with a one-cell face to the south (0x50-0x52).
    TILESET_POKEMON_MANSION = {
      face = { 0x50, 0x51, 0x52 },
      stair = {},
      top = { 0x41 },
    },
    -- Playtest (2026-12-03): Faraway Island's terraces.  Faces: the two
    -- rows south of a higher floor (0x66-0x69 over 0x76-0x79) and their
    -- corners; stairs 0x5a 0x5b (0x54 0x55 are flowers).  Its puddles
    -- (Polished's COLL_PUDDLE) are floor.
    TILESET_FARAWAY_ISLAND = {
      face = { 0x66, 0x67, 0x68, 0x69, 0x76, 0x77, 0x78, 0x79, 0x6a, 0x6b, 0x65, 0x42, 0x43, 0x52, 0x53 },
      stair = { 0x5a, 0x5b },
      land = { 0x85 },
    },
    -- Playtest (2026-12-03): the Orange Islands' roofs (Fire, Ice and
    -- Lightning share one block map).  Polished's Shamouti sheet draws the
    -- rock as Johto's does: faces 0x49-0x4b south of a higher floor, the
    -- stairs 0x5a 0x5b and the cave mouths 0x6d 0x6e 0x7d 0x7e cut into
    -- them.  Only the roofs and the beaches are listed: the sheet's towns
    -- ring their rock with no floor on it.  The beaches (playtest
    -- 2026-12-03): Beautiful, Rocky and Warm Beach's grass stands one face
    -- over the sand coves at the sea's level, with stairs down the face.
    TILESET_SHAMOUTI_ISLAND = {
      face = { 0x49, 0x4a, 0x4b },
      stair = { 0x5a, 0x5b },
      door = { 0x6d, 0x6e, 0x7d, 0x7e },
    },
    -- Playtest (2026-11-26): Ice Path's stairs.
    TILESET_ICE_PATH = {
      face = {},
      stair = { 0x04, 0x05, 0x14, 0x15 },
      flatLedges = true,
      caveWalls = true,
      -- the ice floor the stairs end on (Polished's COLL_ICE)
      land = { 0x23 },
    },
  },
  -- Groups of maps solved as one grid (they share a seam).  Each map: its
  -- pins ({ x, y, level }: cells of that map, px) and the height scale.
  groups = {
    { "ROUTE_47", "ROUTE_48" },
    { "YELLOW_FOREST" },
    { "MOUNT_MORTAR_1F_OUTSIDE" },
    { "MOUNT_MORTAR_2F_INSIDE" },
    { "MOUNT_MORTAR_B1F" },
    { "ICE_PATH_1F" }, { "ICE_PATH_B1F" }, { "ICE_PATH_B2F_MAHOGANY_SIDE" }, { "ICE_PATH_B2F_BLACKTHORN_SIDE" },
    { "ICE_PATH_B3F" },
    { "SEAFOAM_ISLANDS_B1F" }, { "SEAFOAM_ISLANDS_B2F" }, { "SEAFOAM_ISLANDS_B3F" }, { "SEAFOAM_ISLANDS_B4F" },
    { "RUGGED_ROAD_NORTH", "RUGGED_ROAD_SOUTH" }, { "SNOWTOP_MOUNTAIN_INSIDE" },
    { "ROUTE_42", "VIOLET_OUTSKIRTS" }, { "MAGNET_TUNNEL_EAST" }, { "MAGNET_TUNNEL_WEST" },
    { "INDIGO_PLATEAU" },
    { "VICTORY_ROAD_1F" },
    { "ROCK_TUNNEL_1F" }, { "ROCK_TUNNEL_B1F" }, { "ROCK_TUNNEL_2F" },
    { "MAGNET_TUNNEL_INSIDE" }, { "SHAMOUTI_TUNNEL" }, { "LIGHTNING_ISLAND" },
    { "POKEMON_MANSION_1F" }, { "POKEMON_MANSION_B1F" },
    { "DIGLETTS_CAVE" },
    { "SILVER_CAVE_ROOM_1" }, { "SILVER_CAVE_ROOM_2" }, { "SILVER_CAVE_ROOM_3" }, { "SILVER_CAVE_ITEM_ROOMS" },
    { "CERULEAN_CAVE_1F" }, { "CERULEAN_CAVE_2F" }, { "CERULEAN_CAVE_B1F" },
    { "QUIET_CAVE_1F" }, { "QUIET_CAVE_B1F" }, { "QUIET_CAVE_B2F" }, { "QUIET_CAVE_B3F" },
    { "CART_GYM_FIELD_SILVER" },
    { "CINNABAR_ISLAND" },
    { "FARAWAY_ISLAND" },
    { "CINNABAR_VOLCANO_1F" }, { "CINNABAR_VOLCANO_B1F" }, { "CINNABAR_VOLCANO_B2F" },
    { "FIRE_ISLAND_ROOF" }, { "ICE_ISLAND_ROOF" }, { "LIGHTNING_ISLAND_ROOF" },
    { "CART_GYM_FIELD_FIRE_ISLAND" }, { "CART_GYM_FIELD_LIGHTNING_ISLAND" }, { "CART_GYM_FIELD_ICE_ISLAND" },
    { "BEAUTIFUL_BEACH" }, { "ROCKY_BEACH" }, { "WARM_BEACH" },
    { "BLACKTHORN_CITY", "ROUTE_45" },
  },
  maps = {
    -- Bridges: the deck cells { x0, y0, x1, y1 } of each two-level bridge
    -- (the cells its routine swaps that draw the deck).  Water under them in
    -- both states; the floors either end are one level.
    -- Pin: the bridge-level path north of the coast (cell 38,18) stands at
    -- 96; it accepts the one face the art draws 32 px too tall over it
    -- (27,22), against two faces and both west bridges that agree.
    ROUTE_47 = { pins = { { 38, 18, 96 } }, scale = 1,
      bridges = { { 43, 24, 50, 25 }, { 44, 18, 49, 19 }, { 20, 24, 25, 25 }, { 19, 16, 26, 17 } } },
    ROUTE_48 = { pins = {}, scale = 1 },
    -- Pins (playtest 2026-11-24, the jump ledges lay flat).  A ledge here
    -- jumps a whole wall cell, 16 px (voxel/Levels.lua's `ledge`).
    -- * The south ledges (rows 30 and 40, column 41) drop from the middle
    --   floor (28,39) to the bottom one (28,44), but the two stairs down
    --   from the 64 px floors (7,25 and 19,27) are drawn 48 px each, which
    --   made those two floors one level.  The ledges win; the west stair
    --   (4,18's floor down to the bottom) takes the difference.
    -- * The north-east ledge (row 10) drops from the plateau (40,5) to the
    --   112 px floor, but the plateau's one-cell stair down to the river
    --   (39,7) and the river's 16 px bank say the plateau is 112 too.  The
    --   river (33,2) stays 16 px under its banks; the stair takes it.
    YELLOW_FOREST = { pins = { { 4, 18, 64 }, { 28, 39, 16 }, { 28, 44, 0 }, { 40, 5, 128 }, { 33, 2, 96 } },
      scale = 1, bridges = { { 33, 16, 38, 17 } } },
    -- Pin: the floor inside the Route 42 entrance (cell 3,32) at 0, so no
    -- floor sinks under the player (the solver's levels are relative).
    MOUNT_MORTAR_1F_OUTSIDE = { pins = { { 3, 32, 0 } }, scale = 1 },
    MOUNT_MORTAR_2F_INSIDE = { pins = {}, scale = 1 },
    MOUNT_MORTAR_B1F = { pins = {}, scale = 1 },
    -- Ice Path (playtest 2026-11-26): only the stairs drop a floor; the
    -- walls stand 16 px over the highest floor beside them (caveWalls).
    ICE_PATH_1F = { pins = {}, scale = 1, floor0 = true },
    ICE_PATH_B1F = { pins = {}, scale = 1, floor0 = true },
    ICE_PATH_B2F_MAHOGANY_SIDE = { pins = {}, scale = 1, floor0 = true },
    ICE_PATH_B2F_BLACKTHORN_SIDE = { pins = {}, scale = 1, floor0 = true },
    ICE_PATH_B3F = { pins = {}, scale = 1, floor0 = true },
    -- Seafoam Islands (playtest 2026-12-03): the ice platforms stand a
    -- floor over the water and the stairs cut into their rims drop to it.
    -- The mod laid every floor at the water's level between rock boxes up
    -- to 48 px.  Rims a 4 px lip over the floor they ring (`rimLip`,
    -- compat/VoxelLevels.lua).
    SEAFOAM_ISLANDS_B1F = { pins = {}, scale = 1, floor0 = true, rimLip = 4 },
    SEAFOAM_ISLANDS_B2F = { pins = {}, scale = 1, floor0 = true, rimLip = 4 },
    SEAFOAM_ISLANDS_B3F = { pins = {}, scale = 1, floor0 = true, rimLip = 4 },
    SEAFOAM_ISLANDS_B4F = { pins = {}, scale = 1, floor0 = true, rimLip = 4 },
    -- Rugged Road (playtest 2026-11-27): Polished walks on its rock floors
    -- at several heights; the mod stood all the rock as one mesa, so the
    -- sand patches looked like pits and the bridge sank.  Pin: the floor
    -- at the Route 39 gate (cell 15,33) at 0.  The bridge (row 0 of the
    -- south map) crosses the path north, not water (`land`).
    RUGGED_ROAD_NORTH = { pins = {}, scale = 1 },
    RUGGED_ROAD_SOUTH = { pins = { { 15, 33, 0 } }, scale = 1,
      bridges = { { 15, 0, 22, 1, land = true } } },
    -- Snowtop Mountain (playtest 2026-12-07): its snow terraces lay flat.
    -- The sheet draws a raised floor's north edge as a dashed line on a
    -- one-side wall, never a face, and sets small stairs (0x186 0x187)
    -- into the line: the floor south of the line stands 16 px over the one
    -- north of it (`topWallStep`, voxel/Levels.lua's `steps`), and its
    -- tall stair through the rock band (7,16) climbs one step too.  Five
    -- floors, no contradiction.  Pins: the floor at the Rugged Road warp
    -- (9,27) at 0, and the snow outside the walls the player never
    -- reaches (the north band, the west and east strips, two pockets) at
    -- 0 too, the east strip south of row 14 a step up (its dashed edge at
    -- 32,22): no stair joins them to the rest.  The rock bands' faces
    -- order nothing here (voxel/Levels.lua's `faceRuns`).
    SNOWTOP_MOUNTAIN_INSIDE = { pins = { { 9, 27, 0 }, { 4, 0, 0 }, { 0, 0, 0 }, { 31, 0, 0 }, { 33, 0, 0 },
      { 35, 14, 16 }, { 2, 16, 0 }, { 15, 18, 0 } }, scale = 1, topWallStep = 16, upStairs = { 0x186, 0x187 } },
    -- The height audit's first batch (docs/dev/heights-audit-plan.md): no
    -- contradiction on these; the lowest floor stands at 0.
    ROUTE_42 = { pins = {}, scale = 1, floor0 = true },
    -- Violet Outskirts (playtest 2026-12-03): the grass plateau at the
    -- north entrance (cell 17,1) is Route 42's floor across the seam, 8 px
    -- over the rest of the map (16,7), which meets Violet City at 0.  Its
    -- rim is a ledge; the art's rim rows say 16 px, Route 42's pond shore
    -- says 8: the pins win.
    VIOLET_OUTSKIRTS = { pins = { { 16, 7, 0 }, { 17, 1, 8 } }, scale = 1, floor0 = true },
    MAGNET_TUNNEL_EAST = { pins = {}, scale = 1, floor0 = true },
    MAGNET_TUNNEL_WEST = { pins = {}, scale = 1, floor0 = true },
    -- Playtest (2026-11-30): the path climbs three flights from Route 23
    -- (its south edge, at 0) to the League's door.
    INDIGO_PLATEAU = { pins = {}, scale = 1, floor0 = true },
    -- Victory Road (playtest 2026-11-30): the bridge north of the entrance
    -- crosses a field of rocks from one raised floor to the other, but the
    -- mod laid it on the low floor.  It runs north-south (`ns`) over rocks
    -- (`rock`), cells 12-13 of rows 9-13.  Its rocks lie on the low floor,
    -- also right under a plateau's rim (`rocksLow`).
    VICTORY_ROAD_1F = { pins = {}, scale = 1, floor0 = true, rocksLow = true,
      bridges = { { 12, 9, 13, 13, ns = true, rock = true } } },
    -- The tunnel sheet's caves (playtest 2026-12-02): the low floor at 0,
    -- each plateau one face (16 px) over it.  Pins: where two plateaus
    -- meet, the art draws a face between floors the rims around them say
    -- are one level (1F 23,12; 2F 19,2 and 19,16; Lightning Island 5,2),
    -- and B1F draws a face south of the low floor at 19,2.  The rims win.
    ROCK_TUNNEL_1F = { pins = { { 23, 12, 16 } }, scale = 1, floor0 = true },
    ROCK_TUNNEL_B1F = { pins = { { 19, 2, 0 } }, scale = 1, floor0 = true },
    ROCK_TUNNEL_2F = { pins = { { 19, 2, 16 }, { 19, 16, 16 } }, scale = 1, floor0 = true },
    MAGNET_TUNNEL_INSIDE = { pins = {}, scale = 1, floor0 = true },
    SHAMOUTI_TUNNEL = { pins = {}, scale = 1, floor0 = true },
    LIGHTNING_ISLAND = { pins = { { 5, 2, 16 } }, scale = 1, floor0 = true },
    -- The Pokemon Mansion (2026-12-02): its rubble heaps one face (16 px)
    -- over the floor.
    POKEMON_MANSION_1F = { pins = {}, scale = 1, floor0 = true },
    POKEMON_MANSION_B1F = { pins = {}, scale = 1, floor0 = true },
    -- Diglett's Cave (playtest 2026-12-03): its corridors one level, the
    -- rims and the rock masses between them 16 px over it (`rockWalls`,
    -- compat/VoxelLevels.lua).  24 px hid the player in the corridors.  Its
    -- boulders stand on the corridor (`rocksLow`): by the highest floor
    -- beside them they stood on the rock masses and hid the item ball.
    DIGLETTS_CAVE = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16 },
    -- Mt. Silver (playtest 2026-12-04, docs/dev/mt-silver-epic-plan.md):
    -- the four rooms of Silver Cave, boulders on the floor they stand on.
    -- Pins: Room 1's outer rim stands two faces (32 px) over the corridors,
    -- as its faces on every side say, though the face round the cave mouth
    -- at 15,1 is drawn one face tall: the rim wins.  In Room 2 the plateau
    -- under the cave mouth at 13,21 (10,23) is drawn three faces under the
    -- floor north of it and three faces over the entrance's floor south of
    -- it, while the triple stair puts those two floors three faces apart:
    -- the north face (the cave mouth's) wins and the plateau stands at the
    -- entrance's height.  The ledge over the north-east cave mouth (19,0)
    -- stands seven faces over the floor east of it; the mouth's face is
    -- drawn three faces tall over the plateau the upper lake's stair
    -- reaches, which puts it two: the long face wins.
    SILVER_CAVE_ROOM_1 = { pins = { { 0, 0, 32 } }, scale = 1, floor0 = true, rocksLow = true },
    SILVER_CAVE_ROOM_2 = { pins = { { 10, 23, -32 }, { 19, 0, 112 } }, scale = 1, floor0 = true, rocksLow = true,
      edgeFaces = true },
    -- Red's summit: twice as tall (0, 32 and 64 px), so the last stair is
    -- a climb, and the rock no path reaches rises in peaks round it
    -- (compat/VoxelLevels.peaks); its void is the sea of clouds
    -- (compat/VoxelSummit.lua).
    SILVER_CAVE_ROOM_3 = { pins = { { 9, 28, 8 } }, scale = 2, floor0 = true, rocksLow = true,
      peaks = { first = 8, step = 22, max = 200, jag = 6, front = 16 } },
    -- Red's battlefield (cart/runtime/GymFieldData.lua): the platform at
    -- Room 3's height, its back corners' rock in tall peaks.  A field has
    -- no warps to walk from: every floor counts as walked (`allFloors`).
    CART_GYM_FIELD_SILVER = { pins = {}, scale = 2, floor0 = true, rocksLow = true,
      peaks = { first = 16, step = 34, max = 160, jag = 14, front = 16, allFloors = true } },
    SILVER_CAVE_ITEM_ROOMS = { pins = {}, scale = 1, floor0 = true, rocksLow = true },
    -- Cerulean Cave (playtest 2026-12-07): the crystals and rocks stood in
    -- pits, 16 px under the cave floor, and the corridor over the 1F
    -- stairs out of the water lay level with the platform below them.  Its
    -- floors take the art's heights, the rock masses no path reaches stand
    -- 16 px over the floor beside them (`solveReached`,
    -- compat/VoxelLevels.lua).  Pins: 1F's north corridor (12,2) stands
    -- the three rows of stairs (21,3) over the water (18,4), though the
    -- face under it is drawn one row tall: the stairs win.  B1F's pond
    -- (8,8) is at the lake's level; its shore was dropped and lifted the
    -- cave 8 px.
    CERULEAN_CAVE_1F = { pins = { { 12, 2, 48 }, { 18, 4, 0 } }, scale = 1, floor0 = true, rocksLow = true,
      rockWalls = 16, solveReached = true },
    CERULEAN_CAVE_2F = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16, solveReached = true },
    CERULEAN_CAVE_B1F = { pins = { { 8, 8, 0 } }, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16,
      solveReached = true },
    -- Quiet Cave (playtest 2026-12-07): Diglett's Cave's way.  Its paths
    -- are corridors of dark floor ($01) cut into a mass of raised cave
    -- floor ($13) no path reaches; the mod laid the mass at the corridors'
    -- level between rims 16 px tall, so the rock read as more corridors and
    -- the rims as loose walls.  The corridors take the art's heights (the
    -- two stairs up onto a raised floor with an item, 1F 14,29 and B2F
    -- 12,5; the pools a shore under the floor), the mass stands 16 px over
    -- the floor beside it.
    QUIET_CAVE_1F = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16, solveReached = true },
    QUIET_CAVE_B1F = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16, solveReached = true },
    QUIET_CAVE_B2F = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16, solveReached = true },
    QUIET_CAVE_B3F = { pins = {}, scale = 1, floor0 = true, rocksLow = true, rockWalls = 16, solveReached = true },
    -- Cinnabar Island (playtest 2026-12-03): the low floor by the Center
    -- and the docks at 0, each terrace a face higher.  Pins: the ledge row
    -- north of the mansion's terrace (cells 9-11, row 6) jumps between two
    -- floors the faces and stairs around them say are one level (32 px).
    -- The faces win.
    -- (2026-12-03) `noLids` ({ x, y, w, h }, tiles): the burnt mansion's
    -- ruin (voxel/big.lua) lays its own floor; the lid over its claimed
    -- tiles stood as a slab of the terrace above, across its walls.
    CINNABAR_ISLAND = { pins = { { 10, 4, 32 }, { 7, 7, 32 } }, scale = 1, floor0 = true,
      noLids = { { 8, 8, 12, 4 }, { 8, 12, 8, 4 } } },
    -- Faraway Island (playtest 2026-12-03): the rock climbs in terraces
    -- from the dock (16 px over the sea) to the jungle on top (80 px), each
    -- face 16 px, with stairs between them.  The mod stood every floor at
    -- one height, so the faces read as a maze of tall walls.  No pins: the
    -- art's faces and stairs agree everywhere.
    FARAWAY_ISLAND = { pins = {}, scale = 1 },
    CINNABAR_VOLCANO_1F = { pins = { { 0, 0, 16 }, { 9, 2, 32 }, { 18, 2, 16 }, { 2, 12, 0 } }, scale = 1, floor0 = true, ledges = true, pools = LAVA },
    CINNABAR_VOLCANO_B1F = { pins = { { 11, 2, 32 }, { 14, 2, 16 } }, scale = 1, floor0 = true, ledges = true, pools = LAVA },
    CINNABAR_VOLCANO_B2F = { pins = {}, scale = 1, floor0 = true, ledges = true, pools = LAVA },
    -- The Orange Islands' roofs (playtest 2026-12-03): the stairs up from
    -- the sea (row 11) to two terraces and the shrine's lawn on top, each
    -- one face (16 px) over the one below.  The mod stood the terraces as
    -- slabs at the faces' height, with the lawn under them.
    -- (2026-12-07) `scale = 2`: at 16 px a face the island still read flat
    -- from the sea; each face is 32 px now, the lawn 96 px over the stairs.
    -- `noLids`: the cave mouths (voxel/props.lua's ROOF_CAVE_MOUTH) stand
    -- on the floor in front; a lid at the face's height cut through them.
    FIRE_ISLAND_ROOF = { pins = {}, scale = 2, floor0 = true, noLids = { { 6, 14, 2, 2 }, { 12, 18, 2, 2 } } },
    ICE_ISLAND_ROOF = { pins = {}, scale = 2, floor0 = true, noLids = { { 6, 14, 2, 2 }, { 12, 18, 2, 2 } } },
    LIGHTNING_ISLAND_ROOF = { pins = {}, scale = 2, floor0 = true, noLids = { { 6, 14, 2, 2 }, { 12, 18, 2, 2 } } },
    -- Their battlefields (cart/runtime/GymFieldData.lua): the stands behind
    -- the court, a face (16 px) a tier.  Every floor counts as walked.
    CART_GYM_FIELD_FIRE_ISLAND = { pins = {}, scale = 1, floor0 = true },
    CART_GYM_FIELD_LIGHTNING_ISLAND = { pins = {}, scale = 1, floor0 = true },
    CART_GYM_FIELD_ICE_ISLAND = { pins = {}, scale = 1, floor0 = true },
    -- Beautiful Beach (playtest 2026-12-03): the coves of coast sand under
    -- the stairs (cells 20-23,16-17 and 4-7,22-25) are at the sea's level,
    -- the island's grass a face (16 px) over them.  The mod stood both at
    -- one height, so the stairs led nowhere.  `standAt`: the trees south
    -- of the east cove (cells 18-23, rows 18-21) stand on the island, not
    -- in the cove they touch, on the grass of cell 25,15 (not the cove's
    -- sand) (compat/VoxelLevels.lua).
    BEAUTIFUL_BEACH = { pins = {}, scale = 1, standAt = { { 18, 18, 23, 21, 16, { 25, 15 } } } },
    -- Rocky Beach and Warm Beach (the same playtest): their coves the same
    -- way, and Warm Beach's rock over the cave climbs two more faces.
    -- Rocky Beach's trees along the north shore (cells 6-13, rows 10-11)
    -- stand on the grass of cell 7,12, not on the sea the mod saw beside
    -- them.
    -- Playtest (2026-12-07): Rocky Beach's north beach (cells 23-39, rows
    -- 2-6) has a face drawn under it (row 7), but it touches the sea, so it
    -- stood at the sea's level and the face lay flat under the trees.
    -- gpicart's pick: the beach a face (16 px) over the grass, and the trees
    -- between them gone (`noStamps`, compat/VoxelLevels.lua) up to the
    -- forest's edge (column 30); their cells take the path's grass.
    ROCKY_BEACH = { pins = { { 25, 4, 32 } }, scale = 1, noStamps = { { 22, 7, 29, 9 } },
      standAt = { { 6, 10, 13, 11, 16, { 7, 12 } }, { 23, 8, 29, 9, 16, { 23, 11 } } } },
    WARM_BEACH = { pins = {}, scale = 1 },
    -- Route 45 (playtest 2026-12-07): the route climbs down from Blackthorn
    -- City to Route 46 by jump ledges, the river beside it by waterfalls.
    -- The mod laid every floor at one height, the ledges as rails and the
    -- waterfalls as boxes standing out of the flat river.  The art's
    -- ledges do not add up (four ledges down the east side reach the floor
    -- that one ledge reaches on the west), so the floors are pinned: each
    -- ledge is at least one 16 px step, the longest way down sets the
    -- floors (13 steps: the top 208 px over the exit to Route 46, at 0),
    -- and a ledge on a shorter way drops more than one step.  The river is
    -- pinned too, each stretch under its banks and the bridges over it,
    -- falling at the waterfalls (and under three bridges).  Blackthorn,
    -- whose only connection is the route's north end, stands at the top
    -- (its floor joins the route's top floor across the seam), its pond at
    -- the river's 192.  The rock no path reaches rises in peaks over the
    -- floor beside it; the rims and the cells the ledges jump keep their
    -- heights (`rockOnly`, compat/VoxelLevels.lua).
    ROUTE_45 = { pins = {
      -- floors, north to south
      { 14, 0, 208 }, { 14, 10, 192 }, { 12, 16, 176 }, { 20, 16, 176 }, { 12, 20, 160 }, { 4, 24, 144 },
      { 14, 30, 128 }, { 4, 30, 112 }, { 14, 46, 96 }, { 8, 42, 80 }, { 14, 54, 64 }, { 4, 56, 64 },
      { 10, 60, 48 }, { 20, 60, 48 }, { 2, 64, 48 }, { 10, 62, 32 }, { 12, 72, 16 }, { 0, 78, 0 },
      -- the river, north to south, and the pond at its mouth
      { 11, 0, 192 }, { 9, 9, 128 }, { 9, 29, 96 }, { 11, 36, 80 }, { 11, 40, 64 }, { 9, 53, 48 },
      { 7, 60, 16 }, { 9, 70, 16 }, { 7, 75, -16 }, { 7, 86, -16 } },
      -- the river stepping down beside the east terraces (rows 8-23) and
      -- out from under the second and fourth bridges, not all at once
      waterAt = { { 9, 8, 12, 13, 176 }, { 9, 14, 12, 19, 160 }, { 9, 20, 12, 23, 144 }, { 9, 28, 12, 29, 128 },
        { 7, 52, 12, 53, 64 } },
      scale = 1, solveReached = true,
      peaks = { first = 16, step = 12, max = 80, jag = 4, front = 16, rockOnly = true } },
    BLACKTHORN_CITY = { pins = {}, scale = 1, solveReached = true,
      peaks = { first = 16, step = 12, max = 80, jag = 4, front = 16, rockOnly = true } },
  },
  -- Maps solved and reported but drawn by the mod's own heights in 3D
  -- (a map being brought up): { ID = true }.
  off = {},
}
