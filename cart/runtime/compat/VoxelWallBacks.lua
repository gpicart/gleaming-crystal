-- Playtest (2026-12-02): tiles that "eat" the back wall in 3D (gpicart:
-- "there are still some tiles eating the back wall").  An interior's back
-- wall is two tile rows drawn; where furniture stands in front of it in the
-- 2D drawing (the Centers' counter arm and PC, a house's fridge, the Game
-- Corner's machines), its lower row is the furniture's and Gmarc's
-- Structures reads the wall left above it as a one-row run, 8 px high, or
-- the furniture's model takes both rows and leaves no wall at all.  The
-- wall then shows bites and holes down to the void behind the room.
--
-- Two fixes, on indoor maps only, after his scene is built:
--
--   raise    a one-row wall run with furniture under it stands as tall as
--            the row's two-row wall runs (most of them).  Its face's upper
--            band is the wall's upper row, as theirs; the lower band is
--            behind the furniture.
--   backing  behind every other column of such a wall line whose cells
--            are not walkable (furniture, a model), a flat plane of the
--            plain wall at the line's north edge, as tall as the wall:
--            what the furniture does not cover shows wall, not void.
--            The plain wall per column parity is the drawing most of the
--            line's two-row columns wear (a wall's tiles pair mirrored).
local VoxelWallBacks = {}

VoxelWallBacks.ENVIRONMENTS = { INDOOR = true, GATE = true }
-- A hair inside the room, so a model's own back face (at the edge) wins.
VoxelWallBacks.INSET = 0.02
VoxelWallBacks.SHADE = 1
VoxelWallBacks.MIN_HEIGHT = 16

-- The mod's Structures key of tile (tx, ty) (lib/Structures.lua, keyOf).
local function keyOf(tx, ty)
  return (ty + 64) * 4096 + (tx + 64)
end
VoxelWallBacks.keyOf = keyOf

-- The wall run at key `k`, or nil.
local function wallRun(S, k, baseClass)
  local s, run = S.shapeAt[k], S.runs[k]
  if not (s and run and not S.skip[k] and baseClass(s) == "wall") then return nil end
  return run
end

-- Whether the tile at key `k` is solid: a model's or a raised shape's.
local function solid(S, k)
  local s = S.shapeAt[k]
  return S.skip[k] or (s ~= nil and not s.flat)
end

-- The wall lines of a scene: north row -> { h (the height most two-row runs
-- starting there stand), plain = { [0] = "top,bottom", [1] = ... } (per
-- column parity), full = { [tx] = h } (the columns that are such a run) }.
function VoxelWallBacks.lines(S, map, baseClass)
  local def = map.def
  local tw, th = def.width * 4, def.height * 4
  local raw = {}
  for tx = 0, tw - 1 do
    for ty = 0, th - 1 do
      local run = wallRun(S, keyOf(tx, ty), baseClass)
      if run and run.north == ty and run.extent == 2 and (run.h or 0) > 0 then
        local l = raw[ty]
        if not l then
          l = { votes = {}, sigs = { [0] = {}, [1] = {} }, full = {} }
          raw[ty] = l
        end
        l.votes[run.h] = (l.votes[run.h] or 0) + 1
        local sig = tostring(map:tileAt(tx, ty)) .. "," .. tostring(map:tileAt(tx, ty + 1))
        local p = l.sigs[tx % 2]
        p[sig] = (p[sig] or 0) + 1
        l.full[tx] = run.h
      end
    end
  end
  local lines = {}
  for ty, l in pairs(raw) do
    local h, n = 0, 0
    for hh, c in pairs(l.votes) do
      if c > n or (c == n and hh > h) then h, n = hh, c end
    end
    local plain = {}
    for parity = 0, 1 do
      local best, bn = nil, 0
      for sig, c in pairs(l.sigs[parity]) do
        if c > bn or (c == bn and best and sig < best) then best, bn = sig, c end
      end
      plain[parity] = best
    end
    plain[0] = plain[0] or plain[1]
    plain[1] = plain[1] or plain[0]
    lines[ty] = { h = h, plain = plain, full = l.full }
  end
  return lines
end

-- The one-row wall runs to raise: a list of { run, tx, ty, h }.
function VoxelWallBacks.raises(S, map, baseClass, lines)
  local def = map.def
  local tw = def.width * 4
  local out = {}
  for ty, line in pairs(lines) do
    for tx = 0, tw - 1 do
      local k = keyOf(tx, ty)
      local run = wallRun(S, k, baseClass)
      local below = keyOf(tx, ty + 1)
      if run and run.north == ty and run.extent == 1 and (run.h or 0) < line.h
          and solid(S, below) and not S.runs[below] then
        out[#out + 1] = { run = run, tx = tx, ty = ty, h = line.h }
      end
    end
  end
  table.sort(out, function(a, b) return a.ty * 65536 + a.tx < b.ty * 65536 + b.tx end)
  return out
end

-- The backing planes: a list of { tx, ty, h, top, bottom } (tile ids).
-- `walkable(cx, cy)`: whether the player walks on cell (cx, cy).
function VoxelWallBacks.backings(S, map, lines, walkable)
  local def = map.def
  local tw = def.width * 4
  local out = {}
  for ty, line in pairs(lines) do
    if line.h >= VoxelWallBacks.MIN_HEIGHT then
      for tx = 0, tw - 1 do
        local full = line.full[tx]
        local k1, k2 = keyOf(tx, ty), keyOf(tx, ty + 1)
        if not (full and full >= line.h) and map:tileAt(tx, ty) and map:tileAt(tx, ty + 1)
            and (solid(S, k1) or solid(S, k2)) then
          local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
          local open = walkable(cx, cy) or (ty % 2 == 1 and walkable(cx, cy + 1))
          local a, b = (line.plain[tx % 2] or ""):match("^(%d+),(%d+)$")
          if not open and a then
            out[#out + 1] = { tx = tx, ty = ty, h = line.h, top = tonumber(a), bottom = tonumber(b) }
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.ty * 65536 + a.tx < b.ty * 65536 + b.tx end)
  return out
end

-- Adds the planes to S.objectQuads, one 8 px band each: the bottom band
-- wears the wall's lower row, the bands above its upper row.
function VoxelWallBacks.add(S, planes, tileset)
  local perRow = tileset.tilesPerRow or 16
  local aw, ah = tileset.imageWidth or perRow * 8, tileset.imageHeight or 48
  local inset = 0.02
  for _, p in ipairs(planes) do
    local x0, z = p.tx * 8, p.ty * 8 + VoxelWallBacks.INSET
    for band = 0, math.floor(p.h / 8) - 1 do
      local t = band == 0 and p.bottom or p.top
      local y0, y1 = band * 8, band * 8 + 8
      local ax, ay = (t % perRow) * 8, math.floor(t / perRow) * 8
      local u0, u1 = (ax + inset) / aw, (ax + 8 - inset) / aw
      local v0, v1 = (ay + inset) / ah, (ay + 8 - inset) / ah
      S.objectQuads[#S.objectQuads + 1] = {
        { x0, y1, z }, { x0 + 8, y1, z }, { x0 + 8, y0, z }, { x0, y0, z },
        uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }, shade = VoxelWallBacks.SHADE, cartWallBack = true,
      }
    end
  end
end

-- Both fixes on one built scene, once.  Returns raised runs, planes.
function VoxelWallBacks.apply(S, map, baseClass, walkable)
  if type(S) ~= "table" or S.cartWallBacks or type(S.objectQuads) ~= "table" then return 0, 0 end
  S.cartWallBacks = true
  local def = map and map.def
  if not (def and VoxelWallBacks.ENVIRONMENTS[def.environment] and map.tileset) then return 0, 0 end
  local lines = VoxelWallBacks.lines(S, map, baseClass)
  local raises = VoxelWallBacks.raises(S, map, baseClass, lines)
  for _, r in ipairs(raises) do
    r.run.h, r.run.peak = r.h, r.h
  end
  local planes = VoxelWallBacks.backings(S, map, lines, walkable)
  VoxelWallBacks.add(S, planes, map.tileset)
  return #raises, #planes
end

-- `walkable` for a map: its cells' collision (src.core.CollPermissions).
function VoxelWallBacks.walkableOf(map)
  local ok, Coll = pcall(require, "src.core.CollPermissions")
  if not ok or type(map.cellCollision) ~= "function" then return function() return false end end
  return function(cx, cy) return Coll.of(map:cellCollision(cx, cy)) == Coll.LAND end
end

return VoxelWallBacks
