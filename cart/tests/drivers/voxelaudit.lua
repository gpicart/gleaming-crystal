-- Playtest (2026-11-16): which tiles Gmarc's Gen 2 Voxel Mod still draws as
-- a plain box on the cart, over every map.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelaudit.lua
--   tools/voxel_mod.sh --remove
--
-- For each map the mod's own scene builder (lib Structures.forMap, the same
-- call its renderer makes) is run once, without warping there, and every
-- tile of the map's body is put in one of four groups:
--
--   model   claimed by a model: one of Gmarc's or the cart's buildings,
--           a round tree, a bookcase, a sign, a carved-out object
--   flat    ground, water, tall grass, flowers
--   box     an unpinned solid tile the mod stacks into a box (its
--           fallback: the 16 px block the playtest reports are about)
--   pinned  a tile some profile pins to a class and that is still drawn
--           as that class's box (cart/runtime/voxel/*.lua or the mod's)
--
-- The "box" and "pinned" tiles are written to voxel-audit.tsv, one row per
-- tileset and SOURCE tile of Polished's sheet (the key the cart's shape
-- files and tools/voxel_reuse.py use), ranked by how many map tiles show
-- it, with the maps they are on.  voxel-audit-maps.tsv has the count per
-- map.  Nothing is drawn, so the run takes a few minutes for every map.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function keyOf(tx, ty) return (ty + 64) * 4096 + (tx + 64) end

-- A tile's group (see the top of the file) and its mark in a grid dump.
local MARK = { model = "m", flat = ".", box = "B", pinned = "P" }
local function kindOf(S, k)
  local s = S.shapeAt[k]
  if S.skip[k] then return "model" end
  if S.runs[k] then return "box" end
  if not s or s.flat then return "flat" end
  return s.authored and "pinned" or "box"
end

-- voxel-grid-<map>.txt: one line per tile row, the map's source tile
-- (+1000 when X-flipped) and its group's mark.  The map's own tile: the
-- mod's figure pass rewrites S.tileAt under an object it stood up (the
-- table's tiles under Elm's PC), which is not what a model's grid must
-- match.  Then the cells' collision bytes, one line per cell row.
local function writeGrid(id, map, record, S)
  local tw, th = map.def.width * 4, map.def.height * 4
  local g = assert(io.open(L.out .. "/voxel-grid-" .. id .. ".txt", "w"))
  g:write(("%s %s %dx%d tiles\n"):format(id, record.base or map.def.tileset, tw, th))
  for ty = 0, th - 1 do
    local line = {}
    for tx = 0, tw - 1 do
      local tile = map:tileAt(tx, ty) or 0
      local a = record.tileAttrs and record.tileAttrs[tile + 1]
      local source = (record.sources and record.sources[tile + 1] or tile) + ((a and a.xFlip) and 0x1000 or 0)
      line[#line + 1] = ("%04x%s"):format(source, MARK[kindOf(S, keyOf(tx, ty))])
    end
    g:write(table.concat(line, " "), "\n")
  end
  g:write("collision\n")
  for cy = 0, th / 2 - 1 do
    local line = {}
    for cx = 0, tw / 2 - 1 do line[#line + 1] = ("%02x"):format(map:cellCollision(cx, cy) or 0) end
    g:write(table.concat(line, " "), "\n")
  end
  g:close()
end

local function append(list, items)
  for _, item in ipairs(items) do list[#list + 1] = item end
end

-- The suspects of one map (tests/drivers/suspects_lib.lua).  `SX`: the lib,
-- voxel/inherit.lua and CollPermissions.
local function mapSuspects(SX, id, def, record, map, S)
  local base = record.base or def.tileset
  local people = {}
  for _, o in ipairs(def.objects or {}) do
    if type(o.x) == "number" and type(o.y) == "number" then people[o.y * 65536 + o.x] = true end
  end
  return SX.Suspects.forMap({
    id = id, tileset = base, width = def.width * 4, height = def.height * 4,
    indoor = def.environment == "INDOOR" or def.environment == "GATE",
    tile = function(tx, ty)
      local tile = map:tileAt(tx, ty)
      if not tile then return nil end
      return { kind = kindOf(S, keyOf(tx, ty)), source = record.sources and record.sources[tile + 1] or tile }
    end,
    walkable = function(cx, cy) return SX.Coll.of(map:cellCollision(cx, cy)) == SX.Coll.LAND end,
    person = function(cx, cy) return people[cy * 65536 + cx] end,
    inherited = function(source)
      for _, entry in ipairs(SX.inherit[base] or {}) do
        if entry.tiles and entry.tiles[source] then return true end
      end
      return false
    end,
  })
end

-- Playtest (2026-12-02): Rock Tunnel's raised floors stood as pits between
-- tall walls and its boulders as cubes.  Every tile of its sheet was on the
-- suspects lists, and each case was passed one by one ("blocks read fine")
-- from dark pictures; nothing said the cart had never given that sheet any
-- 3D handling at all.  This check does: each tileset some map uses must
-- have something (Gmarc's tiles inherited or reused, a shape file, props,
-- the levels solver) or a line in tools/voxel_tilesets_allow.txt saying why
-- none is needed.  voxel-tilesets.tsv lists what each one has.
local function tilesetCoverage(game, world)
  local has = {}
  local function add(t, why)
    for id in pairs(type(t) == "table" and t or {}) do
      has[id] = has[id] or {}
      has[id][#has[id] + 1] = why
    end
  end
  add(cartModule(game, "voxel.inherit"), "inherit")
  add(cartModule(game, "voxel.reuse"), "reuse")
  add(cartModule(game, "voxel.props"), "props")
  add(cartModule(game, "voxel.mountain_levels").tilesets, "levels")
  add(cartModule(game, "compat.VoxelShapes").FILES, "shape")
  local maps = {}
  for id, def in pairs(world.maps) do
    local record = type(def) == "table" and def.tileset and world.tilesets[def.tileset]
    if record then
      local base = record.base or def.tileset
      maps[base] = maps[base] or {}
      table.insert(maps[base], id)
    end
  end
  local f = io.open(os.getenv("POLISHED_CART_DIR") .. "/../tools/voxel_tilesets_allow.txt", "r")
  local allow = {}
  for line in (f and f:read("*a") or ""):gmatch("[^\n]+") do
    local id = line:match("^(TILESET_[%w_]+)\t")
    if id then allow[id] = true end
  end
  if f then f:close() end
  local ids, bare = {}, {}
  for base in pairs(maps) do ids[#ids + 1] = base end
  table.sort(ids)
  local out = assert(io.open(L.out .. "/voxel-tilesets.tsv", "w"))
  out:write("tileset\tmaps\thandled by\tfirst map\n")
  for _, base in ipairs(ids) do
    table.sort(maps[base])
    local why = has[base] and table.concat(has[base], ",") or (allow[base] and "allowed" or "NOTHING")
    out:write(("%s\t%d\t%s\t%s\n"):format(base, #maps[base], why, maps[base][1]))
    if not has[base] and not allow[base] then
      bare[#bare + 1] = base
      L.say("tileset %s (%d maps, first %s) has no 3D handling", base, #maps[base], maps[base][1])
    end
  end
  out:close()
  return bare
end

-- One of the tools/ lists of suspect cases, by key.
local function caseList(Suspects, name)
  local f = io.open(os.getenv("POLISHED_CART_DIR") .. "/../tools/" .. name, "r")
  local list = Suspects.parseAllow(f and f:read("*a") or "")
  if f then f:close() end
  return list
end

-- voxel-suspects.tsv, with tools/voxel_suspects_allow.txt's reviewed cases
-- marked.  Answers how many cases are on neither that list nor
-- voxel_suspects_baseline.txt (the ones not reviewed yet).
local function writeSuspects(Suspects, suspects)
  local cases = Suspects.merge(suspects)
  local allow = caseList(Suspects, "voxel_suspects_allow.txt")
  local baseline = caseList(Suspects, "voxel_suspects_baseline.txt")
  local open, new, seen = 0, {}, {}
  local f = assert(io.open(L.out .. "/voxel-suspects.tsv", "w"))
  f:write(Suspects.HEADER)
  for i, row in ipairs(cases) do
    f:write(Suspects.line(i, row, allow))
    seen[row.key] = true
    if not allow[row.key] then
      open = open + 1
      if not baseline[row.key] then new[#new + 1] = row.key .. " (" .. row.map .. ")" end
    end
  end
  f:close()
  local gone = {}
  for key in pairs(baseline) do if not seen[key] then gone[#gone + 1] = key end end
  table.sort(gone)
  L.say("suspects: %d cases (%d not reviewed as fine, %d of them new), voxel-suspects.tsv", #cases, open, #new)
  for _, key in ipairs(new) do L.say("new suspect: %s", key) end
  if #gone > 0 then L.say("%d cases of the baseline are gone: drop them from it", #gone) end
  for _, key in ipairs(gone) do L.say("  gone: %s", key) end
  return #new
end

return function(game)
  L.open("voxelaudit")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): nothing to audit", tostring(Voxel.state.reason)) end
  local V = Voxel.state.exports and Voxel.state.exports.lib
  L.check(type(V) == "table" and type(V.require) == "function", "the mod's library is exported")
  local Structures = V.require("Structures")
  local Map = require("src.world.Map")

  local only = os.getenv("VOXEL_AUDIT_MAPS")
  -- Maps whose whole tile grid is written out (voxel-grid-<map>.txt), or
  -- "all" (the shape audit, tools/voxel_shapes.py).
  local grids = os.getenv("VOXEL_AUDIT_GRIDS")
  local ids = {}
  for id, def in pairs(world.maps) do
    if type(def) == "table" and def.tileset and world.tilesets[def.tileset]
        and (not only or (" " .. only .. " "):find(" " .. id .. " ", 1, true)) then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  L.say("%d maps to audit", #ids)

  -- Playtest (2026-11-17): the stair-classed tiles per map (a cave's
  -- stairs drew the player under the flight), voxel-audit-stairs.tsv.
  local Stairs = cartModule(game, "compat.VoxelStairs")
  local okShape, TileShape = pcall(V.require, "TileShape")
  local stairs = {}
  local Suspects = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/suspects_lib.lua")
  -- The suspects (tests/drivers/suspects_lib.lua) and what they read.
  local SX = { Suspects = Suspects, inherit = cartModule(game, "voxel.inherit"),
    Coll = require("src.core.CollPermissions") }
  local suspects = {}
  local rows = {}       -- key -> { base, source, kind, class, tiles, maps = {id = n} }
  local perMap = {}
  local failed = {}
  for n, id in ipairs(ids) do
    local def = world.maps[id]
    local record = world.tilesets[def.tileset]
    local ok, err = pcall(function()
      local map = Map.new(def, record)
      local S = Structures.forMap(map)
      local tw, th = def.width * 4, def.height * 4
      local counts = { model = 0, flat = 0, box = 0, pinned = 0 }
      for ty = 0, th - 1 do
        for tx = 0, tw - 1 do
          local k = keyOf(tx, ty)
          local s, tile = S.shapeAt[k], map:tileAt(tx, ty)
          local kind = kindOf(S, k)
          counts[kind] = counts[kind] + 1
          if s and Stairs.isStair(s, okShape and TileShape.baseClass or nil) and tile then
            local source = record.sources and record.sources[tile + 1] or tile
            stairs[#stairs + 1] = ("%s\t%s\t%d,%d\t0x%03x\t%s"):format(id, record.base or def.tileset,
              tx, ty, source, tostring(s.class))
          end
          if (kind == "box" or kind == "pinned") and tile then
            local source = record.sources and record.sources[tile + 1] or tile
            local class = s and s.class or "?"
            local rk = table.concat({ record.base or def.tileset, source, kind, class }, "|")
            local row = rows[rk]
            if not row then
              row = { base = record.base or def.tileset, source = source, kind = kind, class = class,
                      tiles = 0, maps = {}, at = ("%s %d,%d"):format(id, math.floor(tx / 2), math.floor(ty / 2)) }
              rows[rk] = row
            end
            row.tiles = row.tiles + 1
            row.maps[id] = (row.maps[id] or 0) + 1
          end
        end
      end
      perMap[#perMap + 1] = { id = id, base = record.base or def.tileset, c = counts }
      append(suspects, mapSuspects(SX, id, def, record, map, S))
      if grids and (grids == "all" or (" " .. grids .. " "):find(" " .. id .. " ", 1, true)) then
        writeGrid(id, map, record, S)
      end
    end)
    if not ok then failed[#failed + 1] = id .. ": " .. tostring(err) end
    pcall(Structures.invalidate, id)
    if n % 50 == 0 then
      L.say("%d of %d maps", n, #ids)
      L.U.wait(1)
    end
  end

  local list = {}
  for _, row in pairs(rows) do list[#list + 1] = row end
  table.sort(list, function(a, b)
    if a.tiles ~= b.tiles then return a.tiles > b.tiles end
    if a.base ~= b.base then return a.base < b.base end
    return a.source < b.source
  end)
  local f = assert(io.open(L.out .. "/voxel-audit.tsv", "w"))
  f:write("tiles\tmaps\tkind\tclass\ttileset\tsource\tfirst\tmap list\n")
  for _, row in ipairs(list) do
    local names = {}
    for m, c in pairs(row.maps) do names[#names + 1] = m .. "=" .. c end
    table.sort(names)
    f:write(("%d\t%d\t%s\t%s\t%s\t0x%03x\t%s\t%s\n"):format(row.tiles, #names, row.kind, row.class,
      row.base, row.source, row.at, table.concat(names, " ")))
  end
  f:close()
  f = assert(io.open(L.out .. "/voxel-audit-stairs.tsv", "w"))
  f:write("map\ttileset\ttile\tsource\tclass\n")
  for _, line in ipairs(stairs) do f:write(line, "\n") end
  f:close()
  table.sort(perMap, function(a, b)
    local x, y = a.c.box + a.c.pinned, b.c.box + b.c.pinned
    if x ~= y then return x > y end
    return a.id < b.id
  end)
  f = assert(io.open(L.out .. "/voxel-audit-maps.tsv", "w"))
  f:write("map\ttileset\tbox\tpinned\tmodel\tflat\n")
  local totals = { model = 0, flat = 0, box = 0, pinned = 0 }
  for _, m in ipairs(perMap) do
    f:write(("%s\t%s\t%d\t%d\t%d\t%d\n"):format(m.id, m.base, m.c.box, m.c.pinned, m.c.model, m.c.flat))
    for k, v in pairs(m.c) do totals[k] = totals[k] + v end
  end
  f:close()
  local new = writeSuspects(Suspects, suspects)
  local bare = only and {} or tilesetCoverage(game, world)
  for _, msg in ipairs(failed) do L.say("failed: %s", msg) end
  L.say("totals: %d box, %d pinned, %d model, %d flat tiles; %d distinct box/pinned source tiles",
    totals.box, totals.pinned, totals.model, totals.flat, #list)
  L.check(#failed == 0, "every map built (%d failed)", #failed)
  -- auto-audits PR 5: a case on neither list fails the run (scripts/test.sh
  -- --audits); review it, then fix it or add it to the allow list.
  L.check(new == 0, "no suspect past the allow list and the baseline (%d new)", new)
  L.check(#bare == 0, "every tileset has some 3D handling or a reason in the allow list (%d have none)", #bare)
  L.pass("%d maps audited: voxel-audit.tsv, voxel-audit-maps.tsv", #perMap)
end
