-- The town map's squares and the places each one names
-- (docs/dev/pokegear-free-cursor-plan.md, "The coverage table").
--
-- The Pokégear's map is 18 by 14 squares of 8 px (the tilemap's columns 1
-- to 18, rows 3 to 16).  A landmark is one point; a route drawn over four
-- squares has its point in one.  This module answers, for a region, which
-- landmarks every square belongs to, so a free cursor can name a route
-- wherever on it it stands.
--
-- Built at load from the region's tilemap in the cache, never stored:
--
--   1. every landmark keeps the square its point is in (its home); several
--      points in one square stack there, in the table's order;
--   2. the squares whose tile is a road, a town, a cave, a forest, a sea
--      route... (MapCells.DRAWN) are filled breadth first from every home
--      at once, so each drawn square takes the landmark nearest along the
--      drawing (the first of a stack only);
--   3. MapCells.OVERRIDES, by hand, for what the fill gets wrong.  An
--      override names a square and the landmarks it holds (none: empty).
--
-- A landmark an override moves out of its point's square has its home on
-- the first square that names it.  Plain Lua, no LOVE.
local MapCells = {}

MapCells.W, MapCells.H = 18, 14
-- The tilemap's first column and row (PG.MAP_COLS.first, PG.MAP_ROWS.first).
MapCells.COL0, MapCells.ROW0 = 1, 3
-- The tilemap's width in tiles (the screen's).
MapCells.STRIDE = 20

-- TownMapGFX's tiles that are part of a route, a town or a place.  The rest
-- is land, coast, sea and the region's name.
--   $05 $15 $23 $24 $25          roads (bend, straight, ends, crossing)
--   $0b                          a town or city
--   $0c $0d $0e $0f $1b $2b $2d  a cave, a building, a forest, a lake...
--   $06 $07 $16 $17 $26 $27      the long grey road (Victory Road's)
--   $08 $09 $18 $19 $28 $29      the sea routes' blue lines
--   $1a $1c $1d $34 $35          whirlpools and rocks on sea routes
--   $1e $1f $2e $2f              Mt. Silver
--   $2a                          a bridge
--   $30 $31 $32 $33 $36          islands' rocks, a path through grass
MapCells.DRAWN = {}
for _, t in ipairs({ 0x05, 0x06, 0x07, 0x08, 0x09, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f,
    0x15, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f,
    0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2a, 0x2b, 0x2d, 0x2e, 0x2f,
    0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36 }) do
  MapCells.DRAWN[t] = true
end

-- The hand-written corrections, per region: { x, y, key, ... } (x 0 to 17,
-- y 0 to 13), the square's landmarks, the main one first.  Written from
-- tools/mapcells_dump.lua's grids.
MapCells.OVERRIDES = {
  johto = {
    -- Ecruteak: the golden trees north of the city are Bellchime Trail and
    -- Tin Tower; the roads either side are Route 38's and Route 42's.
    { 6, 0, "TIN_TOWER" }, { 7, 0, "TIN_TOWER" }, { 8, 0, "TIN_TOWER" },
    { 7, 1, "BELLCHIME_TRAIL" }, { 8, 1, "BELLCHIME_TRAIL" },
    { 7, 2, "ECRUTEAK_CITY", "BURNED_TOWER" },
    { 6, 2, "ROUTE_38" }, { 8, 2, "ROUTE_42" },
    -- Mahogany to Blackthorn, Blackthorn's stack town first, Route 45 south.
    { 13, 2, "ROUTE_44" },
    { 15, 2, "BLACKTHORN_CITY", "ICE_PATH" },
    { 15, 3, "ROUTE_45" }, { 16, 3, "SILVER_CAVE" },
    -- Olivine: the Lighthouse on the road's end west of the city.
    { 2, 4, "LIGHTHOUSE" }, { 3, 4, "OLIVINE_CITY" },
    -- Route 36 from the park to Violet; Dark Cave's two mouths.
    { 6, 4, "ROUTE_36" },
    { 12, 4, "DARK_CAVE" }, { 14, 4, "DARK_CAVE" },
    -- Route 32 runs south from Violet to Union Cave.
    { 9, 5, "ROUTE_32" }, { 9, 6, "ROUTE_32" },
    { 9, 9, "ROUTE_32" }, { 9, 10, "ROUTE_32" }, { 9, 11, "ROUTE_32" },
    -- Route 30 from Cherrygrove to the corner where Route 31 starts.
    { 11, 5, "ROUTE_30" }, { 11, 8, "ROUTE_30" },
    -- Route 46 north from Route 29.
    { 14, 6, "ROUTE_46" },
    -- The sea west of Goldenrod: Whirl Islands' whirlpools, Route 35's
    -- coast, Route 34's coast round to Stormy Beach.
    { 1, 7, "WHIRL_ISLANDS" }, { 3, 7, "WHIRL_ISLANDS" },
    { 4, 7, "ROUTE_35_COAST" }, { 5, 7, "ROUTE_35" },
    { 3, 10, "ROUTE_34_COAST" }, { 4, 10, "ROUTE_34_COAST" },
    { 5, 11, "ROUTE_34" },
    -- Ilex Forest's trees.
    { 6, 11, "ILEX_FOREST" }, { 6, 13, "ILEX_FOREST" },
    -- Route 32's coast below Cherrygrove Bay.
    { 10, 10, "ROUTE_32_COAST" },
    -- Route 29 all the way from Cherrygrove to New Bark.
    { 12, 9, "ROUTE_29" }, { 15, 9, "ROUTE_29" },
  },
  kanto = {
    -- Pewter to Cerulean: Routes 3 and 4 either side of Mt. Moon; Route 9.
    { 6, 2, "ROUTE_3" }, { 9, 2, "ROUTE_4" }, { 13, 2, "ROUTE_9" },
    -- Route 2 through Viridian Forest; Diglett's Cave's west mouth.
    { 5, 3, "ROUTE_2" }, { 6, 3, "DIGLETTS_CAVE" },
    { 4, 5, "VIRIDIAN_FOREST" }, { 6, 5, "VIRIDIAN_FOREST" },
    -- Route 16 west of Celadon, Route 17 south of it.
    { 6, 4, "ROUTE_16" }, { 8, 4, "ROUTE_16" }, { 8, 5, "ROUTE_17" },
    -- Saffron's east and Vermilion's east: Routes 8 and 11; Diglett's
    -- Cave's east mouth before the Underground Path.
    { 13, 4, "ROUTE_8" }, { 13, 6, "ROUTE_11" },
    { 13, 5, "DIGLETTS_CAVE", "UNDERGROUND_PATH" },
    -- Route 12 south of Lavender.
    { 16, 5, "ROUTE_12" },
    -- The Safari Zone's trees; Route 19 south of Fuchsia.
    { 12, 9, "SAFARI_ZONE" }, { 10, 11, "ROUTE_19" },
    -- Route 21 from Pallet to Cinnabar, Route 20 east of Cinnabar.
    { 5, 10, "ROUTE_21" }, { 5, 12, "ROUTE_21" }, { 6, 13, "ROUTE_20" },
  },
  orange = {
    -- The way to Faraway Island (sea until it was visited, PG's
    -- hideFaraway).
    { 0, 9, "FARAWAY_ISLAND" }, { 1, 9, "FARAWAY_ISLAND" }, { 2, 9, "FARAWAY_ISLAND" },
    { 3, 9, "FARAWAY_ISLAND" }, { 4, 9, "FARAWAY_ISLAND" }, { 4, 10, "FARAWAY_ISLAND" },
    { 4, 11, "FARAWAY_ISLAND" }, { 4, 12, "FARAWAY_ISLAND" }, { 4, 13, "FARAWAY_ISLAND" },
  },
}

-- The square a landmark's point is in: its pixel position on the screen
-- (the cursor's centre), the map card unshifted.  nil off the map.
function MapCells.cellOf(px, py)
  if type(px) ~= "number" or type(py) ~= "number" then return nil end
  local x = math.floor(px / 8) - MapCells.COL0
  local y = math.floor(py / 8) - MapCells.ROW0
  if x < 0 or y < 0 or x >= MapCells.W or y >= MapCells.H then return nil end
  return x, y
end

-- A square's centre in screen pixels, the same space as a landmark's x, y.
function MapCells.centre(x, y)
  return (x + MapCells.COL0) * 8 + 4, (y + MapCells.ROW0) * 8 + 4
end

-- The tile at square (x, y) of a region's tilemap (the cache's 20 x 18
-- bytes, attributes in the top two bits).
function MapCells.tile(map, x, y)
  local raw = map and map[(y + MapCells.ROW0) * MapCells.STRIDE + x + MapCells.COL0 + 1] or 0
  return raw % 0x40
end

-- `map` the region's tilemap, `landmarks` { { key, x, y, index } } (the
-- region's, any order), `overrides` { { x, y, key, ... } }.  Answers
-- cells[y][x] = { key, ... } (y, x from 0) and home[key] = { x, y }.
function MapCells.build(map, landmarks, overrides)
  local W, H = MapCells.W, MapCells.H
  local cells = {}
  for y = 0, H - 1 do
    cells[y] = {}
    for x = 0, W - 1 do cells[y][x] = {} end
  end
  local list = {}
  for _, l in ipairs(landmarks or {}) do list[#list + 1] = l end
  table.sort(list, function(a, b) return (a.index or 0) < (b.index or 0) end)

  -- 1. The points.
  local queue, owner = {}, {}
  local known = {}
  for _, l in ipairs(list) do
    local x, y = MapCells.cellOf(l.x, l.y)
    if x then
      known[l.key] = true
      local stack = cells[y][x]
      if #stack == 0 then
        queue[#queue + 1] = { x, y }
        owner[y * W + x] = l.key
      end
      stack[#stack + 1] = l.key
    end
  end

  -- 2. The fill over drawn squares, from every point at once.
  local head = 1
  while head <= #queue do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    local key = owner[y * W + x]
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      if nx >= 0 and ny >= 0 and nx < W and ny < H and owner[ny * W + nx] == nil
          and MapCells.DRAWN[MapCells.tile(map, nx, ny)] then
        owner[ny * W + nx] = key
        cells[ny][nx] = { key }
        queue[#queue + 1] = { nx, ny }
      end
    end
  end

  -- 3. The overrides.
  for _, o in ipairs(overrides or {}) do
    local x, y = o[1], o[2]
    if cells[y] and cells[y][x] then
      local keys = {}
      for i = 3, #o do
        if known[o[i]] then keys[#keys + 1] = o[i] end
      end
      cells[y][x] = keys
    end
  end

  -- The homes: the point's square if it still names the landmark, else the
  -- first square that does.
  local home = {}
  for _, l in ipairs(list) do
    local x, y = MapCells.cellOf(l.x, l.y)
    if x then
      for _, k in ipairs(cells[y][x]) do
        if k == l.key then home[l.key] = { x = x, y = y } end
      end
    end
  end
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      for _, k in ipairs(cells[y][x]) do
        if not home[k] then home[k] = { x = x, y = y } end
      end
    end
  end
  return { cells = cells, home = home }
end

-- The keys of a square that `visible(key)` lets through, in order.
function MapCells.visible(table_, x, y, visible)
  local row = table_ and table_.cells[y]
  local out = {}
  for _, k in ipairs(row and row[x] or {}) do
    if not visible or visible(k) then out[#out + 1] = k end
  end
  return out
end

-- A landmark's place in its home square's visible list (1 when it is not
-- there).
function MapCells.pickOf(table_, key, visible)
  local h = table_ and table_.home[key]
  if not h then return 1 end
  for i, k in ipairs(MapCells.visible(table_, h.x, h.y, visible)) do
    if k == key then return i end
  end
  return 1
end

-- A region's table from the cache: `ui` pokegear_ui, `entries` the
-- landmarks by key ({ index, x, y }), `first`, `last` the region's index
-- range.
function MapCells.forRegion(ui, entries, region, first, last)
  local list = {}
  for key, e in pairs(entries or {}) do
    if e.index and first and last and e.index >= first and e.index <= last then
      list[#list + 1] = { key = key, x = e.x, y = e.y, index = e.index }
    end
  end
  return MapCells.build((ui and ui.maps or {})[region], list, MapCells.OVERRIDES[region])
end

-- The dump: a grid of one character a square, a legend.  `legend` gets
-- the characters by key.  '.' land or sea, '?' drawn but nobody's, '*'
-- after a character: a stack.
MapCells.LETTERS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#$%&+=@^~<>"
function MapCells.dump(map, t, order)
  local char = {}
  for i, key in ipairs(order) do char[key] = MapCells.LETTERS:sub(i, i) end
  local lines = { "    " }
  local digits = "0123456789abcdefgh"
  for x = 0, MapCells.W - 1 do lines[1] = lines[1] .. digits:sub(x + 1, x + 1) .. " " end
  for y = 0, MapCells.H - 1 do
    local row = { ("%2d  "):format(y) }
    for x = 0, MapCells.W - 1 do
      local keys = t.cells[y][x]
      local c
      if #keys == 0 then
        c = MapCells.DRAWN[MapCells.tile(map, x, y)] and "? " or ". "
      else
        c = (char[keys[1]] or "!") .. (#keys > 1 and "*" or " ")
      end
      row[#row + 1] = c
    end
    lines[#lines + 1] = table.concat(row)
  end
  local legend = {}
  for _, key in ipairs(order) do
    local h = t.home[key]
    legend[#legend + 1] = ("%s %s %s"):format(char[key], key, h and ("(%d,%d)"):format(h.x, h.y) or "UNREACHABLE")
  end
  for y = 0, MapCells.H - 1 do
    for x = 0, MapCells.W - 1 do
      local keys = t.cells[y][x]
      if #keys > 1 then legend[#legend + 1] = ("stack (%d,%d): %s"):format(x, y, table.concat(keys, ", ")) end
    end
  end
  return table.concat(lines, "\n"), table.concat(legend, "\n")
end

return MapCells
