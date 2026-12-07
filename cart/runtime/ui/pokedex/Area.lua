-- The Pokedex's Area page (engine/pokedex/area.asm: Pokedex_Area,
-- Pokedex_ReloadValidLocations, Pokedex_CycleToKnownArea,
-- Pokedex_GetMonLocations, Pokedex_SetWildLandmark, Pokedex_GetAreaOAM and
-- the PHB_Area* HBlank functions; docs/dev/pokedex-plan.md, PR 4;
-- redrawn by docs/dev/pokedex-restyle-plan.md, PR 3).
-- Plain Lua, tested without LOVE.
--
--   the map     DexTilemap_Johto, _Kanto or _Orange with SCX 0 and SCY 9
--               (the map rows; the restyle's bar and footer cover the rest)
--   the lists   Morning, Day, Night, Surfing, Old Rod, Good Rod, Super Rod,
--               Headbutt, Brick Break (the cart is not FAITHFUL), Bug
--               Contest, Roaming: where the species (and its form; a
--               cosmetic form only by species) lives, one nest per landmark
--   nests       bank 1 $3f in OBJ 3 at the landmark's (y - 5, x - 4); the
--               nest on the player's map in OBJ 2 (the highlight)
--   the frame   pokedex/AreaView.lua (restyle PR 3): the entry's bar, the
--               list's name on a pill, "A" and "SEL Region" in a footer,
--               "Area Unknown" over the map
--   controls    A the next list with nests, SELECT the next region the
--               player has unlocked (Kanto after the Hall of Fame, the
--               Orange Islands once Shamouti has been seen), START the next
--               form, UP and DOWN the next species, LEFT and RIGHT the ring
--
-- The ROM's nest table and its HBlank multiplexing (fifteen OAM slots
-- rewritten down the screen) become one sprite per nest past slot 39.
local Area = {}

Area.TYPES = {
  "Morning", "Day", "Night", "Surfing", "Old Rod", "Good Rod", "Super Rod",
  "Headbutt", "Brick Break", "Bug Contest", "Roaming",
}
-- The DexNav's pages (DexNav.PAGES) behind each list.  GRASS_EVE is not a
-- list: the ROM shows Day in the evening.
Area.PAGE_TYPE = {
  GRASS_MORN = 1, GRASS_DAY = 2, GRASS_NITE = 3, SURF = 4, OLD_ROD = 5, GOOD_ROD = 6,
  SUPER_ROD = 7, HEADBUTT = 8, ROCK_SMASH = 9,
}
Area.CONTEST, Area.ROAMING = 10, 11
-- Grass and surf take the region of the table the map is in
-- (GetWildLocations, any region); the rest the landmark's.
Area.TABLE_REGION = { [1] = true, [2] = true, [3] = true, [4] = true }
Area.REGIONS = { "johto", "kanto", "orange" }
Area.REGION_OF = { JOHTO = 1, KANTO = 2, ORANGE = 3 }
Area.TOD_TYPE = { MORN = 1, DAY = 2, EVE = 2, NITE = 3 }
Area.CONTEST_MAP = "NATIONAL_PARK"

-- The map and the nests (area.asm).
Area.MAP_SCY = 9
Area.NEST_TILE = 0x3f
Area.NEST_ATTR = 0x08 + 3
Area.HIGHLIGHT_ATTR = 0x08 + 2
Area.NEST_SLOT = 40
Area.HIGHLIGHT_SLOT = 6

-- The region of a landmark index: KANTO_LANDMARK (Pallet Town) and
-- SHAMOUTI_LANDMARK (Shamouti Island) split the list.
function Area.regionOf(index, marks)
  index = index or 0
  if marks.SHAMOUTI_ISLAND and index >= marks.SHAMOUTI_ISLAND then return 3 end
  if marks.PALLET_TOWN and index >= marks.PALLET_TOWN then return 2 end
  return 1
end

-- Every place a species lives, by list.  src:
--   maps        the map ids to read, in order
--   pages(id)   the DexNav's pages of a map (DexNav.pages)
--   landmark(id) the map's landmark record { index, x, y } or nil
--   regionOf(index) a landmark's region (1-3)
--   tableRegion(id) the region of the map's wild table (1-3) or nil
--   contest     the Bug Contest's rows { species, form }
--   roamers     the roamers { species, map, form }
-- Returns index[type] = list of { species, form, landmark, region, map }.
function Area.collect(src)
  local index = {}
  for t = 1, #Area.TYPES do index[t] = {} end
  local function add(t, species, form, mapId)
    local mark = src.landmark(mapId)
    if not (mark and species) then return end
    local region = src.regionOf(mark.index)
    if Area.TABLE_REGION[t] and src.tableRegion then region = src.tableRegion(mapId) or region end
    local list = index[t]
    list[#list + 1] = { species = species, form = form, landmark = mark, region = region, map = mapId }
  end
  for _, mapId in ipairs(src.maps or {}) do
    for _, page in ipairs(src.pages(mapId) or {}) do
      local t = Area.PAGE_TYPE[page.id]
      if t then
        for _, row in ipairs(page.rows or {}) do add(t, row.species, row.form, mapId) end
      end
    end
  end
  for _, row in ipairs(src.contest or {}) do add(Area.CONTEST, row.species, row.form, Area.CONTEST_MAP) end
  for _, mon in ipairs(src.roamers or {}) do
    if mon.species and mon.map then add(Area.ROAMING, mon.species, mon.form, mon.map) end
  end
  return index
end

-- DexCompareWildForm: a cosmetic form matches by species, any other by
-- form (nil is the plain one).
function Area.matcher(species, variant, cosmetic)
  return function(entry)
    if entry.species ~= species then return false end
    return cosmetic or entry.form == variant
  end
end

-- The nests of one list in one region: one per landmark, in the order
-- found.  `playerMap` gives the highlight (the nest of the player's map),
-- which is taken out of the list.
function Area.nests(index, t, region, match, playerMap)
  local out, seen, highlight = {}, {}, nil
  for _, e in ipairs(index[t] or {}) do
    if e.region == region and match(e) then
      if e.map == playerMap and not highlight then highlight = e.landmark end
      seen[e.landmark.index] = seen[e.landmark.index] or e.landmark
    end
  end
  local order = {}
  for _, e in ipairs(index[t] or {}) do
    local mark = seen[e.landmark.index]
    if mark and mark ~= highlight and not order[mark] then
      order[mark] = true
      out[#out + 1] = mark
    end
  end
  return out, highlight
end

-- wDexAreaRegionLocations: valid[t][region] when the list has a nest
-- there, for the regions `unlocked` allows.
function Area.valid(index, match, unlocked)
  local valid = {}
  for t = 1, #Area.TYPES do
    valid[t] = {}
    for _, e in ipairs(index[t] or {}) do
      if unlocked[e.region] and match(e) then valid[t][e.region] = true end
    end
  end
  return valid
end

-- Pokedex_CountLocations: the lists with a nest in `region` (any region
-- when nil).
function Area.count(valid, region)
  local n = 0
  for t = 1, #Area.TYPES do
    local row = valid[t] or {}
    if region then
      if row[region] then n = n + 1 end
    elseif next(row) then
      n = n + 1
    end
  end
  return n
end

-- Pokedex_CycleToKnownArea: from list `t` on, the first with a nest in
-- `region`, or nil.
function Area.cycle(valid, region, t)
  for i = 0, #Area.TYPES - 1 do
    local at = (t - 1 + i) % #Area.TYPES + 1
    if (valid[at] or {})[region] then return at end
  end
  return nil
end

-- mode = { region, type, last, unknown }.

-- Pokedex_ReloadValidLocations' end: the last list used, or the next one
-- with nests.
function Area.reset(valid, mode)
  local t = Area.cycle(valid, mode.region, mode.last or mode.type)
  if t then
    mode.type, mode.unknown = t, false
  else
    mode.type, mode.unknown = mode.last or mode.type, true
  end
  return mode
end

-- A: the next list with nests, remembered for the next species.  Nothing
-- with one list or none.
function Area.pressA(valid, mode)
  if Area.count(valid, mode.region) <= 1 then return false end
  local t = Area.cycle(valid, mode.region, mode.type % #Area.TYPES + 1)
  if t then
    mode.type, mode.last, mode.unknown = t, t, false
  else
    mode.unknown = true
  end
  return true
end

-- SELECT: the next region `unlocked` allows, back to Johto past the last.
-- Nothing when no region has a nest.
function Area.pressSelect(valid, mode, unlocked)
  if Area.count(valid, nil) == 0 then return false end
  local region = mode.region + 1
  if region > #Area.REGIONS or not unlocked[region] then region = 1 end
  mode.region = region
  local t = Area.cycle(valid, region, mode.type)
  if t then
    mode.type, mode.unknown = t, false
  else
    mode.unknown = true
  end
  return true
end

-- ------------------------------------------------------------ the layout

-- The map under the restyle's bar (docs/dev/pokedex-restyle-plan.md,
-- decision 11): the region's tilemap from line 20 and the nests, through
-- the tile compositor.  The bar, the footer and "Area Unknown" are
-- pokedex/AreaView.lua's.  view: ui, charmap, region (1-3), unknown, nests,
-- highlight.
function Area.layout(view, screen, P)
  local ui = view.ui or {}
  if view.charmap then screen:setCharmap(view.charmap) end
  screen.windowOn, screen.wx, screen.wy = false, 0, 144
  screen.scx, screen.scy = 0, Area.MAP_SCY
  screen.interrupts = {}
  P.loadVram(screen)
  P.palettes(screen, ui)
  P.placeTilemap(screen, (ui.tilemaps or {})[Area.REGIONS[view.region] or "johto"] or { tiles = {}, attrs = {} },
    ui.width)
  -- DexAreaPals: BG3-BG7.
  for slot, pal in pairs((ui.pals or {}).area or {}) do screen.bgPals[slot] = pal end
  screen.objRows = {}
  for y = 2, 17 do screen.objRows[y] = true end
  if not view.unknown then
    if view.highlight then
      screen:sprite(Area.HIGHLIGHT_SLOT, view.highlight.y + 16 - 5, view.highlight.x + 8 - 4,
        Area.NEST_TILE, Area.HIGHLIGHT_ATTR)
    end
    for i, mark in ipairs(view.nests or {}) do
      screen:sprite(Area.NEST_SLOT + i - 1, mark.y + 16 - 5, mark.x + 8 - 4, Area.NEST_TILE, Area.NEST_ATTR)
    end
    screen.lastSlot = math.max(39, Area.NEST_SLOT + #(view.nests or {}) - 1)
  end
  return screen
end

return Area
