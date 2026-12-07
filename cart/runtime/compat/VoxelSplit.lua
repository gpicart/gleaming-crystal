-- Buildings drawn over two maps, for Gmarc's Gen 2 Voxel Mod (installed by
-- compat/VoxelBattle.lua beside the mountain levels).
--
-- Playtest (2026-12-01, Route 6 under Saffron City): Kanto draws some gates
-- on a seam, the roof on the last rows of the town and the front on the
-- first rows of the route.  voxel/HouseScan.lua finds them and
-- compat/VoxelHouses.lua builds the whole house on the route's map, set
-- back over the seam.  The roof's own tiles, on the town's map, were a slab
-- as high as the house: here they lie flat, under the model.
local VoxelSplit = {}
local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")

local FLAT = { class = "ground", base = "ground", h = 0, art = "flat", flat = true, authored = true }

-- Map id -> list of { x, y, w, h } (tiles): the roofs lying on that map.
local roofs

-- Tiles of one place that take a shape of their own though their tile is
-- shaped for the whole tileset: per map id, { x, y, w, h, kind } (tiles).
-- `kind` "floor" lies flat at the floor beside it, "block" stands BLOCK px
-- over it, "pit" lies flat PIT px under it, "rim" lies at it (a map of voxel/mountain_levels.lua: the floor is the highest
-- floor round the box; elsewhere 0).
-- Playtest (2026-12-03): Cinnabar Island.  The gray stone blocks by the
-- Center and the Gym are the rock's rims in the gray palette, and Gmarc's
-- mountain field, keyed by the source tile, takes them over any pin: they
-- stood as sand-coloured rock at the terraces' heights.  (The burnt
-- mansion's own blocks are its ruin's walls: voxel/big.lua.)
VoxelSplit.CELLS = {
  CINNABAR_ISLAND = {
    -- (2026-12-03, the crater at night: "the stones neither") their sides
    -- wear the block's plain middle (`side`, a tile of it): their own
    -- drawings folded down the sides read as rubble.
    { 28, 4, 4, 4, "block", side = { 29, 5 } }, { 32, 12, 8, 4, "block", side = { 34, 13 } },
    { 40, 32, 4, 4, "block", side = { 41, 33 } },
    -- Playtest (2026-12-03, at night): the volcano's crater (its black
    -- inside $7e and the inner rim $14d-$14f) stood as dark steps over the
    -- terrace.  It is a hole PIT px deep with its own drawing at the
    -- bottom; the rock round it lies at the terrace (`rim`) and its sides
    -- down into the hole wear the crater's black.
    { 33, 5, 6, 6, "pit" },
    { 32, 4, 8, 1, "rim", side = { 35, 7 } }, { 32, 11, 8, 1, "rim", side = { 35, 7 } },
    { 32, 5, 1, 6, "rim", side = { 35, 7 } }, { 39, 5, 1, 6, "rim", side = { 35, 7 } },
  },
}
VoxelSplit.BLOCK = 16
VoxelSplit.PIT = 32

local BLOCK_SHAPE = { class = "wall", base = "wall", authored = true }
-- a crater's floor wears its own (black) drawing, not the ground's
local PIT_SHAPE = { class = "wall", base = "wall", authored = true }
local RIM_SHAPE = { class = "wall", base = "wall", authored = true }
local KINDS = { block = BLOCK_SHAPE, pit = PIT_SHAPE, rim = RIM_SHAPE }
local cellShapes = {}
local function placed(kind, h, side)
  local key = kind .. ":" .. h .. ":" .. tostring(side)
  if not cellShapes[key] then
    local c = {}
    for k, v in pairs(KINDS[kind] or FLAT) do c[k] = v end
    c.h = h
    c.sideTile = side
    -- its height is final: the levels pass leaves it as it is
    c.placed = true
    cellShapes[key] = c
  end
  return cellShapes[key]
end

-- The floor round box `r` on a map of the levels solver (0 elsewhere).
local function floorRound(map, r)
  local ok, Levels = pcall(require, top .. ".compat.VoxelLevels")
  local info = ok and Levels.forMap(map)
  if not info then return 0 end
  local best = 0
  for ty = r[2] - 1, r[2] + r[4] do
    for tx = r[1] - 1, r[1] + r[3] do
      if tx < r[1] or tx >= r[1] + r[3] or ty < r[2] or ty >= r[2] + r[4] then
        local kind, h = Levels.heightAt(info, tx, ty)
        -- a pit's ring is the crater's rim: rock (its lid) as well as floor
        local take = kind == "floor" or ((r[5] == "pit" or r[5] == "rim") and kind == "terrain")
        if take and h and h > best then best = h end
      end
    end
  end
  return best
end

local function cellAt(map, id, tx, ty)
  local list = VoxelSplit.CELLS[id]
  if not list then return nil end
  for _, r in ipairs(list) do
    if tx >= r[1] and tx < r[1] + r[3] and ty >= r[2] and ty < r[2] + r[4] then
      if not r.floor or r.mapRef ~= map then r.floor, r.mapRef = floorRound(map, r), map end
      local h = r.floor + (r[5] == "block" and VoxelSplit.BLOCK or 0) - (r[5] == "pit" and VoxelSplit.PIT or 0)
      return placed(r[5], h, r.side and map.tileAt and map:tileAt(r.side[1], r.side[2]) or nil)
    end
  end
  return nil
end

-- `houses`: compat/VoxelShapes.houses (tileset -> drawings); the ones with
-- `roofMap` and `roofAt` are the buildings over a seam.
function VoxelSplit.read(houses)
  roofs = {}
  for _, list in pairs(houses or {}) do
    for _, d in ipairs(list) do
      if d.roofMap and d.roofAt then
        roofs[d.roofMap] = roofs[d.roofMap] or {}
        table.insert(roofs[d.roofMap], d.roofAt)
      end
    end
  end
  return roofs
end

-- Whether tile tx, ty of map `id` is a roof lying under another map's house.
function VoxelSplit.covered(id, tx, ty)
  local list = roofs and roofs[id]
  if not list then return false end
  for _, r in ipairs(list) do
    if tx >= r[1] and tx < r[1] + r[3] and ty >= r[2] and ty < r[2] + r[4] then return true end
  end
  return false
end

local function idOf(map) return map and (map.id or (map.def and map.def.id)) end

-- `houses()` answers the drawings (read once, at the first tile asked).
function VoxelSplit.install(V, houses)
  local ok, TileShape = pcall(V.require, "TileShape")
  if not (ok and type(TileShape) == "table" and type(TileShape.at) == "function") then return false end
  if TileShape.cartSplitWrapped then return true end
  local at = TileShape.at
  TileShape.at = function(map, shapes, tile, tx, ty)
    if not roofs then VoxelSplit.read(houses and houses()) end
    local id = idOf(map)
    if id and roofs[id] and VoxelSplit.covered(id, tx, ty) then return FLAT end
    local own = id and cellAt(map, id, tx, ty)
    if own then return own end
    return at(map, shapes, tile, tx, ty)
  end
  TileShape.cartSplitWrapped = true
  return true
end

return VoxelSplit
