-- Playtest (2026-11-18): the way to the Yellow Forest in 3D.  Polished walks
-- ON its mountains (Route 47's rock floor, the Yellow Forest's terraces),
-- and Gmarc's mod has one height for a whole mountain, so every floor stood
-- at the same height.  This module reads the floors' heights from the 2D
-- drawing (docs/dev/mountain-levels-plan.md): a pure solver, map cells in,
-- a height per area out.  No engine or mod calls.
--
-- A grid is { W = cells wide, H = cells high, coll(x, y) -> collision byte
-- or nil, tile(tx, ty) -> SOURCE tile of Polished's sheet or nil }.  `data`
-- is the tileset's: { face = {[tile] = true}, stair = {...}, door = {...},
-- land = {[collision byte] = true} (more bytes the player stands on) }.
-- `pins` is a list of { x, y, level } (cells, px): the area holding that
-- cell stands at that level, whatever the art says.
--
-- The art's rules:
-- * a cliff face is drawn SOUTH of the higher floor; each 8 px row of face
--   tiles is 8 px of height.  Stairs and cave mouths sit inside the face
--   rows (a stair cell is a connector, not part of an area);
-- * a sheet that draws its cliffs from above (`topWallStep`, Snowtop's
--   snow terraces) marks a floor's north edge with a dashed line on a
--   one-side wall (Polished's TOP_WALL): the floor south of it stands that
--   step over the floor north of it, and the small stairs set into the
--   line (`upStair`) climb it the same way;
-- * side and back rims carry no height (they are walls; the terrain module
--   stands them at the higher floor beside them);
-- * a jump ledge goes down, by the face rows in the ledge cell and the cell
--   it jumps over (8 px when they draw none);
-- * land the player can step to the water from is at the water's level;
-- * a waterfall is 16 px per cell.
-- Constraints are taken in order of trust (pins, stairs, faces between
-- land, ledges, faces over water, shores, waterfalls) and joined with a
-- union-find carrying the offset.  One that contradicts what is joined is
-- dropped and reported: walkable ground stays exact and the water absorbs
-- the art's mistakes.
local Levels = {}

-- Polished's collision bytes (constants/collision_constants.asm).
local WATERFALL = 0x33
local WATER = { [0x24] = true, [0x27] = true, [0x29] = true, [0x38] = true, [0x39] = true, [0x3a] = true,
  [0x3b] = true }
-- Jump ledges: the way the player jumps.
Levels.LEDGE = { [0xa0] = { 1, 0 }, [0xa1] = { -1, 0 }, [0xa2] = { 0, -1 }, [0xa3] = { 0, 1 },
  [0xa4] = { 1, 1 }, [0xa5] = { -1, 1 } }
-- One-side walls: the cell's edges that are blocked.
local DWALL = {
  [0xb0] = { { 1, 0 } }, [0xb1] = { { -1, 0 } }, [0xb2] = { { 0, -1 } }, [0xb3] = { { 0, 1 } },
  [0xb4] = { { 0, 1 }, { 1, 0 } }, [0xb5] = { { 0, 1 }, { -1, 0 } },
  [0xb6] = { { 0, -1 }, { 1, 0 } }, [0xb7] = { { 0, -1 }, { -1, 0 } },
}
-- Collision bytes the player stands on (cart/runtime/Collision.lua's land
-- rows, without the walls).
local function landByte(c)
  if c == nil then return false end
  if Levels.LEDGE[c] or DWALL[c] then return true end
  if c == 0x00 or c == 0x14 or c == 0x18 or c == 0x02 or c == 0x03 then return true end
  return c >= 0x70 and c <= 0x7f
end

-- Trust order (lower first).
Levels.TRUST = { pin = 0, low = 0, stairs = 1, bridge = 1, face = 2, step = 2, ledge = 3, ["face-water"] = 4, shore = 5,
  waterfall = 6,
  sea = 7 }
-- Kinds whose dropped constraint the water absorbs: not an error.
Levels.ABSORBED = { ["face-water"] = true, shore = true, waterfall = true, sea = true }

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- "land", "water", "fall", "stair", "door" or "wall" for cell (x, y).
-- Stairs and cave mouths are connectors between two areas (or a warp), not
-- part of one.  A jump ledge is land: the player stands on it (and walks
-- along it) before the jump (Polished's .TryJump), so it is part of the
-- floor above; its hop edges are walls (`blocked`).
function Levels.kind(grid, data, x, y)
  if x < 0 or y < 0 or x >= grid.W or y >= grid.H then return nil end
  local c = grid.coll(x, y)
  if c == nil then return "wall" end
  if c == WATERFALL then return "fall" end
  if WATER[c] then return "water" end
  if not (landByte(c) or (data.land and data.land[c])) then return "wall" end
  local door = false
  for j = 0, 1 do
    for i = 0, 1 do
      local t = grid.tile(x * 2 + i, y * 2 + j)
      if data.stair[t] or (data.upStair and data.upStair[t]) then return "stair" end
      if data.door and data.door[t] then door = true end
    end
  end
  if door then return "door" end
  return "land"
end

-- Whether cell (x, y) is drawn as a raised floor of a `top` sheet: any of
-- its four tiles is one of the sheet's top tiles.
function Levels.topCell(grid, data, x, y)
  for j = 0, 1 do
    for i = 0, 1 do
      if data.top[grid.tile(x * 2 + i, y * 2 + j)] then return true end
    end
  end
  return false
end

-- Whether a ledge cell's hop goes over edge (dx, dy): a corner ledge
-- jumps over both of its sides.
local function hopEdge(c, dx, dy)
  local hop = Levels.LEDGE[c]
  if not hop then return false end
  return (dx ~= 0 and dx == hop[1]) or (dy ~= 0 and dy == hop[2])
end

local function blocked(grid, x, y, dx, dy)
  if hopEdge(grid.coll(x, y), dx, dy) or hopEdge(grid.coll(x + dx, y + dy), -dx, -dy) then return true end
  for _, e in ipairs(DWALL[grid.coll(x, y)] or {}) do
    if e[1] == dx and e[2] == dy then return true end
  end
  for _, e in ipairs(DWALL[grid.coll(x + dx, y + dy)] or {}) do
    if e[1] == -dx and e[2] == -dy then return true end
  end
  return false
end
Levels.blocked = blocked

-- The areas: floods of land cells (and of water cells) that step to each
-- other.  Returns K (kinds by y*W+x), area (area id by y*W+x) and the list
-- { kind, cells = { {x, y}... } }.
function Levels.areas(grid, data)
  local W, H = grid.W, grid.H
  local K, area, list = {}, {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do K[y * W + x] = Levels.kind(grid, data, x, y) end
  end
  -- A sheet that draws its raised floors with their own tiles (`top`):
  -- a top cell and a low one are never one area, even where the
  -- collision lets the player step between them.
  local isTop = {}
  if data.top then
    for y = 0, H - 1 do
      for x = 0, W - 1 do isTop[y * W + x] = Levels.topCell(grid, data, x, y) end
    end
  end
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local k = K[y * W + x]
      if (k == "land" or k == "water") and not area[y * W + x] then
        local id = #list + 1
        local cells, queue = {}, { { x, y } }
        area[y * W + x] = id
        while #queue > 0 do
          local c = table.remove(queue)
          cells[#cells + 1] = c
          for _, d in ipairs(DIRS) do
            local nx, ny = c[1] + d[1], c[2] + d[2]
            if nx >= 0 and ny >= 0 and nx < W and ny < H and not area[ny * W + nx] and K[ny * W + nx] == k
                and isTop[ny * W + nx] == isTop[y * W + x]
                and not blocked(grid, c[1], c[2], d[1], d[2]) then
              area[ny * W + nx] = id
              queue[#queue + 1] = { nx, ny }
            end
          end
        end
        table.sort(cells, function(a, b) return a[2] < b[2] or (a[2] == b[2] and a[1] < b[1]) end)
        list[id] = { id = id, kind = k, cells = cells, top = isTop[y * W + x] or nil }
      end
    end
  end
  return K, area, list
end

-- Constraints are { why, a, b, d, at = {x, y} } meaning
-- level(a) - level(b) = d.

-- Faces: one per pair of areas, the tallest run of face rows between them
-- (a bridge or a waterline drawn in front hides face rows, never adds
-- them); a run with stairs wins over runs without.
local function faceRuns(grid, data, area, list, out)
  local W, H = grid.W, grid.H
  local function areaAtTile(ty, tx)
    if ty < 0 or ty >= H * 2 then return nil end
    return area[math.floor(ty / 2) * W + math.floor(tx / 2)]
  end
  local function faceY(t) return data.face[t] or data.stair[t] or (data.door and data.door[t]) end
  local runs = {}
  local function note(tx, y0, y1, stairs)
    local a, b = areaAtTile(y0 - 1, tx), areaAtTile(y1, tx)
    if not (a and b) or a == b then return end
    -- a face under a bridge's deck drops from the deck, not from the water
    -- the deck is drawn over
    local cx = math.floor(tx / 2)
    if grid.deck and (grid.deck(cx, math.floor((y0 - 1) / 2)) or grid.deck(cx, math.floor(y1 / 2))) then return end
    local key = a .. ":" .. b
    local r = runs[key]
    if not r then
      r = { a = a, b = b, d = 0, stairs = false, at = { math.floor(tx / 2), math.floor(y0 / 2) } }
      runs[key] = r
    end
    local d = 8 * (y1 - y0)
    if stairs and not r.stairs then r.stairs, r.d = true, d
    elseif stairs == r.stairs and d > r.d then r.d = d end
  end
  for tx = 0, W * 2 - 1 do
    local ty = 0
    while ty < H * 2 do
      if faceY(grid.tile(tx, ty)) then
        local y0, stairs = ty, false
        while ty < H * 2 and faceY(grid.tile(tx, ty)) do
          stairs = stairs or data.stair[grid.tile(tx, ty)] or false
          ty = ty + 1
        end
        note(tx, y0, ty, stairs)
      else
        ty = ty + 1
      end
    end
  end
  for _, r in pairs(runs) do
    local why = r.stairs and "stairs" or (list[r.b].kind == "water" and "face-water" or "face")
    -- Snowtop's terraces are one step each (`topWallStep`): its tall
    -- stairs through a rock band climb one step too, not 8 px a tile row.
    -- Its rock bands without stairs are walls between floors the dashed
    -- edges already order: read as cliffs they contradicted the edges.
    if data.topWallStep then
      if r.stairs then r.d = data.topWallStep else why = nil end
    end
    if why then out[#out + 1] = { why = why, a = r.a, b = r.b, d = r.d, at = r.at } end
  end
end

local function inside(grid, x, y) return x >= 0 and y >= 0 and x < grid.W and y < grid.H end

-- Shores: land the player steps to the water from is at the water's level.
local function shores(grid, K, area, x, y, seen, out)
  local W = grid.W
  local a = area[y * W + x]
  for _, d in ipairs(DIRS) do
    local nx, ny = x + d[1], y + d[2]
    -- a bridge's deck (grid.deck) is water drawn under the bridge: the bank
    -- at its end stands at the deck, not at the water
    if inside(grid, nx, ny) and K[ny * W + nx] == "water" and not blocked(grid, x, y, d[1], d[2])
       and not (grid.deck and grid.deck(nx, ny)) then
      local b = area[ny * W + nx]
      if not seen[a .. ":" .. b] then
        seen[a .. ":" .. b] = true
        out[#out + 1] = { why = "shore", a = a, b = b, d = 0, at = { x, y } }
      end
    end
  end
end

-- A ledge: the player stands on it and jumps two cells (Polished's
-- .TryJump), over the next one: every ledge of Polished's maps is drawn
-- that way, the drop in a wall cell and the landing on the cell after it
-- (cart/tests/drivers/ledgescan.lua).  When the next cell is already a
-- floor, that floor is the landing.  The face rows drawn in the ledge cell
-- and a jumped wall are the drop (8 px if none).
local function ledge(grid, data, area, x, y, out)
  local W = grid.W
  local hop = Levels.LEDGE[grid.coll(x, y)]
  local a = area[y * W + x]
  local nx, ny = x + hop[1], y + hop[2]
  local b = inside(grid, nx, ny) and area[ny * W + nx]
  local jumped = not b
  if jumped then
    local lx, ly = x + 2 * hop[1], y + 2 * hop[2]
    b = inside(grid, lx, ly) and area[ly * W + lx]
  end
  if not (a and b) or a == b then return end
  local rows = 0
  for r = 0, 1 do
    if data.face[grid.tile(x * 2, y * 2 + r)] then rows = rows + 1 end
    if jumped and data.face[grid.tile(nx * 2, ny * 2 + r)] then rows = rows + 1 end
  end
  local d = rows > 0 and 8 * rows or 8
  -- a jumped wall is a whole cell: 8 px read as a seam in 3D (playtest
  -- 2026-11-24), so it drops at least the cell's 16
  if jumped then d = math.max(d, 16) end
  out[#out + 1] = { why = "ledge", a = a, b = b, d = d, at = { x, y } }
end

-- Waterfalls: vertical runs of waterfall cells between two waters, 16 px a
-- cell (the tallest run between the same two).
local function waterfalls(grid, K, area, out)
  local W, H = grid.W, grid.H
  local falls = {}
  for x = 0, W - 1 do
    local y = 0
    while y < H do
      if K[y * W + x] == "fall" then
        local y0 = y
        while y < H and K[y * W + x] == "fall" do y = y + 1 end
        local a = y0 > 0 and area[(y0 - 1) * W + x]
        local b = y < H and area[y * W + x]
        if a and b and a ~= b then
          local key = a .. ":" .. b
          if not falls[key] then
            falls[key] = { why = "waterfall", a = a, b = b, d = 0, at = { x, y0 } }
            out[#out + 1] = falls[key]
          end
          falls[key].d = math.max(falls[key].d, 16 * (y - y0))
        end
      else
        y = y + 1
      end
    end
  end
end

-- Whether cell (x, y) holds one of the sheet's stairs drawn into a dashed
-- edge (`upStair`).
function Levels.upStairCell(grid, data, x, y)
  if not data.upStair then return false end
  for j = 0, 1 do
    for i = 0, 1 do
      if data.upStair[grid.tile(x * 2 + i, y * 2 + j)] then return true end
    end
  end
  return false
end

-- Playtest (2026-12-07): Snowtop Mountain's snow terraces lay flat in 3D.
-- Its sheet draws no face under a raised floor; the floor's north edge is a
-- dashed line on a one-side wall (Polished's TOP_WALL: the player cannot
-- step onto it from the north), and small stairs set into the line climb
-- it.  On a map that asks for it (`topWallStep`) the floor south of such an
-- edge stands that step over the floor north of it, and so does the floor
-- south of a run of those stairs over the floor north of it.
local function steps(grid, data, K, area, out)
  local step = data.topWallStep
  if not step then return end
  local W, H = grid.W, grid.H
  local function topWall(x, y)
    for _, e in ipairs(DWALL[grid.coll(x, y)] or {}) do
      if e[1] == 0 and e[2] == -1 then return true end
    end
    return false
  end
  local seen = {}
  local function add(why, a, b, x, y)
    if not (a and b) or a == b or seen[a .. ":" .. b] then return end
    seen[a .. ":" .. b] = true
    out[#out + 1] = { why = why, a = a, b = b, d = step, at = { x, y } }
  end
  for y = 1, H - 1 do
    for x = 0, W - 1 do
      if K[y * W + x] == "land" and K[(y - 1) * W + x] == "land" and topWall(x, y) then
        add("step", area[y * W + x], area[(y - 1) * W + x], x, y)
      end
    end
  end
  for x = 0, W - 1 do
    local y = 0
    while y < H do
      if K[y * W + x] == "stair" and Levels.upStairCell(grid, data, x, y) then
        local y0 = y
        while y < H and K[y * W + x] == "stair" and Levels.upStairCell(grid, data, x, y) do y = y + 1 end
        local b = y0 > 0 and area[(y0 - 1) * W + x]
        local a = y < H and area[y * W + x]
        add("stairs", a, b, x, y0)
      else
        y = y + 1
      end
    end
  end
end

-- Every constraint the art states.
function Levels.constraints(grid, data, K, area, list)
  local out, seen = {}, {}
  faceRuns(grid, data, area, list, out)
  steps(grid, data, K, area, out)
  for y = 0, grid.H - 1 do
    for x = 0, grid.W - 1 do
      local k = K[y * grid.W + x]
      if k == "land" then
        shores(grid, K, area, x, y, seen, out)
        if Levels.LEDGE[grid.coll(x, y)] and not data.flatLedges then ledge(grid, data, area, x, y, out) end
      end
    end
  end
  waterfalls(grid, K, area, out)
  return out
end

-- Union-find with offsets: level[x] = level[root] + off[x].
local function newSets(n)
  local parent, off = {}, {}
  for i = 0, n do parent[i], off[i] = i, 0 end
  local function find(x)
    if parent[x] == x then return x, 0 end
    local r, o = find(parent[x])
    parent[x] = r
    off[x] = off[x] + o
    return r, off[x]
  end
  -- level(a) - level(b) = d; false when it contradicts.
  local function join(a, b, d)
    local ra, oa = find(a)
    local rb, ob = find(b)
    if ra == rb then return oa - ob == d, oa - ob end
    parent[ra] = rb
    off[ra] = d + ob - oa
    return true
  end
  return find, join
end

-- A group of areas the ground does not reach (a pocket behind trees):
-- its lowest area is 0, then it takes the level of the grounded area it
-- borders most, through up to two wall cells (an area of the same kind: a
-- pocket of land sits on land, not on the sea).
local function settle(grid, area, list, members, floating, data)
  local W = grid.W
  local low, inGroup = math.huge, {}
  for _, ar in ipairs(members) do
    low = math.min(low, ar.rel)
    inGroup[ar.id] = true
  end
  -- A `top` sheet's raised floors no face joins to the ground: the lowest
  -- stands `topHeight` over it.
  if data and data.top then
    local lowTop = math.huge
    for _, ar in ipairs(members) do
      if ar.top then lowTop = math.min(lowTop, ar.rel) end
    end
    if lowTop < math.huge then
      for _, ar in ipairs(members) do
        ar.level = ar.rel - lowTop + (data.topHeight or 16)
        floating[#floating + 1] = ar.id
      end
      return
    end
  end
  local votes, best, bestN = {}, nil, 0
  for _, ar in ipairs(members) do
    for _, c in ipairs(ar.cells) do
      for dy = -3, 3 do
        for dx = -3, 3 do
          local nx, ny = c[1] + dx, c[2] + dy
          local o = inside(grid, nx, ny) and area[ny * W + nx]
          if o and not inGroup[o] and list[o].level and list[o].kind == ar.kind then
            local key = ar.id .. ":" .. o
            votes[key] = (votes[key] or 0) + 1
            if votes[key] > bestN then best, bestN = { ar, list[o] }, votes[key] end
          end
        end
      end
    end
  end
  local base = best and (best[1].rel - best[2].level) or low
  for _, ar in ipairs(members) do
    ar.level = ar.rel - base
    floating[#floating + 1] = ar.id
  end
end

-- Solves `grid`.  Returns { areas = list (each with .level), level =
-- function(x, y), dropped = { constraint + had }, floating = { area ids },
-- K, area }.  Node 0 is the ground (level 0): pins join to it, and the
-- largest water joins it last.
function Levels.solve(grid, data, pins)
  local K, area, list = Levels.areas(grid, data)
  local cons = Levels.constraints(grid, data, K, area, list)
  for _, p in ipairs(pins or {}) do
    if #p >= 4 then
      -- a bridge: the floors at its two ends are one level (the deck is
      -- drawn level; nothing in the art says otherwise)
      local a, b = area[p[2] * grid.W + p[1]], area[p[4] * grid.W + p[3]]
      if a and b and a ~= b then cons[#cons + 1] = { why = "bridge", a = a, b = b, d = 0, at = { p[1], p[2] } } end
    else
      local a = area[p[2] * grid.W + p[1]]
      if a then cons[#cons + 1] = { why = "pin", a = a, b = 0, d = p[3], at = { p[1], p[2] } } end
    end
  end
  -- A `top` sheet draws its raised floors with their own tiles; their side
  -- rims draw no face, so the floors they ring would float.  Every low
  -- floor stands at the ground (0); a raised one takes its height from
  -- the faces the art draws, and one no face reaches stands `topHeight`
  -- (16 px by default) over the ground (`settle`, below).
  if data.top then
    for _, ar in ipairs(list) do
      if ar.kind == "land" and not ar.top then
        cons[#cons + 1] = { why = "low", a = ar.id, b = 0, d = 0, at = ar.cells[1] }
      end
    end
  end
  local sea, seaSize = nil, -1
  for _, ar in ipairs(list) do
    if ar.kind == "water" and #ar.cells > seaSize then sea, seaSize = ar.id, #ar.cells end
  end
  if sea then cons[#cons + 1] = { why = "sea", a = sea, b = 0, d = 0, at = list[sea].cells[1] } end
  local function size(c) return (c.b > 0 and #list[c.b].cells or 0) + #list[c.a].cells end
  table.sort(cons, function(p, q)
    local tp, tq = Levels.TRUST[p.why], Levels.TRUST[q.why]
    if tp ~= tq then return tp < tq end
    local sp, sq = size(p), size(q)
    if sp ~= sq then return sp > sq end
    if p.a ~= q.a then return p.a < q.a end
    return p.b < q.b
  end)
  local find, join = newSets(#list)
  local dropped = {}
  for _, c in ipairs(cons) do
    local ok, had = join(c.a, c.b, c.d)
    if not ok then
      c.had = had
      dropped[#dropped + 1] = c
    end
  end
  -- Levels: against the ground when joined to it; the other groups settle.
  local groundRoot = find(0)
  local groups = {}
  for _, ar in ipairs(list) do
    local r, o = find(ar.id)
    ar.rel = o
    if r == groundRoot then
      local _, og = find(0)
      ar.level = o - og
    else
      groups[r] = groups[r] or {}
      table.insert(groups[r], ar)
    end
  end
  local floating = {}
  for _, members in pairs(groups) do settle(grid, area, list, members, floating, data) end
  table.sort(floating)
  local W = grid.W
  local function level(x, y)
    if not inside(grid, x, y) then return nil end
    local a = area[y * W + x]
    return a and list[a].level or nil
  end
  return { areas = list, level = level, dropped = dropped, floating = floating, K = K, area = area,
    constraints = cons }
end

-- Dropped constraints that are errors: not absorbed by the water, and with
-- no pinned area among their two.
function Levels.errors(result)
  local pinned = {}
  for _, c in ipairs(result.constraints) do
    if c.why == "pin" then pinned[c.a] = true end
  end
  local out = {}
  for _, c in ipairs(result.dropped) do
    if not Levels.ABSORBED[c.why] and c.why ~= "pin" and not pinned[c.a] and not pinned[c.b] then
      out[#out + 1] = c
    end
  end
  return out
end

-- The report's lines for one solved grid.
function Levels.report(name, result)
  local lines = {}
  local land, water = 0, 0
  for _, ar in ipairs(result.areas) do
    if ar.kind == "water" then water = water + 1 else land = land + 1 end
  end
  lines[#lines + 1] = ("%s: %d areas (%d land, %d water), %d dropped, %d floating, %d errors"):format(name,
    #result.areas, land, water, #result.dropped, #result.floating, #Levels.errors(result))
  for _, ar in ipairs(result.areas) do
    lines[#lines + 1] = ("  area %d %s %d cells at %d,%d: %d px"):format(ar.id, ar.kind, #ar.cells,
      ar.cells[1][1], ar.cells[1][2], ar.level)
  end
  for _, c in ipairs(result.dropped) do
    lines[#lines + 1] = ("  dropped %s at %d,%d: area %d - area %d = %d, solved %d%s"):format(c.why,
      c.at[1], c.at[2], c.a, c.b, c.d, c.had or 0, Levels.ABSORBED[c.why] and " (water)" or "")
  end
  return lines
end

-- Several grids joined into one: `parts` = { { grid, ox, oy }... } (cells).
-- A cell no part covers is a wall.
function Levels.join(parts)
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for _, p in ipairs(parts) do
    x0, y0 = math.min(x0, p[2]), math.min(y0, p[3])
    x1, y1 = math.max(x1, p[2] + p[1].W), math.max(y1, p[3] + p[1].H)
  end
  local function at(x, y)
    for _, p in ipairs(parts) do
      local lx, ly = x + x0 - p[2], y + y0 - p[3]
      if lx >= 0 and ly >= 0 and lx < p[1].W and ly < p[1].H then return p, lx, ly end
    end
  end
  return {
    W = x1 - x0, H = y1 - y0, x0 = x0, y0 = y0,
    coll = function(x, y)
      local p, lx, ly = at(x, y)
      return p and p[1].coll(lx, ly) or nil
    end,
    tile = function(tx, ty)
      local p, lx, ly = at(math.floor(tx / 2), math.floor(ty / 2))
      return p and p[1].tile(lx * 2 + tx % 2, ly * 2 + ty % 2) or nil
    end,
    deck = function(x, y)
      local p, lx, ly = at(x, y)
      return p and p[1].deck and p[1].deck(lx, ly) or false
    end,
  }
end

-- Where each of `ids` (map ids joined by connections) sits in one grid, in
-- cells: { [id] = { ox, oy } }.  `defOf(id)` gives the map's definition
-- (width, height in blocks; connections[dir] = { mapId or map, offset in
-- blocks }), as Gmarc's MountainShape reads them.  A map no connection
-- reaches from the first is left out.
function Levels.layout(ids, defOf)
  local want = {}
  for _, id in ipairs(ids) do want[id] = true end
  local at = { [ids[1]] = { 0, 0 } }
  local queue = { ids[1] }
  while #queue > 0 do
    local id = table.remove(queue, 1)
    local def = defOf(id)
    local W, H = def.width * 2, def.height * 2
    for dir, conn in pairs(def.connections or {}) do
      local other = conn.mapId or conn.map
      if want[other] and not at[other] then
        local od = defOf(other)
        local off = (conn.offset or 0) * 2
        local ox, oy
        if dir == "east" then ox, oy = W, off
        elseif dir == "west" then ox, oy = -od.width * 2, off
        elseif dir == "south" then ox, oy = off, H
        elseif dir == "north" then ox, oy = off, -od.height * 2 end
        if ox then
          at[other] = { at[id][1] + ox, at[id][2] + oy }
          queue[#queue + 1] = other
        end
      end
    end
  end
  return at
end

-- A grid over a map of the engine: `map:cellCollision(x, y)`,
-- `map:tileAt(tx, ty)` and the converted record's `sources` (Polished's
-- source tile of each record tile).
function Levels.gridOf(map, record)
  local sources = record and record.sources
  return {
    W = map.def.width * 2, H = map.def.height * 2,
    coll = function(x, y) return map:cellCollision(x, y) end,
    tile = function(tx, ty)
      local t = map:tileAt(tx, ty)
      if t == nil then return nil end
      return sources and sources[t + 1] or t
    end,
  }
end

-- The data's tile lists as sets: { face = {[t] = true}, ... }; a flag
-- (flatLedges: the tileset's ledges set no drop) is kept as it is.
function Levels.tileData(lists)
  local out = {}
  for k, list in pairs(lists or {}) do
    if type(list) == "table" then
      out[k] = {}
      for _, t in ipairs(list) do out[k][t] = true end
    else
      out[k] = list
    end
  end
  out.face, out.stair = out.face or {}, out.stair or {}
  return out
end

return Levels
