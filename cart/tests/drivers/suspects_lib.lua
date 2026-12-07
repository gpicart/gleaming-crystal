-- The 3D suspects (docs/dev/auto-audits-plan.md, PR 3): which of the tiles
-- Gmarc's Voxel Mod draws as a box on one map look like a bug, grouped into
-- cases.  Plain Lua, no mod and no game: voxelaudit.lua feeds it each map,
-- and tests/polished_cart_voxel_suspects_test.lua a fixture.
--
-- A tile is a box when the mod stacks it into a plain block ("box") or draws
-- a pinned class's block ("pinned").  A box tile is a suspect when one of
-- these holds (the reasons, in the tsv's order):
--
--   walkable  it stands on a cell the player walks on (a box can only be
--             walked through, or a walkable rock floor drawn as one mesa:
--             Route 47's mountain)
--   room      the map is indoors and the tile is below the room's back
--             wall (the top block, two cell rows): furniture drawn as a block
--   tower     it is in a column of 3 or more box tiles at most 2 tiles wide
--             (the radio)
--   beside    two or more of its cell's four neighbours are walkable, or one
--             holds a person (the table that hid the farmer)
--
-- "new art" (a Polished tile with no Crystal tile it was inherited from,
-- voxel/inherit.lua) is not a reason on its own: most of Polished's
-- outdoor walls are new art and draw well as blocks.  It is listed on a
-- case so the review can tell the furniture Gmarc never saw.
--
-- Touching suspect tiles (four neighbours) of one map make one case.  A case
-- of more than Suspects.MASS tiles is terrain (a cliff, a wall of trees, a
-- cave's rock) that the mod draws as blocks on purpose, and is dropped unless
-- some of it is walkable.  A
-- case's key is its tileset and its sorted source tiles, so the same
-- furniture on another map is the same case: Suspects.merge folds them.
local Suspects = {}

Suspects.REASONS = { "walkable", "room", "tower", "beside" }
Suspects.TOWER = 3
Suspects.MASS = 48

local function keyOf(tx, ty) return ty * 65536 + tx end

-- `m`: { id, tileset, width, height (in tiles), indoor,
--   tile(tx, ty) -> nil or { kind = "box"|"pinned"|..., source = n },
--   walkable(cx, cy) -> bool, person(cx, cy) -> bool, inherited(source) -> bool }
-- Returns the map's cases: { key, tileset, sources = {n...}, reasons = {name = tiles},
--   tiles, newArt, map, at = {tx, ty} } with `at` the case's middle tile.
local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- The map as the reasons read it: box tiles (cached), walkable cells, runs.
local function view(m)
  local W, H, boxes = m.width, m.height, {}
  local v = { W = W, H = H }
  function v.box(tx, ty)
    if tx < 0 or ty < 0 or tx >= W or ty >= H then return false end
    local k = keyOf(tx, ty)
    if boxes[k] == nil then
      local t = m.tile(tx, ty)
      boxes[k] = (t ~= nil and (t.kind == "box" or t.kind == "pinned")) and t or false
    end
    return boxes[k]
  end
  function v.walk(cx, cy)
    if cx < 0 or cy < 0 or cx * 2 >= W or cy * 2 >= H then return false end
    return m.walkable(cx, cy) and true or false
  end
  function v.run(tx, ty, dx, dy)
    local a, b = 0, 0
    while v.box(tx - (a + 1) * dx, ty - (a + 1) * dy) do a = a + 1 end
    while v.box(tx + (b + 1) * dx, ty + (b + 1) * dy) do b = b + 1 end
    return a + b + 1
  end
  return v
end

-- The reasons one box tile is a suspect, or nil.
local function reasonsAt(m, v, tx, ty)
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  local why = {}
  if v.walk(cx, cy) then why.walkable = true end
  if m.indoor and cy > 1 then why.room = true end
  if v.run(tx, ty, 0, 1) >= Suspects.TOWER and v.run(tx, ty, 1, 0) <= 2 then why.tower = true end
  local open, people = 0, false
  for _, d in ipairs(SIDES) do
    if v.walk(cx + d[1], cy + d[2]) then open = open + 1 end
    if m.person and m.person(cx + d[1], cy + d[2]) then people = true end
  end
  if open >= 2 or people then why.beside = true end
  return next(why) and why or nil
end

-- The suspects touching (tx, ty), marked in `seen`.
local function flood(v, suspect, seen, tx, ty)
  local stack, tiles = { { tx, ty } }, {}
  seen[keyOf(tx, ty)] = true
  while #stack > 0 do
    local p = table.remove(stack)
    tiles[#tiles + 1] = p
    for _, d in ipairs(SIDES) do
      local nx, ny = p[1] + d[1], p[2] + d[2]
      local k = keyOf(nx, ny)
      if nx >= 0 and ny >= 0 and nx < v.W and ny < v.H and suspect[k] and not seen[k] then
        seen[k] = true
        stack[#stack + 1] = { nx, ny }
      end
    end
  end
  return tiles
end

-- One case out of its tiles, or nil for terrain.
local function caseOf(m, v, suspect, tiles)
  local sources, set, reasons, newArt = {}, {}, {}, 0
  local sx, sy = 0, 0
  for _, p in ipairs(tiles) do
    local t = v.box(p[1], p[2])
    if not set[t.source] then
      set[t.source] = true
      sources[#sources + 1] = t.source
    end
    if m.inherited and not m.inherited(t.source) then newArt = newArt + 1 end
    for name in pairs(suspect[keyOf(p[1], p[2])]) do reasons[name] = (reasons[name] or 0) + 1 end
    sx, sy = sx + p[1], sy + p[2]
  end
  if #tiles > Suspects.MASS and not reasons.walkable then return nil end
  table.sort(sources)
  local hex = {}
  for i, source in ipairs(sources) do hex[i] = ("%03x"):format(source) end
  return {
    key = m.tileset .. ":" .. table.concat(hex, ","), tileset = m.tileset, sources = sources,
    reasons = reasons, tiles = #tiles, newArt = newArt, map = m.id,
    at = { math.floor(sx / #tiles + 0.5), math.floor(sy / #tiles + 0.5) },
  }
end

function Suspects.forMap(m)
  local v = view(m)
  local suspect = {}
  for ty = 0, v.H - 1 do
    for tx = 0, v.W - 1 do
      if v.box(tx, ty) then suspect[keyOf(tx, ty)] = reasonsAt(m, v, tx, ty) end
    end
  end
  local cases, seen = {}, {}
  for ty = 0, v.H - 1 do
    for tx = 0, v.W - 1 do
      local k = keyOf(tx, ty)
      if suspect[k] and not seen[k] then
        cases[#cases + 1] = caseOf(m, v, suspect, flood(v, suspect, seen, tx, ty))
      end
    end
  end
  return cases
end

-- Fold the cases of every map by key: { key, tileset, sources, reasons
-- (summed), tiles (summed), newArt, maps = {id = tiles}, map, at } with
-- `map`/`at` the biggest instance (the one a picture is taken of).
function Suspects.merge(all)
  local byKey, list = {}, {}
  for _, c in ipairs(all) do
    local row = byKey[c.key]
    if not row then
      row = { key = c.key, tileset = c.tileset, sources = c.sources, reasons = {}, tiles = 0, newArt = 0,
        maps = {}, map = c.map, at = c.at, biggest = 0 }
      byKey[c.key] = row
      list[#list + 1] = row
    end
    row.tiles = row.tiles + c.tiles
    row.newArt = row.newArt + c.newArt
    row.maps[c.map] = (row.maps[c.map] or 0) + c.tiles
    for name, n in pairs(c.reasons) do row.reasons[name] = (row.reasons[name] or 0) + n end
    if c.tiles > row.biggest then row.biggest, row.map, row.at = c.tiles, c.map, c.at end
  end
  table.sort(list, function(a, b)
    if a.tiles ~= b.tiles then return a.tiles > b.tiles end
    return a.key < b.key
  end)
  return list
end

-- The allow list: "key<TAB>reason" lines, # comments.
function Suspects.parseAllow(text)
  local allow = {}
  for line in (text or ""):gmatch("[^\n]+") do
    if not line:match("^%s*#") then
      local key, why = line:match("^([^\t]+)\t(.+)$")
      if key then allow[key] = why end
    end
  end
  return allow
end

-- One tsv line per case; `allow` marks the ones reviewed as fine.
Suspects.HEADER = "case\tkey\ttiles\tmaps\treasons\tnew art\tmap\ttile\tallowed\tmap list\n"
function Suspects.line(i, row, allow)
  local why = {}
  for _, name in ipairs(Suspects.REASONS) do
    if row.reasons[name] then why[#why + 1] = name .. "=" .. row.reasons[name] end
  end
  local names = {}
  for id, n in pairs(row.maps) do names[#names + 1] = id .. "=" .. n end
  table.sort(names)
  return ("%d\t%s\t%d\t%d\t%s\t%d\t%s\t%d,%d\t%s\t%s\n"):format(i, row.key, row.tiles, #names,
    table.concat(why, " "), row.newArt, row.map, row.at[1], row.at[2],
    allow and allow[row.key] and "yes" or "", table.concat(names, " "))
end

return Suspects
