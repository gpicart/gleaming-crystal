-- Playtest (2026-11-18): Polished walks ON its mountains (Route 47's rock
-- floor, the Yellow Forest's terraces) and Gmarc's mod gives a whole
-- mountain one height, so every floor stood at the same height and the
-- cliff faces lay flat on the ground.  docs/dev/mountain-levels-plan.md.
--
-- On the maps voxel/mountain_levels.lua lists, this wraps the mod's
-- TileShape.at (the one entry the mesher and the actors' ground height both
-- read) and answers each tile's height from the floors voxel/Levels.lua
-- solves:
-- * a floor tile: its area's level (water: the level plus the water's own
--   recess);
-- * a face tile (and the stairs and cave mouths in a face): a stepped slope
--   from the floor above down toward the floor below, 8 px a tile row when
--   the solved drop is 8 px a row, spread evenly when it is not;
-- * a waterfall: steps from the water above to the water below;
-- * a rim, a ledge or any other terrain wall: the highest floor beside it,
--   so a rim is the edge of the upper floor;
-- * anything else standing on a floor (trees, signs, boulders): the mod's
--   own height plus that floor's level.
-- Every other map gets the mod's answer untouched.
local VoxelLevels = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
local Levels = require(top .. ".voxel.Levels")
VoxelLevels.data = require(top .. ".voxel.mountain_levels")

local world = nil      -- { maps, tilesets, Map } once bound
local infos = {}       -- map id -> info (false: not listed)
local groupOf = {}
for _, ids in ipairs(VoxelLevels.data.groups) do
  for _, id in ipairs(ids) do groupOf[id] = ids end
end

-- The maps and tilesets to join a group's maps with (the mod's world
-- state, or a driver's).
function VoxelLevels.bind(maps, tilesets)
  if world and world.maps == maps then return end
  world = { maps = maps, tilesets = tilesets }
  infos = {}
end

function VoxelLevels.reset() infos = {} end

local function baseOf(record, def) return (record and record.base) or (def and def.tileset) end

-- The solver's tile data for map `id` on tileset `base`: the tileset's
-- lists, with what the map asks for over them (`ledges`: its jump ledges
-- drop a floor even where the tileset's are flat).
function VoxelLevels.dataFor(id, base)
  local lists = VoxelLevels.data.tilesets[base]
  if not lists then return nil end
  local data = Levels.tileData(lists)
  local m = VoxelLevels.data.maps[id] or {}
  if m.ledges then data.flatLedges = nil end
  -- a sheet that draws its cliffs from above (voxel/Levels.lua's `steps`)
  if m.topWallStep then
    data.topWallStep = m.topWallStep
    data.upStair = {}
    for _, t in ipairs(m.upStairs or {}) do data.upStair[t] = true end
  end
  return data
end

local function tileData(def, record)
  return VoxelLevels.dataFor(def and def.id, baseOf(record, def))
end

-- Heights of every tile of one map (part of a solved group): `floor[c]`
-- for its area cells (land and water), `terrain[t]` for face, stair, door
-- and waterfall tiles, `beside[c]` for every other cell (the highest floor
-- within three cells).  Scaled.  `ctx` = { grid, lv(x, y), kind(x, y),
-- data, sc(v) }.

local function floors(ctx, info)
  local W = info.W
  for y = 0, info.H - 1 do
    for x = 0, W - 1 do
      local l = ctx.lv(x, y)
      if l then
        info.floor[y * W + x] = ctx.sc(l)
        info.water[y * W + x] = ctx.kind(x, y) == "water"
      elseif ctx.kind(x, y) == "stair" and Levels.upStairCell(ctx.grid, ctx.data, x, y) then
        -- a stair set into a dashed edge (`upStairs`): a floor halfway
        -- between the floors north and south of its run
        local a, b
        for dy = 1, 2 do a = a or ctx.lv(x, y - dy); b = b or ctx.lv(x, y + dy) end
        local h = (a and b) and (a + b) / 2 or a or b
        if h then info.floor[y * W + x] = ctx.sc(h) end
      end
    end
  end
end

-- The highest floor at or next to cell (x, y).
local function near(ctx, x, y)
  local l = ctx.lv(x, y)
  if l then return l end
  for dy = -1, 1 do
    for dx = -1, 1 do
      local n = ctx.lv(x + dx, y + dy)
      if n and (not l or n > l) then l = n end
    end
  end
  return l
end

-- The highest floor in the nearest ring (up to three cells) that has one.
local function ring(ctx, x, y)
  for r = 1, 3 do
    local best
    for dy = -r, r do
      for dx = -r, r do
        if math.max(math.abs(dx), math.abs(dy)) == r then
          local l = ctx.lv(x + dx, y + dy)
          if l and (not best or l > best) then best = l end
        end
      end
    end
    if best then return best end
  end
  return nil
end

-- Faces, per tile column: the run between the floor above (or, when a tree
-- or a rim stands on its edge, the highest floor next to that cell, or in
-- the nearest ring that has one) and the floor below.
local function faces(ctx, info)
  local data, grid = ctx.data, ctx.grid
  local TW, TH = info.W * 2, info.H * 2
  local function faceAt(tx, ty)
    local t = grid.tile(tx, ty)
    return (data.face[t] or data.stair[t] or (data.door and data.door[t]))
      and not ctx.lv(math.floor(tx / 2), math.floor(ty / 2))
  end
  for tx = 0, TW - 1 do
    local ty = 0
    while ty < TH do
      if faceAt(tx, ty) then
        local y0 = ty
        while ty < TH and faceAt(tx, ty) do ty = ty + 1 end
        -- a face whose top cell and its neighbours are all trees or rims
        -- (the Yellow Forest's) takes the nearest floor around: without
        -- it the face's foot fell to the floor below, a notch in the cliff
        local ax, ay = math.floor(tx / 2), math.floor((y0 - 1) / 2)
        local a = y0 > 0 and (near(ctx, ax, ay) or ring(ctx, ax, ay)) or nil
        local b = ty < TH and ctx.lv(math.floor(tx / 2), math.floor(ty / 2)) or nil
        local k = ty - y0
        -- Playtest (2026-12-07): Silver Cave Room 2's rock over the cave
        -- mouth starts at the map's top edge, with no floor above it, and
        -- lay flat at the plateau's height, the mouth painted on its top.
        -- On an `edgeFaces` map a face run from the top edge stands as
        -- drawn: 8 px a tile row over the floor below.
        if not a and b and y0 == 0 and ctx.edgeFaces then a = b + 8 * k end
        local function at(i)
          local h = (a and b and a > b) and (a - (a - b) * i / k) or a or b
          -- Playtest (2026-12-07): a cave mouth in a face taller than the
          -- drawing (Silver Cave Room 1's rim stands two faces over the
          -- corridor, the mouth drawn in one) stretched over the whole drop,
          -- its arch drawn twice.  The mouth keeps 8 px a tile row from the
          -- floor below; the rock over it carries the rest.
          local t = grid.tile(tx, y0 + i)
          if h and b and data.door and data.door[t] then h = math.min(h, b + 8 * k) end
          return h
        end
        for i = 0, k - 1 do
          local h = at(i)
          if h then info.terrain[(y0 + i) * TW + tx] = ctx.sc(h) end
          -- a stair cell is one flight (the mod's stair model, built from
          -- 0 to its height): its rise over the cell's two rows and the
          -- floor it stands on, read at its top row
          local cy = math.floor((y0 + i) / 2)
          if h and (y0 + i) % 2 == 0 and data.stair[grid.tile(tx, y0 + i)] then
            local foot = at(math.min(k, i + 2))
            local c = cy * info.W + math.floor(tx / 2)
            info.stairFoot[c] = ctx.sc(foot)
            -- a flight that climbs nothing (a `rockWalls` map's, whose
            -- floors are one level) is no flight: the mod's stair model
            -- of height 0 breaks the whole map's mesh
            local rise = math.max(0, ctx.sc(h) - ctx.sc(foot))
            if rise > 0 then info.stairRise[c] = rise else info.stairFoot[c] = nil end
          end
        end
      else
        ty = ty + 1
      end
    end
  end
end

-- Waterfalls, per cell column: steps from the water above to the water
-- below.
local function falls(ctx, info)
  local TW = info.W * 2
  for x = 0, info.W - 1 do
    local y = 0
    while y < info.H do
      if ctx.kind(x, y) == "fall" then
        local y0 = y
        while y < info.H and ctx.kind(x, y) == "fall" do y = y + 1 end
        local a = y0 > 0 and ctx.lv(x, y0 - 1) or nil
        local b = y < info.H and ctx.lv(x, y) or nil
        local n = (y - y0) * 2
        -- Playtest (2026-12-07): Silver Cave Room 2's waterfall pours from
        -- the map's top edge, with no water above it, and lay flat on the
        -- lake.  On an `edgeFaces` map it falls 16 px a cell to the water.
        if not a and b and y0 == 0 and ctx.edgeFaces then a = b + 16 * (y - y0) end
        for i = 0, n - 1 do
          local h = (a and b) and (a - (a - b) * (i + 1) / n) or a or b
          if h then
            for dx = 0, 1 do info.terrain[(y0 * 2 + i) * TW + x * 2 + dx] = ctx.sc(h) end
          end
        end
      else
        y = y + 1
      end
    end
  end
end

-- Cells with no floor (trees, rims, walls): the highest floor among the
-- nearest ones, at any distance (rings of cells, as `ring` reads them).  A
-- three-cell limit left the heart of a wide tree mass at 0: pits and
-- pillars of trees between the forest's floors.
-- Each cell that is no floor takes the highest floor around it (`beside`):
-- a rim stands with the floor it edges.  `low`: the lowest instead.
local function besides(ctx, info, low)
  local W, H = info.W, info.H
  local value, layer = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local l = ctx.lv(x, y)
      if l then value[y * W + x] = l; layer[#layer + 1] = y * W + x end
    end
  end
  while #layer > 0 do
    local nextLayer, fresh = {}, {}
    for _, c in ipairs(layer) do
      local x, y = c % W, math.floor(c / W)
      for dy = -1, 1 do
        for dx = -1, 1 do
          local nx, ny = x + dx, y + dy
          local n = ny * W + nx
          if nx >= 0 and ny >= 0 and nx < W and ny < H and (value[n] == nil or fresh[n]) then
            if not fresh[n] then fresh[n] = true; nextLayer[#nextLayer + 1] = n end
            if value[n] == nil or (low and value[c] < value[n]) or (not low and value[c] > value[n]) then
              value[n] = value[c]
            end
          end
        end
      end
    end
    layer = nextLayer
  end
  local out = low and info.besideLow or info.beside
  for c = 0, W * H - 1 do
    if not info.floor[c] then out[c] = value[c] and ctx.sc(value[c]) or 0 end
  end
end

-- Playtest (2026-12-03): Cinnabar Volcano's lava.  A pool is wall to the
-- solver, so each of its cells took the highest floor beside it and the
-- lava climbed in steps between the floors round it.  A map that lists its
-- pools' tiles (`pools`) lays each pool (its joined cells) flat at the
-- lowest floor round it (`info.pool`).
local function lowPools(ctx, info, tiles)
  local W, H = info.W, info.H
  local set = {}
  for _, t in ipairs(tiles) do set[t] = true end
  local function isPool(x, y)
    if info.floor[y * W + x] then return false end
    for j = 0, 1 do
      for i = 0, 1 do
        if set[ctx.grid.tile(x * 2 + i, y * 2 + j)] then return true end
      end
    end
    return false
  end
  info.pool = {}
  local seen = {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local c = y * W + x
      if not seen[c] and isPool(x, y) then
        local cells, stack, low = {}, { c }, nil
        seen[c] = true
        while #stack > 0 do
          local k = table.remove(stack)
          cells[#cells + 1] = k
          local kx, ky = k % W, math.floor(k / W)
          for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local nx, ny = kx + d[1], ky + d[2]
            if nx >= 0 and ny >= 0 and nx < W and ny < H then
              local n = ny * W + nx
              if info.floor[n] and not info.water[n] then
                if low == nil or info.floor[n] < low then low = info.floor[n] end
              elseif not seen[n] and isPool(nx, ny) then
                seen[n] = true
                stack[#stack + 1] = n
              end
            end
          end
        end
        for _, k in ipairs(cells) do info.pool[k] = low or info.beside[k] or 0 end
      end
    end
  end
end

-- Bridge decks: at the floors either end of each row, sloped evenly
-- between them when they differ.
local function decks(ctx, info, bridges)
  for _, b in ipairs(bridges or {}) do
    local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
    for y = y0, y1 do
      local a, c = ctx.lv(x0 - 1, y), ctx.lv(x1 + 1, y)
      for x = x0, x1 do
        -- a north-south bridge (`ns`): its ends are the floors north and
        -- south of each column
        if b.ns then a, c = ctx.lv(x, y0 - 1), ctx.lv(x, y1 + 1) end
        local t = b.ns and (y - y0 + 0.5) / (y1 - y0 + 1) or (x - x0 + 0.5) / (x1 - x0 + 1)
        local h = (a and c) and (a + (c - a) * t) or a or c
        if h then
          info.deck[y * info.W + x] = ctx.sc(h)
          -- over land: the cell whose floor art the path under it takes
          -- (the bridge's west end: the mountain's rock)
          if b.land then info.deckLand[y * info.W + x] = x0 - 1 end
          if b.ns then info.deckNs[y * info.W + x] = true end
          if b.rock then info.deckRock[y * info.W + x] = true end
        end
      end
    end
  end
end

-- The deck cells of a map: cell index -> the bridge's entry.
local function deckSet(id, W)
  local set = {}
  for _, b in ipairs((VoxelLevels.data.maps[id] or {}).bridges or {}) do
    for y = b[2], b[4] do
      for x = b[1], b[3] do set[y * W + x] = b end
    end
  end
  return set
end

-- Playtest (2026-11-27): the Rugged Road's bridge crosses a path, not
-- water.  Its walk-over blocks wall the deck's north and south edges
-- (COLL_TOP_WALL, COLL_BOTTOM_WALL); the walk-under ones are the path's
-- floor.  The deck is up while the walk-over blocks are in.
local DECK_EDGE = { [0xb2] = true, [0xb3] = true }
VoxelLevels.DECK_EDGE = DECK_EDGE

local function heights(id, grid, result, ox, oy, data, scale)
  local ctx = {
    grid = grid, data = data,
    lv = function(x, y) return result.level(x + ox, y + oy) end,
    kind = function(x, y) return result.K[(y + oy) * result.W + (x + ox)] end,
    sc = function(v) return math.floor(v * scale + 0.5) end,
    edgeFaces = (VoxelLevels.data.maps[id] or {}).edgeFaces,
  }
  local info = { id = id, W = grid.W, H = grid.H, floor = {}, water = {}, terrain = {}, beside = {}, deck = {},
    deckLand = {}, deckNs = {}, deckRock = {},
    stairFoot = {}, stairRise = {}, caveWalls = data.caveWalls,
    rockWalls = (VoxelLevels.data.maps[id] or {}).rockWalls, rimLip = (VoxelLevels.data.maps[id] or {}).rimLip }
  floors(ctx, info)
  -- Playtest (2026-12-07): Route 45's river.  One stretch of water is one
  -- area to the solver, one level; where the art draws no waterfall but
  -- the banks step down beside it, a map lists boxes of water cells
  -- ({ x0, y0, x1, y1, level }, cells, px) that stand at their own level,
  -- so the river steps down with its banks instead of all at once under a
  -- bridge.
  for _, b in ipairs((VoxelLevels.data.maps[id] or {}).waterAt or {}) do
    for y = b[2], b[4] do
      for x = b[1], b[3] do
        local c = y * info.W + x
        if x >= 0 and y >= 0 and x < info.W and y < info.H and info.water[c] then info.floor[c] = ctx.sc(b[5]) end
      end
    end
  end
  decks(ctx, info, (VoxelLevels.data.maps[id] or {}).bridges)
  faces(ctx, info)
  falls(ctx, info)
  besides(ctx, info)
  -- Playtest (2026-12-03): Beautiful Beach's trees south of a sand cove
  -- took the cove's level (the nearest floor beside them) and sank with
  -- the sand under them, a hole in the island.  A map lists such boxes of
  -- cells with no floor ({ x0, y0, x1, y1, level }, cells, px): they stand
  -- at that level.
  for _, b in ipairs((VoxelLevels.data.maps[id] or {}).standAt or {}) do
    for y = b[2], b[4] do
      for x = b[1], b[3] do
        local c = y * info.W + x
        if x >= 0 and y >= 0 and x < info.W and y < info.H and not info.floor[c] then info.beside[c] = ctx.sc(b[5]) end
      end
    end
  end
  -- Playtest (2026-11-30): Victory Road's rocks stand on the low floor
  -- right under a plateau's rim; by the highest floor beside them they
  -- floated at the plateau's level.  A map that asks for it (`rocksLow`)
  -- stands its rocks and their lids on the lowest floor around them.
  if (VoxelLevels.data.maps[id] or {}).rocksLow then
    info.besideLow = {}
    besides(ctx, info, true)
  end
  local pools = (VoxelLevels.data.maps[id] or {}).pools
  if pools then lowPools(ctx, info, pools) end
  return info
end

-- Playtest (2026-11-30): Victory Road's bridge crosses a field of rocks
-- between two raised floors (`rock`).  Polished draws it as plain floor; the
-- rocks under it are walls, so the solver takes the deck as a wall too and
-- the rocks beside it stand by the floors they touch, not by the deck.
local ROCK_WALL = 0x07

-- Map `m`'s solver grid: a bridge's deck cells are the water under it,
-- whichever blocks the bridge's routine has swapped in.  A bridge over land
-- (`land`): the path under it, whichever blocks are in.  A bridge over
-- rocks (`rock`): a wall.
function VoxelLevels.gridOf(m, mapObj, record)
  local g = Levels.gridOf(mapObj, record)
  local deck, coll = deckSet(m, g.W), g.coll
  g.coll = function(x, y)
    local b = deck[y * g.W + x]
    if b and b.rock then return ROCK_WALL end
    if b and b.land then
      local c = coll(x, y)
      return DECK_EDGE[c] and 0x00 or c
    end
    if b then return 0x29 end
    return coll(x, y)
  end
  g.deck = function(x, y)
    local b = deck[y * g.W + x]
    return (b and not b.land and not b.rock) and true or false
  end
  return g
end

-- The pins of joined `parts` in `grid`'s cells, and each bridge's two ends
-- as one floor.
function VoxelLevels.pinsOf(parts, grid)
  local pins = {}
  for _, p in ipairs(parts) do
    local ox, oy = p[2] - grid.x0, p[3] - grid.y0
    local m = VoxelLevels.data.maps[p.id] or {}
    for _, pin in ipairs(m.pins or {}) do
      pins[#pins + 1] = { pin[1] + ox, pin[2] + oy, pin[3] }
    end
    for _, b in ipairs(m.bridges or {}) do
      if b.ns then
        pins[#pins + 1] = { b[1] + ox, b[2] - 1 + oy, b[1] + ox, b[4] + 1 + oy }
      else
        pins[#pins + 1] = { b[1] - 1 + ox, b[2] + oy, b[3] + 1 + ox, b[2] + oy }
      end
    end
  end
  return pins
end

-- A group whose maps ask for it (`floor0`) has its lowest floor at 0: the
-- player floats over a floor below 0.  Ice Path's floors stand only on
-- their stairs, with no pin the art could agree with.
function VoxelLevels.raise(result, parts)
  local want = false
  for _, p in ipairs(parts) do
    if (VoxelLevels.data.maps[p.id] or {}).floor0 then want = true end
  end
  if not want then return 0 end
  local low = 0
  for _, ar in ipairs(result.areas) do
    if ar.level and ar.level < low then low = ar.level end
  end
  if low < 0 then
    for _, ar in ipairs(result.areas) do
      if ar.level then ar.level = ar.level - low end
    end
  end
  return -low
end

-- Playtest (2026-12-03): Diglett's Cave looked flat.  Polished walks on its
-- raised cave floor ($13) and rings the corridors with rims; the mod stands
-- the floor and the rims both at 16 px, so the walls lay level with the
-- path.  Its art draws no heights the solver can trust (the dark rooms are
-- left without a step), so on a map that asks for it (`rockWalls = h`)
-- every floor the player reaches is one level (0) and the floors no path
-- reaches (the rock masses between corridors, drawn with floor tiles) stand
-- `h` px over it; the rims stand `h` over the lowest floor beside them.
function VoxelLevels.rockLevels(result, id, map)
  local h = (VoxelLevels.data.maps[id] or {}).rockWalls
  if not (h and map and map.def) then return end
  -- `solveReached`: the solver's levels stand (VoxelLevels.dropUnreached)
  if (VoxelLevels.data.maps[id] or {}).solveReached then return end
  local okC, Coll = pcall(require, "src.core.CollPermissions")
  if not (okC and type(Coll) == "table" and type(Coll.of) == "function") then return end
  local function perm(c)
    local p = Coll.of(c)
    return p == Coll.LAND and "land" or p == Coll.WATER and "water" or "wall"
  end
  local seen = require(top .. ".compat.VoxelWalkRock").reach(map, perm)
  local w = map.def.width * 2
  for _, ar in ipairs(result.areas) do
    local reached = false
    for _, c in ipairs(ar.cells) do
      if seen[c[2] * w + c[1]] then reached = true; break end
    end
    ar.level = reached and 0 or h
  end
end

-- Playtest (2026-12-07): Cerulean Cave.  Its raised platforms, stairs and
-- water draw heights the solver can trust, but its rock masses (cave floor
-- inside the rims that no path reaches, the ring round the map too) draw
-- faces of their own: solved with the rest, they dropped the real floors'
-- faces and pulled the floors out of place.  On a map that asks for it
-- (`solveReached`, with `rockWalls`) the masses are walls to the solver
-- (`g`'s collision), so only the floors the player reaches take levels, and
-- the masses stand `rockWalls` over the lowest floor beside them.
function VoxelLevels.dropUnreached(g, map)
  local okC, Coll = pcall(require, "src.core.CollPermissions")
  if not (okC and type(Coll) == "table" and type(Coll.of) == "function" and map.def) then return end
  local function perm(c)
    local p = Coll.of(c)
    return p == Coll.LAND and "land" or p == Coll.WATER and "water" or "wall"
  end
  local seen = require(top .. ".compat.VoxelWalkRock").reach(map, perm)
  local w, coll = map.def.width * 2, g.coll
  g.coll = function(x, y)
    local c = coll(x, y)
    if c ~= nil and perm(c) == "land" and not seen[y * w + x] then return ROCK_WALL end
    return c
  end
end

-- Solves the group `id` belongs to; fills `infos` for each of its maps.
local function solveGroup(id, map)
  local ids = groupOf[id]
  local defOf = function(m) return world and world.maps and world.maps[m] or (m == id and map.def) or nil end
  local present = {}
  for _, m in ipairs(ids) do
    if defOf(m) then present[#present + 1] = m end
  end
  -- The asked map first, so a group the world cannot join still solves it.
  table.sort(present, function(a, b) return (a == id) and b ~= id end)
  local at = Levels.layout(present, defOf)
  local parts, data = {}, nil
  for _, m in ipairs(present) do
    if at[m] then
      local def = defOf(m)
      local record = (m == id and map.tileset) or (world and world.tilesets and world.tilesets[def.tileset])
      local mapObj = (m == id) and map or (record and require("src.world.Map").new(def, record))
      data = data or tileData(def, record)
      if mapObj and record then
        local g = VoxelLevels.gridOf(m, mapObj, record)
        if (VoxelLevels.data.maps[m] or {}).solveReached then VoxelLevels.dropUnreached(g, mapObj) end
        parts[#parts + 1] = { g, at[m][1], at[m][2], id = m }
      end
    end
  end
  if not data or #parts == 0 then
    infos[id] = false
    return
  end
  local grid = Levels.join(parts)
  local result = Levels.solve(grid, data, VoxelLevels.pinsOf(parts, grid))
  result.W = grid.W
  VoxelLevels.raise(result, parts)
  if #parts == 1 then VoxelLevels.rockLevels(result, parts[1].id, map) end
  for _, p in ipairs(parts) do
    local scale = VoxelLevels.data.maps[p.id].scale or 1
    infos[p.id] = heights(p.id, p[1], result, p[2] - grid.x0, p[3] - grid.y0, data, scale)
  end
end

-- The heights of map `map` (nil when it is not listed).
function VoxelLevels.forMap(map)
  local id = map and (map.id or (map.def and map.def.id))
  if not id or not groupOf[id] or (VoxelLevels.data.off or {})[id] then return nil end
  if infos[id] == nil then
    local ok, err = pcall(solveGroup, id, map)
    if not ok then
      infos[id] = false
      if VoxelLevels.log then VoxelLevels.log("voxel: mountain levels off on %s (%s)", id, tostring(err)) end
    end
  end
  return infos[id] or nil
end

-- The tile's height on a listed map: kind ("floor", "water", "terrain",
-- "beside") and the height in px.
function VoxelLevels.heightAt(info, tx, ty)
  local W = info.W
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  -- Outside the map: the nearest edge cell's answer.
  local ix = math.max(0, math.min(W - 1, cx))
  local iy = math.max(0, math.min(info.H - 1, cy))
  if ix ~= cx or iy ~= cy then
    tx, ty = ix * 2 + tx % 2, iy * 2 + ty % 2
    cx, cy = ix, iy
  end
  local c = cy * W + cx
  if info.floor[c] then return info.water[c] and "water" or "floor", info.floor[c] end
  local t = info.terrain[ty * W * 2 + tx]
  if t then return "terrain", t end
  return "beside", info.beside[c] or 0
end

-- A copy of shape `s` with height `h`, cached per shape and height (the
-- mod's shapes are shared tables: never write into one).
local rockWallShape
local skirts
local copies = setmetatable({}, { __mode = "k" })
local function withH(s, h, flatten)
  local per = copies[s]
  if not per then per = {}; copies[s] = per end
  local key = flatten and -h - 100000 or h
  local c = per[key]
  if not c then
    c = {}
    for k, v in pairs(s) do c[k] = v end
    c.h = h
    c.authored = true
    if flatten then c.flat = true end
    per[key] = c
  end
  return c
end

-- The tallest lip a rock edge keeps over the floor beside it on a listed
-- map (the mod's own terrain edges: lipHeight and shoreHeight, 2 px).
VoxelLevels.LIP = 2

-- Terrain the floor heights replace: a flat tile, or one of the mountain
-- classes (art "flat", base "wall"), or a bare wall box.
local function isTerrain(s)
  return s.flat or s.art == "flat" or s.class == "wall"
end

-- On a `rockWalls` map (VoxelLevels.rockLevels): the cave's rims stand the
-- map's wall height over the lowest floor beside them (by the highest, a
-- rim between a corridor and a rock mass would stand over the mass); a rim
-- drawn on a floor cell (the thin ridges, walkable from three sides) lies
-- on it.  A stair whose floors are one level, and the step under an exit
-- mat ($32, his upright wall), are plain ground: no wall stands in the
-- doorway of a floor that no longer drops.
local GROUND = { class = "ground", art = "flat", base = "ground", h = 0, flat = true }
VoxelLevels.ROCK_RIMS = { gleaming_cave_rim = true, gleaming_cave_plateau = true }
rockWallShape = function(info, s, kind, h, tx, ty)
  if s.art == "stair" or (s.class == "wall" and s.art == "upright") then return withH(GROUND, h, true) end
  if not VoxelLevels.ROCK_RIMS[s.class] then return nil end
  if kind == "floor" then
    if s.class == "gleaming_cave_rim" then return withH(s, h) end
    return nil
  end
  local low = info.besideLow and info.besideLow[math.floor(ty / 2) * info.W + math.floor(tx / 2)]
  return withH(s, (low or h) + info.rockWalls)
end

-- Peaks (Mt. Silver's summit, docs/dev/mt-silver-epic-plan.md): on a map
-- with a `peaks` option, a cell no path reaches rises with its distance
-- from the nearest floor the player walks (`first` px beside it, `step` px
-- more per cell, `jag` px of fixed jitter every other step, at most `max`
-- px over that floor), so the rock round a summit reads as a crown of
-- mountain, not a flat mesa.  A cell with a walked floor north of it in its
-- column stays low (`front` px at most): nothing rises between the camera
-- and the player.  The void (block 0) is not rock and stays out.  A
-- battlefield's (`allFloors`) walked floor is every floor it has.  Cells
-- are 16 px; nil where a cell is not a peak.
-- Route 45 (playtest 2026-12-07): `rockOnly` raises only the rock mass no
-- path reaches (land by collision); its rims and the wall cells its jump
-- ledges hop stay at the heights the solver gives them, a rim or a ledge's
-- face, not a peak.
function VoxelLevels.peaks(info, map, cfg)
  local W, H = info.W, info.H
  local okC, Coll = pcall(require, "src.core.CollPermissions")
  if not (okC and type(Coll) == "table" and type(Coll.of) == "function") then return {} end
  local function perm(c)
    local p = Coll.of(c)
    return p == Coll.LAND and "land" or p == Coll.WATER and "water" or "wall"
  end
  -- a battlefield has no warps to walk from: its floors are the walk
  local seen = cfg.allFloors and setmetatable({}, { __index = function() return true end })
    or require(top .. ".compat.VoxelWalkRock").reach(map, perm)
  local function walked(c) return seen[c] and info.floor[c] ~= nil end
  -- breadth first from every walked floor, 8 ways: the distance and the
  -- floor it was measured from
  local dist, base, q = {}, {}, {}
  for c = 0, W * H - 1 do
    if walked(c) then dist[c], base[c] = 0, info.floor[c]; q[#q + 1] = c end
  end
  local i = 1
  while q[i] do
    local c = q[i]; i = i + 1
    local x, y = c % W, math.floor(c / W)
    for dy = -1, 1 do
      for dx = -1, 1 do
        local nx, ny = x + dx, y + dy
        if (dx ~= 0 or dy ~= 0) and nx >= 0 and ny >= 0 and nx < W and ny < H then
          local n = ny * W + nx
          if dist[n] == nil then dist[n], base[n] = dist[c] + 1, base[c]; q[#q + 1] = n end
        end
      end
    end
  end
  local blocks, bw = map.def.blocks, map.def.width
  local out = {}
  for c = 0, W * H - 1 do
    local x, y = c % W, math.floor(c / W)
    local block = blocks and blocks[math.floor(y / 2) * bw + math.floor(x / 2) + 1]
    -- `rockOnly`: only the rock mass no path reaches (land by collision);
    -- rims and the cells a ledge jumps keep their own heights
    local rock = true
    if cfg.rockOnly then
      local okc, cc = pcall(map.cellCollision, map, x, y)
      rock = okc and cc ~= nil and perm(cc) == "land"
    end
    if rock and dist[c] and dist[c] > 0 and block ~= 0 then
      local front = false
      for yy = 0, y - 1 do
        if walked(yy * W + x) then front = true; break end
      end
      local d = dist[c]
      if front then
        out[c] = base[c] + math.min(cfg.front, cfg.first + (d - 1) * 4)
      else
        local jag = d > 1 and ((x * 7 + y * 13) % 3) * (cfg.jag or 0) or 0
        out[c] = base[c] + math.min(cfg.max, cfg.first + (d - 1) * cfg.step + jag)
      end
    end
  end
  return out
end

-- The peak's height under tile (tx, ty), or nil.
function VoxelLevels.peakAt(info, tx, ty, map)
  local cfg = (VoxelLevels.data.maps[info.id] or {}).peaks
  if not (cfg and map and map.def) then return nil end
  if info.peakH == nil then
    local ok, out = pcall(VoxelLevels.peaks, info, map, cfg)
    info.peakH = ok and out or false
    if not ok and VoxelLevels.log then VoxelLevels.log("voxel: peaks off on %s (%s)", tostring(info.id), tostring(out)) end
  end
  if not info.peakH then return nil end
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  if cx < 0 or cy < 0 or cx >= info.W or cy >= info.H then return nil end
  return info.peakH[cy * info.W + cx]
end

-- `s` (the mod's shape) as it stands on a listed map.
function VoxelLevels.shape(info, s, tx, ty, map)
  if type(s) ~= "table" then return s end
  -- a place's own shape (compat/VoxelSplit.CELLS) is already at its height
  if s.placed then return s end
  -- a peak's rock (its stairs keep their floors)
  if s.art ~= "stair" then
    local peak = VoxelLevels.peakAt(info, tx, ty, map)
    if peak then return withH(s, peak) end
  end
  local kind, h = VoxelLevels.heightAt(info, tx, ty)
  -- on a bridge's deck: the deck while its blocks are the walk-over ones
  -- (land), the water under it while they are the walk-under ones
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  local deck = info.deck and info.deck[cy * info.W + cx]
  if deck and info.deckLand and info.deckLand[cy * info.W + cx] then
    -- over land: the deck while its blocks wall its edges, the path under
    -- it otherwise (the floor answer below)
    if map and map.cellCollision and DECK_EDGE[map:cellCollision(cx, cy)] then return withH(s, deck, true) end
  elseif deck and map and map.isWaterCell and not map:isWaterCell(cx, cy) then
    return withH(s, deck, true)
  end
  local pool = info.pool and info.pool[cy * info.W + cx]
  if pool then return withH(s, pool, true) end
  if kind == "water" then return withH(s, h + math.min(0, s.h or 0)) end
  if kind == "floor" then
    if isTerrain(s) then return withH(s, h) end
    return withH(s, h + (s.h or 0))
  end
  -- Playtest (2026-11-23): Mt. Mortar's stairs.  The mod builds a stair
  -- cell as one model from its top-left tile's height, lifted by the floor
  -- under each quad: stepped per row, it came out as two flights.  It is
  -- the flight's rise here, and liftQuads stands it on its foot.
  local stair = s.art == "stair" and info.stairRise
    and info.stairRise[math.floor(ty / 2) * info.W + math.floor(tx / 2)]
  if stair then return withH(s, stair) end
  if info.rockWalls then
    local h2 = rockWallShape(info, s, kind, h, tx, ty)
    if h2 then return h2 end
  end
  if kind == "terrain" then return withH(s, h, true) end
  -- Playtest (2026-12-03): Mt. Mortar's lake shores stood as walls 48 px
  -- tall out of the water.  The mod's rock edges by the water (its terrain
  -- edges: base "ledge") are a low lip, but its mountain height field
  -- raises them with the rest of the rock.  Here the floors carry the
  -- cliffs, so an edge on a cell with no floor is a lip over the highest
  -- floor beside it, not a second mountain on top of it.
  if s.base == "ledge" and s.art == "top" then return withH(s, h + math.min(s.h or 0, VoxelLevels.LIP)) end
  -- a cave's rock wall stands its own height over the highest floor
  -- beside it (Ice Path: walls are walls, only the stairs drop)
  -- Playtest (2026-12-03): Seafoam's ice platforms are raised floors
  -- ringed by a thin rock rim, the stairs cut into the rim down to the
  -- water.  A map that asks for it (`rimLip`) stands a rim that lip over
  -- the highest floor beside it; a rock out in the water keeps its own
  -- height.  By `caveWalls` the rims stood 16 px over the platform, which
  -- read as a pit between tall walls.
  if info.rimLip and s.class == "wall" then return withH(s, math.max(h + info.rimLip, s.h or 0)) end
  if info.caveWalls and s.class == "wall" then return withH(s, h + (s.h or 0)) end
  if isTerrain(s) then return withH(s, h) end
  return withH(s, h + (s.h or 0))
end

-- The orbit camera looks at height 0 (Voxel3D.viewProjection's focus), so
-- on a floor 128 px up the terrain rose into the lens and hid the player.
-- On a listed map the camera rises with the player's floor, eased so a
-- flight of stairs is a glide, not a jump.  A raised camera is the world
-- moved down: the matrix gets a translate, the eye and the focus the lift.
local lift = { h = 0, map = nil }

function VoxelLevels.cameraLift(state, groundAt)
  local map = state and state.map
  local p = state and state.player
  if not (map and p and groundAt and VoxelLevels.forMap(map)) then
    lift.h, lift.map = 0, nil
    return 0
  end
  local target = groundAt(map, p.cellX, p.cellY) or 0
  if lift.map == nil then
    lift.h = target
  else
    lift.h = lift.h + (target - lift.h) * 0.15
    if math.abs(target - lift.h) < 0.25 then lift.h = target end
  end
  lift.map = map
  return lift.h
end

local function installCamera(V)
  local ok3, Voxel3D = pcall(V.require, "Voxel3D")
  local okS, VoxelScene = pcall(V.require, "VoxelScene")
  local okM, Mat4 = pcall(V.require, "Mat4")
  if not (ok3 and okS and okM and type(Voxel3D) == "table" and type(VoxelScene) == "table"
          and type(Voxel3D.viewProjection) == "function" and type(VoxelScene.render) == "function"
          and type(VoxelScene.groundAt) == "function") then
    return false
  end
  local current = nil
  local render = VoxelScene.render
  local function done(...) current = nil; return ... end
  VoxelScene.render = function(state, ...)
    current = state
    return done(render(state, ...))
  end
  local viewProjection = Voxel3D.viewProjection
  Voxel3D.viewProjection = function(cx, cy, vw, vh)
    local m = viewProjection(cx, cy, vw, vh)
    -- only the overworld's orbit: a placed camera (battle, first person)
    -- brings its own eye
    if not current or Voxel3D.camera then return m end
    local h = VoxelLevels.cameraLift(current, VoxelScene.groundAt)
    if h == 0 then return m end
    local e, f = Voxel3D.eye, Voxel3D.focus
    if e then Voxel3D.eye = { e[1], e[2] + h, e[3] } end
    if f then Voxel3D.focus = { f[1], f[2] + h, f[3] } end
    return Mat4.mul(m, Mat4.translate(0, -h, 0))
  end
  return true
end

-- Things the mod builds at height 0 beside the terrain (Structures.forMap):
-- the tall-grass tufts, the flowers, the extracted props, the round and the
-- authored stamps (the trees), the figures.  On a listed map each stands
-- on the floor under its middle.  A stamp's tile is claimed ground the
-- mesher paints at height 0, so a raised floor gets a lid of that ground
-- at its level over the hole.
-- The floor a stamp (a rock, a tree) stands on: the lowest floor around a
-- rock on a `rocksLow` map.
local function stampFloorAt(info, tx, ty)
  local kind, h = VoxelLevels.heightAt(info, tx, ty)
  if kind == "beside" and info.besideLow then
    local cx = math.max(0, math.min(info.W - 1, math.floor(tx / 2)))
    local cy = math.max(0, math.min(info.H - 1, math.floor(ty / 2)))
    return kind, info.besideLow[cy * info.W + cx] or h
  end
  return kind, h
end
VoxelLevels.stampFloorAt = stampFloorAt

local function floorAt(info, x, z)
  local _, h = VoxelLevels.heightAt(info, math.floor(x / 8), math.floor(z / 8))
  return h or 0
end
local function stampFloor(info, x, z)
  local _, h = stampFloorAt(info, math.floor(x / 8), math.floor(z / 8))
  return h or 0
end

local function liftQuads(info, quads)
  for _, q in ipairs(quads or {}) do
    local x = (q[1][1] + q[2][1] + q[3][1] + q[4][1]) / 4
    local z = (q[1][3] + q[2][3] + q[3][3] + q[4][3]) / 4
    local cx, cz = math.floor(x / 16), math.floor(z / 16)
    local foot = info.stairFoot
    -- Playtest (2026-12-07): a north flight's east side lies on its cell's
    -- east edge, so its middle read the cell east of it (the rock beside
    -- the stairs) and stood that much higher, a sliver of stair over the
    -- rim.  A quad on a cell edge belongs to the stair cell it touches.
    if foot and not foot[cz * info.W + cx] and x == cx * 16 and foot[cz * info.W + cx - 1] then cx = cx - 1 end
    if foot and not foot[cz * info.W + cx] and z == cz * 16 and foot[(cz - 1) * info.W + cx] then cz = cz - 1 end
    local h = foot and foot[cz * info.W + cx] or floorAt(info, x, z)
    if h ~= 0 then
      for i = 1, 4 do q[i] = { q[i][1], q[i][2] + h, q[i][3] } end
    end
  end
end

-- The middle of a stamp's model, in world px.
local function middleOf(st)
  local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
  for _, q in ipairs(st.quads or {}) do
    for i = 1, 4 do
      x0, x1 = math.min(x0, q[i][1]), math.max(x1, q[i][1])
      z0, z1 = math.min(z0, q[i][3]), math.max(z1, q[i][3])
    end
  end
  if x0 > x1 then return st.mx or 0, st.mz or 0 end
  return (st.mx or 0) + (x0 + x1) / 2, (st.mz or 0) + (z0 + z1) / 2
end

-- A copy of a shared template's quads raised by h (cached per template).
local raised = setmetatable({}, { __mode = "k" })
local function raisedQuads(quads, h)
  local per = raised[quads]
  if not per then per = {}; raised[quads] = per end
  if not per[h] then
    local out = {}
    for n, q in ipairs(quads) do
      local c = {}
      for k, v in pairs(q) do c[k] = v end
      for i = 1, 4 do c[i] = { q[i][1], q[i][2] + h, q[i][3] } end
      out[n] = c
    end
    per[h] = out
  end
  return per[h]
end

-- Playtest (2026-12-07): Rocky Beach's trees on the island's grass, over
-- the sand beside it.  A lid is a flat quad at its floor's level with no
-- sides, so under its edge the ground the mod paints at height 0 showed
-- as a white gap.  Each lid edge over lower ground gets a wall down to it,
-- in the map's own cliff face (the atlas tile its face rows use most).
local function faceTileOf(info, map)
  if info.skirtTile ~= nil then return info.skirtTile or nil end
  local count, best, tile = {}, 0, nil
  local TW = info.W * 2
  for k in pairs(info.terrain) do
    local tx, ty = k % TW, math.floor(k / TW)
    if not (info.stairRise and info.stairRise[math.floor(ty / 2) * info.W + math.floor(tx / 2)]) then
      local t = map:tileAt(tx, ty)
      if t then
        count[t] = (count[t] or 0) + 1
        if count[t] > best then best, tile = count[t], t end
      end
    end
  end
  info.skirtTile = tile or false
  return tile
end

local SKIRT_SIDES = {
  -- { dx, dy, the edge's two corners (x, z as offsets in the tile), shade }
  { 0, 1, { 0, 8 }, { 8, 8 }, 0.8 },
  { 0, -1, { 8, 0 }, { 0, 0 }, 0.8 },
  { 1, 0, { 8, 8 }, { 8, 0 }, 0.7 },
  { -1, 0, { 0, 0 }, { 0, 8 }, 0.7 },
}

skirts = function(info, S, map, lidded, lidList)
  if #lidList == 0 then return end
  local face = faceTileOf(info, map)
  if not face then return end
  local ts = map.tileset or {}
  local perRow = ts.tilesPerRow or 16
  local aw, ah = ts.imageWidth or perRow * 8, ts.imageHeight or 48
  local inset = 0.02
  local fx, fy = (face % perRow) * 8, math.floor(face / perRow) * 8
  local u0, u1 = (fx + inset) / aw, (fx + 8 - inset) / aw
  local v0, v1 = (fy + inset) / ah, (fy + 8 - inset) / ah
  -- the ground beside a lid: another lid's level, a skipped tile with no
  -- lid painted at 0, else the tile's own height
  local function ground(tx, ty)
    local k = (ty + 64) * 4096 + (tx + 64)
    if lidded[k] then return lidded[k] end
    if S.skip and S.skip[k] then return 0 end
    local _, h = VoxelLevels.heightAt(info, tx, ty)
    return h or 0
  end
  for _, l in ipairs(lidList) do
    local tx, ty, h = l[1], l[2], l[3]
    for _, sd in ipairs(SKIRT_SIDES) do
      local b = ground(tx + sd[1], ty + sd[2])
      if b < h then
        local ax, az = tx * 8 + sd[3][1], ty * 8 + sd[3][2]
        local cx, cz = tx * 8 + sd[4][1], ty * 8 + sd[4][2]
        -- 8 px rows of the face, the top one cut to what is left
        local y = b
        while y < h do
          local yTop = math.min(h, y + 8)
          local vt = v1 - (v1 - v0) * (yTop - y) / 8
          S.objectQuads[#S.objectQuads + 1] = {
            { ax, y, az }, { cx, y, cz }, { cx, yTop, cz }, { ax, yTop, az },
            uv = { { u0, v1 }, { u1, v1 }, { u1, vt }, { u0, vt } }, shade = sd[5], cartLid = true,
          }
          y = yTop
        end
      end
    end
  end
end

local function lids(info, S, map)
  local ts = map.tileset or {}
  local perRow = ts.tilesPerRow or 16
  local aw, ah = ts.imageWidth or perRow * 8, ts.imageHeight or 48
  local inset = 0.02
  local id = map.id or (map.def and map.def.id)
  local noLids = (VoxelLevels.data.maps[id] or {}).noLids or {}
  local function open(tx, ty)
    for _, r in ipairs(noLids) do
      if tx >= r[1] and tx < r[1] + r[3] and ty >= r[2] and ty < r[2] + r[4] then return true end
    end
    return false
  end
  -- Playtest (2026-12-03): Beautiful Beach's trees by a sand cove.  The
  -- mod paints a stamp's claimed tile with the ground of a floor at its own
  -- height, which was the cove's sand under trees standing on the island's
  -- grass.  A `standAt` box that names a cell ({ ..., { x, y } }) lays the
  -- lids inside it with that cell's ground.
  local boxes = (VoxelLevels.data.maps[id] or {}).standAt or {}
  local function boxArt(tx, ty)
    local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
    for _, b in ipairs(boxes) do
      if b[6] and cx >= b[1] and cx <= b[3] and cy >= b[2] and cy <= b[4] then
        return map:tileAt(b[6][1] * 2 + tx % 2, b[6][2] * 2 + ty % 2)
      end
    end
    return nil
  end
  local lidded, lidList = {}, {}
  for k, skipped in pairs(S.skip or {}) do
    local g = S.ground and S.ground[k]
    local tx, ty = k % 4096 - 64, math.floor(k / 4096) - 64
    if skipped and type(g) == "number" and not open(tx, ty) then
      local kind, h = stampFloorAt(info, tx, ty)
      -- a stair cell is the mod's flight (ground 0 is its tile id, not a
      -- stamp's claim): a lid there covered the steps
      local stair = info.stairRise and info.stairRise[math.floor(ty / 2) * info.W + math.floor(tx / 2)]
      if h > 0 and kind ~= "water" and not stair then
        g = boxArt(tx, ty) or g
        local ax, ay = (g % perRow) * 8, math.floor(g / perRow) * 8
        local u0, u1 = (ax + inset) / aw, (ax + 8 - inset) / aw
        local v0, v1 = (ay + inset) / ah, (ay + 8 - inset) / ah
        local x0, z0 = tx * 8, ty * 8
        S.objectQuads[#S.objectQuads + 1] = {
          { x0, h, z0 }, { x0 + 8, h, z0 }, { x0 + 8, h, z0 + 8 }, { x0, h, z0 + 8 },
          uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }, shade = 1, cartLid = true,
        }
        lidded[k] = h
        lidList[#lidList + 1] = { tx, ty, h }
      end
    end
  end
  skirts(info, S, map, lidded, lidList)
end

-- A bridge is a deck slab at its level over the water: the deck's own art
-- on top, 4 px of it on the open sides, and the water's ground under it.
local DECK_THICK = 4
local function bridgeDecks(info, S, map)
  local ts = map.tileset or {}
  local perRow = ts.tilesPerRow or 16
  local aw, ah = ts.imageWidth or perRow * 8, ts.imageHeight or 48
  local W = info.W
  local function uv(t)
    local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
    return (ax + 0.02) / aw, (ax + 7.98) / aw, (ay + 0.02) / ah, (ay + 7.98) / ah
  end
  local function deckAt(tx, ty)
    if tx < 0 or ty < 0 or tx >= W * 2 or ty >= info.H * 2 then return nil end
    return info.deck[math.floor(ty / 2) * W + math.floor(tx / 2)]
  end
  -- the floor drawn under a deck over rocks: the ground of the nearest tile
  -- along its row that is no deck (the rocks' own claimed ground)
  local function rockTile(tx, ty)
    for d = 1, 6 do
      for _, sx in ipairs({ tx - d * 2, tx + d * 2 }) do
        if sx >= 0 and sx < W * 2 and not deckAt(sx, ty) then
          local k = (ty + 64) * 4096 + (sx + 64)
          return S.ground[k] or map:tileAt(sx, ty)
        end
      end
    end
    return nil
  end
  -- the water drawn under a deck tile: the same tile of the nearest water
  -- cell up or down its column that is no deck
  local function waterTile(tx, ty)
    for d = 1, 6 do
      for _, sy in ipairs({ ty - d * 2, ty + d * 2 }) do
        local c = math.floor(sy / 2) * W + math.floor(tx / 2)
        if sy >= 0 and sy < info.H * 2 and info.water[c] and not info.deck[c] then return map:tileAt(tx, sy) end
      end
    end
    return nil
  end
  for c, h in pairs(info.deck) do
    local cx, cy = c % W, math.floor(c / W)
    for t = 0, 3 do
      local tx, ty = cx * 2 + t % 2, cy * 2 + math.floor(t / 2)
      local tile = map:tileAt(tx, ty)
      if tile then
        local k = (ty + 64) * 4096 + (tx + 64)
        -- over land the mod draws the path under the deck itself (a skipped
        -- tile's ground is painted at height 0, under the path's floor)
        local w = not info.deckLand[c] and (info.deckRock[c] and rockTile(tx, ty) or waterTile(tx, ty))
        if w then
          S.skip[k] = true
          S.ground[k] = w
        end
        local u0, u1, v0, v1 = uv(tile)
        local x0, z0, x1, z1 = tx * 8, ty * 8, tx * 8 + 8, ty * 8 + 8
        local q = S.objectQuads
        -- gpicart (2026-11-27): the path under a bridge over land showed the
        -- bridge's own art; it takes the mountain's rock, laid just over it
        local endX = info.deckLand[c]
        local rock = endX and info.floor[c] and info.floor[c] < h and map:tileAt(endX * 2 + t % 2, ty)
        if rock then
          local r0, r1, s0, s1 = uv(rock)
          local fy = info.floor[c] + 0.05
          q[#q + 1] = { { x0, fy, z0 }, { x1, fy, z0 }, { x1, fy, z1 }, { x0, fy, z1 },
            uv = { { r0, s0 }, { r1, s0 }, { r1, s1 }, { r0, s1 } }, shade = 1, cartDeck = true }
        end
        q[#q + 1] = { { x0, h, z0 }, { x1, h, z0 }, { x1, h, z1 }, { x0, h, z1 },
          uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }, shade = 1, cartDeck = true }
        local b = h - DECK_THICK
        local side = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } }
        if not info.deckNs[c] and not deckAt(tx, ty + 1) then
          q[#q + 1] = { { x0, b, z1 }, { x1, b, z1 }, { x1, h, z1 }, { x0, h, z1 },
            uv = side, shade = 0.8, cartDeck = true }
        end
        if not info.deckNs[c] and not deckAt(tx, ty - 1) then
          q[#q + 1] = { { x1, b, z0 }, { x0, b, z0 }, { x0, h, z0 }, { x1, h, z0 },
            uv = side, shade = 0.8, cartDeck = true }
        end
        -- a north-south bridge is open to the east and the west
        if info.deckNs[c] and not deckAt(tx + 1, ty) then
          q[#q + 1] = { { x1, b, z1 }, { x1, b, z0 }, { x1, h, z0 }, { x1, h, z1 },
            uv = side, shade = 0.7, cartDeck = true }
        end
        if info.deckNs[c] and not deckAt(tx - 1, ty) then
          q[#q + 1] = { { x0, b, z0 }, { x0, b, z1 }, { x0, h, z1 }, { x0, h, z0 },
            uv = side, shade = 0.7, cartDeck = true }
        end
      end
    end
  end
end

function VoxelLevels.lift(S, map)
  local info = VoxelLevels.forMap(map)
  if not (info and S) or S.cartLevelsLifted then return S end
  S.cartLevelsLifted = true
  -- Playtest (2026-12-07): Rocky Beach's row of trees under the beach's
  -- cliff stood on a ledge between two floors and read badly.  A map's
  -- `noStamps` boxes ({ x0, y0, x1, y1 }, cells) drop the stamps (trees,
  -- rocks) whose middle is in them; the cells stay walls.
  local clear = (VoxelLevels.data.maps[info.id] or {}).noStamps
  if clear then
    local function inBox(st)
      local x, z = middleOf(st)
      local cx, cy = math.floor(x / 16), math.floor(z / 16)
      for _, b in ipairs(clear) do
        if cx >= b[1] and cx <= b[3] and cy >= b[2] and cy <= b[4] then return true end
      end
      return false
    end
    for _, list in ipairs({ S.assetStamps or {}, S.roundStamps or {} }) do
      for i = #list, 1, -1 do
        if inBox(list[i]) then table.remove(list, i) end
      end
    end
  end
  liftQuads(info, S.grassQuads)
  liftQuads(info, S.flowerQuads)
  liftQuads(info, S.objectQuads)
  for _, st in ipairs(S.assetStamps or {}) do
    local h
    if st.cartFoot == "front" and st.cartBox then
      -- a piece of a face (voxel/props.lua's `foot`): on the floor in front
      local b = st.cartBox
      h = floorAt(info, (b[1] + b[3] / 2) * 8, (b[2] + b[4]) * 8 + 4)
    else
      h = stampFloor(info, middleOf(st))
    end
    if h ~= 0 then
      st.my = (st.my or 0) + h
      -- the instanced trees are drawn at height 0 whatever `my` says
      st.tree = nil
    end
  end
  for _, st in ipairs(S.roundStamps or {}) do
    local h = stampFloor(info, middleOf(st))
    if h ~= 0 then st.quads = raisedQuads(st.quads, h) end
  end
  for _, f in ipairs(S.figures or {}) do
    f.y = (f.y or 0) + floorAt(info, f.wx or 0, f.wz or 0)
  end
  lids(info, S, map)
  bridgeDecks(info, S, map)
  return S
end

local function installLift(V)
  local ok, Structures = pcall(V.require, "Structures")
  if not (ok and type(Structures) == "table" and type(Structures.forMap) == "function") then return false end
  local forMap = Structures.forMap
  Structures.forMap = function(map, ...)
    return VoxelLevels.lift(forMap(map, ...), map)
  end
  return true
end

-- The overworld battle stages on the map: BattleArena.clearance asks
-- whether the camera sees both mons, with the rig and the mons at height
-- 0.  On a raised floor every line ran through rock, no arena passed and
-- the fight fell back to one the camera sat inside.  On a listed map it is
-- asked about heights over the arena's own floor, and only of an arena
-- whose two mons stand on the same floor.  A canyon's rim between the
-- camera and the mons grazed the lines and hid the near mon's lower half,
-- so ground over the arena's floor counts 8 px taller.
function VoxelLevels.clearance(original, VoxelScene, BattleScene, map, arena)
  if not VoxelLevels.forMap(map) or arena.discs then return original(map, arena) end
  local groundAt = VoxelScene.groundAt
  local g = BattleScene.groundY(map, arena) or 0
  if arena.enemyCell then
    local ok, e = pcall(groundAt, map, arena.enemyCell[1], arena.enemyCell[2])
    if ok and e and e ~= g then return false end
  end
  if g == 0 then return original(map, arena) end
  -- the mod reads one tile of the cell; a rim or a face can stand taller
  -- in the other three, so the highest of the four counts here
  local info = VoxelLevels.forMap(map)
  VoxelScene.groundAt = function(m, x, y)
    local h = groundAt(m, x, y) or 0
    if m == map then
      for t = 0, 3 do
        local _, th = VoxelLevels.heightAt(info, x * 2 + t % 2, y * 2 + math.floor(t / 2))
        if th and th > h then h = th end
      end
    end
    -- anything over the arena's floor counts a block (8 px) taller: the
    -- lines run to the mons' middles, and a ridge they graze still hides
    -- half a sprite
    if h > g then return h - g + 8 end
    return h - g
  end
  local ok, r = pcall(original, map, arena)
  VoxelScene.groundAt = groundAt
  if not ok then error(r, 0) end
  return r
end

local function installBattle(V)
  local okA, BattleArena = pcall(V.require, "BattleArena")
  local okS, VoxelScene = pcall(V.require, "VoxelScene")
  local okB, BattleScene = pcall(V.require, "BattleScene")
  if not (okA and okS and okB and type(BattleArena) == "table" and type(BattleArena.clearance) == "function"
          and type(BattleScene) == "table" and type(BattleScene.groundY) == "function") then
    return false
  end
  local original = BattleArena.clearance
  BattleArena.clearance = function(map, arena)
    return VoxelLevels.clearance(original, VoxelScene, BattleScene, map, arena)
  end
  return true
end

-- Wraps the mod's TileShape.at and TileShape.bindWorld (V: the mod's lib).
function VoxelLevels.install(V, Log)
  if Log then VoxelLevels.log = function(...) Log.say(...) end end
  local ok, TileShape = pcall(V.require, "TileShape")
  if not (ok and type(TileShape) == "table" and type(TileShape.at) == "function") then
    if Log then Log.say("voxel: mountain levels off (no TileShape.at)") end
    return false
  end
  if TileShape.cartLevelsWrapped then return true end
  local original = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    local s = original(map, shapes, tile, tx, ty)
    local info = VoxelLevels.forMap(map)
    if not info then return s end
    return VoxelLevels.shape(info, s, tx, ty, map)
  end
  if type(TileShape.bindWorld) == "function" then
    local bind = TileShape.bindWorld
    TileShape.bindWorld = function(state)
      if state and state.maps and state.tilesets then VoxelLevels.bind(state.maps, state.tilesets) end
      return bind(state)
    end
  end
  if not installCamera(V) and Log then Log.say("voxel: mountain levels camera off") end
  if not installLift(V) and Log then Log.say("voxel: mountain levels lift off") end
  if not installBattle(V) and Log then Log.say("voxel: mountain levels battle off") end
  TileShape.cartLevelsWrapped = true
  return true
end

return VoxelLevels
