-- Every distinct house drawing on Polished's maps, for the cart's generated
-- 3D models (compat/VoxelHouses.lua), found in the cache's maps
-- (Convert.lua runs it at every boot; the audit's M5:
-- nothing derived from the ROM is committed).  tools/voxel_houses.lua runs
-- the same scan from the command line.
--
-- A house is found from its roof's top row (a run of roof tiles pinned
-- `roof` in the tileset's shape file with no roof above), cut where houses
-- stand side by side, and taken down over its roof rows and its wall rows to
-- the next roof (a house right behind it), with a side column of blocked
-- unpinned tiles (its edge) when there is one; doors and windows inside the
-- box come with it.  The rows from the top that are mostly roof are the
-- roof; the rest is the facade.  A box that is less than FILL roof or wall,
-- has no roof or no facade, or is smaller than 4 x 3 tiles, is skipped.
-- Each tile is written as source tile (bank * 256 + VRAM tile) * 256 + its
-- attributes without the bank (palette, flips, priority), the key the cart's
-- conversion gives one tile id per.  A box with walkable tiles above its
-- last collision row (a door's) is skipped: the model would cover a street.
-- Drawings are deduplicated per tileset; compat/VoxelHouses.lua builds the
-- model at run time.  The big buildings it cannot find (voxel/big.lua,
-- phase 28) are added by hand at the end.
local HouseScan = {}

-- What the scan reports (dropped and replaced drawings), and HOUSES_DEBUG's
-- map ("all" for every map): set by tools/voxel_houses.lua; silent at import.
HouseScan.log = nil
HouseScan.debug = nil
-- The buildings the last build() found and could not make a house of:
-- { map, box = { x, y, w, h } in tiles, open = walkable tiles inside }.
HouseScan.lost = {}
-- The doors into a roofed map with no house over them (doorlessOf).
HouseScan.doorless = {}
local function report(text)
  if HouseScan.log then HouseScan.log(text) end
end

local tilesets, maps, Shapes, loader
local FILL = 0.8
local SIGN = { 0x46, 0x47, 0x56, 0x57 }
-- voxel/signs.lua, loaded once per build (the other boards).
local signsList
local function signList()
  if signsList == nil then
    local ok, t = pcall(loader, "cart.runtime.voxel.signs")
    signsList = ok and type(t) == "table" and t or {}
  end
  return signsList
end


-- Polished's walkable collision codes (tools/voxel_suggest.py's list).
local WALKABLE = {}
for _, c in ipairs({ 0x00, 0x01, 0x18, 0x14, 0x24, 0x27, 0x29, 0x70, 0x71, 0x72, 0x76, 0x7a, 0x7b, 0x7e,
  0xa0, 0xa1, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xb0, 0xb1, 0xb2, 0xb3 }) do WALKABLE[c] = true end

local function classes(id)
  local shape = Shapes.FILES[id] and loader("cart.runtime.voxel." .. Shapes.FILES[id])
  if not shape then return nil end
  local kind, signs = {}, {}
  local function baseOf(class)
    if class == "roof" or class == "wall" then return class end
    local def = shape.classes and shape.classes[class]
    if def and (def.base == "roof" or def.base == "wall") then return def.base end
  end
  for class, tiles in pairs(shape.pins or {}) do
    local b = baseOf(class) or "other"
    for _, t in ipairs(tiles) do
      kind[t] = b
      if class == "sign" then signs[t] = true end
    end
  end
  local starts = {}
  for _, t in ipairs(shape.houseStarts or {}) do starts[t] = true end
  -- A band of roof tiles drawn across a front, between two storeys
  -- (`houseBands`): under the walls it is still the same house.
  local bands = {}
  for _, t in ipairs(shape.houseBands or {}) do bands[t] = true end
  return kind, signs, starts, bands, shape.sharesSheet
end

-- Tile i (1-16) of block b: source tile * 256 + the attributes without
-- the bank, what tells the cart's tile ids apart (Tilesets.planInOrder's key).
local function tileKey(ts, b, i)
  local block = ts.blocks[b + 1] or {}
  local attrs = ts.attributes and ts.attributes[b + 1] or {}
  local a = attrs[i] or 0
  local banked = math.floor(a / 8) % 2 == 1
  return ((block[i] or 0) + (banked and 256 or 0)) * 256 + a - (banked and 8 or 0)
end
HouseScan.tileKey = tileKey

-- The source tile grid of a map: (width * 4) x (height * 4).
local function grid(map, ts)
  local w, h = map.width * 4, map.height * 4
  local g, blocked = {}, {}
  for by = 0, map.height - 1 do
    for bx = 0, map.width - 1 do
      local b = map.blocks[by * map.width + bx + 1] or 0
      local coll = ts.collision and ts.collision[b + 1] or {}
      for i = 1, 16 do
        local x, y = bx * 4 + (i - 1) % 4, by * 4 + math.floor((i - 1) / 4)
        g[y * w + x] = tileKey(ts, b, i)
        local q = coll[math.floor(((i - 1) % 4) / 2) + math.floor(math.floor((i - 1) / 4) / 2) * 2 + 1] or 0
        blocked[y * w + x] = not WALKABLE[q]
      end
    end
  end
  return g, w, h, blocked
end

-- The big buildings' boxes (phase 28): no automatic house takes one of
-- their columns as its side edge.
-- Playtest (2026-12-03): the 2D vs 3D photo audits passed Route 12's gate
-- and the Safari Zone hub's gate (their fronts lay flat in 3D), judged by
-- eye from far-off shots.  A front no house of the scan takes in lies flat
-- whatever the pictures show, so the scan lists them: on an outdoor map, a
-- group of wall tiles (4-connected) at least 4 wide, 2 tall and 8 tiles,
-- none of them in a house the scan found (`units`), a front over a seam
-- (`fronts`) or a big building's box.  tools/voxel_houses.lua prints them
-- and tests/polished_cart_voxel_test.lua fails on one that
-- tools/voxel_facades_allow.txt does not list (a cliff, a sea wall, a
-- building Gmarc's own model stands on).
local OUTDOOR = { ROUTE = true, TOWN = true }
local function orphansOf(grids, mapIds, reserved)
  local out = {}
  for _, mapId in ipairs(mapIds) do
    local gr, env = grids[mapId], maps[mapId].environment
    if gr and OUTDOOR[env] then
      local w, h, covered, seen = gr.w, gr.h, {}, {}
      local function mark(box)
        for y = box[2], box[4] do
          for x = box[1], box[3] do covered[y * w + x] = true end
        end
      end
      for _, u in ipairs(gr.units) do mark(u) end
      for _, f in ipairs(gr.fronts) do mark(f) end
      for p = 0, w * h - 1 do
        if not seen[p] and not covered[p] and gr.part(p) == "wall" then
          local stack, n, x0, y0, x1, y1, taken = { p }, 0, math.huge, math.huge, -1, -1, false
          seen[p] = true
          while #stack > 0 do
            local q = table.remove(stack)
            local x, y = q % w, math.floor(q / w)
            n = n + 1
            x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
            if reserved[mapId .. ":" .. x .. "," .. y] then taken = true end
            for _, o in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
              local nx, ny = x + o[1], y + o[2]
              local r = ny * w + nx
              if nx >= 0 and ny >= 0 and nx < w and ny < h and not seen[r] then
                if covered[r] then taken = true
                elseif gr.part(r) == "wall" then
                  seen[r] = true
                  stack[#stack + 1] = r
                end
              end
            end
          end
          local bw, bh = x1 - x0 + 1, y1 - y0 + 1
          if not taken and bw >= 4 and bh >= 2 and n >= 8 then
            out[#out + 1] = { map = mapId, ts = gr.ts, box = { x0, y0, bw, bh }, n = n }
          end
        end
      end
    end
  end
  return out
end

-- Playtest (2026-12-03): Valencia Island's houses stood as Gmarc's
-- fallback boxes (low flat roofs, squat walls) and neither audit saw them:
-- its shape file pinned no roof and no wall, so the scan found no house
-- and the facade check (orphansOf, which counts pinned wall tiles) had no
-- wall to count.  This one asks the other way round, from the doors: a
-- door on an outdoor map into a map with a roof over it (its environment
-- not ROUTE, TOWN or CAVE: a house, a gate, a gym) whose door tile no
-- house of the scan, front over a seam or big building takes in, when
-- it is a front door (a wall over it, the street under it).
-- tools/voxel_houses.lua prints them as DOOR and
-- tests/polished_cart_voxel_test.lua fails on one that
-- tools/voxel_doors_allow.txt does not list (a building Gmarc's own model
-- stands on, a door in a cliff).
local ROOFLESS = { ROUTE = true, TOWN = true, CAVE = true }
local function doorlessOf(grids, mapIds, reserved)
  local out = {}
  for _, mapId in ipairs(mapIds) do
    local map = maps[mapId]
    local gr = grids[mapId]
    if gr and OUTDOOR[map.environment] and type(map.warps) == "table" then
      local function inside(x, y)
        if reserved[mapId .. ":" .. x .. "," .. y] then return true end
        for _, list in ipairs({ gr.units, gr.fronts }) do
          for _, b in ipairs(list) do
            if x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4] then return true end
          end
        end
        return false
      end
      local seen = {}
      for _, w in ipairs(map.warps) do
        local dest = w.destMap and maps[w.destMap]
        local x, y = (w.x or 0) * 2, (w.y or 0) * 2
        local key = w.x .. "," .. w.y
        -- A front door: a building's wall over it, the street under it
        -- (a gatehouse's side doors, between its own walls, are not).
        local front = y > 0 and gr.blocked[(y - 1) * gr.w + x]
          and y + 2 < gr.h and not gr.blocked[(y + 2) * gr.w + x]
        if type(dest) == "table" and not ROOFLESS[dest.environment] and not seen[key] and front
          and not inside(x, y) and not inside(x + 1, y) then
          seen[key] = true
          out[#out + 1] = { map = mapId, ts = gr.ts, x = w.x, y = w.y, dest = w.destMap }
        end
      end
    end
  end
  return out
end

-- The drawings, by tileset: { [key] = { n, rows, roofRows, doors, map, sign, tower } }.
-- `data` holds the cache's tilesets and maps; `shapes` is compat/VoxelShapes;
-- `load(name)` loads a voxel shape file by module name; `bigList` is voxel/big.lua.
function HouseScan.build(data, shapes, load, bigList)
  tilesets, maps, Shapes, loader = data.tilesets, data.maps, shapes, load
  signsList = nil
  local BIG = bigList
  local reserved = {}
  for _, big in ipairs(BIG) do
    local bx, by, bw, bh = big.box[1], big.box[2], big.box[3], big.box[4]
    for y = by, by + bh - 1 do
      for x = bx, bx + bw - 1 do reserved[big.map .. ":" .. x .. "," .. y] = true end
    end
  end

  local result, count = {}, {}
  local lost = {}
  HouseScan.lost = lost
  local grids = {} -- per map: its tile grid and which tiles are roof or wall
  local mapIds = {}
  for id in pairs(maps) do mapIds[#mapIds + 1] = id end
  table.sort(mapIds)
  for _, mapId in ipairs(mapIds) do
    local map = maps[mapId]
    local tsId = map.tileset and map.tileset:gsub("@.*$", "")
    local ts = tsId and tilesets[tsId]
    local kind, signs, starts, bands, sheet
    if tsId then kind, signs, starts, bands, sheet = classes(tsId) end
    if ts and kind and type(map.blocks) == "table" then
      local g, w, h, blocked = grid(map, ts)
      local built = {}
      for p = 0, w * h - 1 do
        local k = kind[math.floor(g[p] / 256)]
        built[p] = k == "roof" or k == "wall"
      end
      grids[mapId] = { g = g, w = w, h = h, ts = tsId, built = built, units = {}, blocked = blocked,
        sheet = sheet, fronts = {} }
      local function part(p)
        local k = kind[math.floor(g[p] / 256)]
        if k == "roof" or k == "wall" then return k end
        if k == nil and blocked[p] then return "edge" end
        return nil
      end
      grids[mapId].part = part
      -- The signboards drawn on tiles $46 $47 / $56 $57 (Polished's board
      -- on two posts), where the shape file pins them `sign`, and the
      -- tileset's other boards (voxel/signs.lua): each stands up as a thin
      -- board (VoxelHouses.sign).
      local patterns = {}
      if signs[SIGN[1]] and signs[SIGN[4]] then patterns[1] = { tiles = SIGN, sign = true } end
      for _, e in ipairs(signList()) do
        for _, id in ipairs(e.tilesets) do
          if id == tsId then patterns[#patterns + 1] = { tiles = e.tiles, sign = e.name } end
        end
      end
      for y = 0, h - 2 do
        for x = 0, w - 2 do
          local a, b = g[y * w + x], g[y * w + x + 1]
          local c, d = g[(y + 1) * w + x], g[(y + 1) * w + x + 1]
          for _, pat in ipairs(patterns) do
            local t = pat.tiles
            if math.floor(a / 256) == t[1] and math.floor(b / 256) == t[2]
                and math.floor(c / 256) == t[3] and math.floor(d / 256) == t[4] then
              local rows = { { a, b }, { c, d } }
              local key = "sign:" .. a .. "," .. b .. "," .. c .. "," .. d
              result[tsId] = result[tsId] or {}
              if not result[tsId][key] then
                count[tsId] = (count[tsId] or 0) + 1
                result[tsId][key] = { n = count[tsId], rows = rows, sign = pat.sign, map = mapId }
              end
              break
            end
          end
        end
      end
      -- One house under a group's box: the drawing, its roof rows, its doors.
      local function house(x0, y0, x1, y1)
        local bw, bh = x1 - x0 + 1, y1 - y0 + 1
        -- the house's roof and wall tiles' box (not its blocked edges), for
        -- strayOf
        local cx0, cy0, cx1, cy1 = math.huge, math.huge, -1, -1
        for y = y0, y1 do
          for x = x0, x1 do
            local k = part(y * w + x)
            if k == "roof" or k == "wall" then
              cx0, cy0, cx1, cy1 = math.min(cx0, x), math.min(cy0, y), math.max(cx1, x), math.max(cy1, y)
            end
          end
        end
        local units = grids[mapId].units
        units[#units + 1] = { cx0, cy0, cx1, cy1 }
        local filled, rows, roofRows, done, open = 0, {}, 0, false, 0
        for y = y0, y1 do
          local row, roofs = {}, 0
          for x = x0, x1 do
            row[#row + 1] = g[y * w + x]
            local k = part(y * w + x)
            if k then filled = filled + 1 end
            if k == "roof" then roofs = roofs + 1 end
            if y < y1 - 1 and not blocked[y * w + x] then open = open + 1 end
          end
          rows[#rows + 1] = row
          if not done and roofs * 2 > bw then roofRows = roofRows + 1 else done = true end
        end
        if open > 0 and HouseScan.debug == "1" then
          report(("open %s %d,%d %dx%d: %d walkable\n"):format(mapId, x0, y0, bw, bh, open))
        end
        if not (bw >= 4 and bh >= 3 and bw <= 32 and bh <= 32 and filled >= FILL * bw * bh
            and roofRows >= 1 and roofRows < bh and open == 0) then
          if HouseScan.debug == mapId or HouseScan.debug == "all" then
            report(("skip %s %d,%d %dx%d fill %.2f roof %d open %d\n"):format(mapId, x0, y0, bw, bh,
              filled / (bw * bh), roofRows, open))
          end
          -- A box that has a roof over a facade and is built enough is a
          -- building, skipped only for its size or for ground to walk on
          -- inside it: it lies on the ground as slabs in 3D unless a big
          -- building of voxel/big.lua stands there (`lost`, checked by
          -- tests/polished_cart_voxel_test.lua and listed by
          -- tools/voxel_houses.lua).
          if bw >= 4 and bh >= 3 and filled >= FILL * bw * bh and roofRows >= 1 and roofRows < bh then
            local inBig = 0
            for y = y0, y1 do
              for x = x0, x1 do if reserved[mapId .. ":" .. x .. "," .. y] then inBig = inBig + 1 end end
            end
            if inBig * 2 < bw * bh then
              lost[#lost + 1] = { map = mapId, box = { x0, y0, bw, bh }, open = open }
            end
          end
          return
        end
        if HouseScan.debug == mapId then
          report(("keep %s %d,%d %dx%d\n"):format(mapId, x0, y0, bw, bh))
        end
        local key = {}
        for _, row in ipairs(rows) do key[#key + 1] = table.concat(row, ",") end
        key = table.concat(key, "/")
        result[tsId] = result[tsId] or {}
        if result[tsId][key] then return end
        count[tsId] = (count[tsId] or 0) + 1
        -- The doors: runs of walkable tiles in the bottom row, as
        -- { first column (0-based), width } in tiles.
        local doors, run = {}, nil
        for x = x0, x1 + 1 do
          local walk = x <= x1 and not blocked[y1 * w + x]
          if walk and not run then run = { x - x0, 0 } end
          if walk then run[2] = run[2] + 1 end
          if not walk and run then doors[#doors + 1] = run run = nil end
        end
        result[tsId][key] = { n = count[tsId], rows = rows, roofRows = roofRows, doors = doors, map = mapId,
          box = { x0, y0, x1, y1 } }
      end

      -- Houses are found from their roofs' top rows: a run of roof tiles with
      -- no roof right above it.  A run is cut where its first tile starts over
      -- right after a tile that is not the roof's fill (houses side by side,
      -- Goldenrod's rows of shops); each piece goes down over its roof rows,
      -- then its wall rows, and stops at the next roof (a house right behind
      -- in Goldenrod's blocks) or where the columns are no longer built; a
      -- side column of the drawing's blocked edge tiles comes with it.
      local function at(x, y)
        if x < 0 or y < 0 or x >= w or y >= h then return nil end
        return part(y * w + x)
      end
      -- (a band between two storeys is no roof's top: `houseBands`)
      -- Playtest (2026-12-07): never a tile of a big building's box
      -- (voxel/big.lua).  The Ecruteak shrine's courtyard wall runs into
      -- the shrine's eaves on the same row: the wall's run took the eave
      -- tips into a house of its own and the shrine's model never matched.
      local function topOfRoof(x, y)
        return at(x, y) == "roof" and at(x, y - 1) ~= "roof" and not bands[math.floor(g[y * w + x] / 256)]
          and not reserved[mapId .. ":" .. x .. "," .. y]
      end
      local function down(a, b, y0)
        local phase, y1 = "roof", y0 - 1
        for y = y0, h - 1 do
          local built2, roofs, band = 0, 0, 0
          for x = a, b do
            local k = at(x, y)
            if k then built2 = built2 + 1 end
            if k == "roof" then
              roofs = roofs + 1
              if bands[math.floor(g[y * w + x] / 256)] then band = band + 1 end
            end
          end
          local n = b - a + 1
          if built2 * 2 <= n then break end
          local roofy = roofs * 2 > n
          -- Playtest (2026-12-01): the band between the storeys of Kanto's
          -- two-storey houses is the flat roof's bottom edge; the scan
          -- stopped on it, the upper storey stood alone and the ground
          -- floor was left as slabs under it.
          if phase == "wall" and roofy and band == roofs then roofy = false end
          if phase == "wall" and roofy then break end
          -- under the walls, the top of another roof over part of the run
          -- is the next house (Goldenrod's shops in front of one another):
          -- going on would take its roof in as this one's facade
          if phase == "wall" then
            local next = false
            for x = a, b do if topOfRoof(x, y) then next = true break end end
            if next then break end
          end
          if not roofy then phase = "wall" end
          y1 = y
        end
        return y1
      end
      local function side(x, y0, y1)
        -- never a column of a big building's box (voxel/big.lua)
        for y = y0, y1 do if reserved[mapId .. ":" .. x .. "," .. y] then return false end end
        -- Playtest (2026-12-02): never a column with ground to walk on above
        -- the door's row (house()'s `open` rule).  Route 10's Power Plant
        -- stands between two cliffs whose blocked faces passed for its
        -- edges; their walkable tops made the whole box "open", the plant
        -- was skipped and lay on the ground as slabs between the cliffs.
        for y = y0, y1 - 2 do
          if x < 0 or x >= w or not blocked[y * w + x] then return false end
        end
        local n = 0
        for y = y0, y1 do if at(x, y) == "edge" then n = n + 1 end end
        return n >= FILL * (y1 - y0 + 1)
      end
      for y = 0, h - 1 do
        local x = 0
        while x < w do
          if topOfRoof(x, y) then
            local a = x
            while x + 1 < w and topOfRoof(x + 1, y) do x = x + 1 end
            local b = x
            local first, fill = g[y * w + a], g[y * w + a + 1]
            -- never through a door: a seam of the roof over a door is one
            -- building (Goldenrod's)
            local bottom = down(a, b, y)
            local function door(c) return bottom > y and not blocked[bottom * w + c] end
            local cuts = { a }
            local pieceFirst = first
            for c = a + 1, b do
              local cur, prev = g[y * w + c], g[y * w + c - 1]
              -- a piece that ends on its first tile's mirror image is a
              -- whole building: the next one starts right after it
              local closed = c - 1 > cuts[#cuts] and (prev == pieceFirst + 0x20 or prev == pieceFirst - 0x20)
              -- a shape file's houseStarts tile (not mirrored) opens a
              -- building of its own (Kanto's Mart and Center, drawn right
              -- against a house)
              local opens = cur ~= prev and math.floor(cur / 0x20) % 2 == 0 and starts[math.floor(cur / 256)]
              if (cur == first and prev ~= fill or closed or opens) and not (door(c - 1) and door(c)) then
                cuts[#cuts + 1] = c
                pieceFirst = cur
              end
            end
            cuts[#cuts + 1] = b + 1
            for i = 1, #cuts - 1 do
              local p0, p1 = cuts[i], cuts[i + 1] - 1
              local y1 = down(p0, p1, y)
              if y1 > y then
                if side(p0 - 1, y, y1) then p0 = p0 - 1 end
                if side(p1 + 1, y, y1) then p1 = p1 + 1 end
                house(p0, y, p1, y1)
              end
            end
          end
          x = x + 1
        end
      end
    end
  end

  -- Playtest (2026-12-01): a building drawn over two maps, its roof on the
  -- last rows of the map to the north and its front on this map's first rows
  -- (Kanto's gates south of Saffron, Viridian and Fuchsia).  Neither half is
  -- a house alone, so each stood as a slab: the front lying on the ground.
  -- The front is found on the top edge under a north connection, with roof
  -- right above it over the seam; the drawing is the front (`rows`, what the
  -- mod matches on this map) with the roof above it (`top`), and `roofAt`
  -- says where the roof lies on the other map (compat/VoxelSplit.lua lays
  -- those tiles flat under the model).
  -- Playtest (2026-12-03): the two maps may draw with two tilesets when
  -- the front's tileset keeps the roof's sheet (`sharesSheet`: Route 12
  -- South's TILESET_INDIGO_PLATEAU under Route 12 North's TILESET_KANTO);
  -- the roof's tiles are then the front tileset's own.  Route 12's gate
  -- was skipped and its front lay flat under a loose roof slab.
  for _, mapId in ipairs(mapIds) do
    local gr, map = grids[mapId], maps[mapId]
    local north = gr and type(map.connections) == "table" and map.connections.north
    local up = north and grids[north.mapId]
    if up and (up.ts == gr.ts or gr.sheet == up.ts) and type(north.offset) == "number" then
      local dx = -north.offset * 4
      local function front(x, y) return x >= 0 and x < gr.w and y < gr.h and gr.part(y * gr.w + x) == "wall" end
      local function roof(x, y)
        local ux = x + dx
        return ux >= 0 and ux < up.w and y >= 0 and up.part(y * up.w + ux) == "roof"
      end
      local x = 0
      while x < gr.w do
        if front(x, 0) and roof(x, up.h - 1) then
          local a = x
          while front(x + 1, 0) and roof(x + 1, up.h - 1) do x = x + 1 end
          local b = x
          -- the front's rows down (most of each row wall: the door's tiles
          -- are walkable), the roof's rows up (every tile roof)
          local y1 = 0
          while y1 + 1 < gr.h do
            local n = 0
            for c = a, b do if front(c, y1 + 1) then n = n + 1 end end
            if n * 2 <= b - a + 1 then break end
            y1 = y1 + 1
          end
          local r0 = up.h - 1
          while r0 > 0 do
            local all = true
            for c = a, b do if not roof(c, r0 - 1) then all = false break end end
            if not all then break end
            r0 = r0 - 1
          end
          local bw, fh, rh = b - a + 1, y1 + 1, up.h - r0
          if bw >= 4 and bw <= 32 and fh >= 2 and fh + rh <= 32 then
            local rows, top = {}, {}
            for y = 0, y1 do
              local row = {}
              for c = a, b do row[#row + 1] = gr.g[y * gr.w + c] end
              rows[#rows + 1] = row
            end
            for y = r0, up.h - 1 do
              local row = {}
              for c = a, b do row[#row + 1] = up.g[y * up.w + c + dx] end
              top[#top + 1] = row
            end
            local doors, run = {}, nil
            for c = a, b + 1 do
              local walk = c <= b and not gr.blocked[y1 * gr.w + c]
              if walk and not run then run = { c - a, 0 } end
              if walk then run[2] = run[2] + 1 end
              if not walk and run then doors[#doors + 1] = run run = nil end
            end
            gr.fronts[#gr.fronts + 1] = { a, 0, b, y1 }
            result[gr.ts] = result[gr.ts] or {}
            count[gr.ts] = (count[gr.ts] or 0) + 1
            result[gr.ts][("split:%s:%d"):format(mapId, a)] = { n = count[gr.ts], rows = rows, top = top,
              roofRows = rh, doors = doors, map = mapId, split = true, roofMap = north.mapId,
              roofAt = { a + dx, r0, bw, rh } }
            report(("split %s %d,0 %dx%d under %s %d,%d %dx%d\n"):format(mapId, a, bw, fh, north.mapId,
              a + dx, r0, bw, rh))
          end
        end
        x = x + 1
      end
    end
  end

  -- Playtest (2026-12-01): a building drawn over an east-west seam, its
  -- left columns on the last columns of one map and the rest on the first
  -- columns of the map to its east (Fuchsia's east gate: four tiles on the
  -- city, eight on Route 15; Route 36's gate into Violet).  Each part was
  -- found as a narrow house of its own, then dropped (the same tiles lie
  -- inside the whole gates of other maps), and stood as slabs.  The two
  -- drawings side by side are one house (`full`); each map gets its part of
  -- it (`part`: first column and width in tiles), the model tied to that
  -- map (compat/VoxelHouses.lua cuts the whole house's voxels in two).
  for _, mapId in ipairs(mapIds) do
    local gr, map = grids[mapId], maps[mapId]
    local east = gr and type(map.connections) == "table" and map.connections.east
    local right = east and grids[east.mapId]
    -- (the two maps may draw with different tilesets: Route 15's is not
    -- Fuchsia's; each part's tiles are its own tileset's)
    if right and type(east.offset) == "number" then
      local dy = -east.offset * 4
      local lefts, rights = result[gr.ts] or {}, result[right.ts] or {}
      local function sorted(drawings)
        local keys = {}
        for key in pairs(drawings) do keys[#keys + 1] = key end
        table.sort(keys, function(a, b) return drawings[a].n < drawings[b].n end)
        return keys
      end
      local rightKeys = sorted(rights)
      for _, lk in ipairs(sorted(lefts)) do
        local l = lefts[lk]
        if l and l.box and l.map == mapId and l.box[3] == gr.w - 1 and not l.sign and not l.split then
          for _, rk in ipairs(rightKeys) do
            local r = rights[rk]
            if r and r.box and r.map == east.mapId and r.box[1] == 0 and not r.sign and not r.split
                and r.box[2] == l.box[2] + dy and #r.rows == #l.rows and r.roofRows == l.roofRows then
              local full = {}
              for y = 1, #l.rows do
                local row = {}
                for _, t in ipairs(l.rows[y]) do row[#row + 1] = t end
                for _, t in ipairs(r.rows[y]) do row[#row + 1] = t end
                full[y] = row
              end
              local lw, rw = #l.rows[1], #r.rows[1]
              local doors = {}
              for _, d in ipairs(l.doors or {}) do doors[#doors + 1] = { d[1], d[2] } end
              for _, d in ipairs(r.doors or {}) do doors[#doors + 1] = { d[1] + lw, d[2] } end
              lefts[lk], rights[rk] = nil, nil
              lefts[("seam:%s:%d"):format(mapId, l.box[2])] = { n = l.n, rows = l.rows, full = full,
                part = { 0, lw }, roofRows = l.roofRows, doors = doors, map = mapId, split = true }
              rights[("seam:%s:%d"):format(east.mapId, r.box[2])] = { n = r.n, rows = r.rows, full = full,
                part = { lw, rw }, roofRows = r.roofRows, doors = doors, map = east.mapId, split = true }
              report(("seam %s %d,%d %dx%d + %s %d,%d %dx%d\n"):format(mapId, l.box[1], l.box[2], lw, #l.rows,
                east.mapId, r.box[1], r.box[2], rw, #r.rows))
              break
            end
          end
        end
      end
    end
  end

  -- The mod stamps a model wherever its tile grid occurs.  A drawing that also
  -- occurs where it is not a house of its own (inside a bigger building: a
  -- small house's tiles in one of Goldenrod's blocks) would stand there as a
  -- loose piece: drop it.
  local function occursAt(gr, rows, x, y)
    for r = 1, #rows do
      for c = 1, #rows[1] do
        if gr.g[(y + r - 1) * gr.w + x + c - 1] ~= rows[r][c] then return false end
      end
    end
    return true
  end

  -- Whether a house found on the map holds the box and is bigger.
  local function inBigger(gr, x0, y0, x1, y1)
    for _, u in ipairs(gr.units) do
      if u[1] <= x0 and u[2] <= y0 and u[3] >= x1 and u[4] >= y1
          and (u[1] < x0 or u[2] < y0 or u[3] > x1 or u[4] > y1) then
        return true
      end
    end
    return false
  end

  local function strayOf(tsId, rows)
    local dh, dw = #rows, #rows[1]
    for mapId, gr in pairs(grids) do
      if gr.ts == tsId then
        for y = 0, gr.h - dh do
          for x = 0, gr.w - dw do
            if occursAt(gr, rows, x, y) and inBigger(gr, x, y, x + dw - 1, y + dh - 1) then
              return ("%s %d,%d"):format(mapId, x, y)
            end
          end
        end
      end
    end
  end

  for tsId, drawings in pairs(result) do
    for key, d in pairs(drawings) do
      local stray = not d.sign and not d.split and strayOf(tsId, d.rows)
      if stray then
        report(("dropped a %dx%d drawing of %s: also inside a bigger building at %s\n")
          :format(#d.rows[1], #d.rows, d.map, stray))
        drawings[key] = nil
      end
    end
  end

  -- Phase 28: the big buildings by hand (voxel/big.lua): each box's
  -- tiles off its map, standing as a tower; an automatic drawing of the same
  -- map lying mostly inside the box is dropped.
  for _, big in ipairs(BIG) do
    local gr = grids[big.map]
    assert(gr, "voxel_big: no shaped tileset for " .. big.map)
    local bx, by, bw, bh = big.box[1], big.box[2], big.box[3], big.box[4]
    local x1, y1 = bx + bw - 1, by + bh - 1
    for key, d in pairs(result[gr.ts] or {}) do
      local ox = d.box and math.min(d.box[3], x1) - math.max(d.box[1], bx) + 1 or 0
      local oy = d.box and math.min(d.box[4], y1) - math.max(d.box[2], by) + 1 or 0
      local area = d.box and (d.box[3] - d.box[1] + 1) * (d.box[4] - d.box[2] + 1) or 1
      if d.map == big.map and ox > 0 and oy > 0 and ox * oy * 2 > area then
        report(("big %s replaces a %dx%d drawing at %d,%d\n"):format(big.name, #d.rows[1], #d.rows,
          d.box[1], d.box[2]))
        result[gr.ts][key] = nil
      end
    end
    local rows = {}
    for y = by, y1 do
      local row = {}
      for x = bx, x1 do row[#row + 1] = gr.g[y * gr.w + x] end
      rows[#rows + 1] = row
    end
    local doors, run = {}, nil
    for x = bx, x1 + 1 do
      local walk = x <= x1 and not gr.blocked[y1 * gr.w + x]
      if walk and not run then run = { x - bx, 0 } end
      if walk then run[2] = run[2] + 1 end
      if not walk and run then doors[#doors + 1] = run run = nil end
    end
    result[gr.ts] = result[gr.ts] or {}
    count[gr.ts] = (count[gr.ts] or 0) + 1
    result[gr.ts]["big:" .. big.name] = { n = count[gr.ts], rows = rows, roofRows = big.roofRows, doors = doors,
      map = big.map, tower = big.depth, open = big.open, gable = big.gable, porch = big.porch, pagoda = big.pagoda, ruin = big.ruin, slim = big.slim,
      lid = big.lid }
    -- `changed`: blocks a map script swaps in ({ block x, block y, block },
    -- Polished's changeblock): the same building drawn that way too, as its
    -- own drawing, since the mod only places a model whose every tile matches.
    if big.changed then
      local ts = tilesets[gr.ts]
      local alt = {}
      for r, row in ipairs(rows) do
        alt[r] = {}
        for c, key in ipairs(row) do alt[r][c] = key end
      end
      for _, ch in ipairs(big.changed) do
        for i = 1, 16 do
          local x, y = ch[1] * 4 + (i - 1) % 4, ch[2] * 4 + math.floor((i - 1) / 4)
          if x >= bx and x <= x1 and y >= by and y <= y1 then alt[y - by + 1][x - bx + 1] = tileKey(ts, ch[3], i) end
        end
      end
      count[gr.ts] = count[gr.ts] + 1
      result[gr.ts]["big:" .. big.name .. ":changed"] = { n = count[gr.ts], rows = alt, roofRows = big.roofRows,
        doors = doors, map = big.map, tower = big.depth, open = big.open, gable = big.gable, porch = big.porch, pagoda = big.pagoda, ruin = big.ruin, slim = big.slim,
      lid = big.lid }
    end
  end

  HouseScan.orphans = orphansOf(grids, mapIds, reserved)
  HouseScan.doorless = doorlessOf(grids, mapIds, reserved)
  return result
end

-- The drawings as compat/VoxelShapes.houses reads them: tileset -> a list
-- in the order they were found of { tiles = rows of source * 256 +
-- attributes, roofRows or sign, tower, doors, map, open }; a building over
-- two maps also has top (its roof's rows), roofMap and roofAt, or full
-- and part (over an east-west seam).
function HouseScan.list(result)
  local out = {}
  for id, drawings in pairs(result) do
    local list = {}
    for _, d in pairs(drawings) do list[#list + 1] = d end
    table.sort(list, function(a, b) return a.n < b.n end)
    local entries = {}
    for _, d in ipairs(list) do
      local e = { tiles = d.rows, map = d.map, tower = d.tower, open = d.open, gable = d.gable, porch = d.porch, pagoda = d.pagoda, ruin = d.ruin,
        slim = d.slim, lid = d.lid,
        top = d.top, roofMap = d.roofMap, roofAt = d.roofAt, full = d.full, part = d.part }
      if d.sign then e.sign = d.sign else e.roofRows = d.roofRows end
      if d.doors and #d.doors > 0 then e.doors = d.doors end
      entries[#entries + 1] = e
    end
    out[id] = entries
  end
  return out
end

-- The drawings as the Lua source of a module.
function HouseScan.encode(result)
  local lines = {
    "-- Generated by voxel/HouseScan.lua at import; do not edit by hand.",
    "-- Tileset -> the house drawings on Polished's maps: source tile * 256 + attributes, row",
    "-- by row, and",
    "-- how many rows from the top are roof (phase 23, PR 7; compat/VoxelHouses.lua).",
    "return {",
  }
  local listed = HouseScan.list(result)
  local ids = {}
  for id in pairs(listed) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    lines[#lines + 1] = "  " .. id .. " = {"
    for _, d in ipairs(listed[id]) do
      local rows = {}
      for _, row in ipairs(d.tiles) do
        local cells = {}
        for _, t in ipairs(row) do cells[#cells + 1] = ("0x%05x"):format(t) end
        rows[#rows + 1] = "{ " .. table.concat(cells, ", ") .. " }"
      end
      local what = d.sign and ((d.sign == true) and "sign = true" or ("sign = %q"):format(d.sign))
        or ("roofRows = %d"):format(d.roofRows)
      if d.tower then what = what .. (", tower = %d"):format(d.tower) end
      if d.gable then what = what .. (", gable = %d"):format(d.gable) end
      if d.open then
        local openList = {}
        for _, t in ipairs(d.open) do openList[#openList + 1] = ("{ %d, %d }"):format(t[1], t[2]) end
        what = what .. ", open = { " .. table.concat(openList, ", ") .. " }"
      end
      if d.doors then
        local doorList = {}
        for _, r in ipairs(d.doors) do doorList[#doorList + 1] = ("{ %d, %d }"):format(r[1], r[2]) end
        what = what .. ", doors = { " .. table.concat(doorList, ", ") .. " }"
      end
      if d.top then
        local topRows = {}
        for _, row in ipairs(d.top) do
          local cells = {}
          for _, t in ipairs(row) do cells[#cells + 1] = ("0x%05x"):format(t) end
          topRows[#topRows + 1] = "{ " .. table.concat(cells, ", ") .. " }"
        end
        what = what .. (", roofMap = %q, roofAt = { %d, %d, %d, %d }, top = { %s }"):format(d.roofMap,
          d.roofAt[1], d.roofAt[2], d.roofAt[3], d.roofAt[4], table.concat(topRows, ", "))
      end
      lines[#lines + 1] = ("    { %s, tiles = { %s } }, -- %s"):format(what, table.concat(rows, ", "), d.map)
    end
    lines[#lines + 1] = "  },"
  end
  lines[#lines + 1] = "}"
  return table.concat(lines, "\n") .. "\n"
end

return HouseScan
