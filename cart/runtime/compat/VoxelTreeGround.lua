-- Playtest (2026-11-26): on Route 44's east end, before the Ice Path, the
-- row of trees at the foot of the cliff stood on a strip of rock in 3D.
--
-- Gmarc's mod paints a floor under every model it stamps (Buildings.stamp):
-- the commonest flat tile around the model's feet.  Polished's cliff top
-- (the cart's gleaming_johto_cliff, a flat 16 px block) counts as flat, so a
-- tree with the cliff behind it and grass in front draws a tie, and the
-- north side is counted first: the rock wins and the tree's floor wears it.
--
-- This wraps Buildings.stamp: when the floor it chose is the art of a RAISED
-- neighbour (a flat tile standing above the ground), the vote runs again
-- over the neighbours at ground height (water left out) and the floors
-- already painted under the models beside it.  A model with nothing but
-- raised tiles around it keeps the mod's answer, and so do the maps whose
-- floors stand at their own heights (compat/VoxelLevels.lua): there a rock
-- floor is ground.
--
-- Playtest (2026-11-27): on Route 27, leaving Tohjo Falls east, the trees
-- by the water stood in water in 3D.  The same vote counts water as a flat
-- tile, so a tree with more water than land around it, or a row of trees
-- whose first one did, took the water as its floor.  Once the map's scene
-- is built (Structures.forMap), no cell that is land in the 2D keeps a
-- water floor: it takes the commonest land floor within two tiles, on
-- every map.
local VoxelTreeGround = {}

local top = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

-- The neighbours of the model's footprint, in the mod's order (north and
-- south of each column, then west and east of each row).
local function around(tx, ty, bw, bh)
  local out = {}
  for c = 0, bw - 1 do
    out[#out + 1] = { tx + c, ty - 1 }
    out[#out + 1] = { tx + c, ty + bh }
  end
  for r = 0, bh - 1 do
    out[#out + 1] = { tx - 1, ty + r }
    out[#out + 1] = { tx + bw, ty + r }
  end
  return out
end

-- The floor tile for a model at tx, ty (bw x bh tiles) whose floor is now
-- `chosen`, or nil to keep it.  `baseClass(shape)`: the mod's
-- TileShape.baseClass.
function VoxelTreeGround.floor(S, tx, ty, bw, bh, chosen, baseClass)
  if chosen == nil or chosen == false then return nil end
  local raised, votes = false, {}
  local best, bestN = nil, 0
  local function vote(tile)
    votes[tile] = (votes[tile] or 0) + 1
    if votes[tile] > bestN then best, bestN = tile, votes[tile] end
  end
  for _, p in ipairs(around(tx, ty, bw, bh)) do
    local k = keyOf(p[1], p[2])
    local ns = S.shapeAt[k]
    if S.skip and S.skip[k] then
      -- another model's cell: its painted floor, when it is not the rock
      local g = S.ground and S.ground[k]
      if g and g ~= chosen then vote(g) end
    elseif ns and ns.flat and ns.class ~= "void" then
      local tile = S.tileAt[k]
      if (tonumber(ns.h) or 0) > 0 then
        if tile == chosen then raised = true end
      elseif baseClass(ns) ~= "water" then
        vote(tile)
      end
    end
  end
  if raised and best ~= nil and best ~= chosen then return best end
  return nil
end

-- After the mod's stamp: the claimed cells that took the raised floor get
-- the ground's tile instead.
function VoxelTreeGround.fix(S, map, tx, ty, bw, bh, t, baseClass, levelsOn)
  if not (S and S.ground and S.shapeAt and S.tileAt) then return end
  if t and t.groundTile then return end
  if levelsOn and levelsOn(map) then return end
  local chosen = S.ground[keyOf(tx, ty)]
  local floor = VoxelTreeGround.floor(S, tx, ty, bw, bh, chosen, baseClass)
  if floor == nil then return end
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local k = keyOf(tx + c, ty + r)
      if S.ground[k] == chosen then S.ground[k] = floor end
    end
  end
end

-- The scene's water floors under cells that are land in the 2D, given the
-- land around them.  `isWater(tx, ty)`: whether the 2D tile stands in water
-- (nil off the map: those cells are left alone).  Rows of trees pass their
-- land floor along, so it runs until nothing changes.  Returns the number
-- of cells changed.
function VoxelTreeGround.dry(S, isWater, baseClass)
  if not (S and S.ground and S.skip and S.shapeAt and S.tileAt) then return 0 end
  local wet = {}
  for k, s in pairs(S.shapeAt) do
    if type(s) == "table" and s.flat and baseClass(s) == "water" and S.tileAt[k] then wet[S.tileAt[k]] = true end
  end
  local todo = {}
  for k, skipped in pairs(S.skip) do
    local g = S.ground[k]
    if skipped and g and wet[g] and not (S.cartOpenFloor and S.cartOpenFloor[k]) then
      local tx, ty = k % 4096 - 64, math.floor(k / 4096) - 64
      if isWater(tx, ty) == false then todo[#todo + 1] = { k, tx, ty } end
    end
  end
  table.sort(todo, function(a, b) return a[1] < b[1] end)
  local changed = 0
  for _ = 1, 16 do
    local again = {}
    for _, c in ipairs(todo) do
      local votes, best, bestN = {}, nil, 0
      for dy = -2, 2 do
        for dx = -2, 2 do
          local nk = keyOf(c[2] + dx, c[3] + dy)
          local tile
          if S.skip[nk] then
            tile = S.ground[nk]
          else
            local ns = S.shapeAt[nk]
            if type(ns) == "table" and ns.flat and ns.class ~= "void" and (tonumber(ns.h) or 0) <= 0 then
              tile = S.tileAt[nk]
            end
          end
          if tile and not wet[tile] then
            votes[tile] = (votes[tile] or 0) + 1
            if votes[tile] > bestN then best, bestN = tile, votes[tile] end
          end
        end
      end
      if best then
        S.ground[c[1]] = best
        changed = changed + 1
      else
        again[#again + 1] = c
      end
    end
    if #again == 0 or #again == #todo then break end
    todo = again
  end
  return changed
end

-- The 2D vs 3D audit (2026-12-01): Kanto's woods past the first row of
-- trees (Route 11's south edge, the forest round Saffron, the ring past
-- every map's edge) stood on a grey floor that showed between the round
-- trees, a chequerboard.  The mod's vote only reads the flat tiles touching
-- a model: a tree with nothing but trees around it has no vote and takes
-- no floor of the ground's.
--
-- `VoxelTreeGround.lone(S, tx, ty, bw, bh)` says whether a model has no
-- flat tile at its feet at all; the stamp's wrap notes those cells in
-- S.cartLoneFloor, and once the scene is built `VoxelTreeGround.spread`
-- gives each the floor most models of its drawing took on the map, or else
-- the commonest floor of the models and flat ground within two tiles that
-- have one (water left out), row after row into the wood.
-- Returns the number of cells changed.
function VoxelTreeGround.lone(S, tx, ty, bw, bh)
  for _, p in ipairs(around(tx, ty, bw, bh)) do
    local ns = S.shapeAt[keyOf(p[1], p[2])]
    if ns and ns.flat and ns.class ~= "void" then return false end
  end
  return true
end

-- The floor most model cells of each drawing (source tile) took: tile ->
-- floor, the lone ones left out.
local function usualFloors(S, lone)
  local byTile, out = {}, {}
  for k, skipped in pairs(S.skip) do
    local g, tile = S.ground[k], S.tileAt[k]
    if skipped and g and tile and not lone[k] then
      local n = byTile[tile]
      if not n then n = {}; byTile[tile] = n end
      n[g] = (n[g] or 0) + 1
      local best = out[tile]
      if not best or n[g] > n[best] or (n[g] == n[best] and g < best) then out[tile] = g end
    end
  end
  return out
end

-- The commonest floor within two tiles of tx, ty: the models' that have
-- one, and the flat ground (water left out).
local function nearFloor(S, lone, tx, ty, baseClass)
  local votes, best, bestN = {}, nil, 0
  for dy = -2, 2 do
    for dx = -2, 2 do
      local nk = keyOf(tx + dx, ty + dy)
      local tile
      if S.skip[nk] then
        if not lone[nk] then tile = S.ground[nk] end
      else
        local ns = S.shapeAt[nk]
        if type(ns) == "table" and ns.flat and ns.class ~= "void" and (tonumber(ns.h) or 0) <= 0
            and baseClass(ns) ~= "water" then
          tile = S.tileAt[nk]
        end
      end
      if tile then
        votes[tile] = (votes[tile] or 0) + 1
        if votes[tile] > bestN then best, bestN = tile, votes[tile] end
      end
    end
  end
  return best
end

function VoxelTreeGround.spread(S, baseClass)
  local lone = S and S.cartLoneFloor
  if not (lone and S.ground and S.skip and S.shapeAt and S.tileAt) then return 0 end
  local todo = {}
  for k in pairs(lone) do
    if S.skip[k] then todo[#todo + 1] = { k, k % 4096 - 64, math.floor(k / 4096) - 64 } end
  end
  table.sort(todo, function(a, b) return a[1] < b[1] end)
  local changed = 0
  local function set(k, floor)
    S.ground[k] = floor
    lone[k] = nil
    changed = changed + 1
  end
  -- First the floor most models of the same drawing took on this map (a
  -- wood's trees by a path would hand the path's paving on to the whole
  -- wood behind them; most trees of a map stand on its grass).
  local usual, rest = usualFloors(S, lone), {}
  for _, c in ipairs(todo) do
    local floor = usual[S.tileAt[c[1]]]
    if floor then set(c[1], floor) else rest[#rest + 1] = c end
  end
  todo = rest
  for _ = 1, 64 do
    local again, found = {}, {}
    for _, c in ipairs(todo) do
      local best = nearFloor(S, lone, c[2], c[3], baseClass)
      if best then found[#found + 1] = { c[1], best } else again[#again + 1] = c end
    end
    -- a whole row at once, so a row's answer does not depend on the order
    for _, f in ipairs(found) do set(f[1], f[2]) end
    if #again == 0 or #found == 0 then break end
    todo = again
  end
  return changed
end

-- The same audit: a tree standing by a path or a fence took the paving as
-- its floor (the mod's vote: the commonest flat tile at its feet), so rows
-- of trees stood on pale strips, and Kanto's woods, whose first row touches
-- a fence, on grey.  The 2D draws a tree's own ground in the tree's
-- palette: the grass's.  So a tree (a model the mod or the cart marks
-- `border`) whose floor wears another palette than the tree does takes the
-- map's commonest flat ground tile in the tree's palette, when there is
-- one (water, raised floors and tall grass left out).
--
-- `paletteOf(tile)`: the palette a tile of the map's tileset is drawn in.
-- Returns the floor, or nil to keep the mod's.
-- The palette most of a model's tiles are drawn in.
local function modelPalette(S, tx, ty, bw, bh, paletteOf)
  local count, pal, palN = {}, nil, 0
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local p = paletteOf(S.tileAt[keyOf(tx + c, ty + r)])
      if p ~= nil then
        count[p] = (count[p] or 0) + 1
        if count[p] > palN then pal, palN = p, count[p] end
      end
    end
  end
  return pal
end

-- The scene's commonest flat ground tile drawn in `pal`, or false.
local function groundIn(S, pal, paletteOf, baseClass)
  local votes, best, bestN = {}, false, 0
  for k, ns in pairs(S.shapeAt) do
    local tile = S.tileAt[k]
    if tile and type(ns) == "table" and ns.flat and ns.class ~= "void" and (tonumber(ns.h) or 0) <= 0
        and paletteOf(tile) == pal then
      local base = baseClass(ns)
      if base ~= "water" and base ~= "grass" then
        votes[tile] = (votes[tile] or 0) + 1
        if votes[tile] > bestN or (votes[tile] == bestN and tile < best) then best, bestN = tile, votes[tile] end
      end
    end
  end
  return best
end

function VoxelTreeGround.paletteFloor(S, tx, ty, bw, bh, paletteOf, baseClass)
  local pal = modelPalette(S, tx, ty, bw, bh, paletteOf)
  if pal == nil then return nil end
  local chosen = S.ground[keyOf(tx, ty)]
  if chosen and paletteOf(chosen) == pal then return nil end
  S.cartPaletteFloors = S.cartPaletteFloors or {}
  local floors = S.cartPaletteFloors
  if floors[pal] == nil then floors[pal] = groundIn(S, pal, paletteOf, baseClass) end
  return floors[pal] or nil
end

-- A tree's floor after the mod's stamp (see paletteFloor).
function VoxelTreeGround.tree(S, map, tx, ty, bw, bh, baseClass)
  local ts = map and map.tileset
  local pals, attrs = ts and ts.tilePalettes, ts and ts.tileAttrs
  if not (pals or attrs) then return end
  local floor = VoxelTreeGround.paletteFloor(S, tx, ty, bw, bh, function(tile)
    if not tile then return nil end
    if pals and pals[tile + 1] ~= nil then return pals[tile + 1] end
    local a = attrs and attrs[tile + 1]
    return a and a.palette
  end, baseClass)
  if not floor then return end
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local k = keyOf(tx + c, ty + r)
      if S.skip[k] then
        S.ground[k] = floor
        if S.cartLoneFloor then S.cartLoneFloor[k] = nil end
      end
    end
  end
end

-- Playtest (2026-12-07): the big boulder (voxel/props.lua, `openFloor`)
-- stands in the sea as often as on the grass, and wears the rock's palette:
-- the palette floor gave it the rock's own flat tile (a brown box under it)
-- and `dry` would take any water away, its 2D cell being a wall.  Its floor
-- is the commonest tile at its feet at ground height, water included; the
-- other floor passes leave it alone (S.cartOpenFloor).
function VoxelTreeGround.open(S, tx, ty, bw, bh, _baseClass)
  if not (S and S.ground and S.skip and S.shapeAt and S.tileAt) then return nil end
  -- The open ground first (a tree beside it hands on the grass it stands
  -- on, so a rock at the sea's edge under a wood took the grass); the
  -- floors under the models beside it only when there is none.
  local best
  for _, models in ipairs({ false, true }) do
    local votes, bestN = {}, 0
    for _, p in ipairs(around(tx, ty, bw, bh)) do
      local k = keyOf(p[1], p[2])
      local tile
      if S.skip[k] then
        if models and not (S.cartOpenFloor and S.cartOpenFloor[k]) then tile = S.ground[k] end
      else
        local ns = S.shapeAt[k]
        if type(ns) == "table" and ns.flat and ns.class ~= "void" and (tonumber(ns.h) or 0) <= 0 then
          tile = S.tileAt[k]
        end
      end
      if tile then
        votes[tile] = (votes[tile] or 0) + 1
        if votes[tile] > bestN or (votes[tile] == bestN and tile < best) then best, bestN = tile, votes[tile] end
      end
    end
    if best then break end
  end
  S.cartOpenFloor = S.cartOpenFloor or {}
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local k = keyOf(tx + c, ty + r)
      if S.skip[k] then
        if best then S.ground[k] = best end
        S.cartOpenFloor[k] = true
        if S.cartLoneFloor then S.cartLoneFloor[k] = nil end
      end
    end
  end
  return best
end

-- The cells of a model with no flat tile at its feet, noted for `spread`.
local function noteLone(S, tx, ty, bw, bh)
  S.cartLoneFloor = S.cartLoneFloor or {}
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local k = keyOf(tx + c, ty + r)
      if S.skip[k] then S.cartLoneFloor[k] = true end
    end
  end
end

-- Wraps the mod's Buildings.stamp and Structures.forMap (V: the mod's
-- exported lib).
function VoxelTreeGround.install(V)
  local ok, Buildings = pcall(V.require, "Buildings")
  if not (ok and type(Buildings) == "table" and type(Buildings.stamp) == "function") then return false end
  if Buildings.cartTreeGroundWrapped then return true end
  local okT, TileShape = pcall(V.require, "TileShape")
  local baseClass = (okT and type(TileShape) == "table" and type(TileShape.baseClass) == "function")
    and TileShape.baseClass or function(shape) return shape.class end
  local levelsOn = nil
  local okL, VoxelLevels = pcall(require, top .. ".compat.VoxelLevels")
  if okL and type(VoxelLevels) == "table" and type(VoxelLevels.forMap) == "function" then
    levelsOn = function(map) return VoxelLevels.forMap(map) end
  end
  -- A cart prop is not stamped on the maps its `notOn` names (voxel/props.lua):
  -- its cells stay unclaimed, drawn by the mod's own shapes.
  local okV, VoxelShapes = pcall(require, top .. ".compat.VoxelShapes")
  local notOn = okV and type(VoxelShapes) == "table" and type(VoxelShapes.notOn) == "function"
    and VoxelShapes.notOn() or {}
  -- and a prop's `foot` goes on its stamp (compat/VoxelLevels.lift reads it)
  local feet = okV and type(VoxelShapes.feet) == "function" and VoxelShapes.feet() or {}
  -- and whose floor is the ground at its feet (`openFloor`), in any colour
  local openFloors = okV and type(VoxelShapes.openFloors) == "function" and VoxelShapes.openFloors() or {}
  local function open(t)
    if not (t and t.id) then return false end
    local base = tostring(t.id):gsub("@.*$", ""):gsub("_pal%d+$", "")
    return openFloors[base] == true
  end
  local original = Buildings.stamp
  Buildings.stamp = function(S, map, quads, tx, ty, bw, bh, t, ...)
    local off = t and t.id and notOn[t.id]
    if off and map and off[map.id or (map.def and map.def.id) or ""] then return nil end
    local lone = type(S) == "table" and S.shapeAt and not (t and (t.groundTile or t.cutFloor))
      and VoxelTreeGround.lone(S, tx, ty, bw, bh)
    local result = original(S, map, quads, tx, ty, bw, bh, t, ...)
    local foot = t and t.id and feet[t.id]
    local last = foot and type(S) == "table" and S.assetStamps and S.assetStamps[#S.assetStamps]
    if last and last.quads == quads then last.cartFoot, last.cartBox = foot, { tx, ty, bw, bh } end
    if open(t) and type(S) == "table" then
      VoxelTreeGround.open(S, tx, ty, bw, bh, baseClass)
      return result
    end
    if lone and S.skip then noteLone(S, tx, ty, bw, bh) end
    if t and t.border and not t.groundTile and type(S) == "table" and S.ground and S.skip
        and not (levelsOn and levelsOn(map)) then
      VoxelTreeGround.tree(S, map, tx, ty, bw, bh, baseClass)
    end
    VoxelTreeGround.fix(S, map, tx, ty, bw, bh, t, baseClass, levelsOn)
    return result
  end
  Buildings.cartTreeGroundWrapped = true
  local okS, Structures = pcall(V.require, "Structures")
  if okS and type(Structures) == "table" and type(Structures.forMap) == "function" then
    local forMap = Structures.forMap
    Structures.forMap = function(map, ...)
      local S = forMap(map, ...)
      if type(S) == "table" and not S.cartTreeGroundSpread then
        S.cartTreeGroundSpread = true
        VoxelTreeGround.spread(S, baseClass)
      end
      if type(S) == "table" and not S.cartTreeGroundDry and map and map.isWaterCell and map.def then
        S.cartTreeGroundDry = true
        local W, H = (map.def.width or 0) * 4, (map.def.height or 0) * 4
        VoxelTreeGround.dry(S, function(tx, ty)
          if tx < 0 or ty < 0 or tx >= W or ty >= H then return nil end
          return map:isWaterCell(math.floor(tx / 2), math.floor(ty / 2)) and true or false
        end, baseClass)
      end
      return S
    end
  end
  return true
end

return VoxelTreeGround
