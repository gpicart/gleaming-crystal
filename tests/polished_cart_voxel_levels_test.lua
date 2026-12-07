-- The mountain floors' solver (cart/runtime/voxel/Levels.lua,
-- docs/dev/mountain-levels-plan.md) on small hand-made grids.
package.path = "./?.lua;./?/init.lua;" .. package.path

local Levels = dofile("cart/runtime/voxel/Levels.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The overcast sheet's tiles.
local DATA = { face = { [0x4a] = true }, stair = { [0x2c] = true }, door = { [0x4e] = true } }
-- One character per cell: its collision byte and the source tile its four
-- tiles draw (a third value: its bottom row's).  'f' is a wall whose top
-- row is floor and bottom row face.
local CELL = {
  ["."] = { 0x00, 0x3a }, F = { 0x07, 0x4a }, S = { 0x00, 0x2c }, ["~"] = { 0x29, 0x14 },
  W = { 0x33, 0x14 }, ["#"] = { 0x07, 0x39 }, v = { 0xa3, 0x4a }, D = { 0x71, 0x4e },
  [">"] = { 0xa0, 0x3a }, f = { 0x07, 0x3a, 0x4a },
}
local function grid(rows)
  local H, W = #rows, #rows[1]
  return {
    W = W, H = H,
    coll = function(x, y) return CELL[rows[y + 1]:sub(x + 1, x + 1)][1] end,
    tile = function(tx, ty)
      local ch = rows[math.floor(ty / 2) + 1]:sub(math.floor(tx / 2) + 1, math.floor(tx / 2) + 1)
      local c = CELL[ch]
      return (ty % 2 == 1 and c[3]) or c[2]
    end,
  }
end

-- Terraces climbed by stairs: each face cell is 16 px.
do
  local r = Levels.solve(grid({
    ".....",
    "FFSFF",
    "FFSFF",
    ".....",
    "FFSFF",
    ".....",
    "~~~~~",
  }), DATA)
  eq(r.level(0, 6), 0, "the sea is 0")
  eq(r.level(0, 5), 0, "the shore floor stands at the sea")
  eq(r.level(4, 3), 16, "one face cell up: 16 px")
  eq(r.level(0, 0), 48, "two more face cells: 48 px")
  eq(r.level(2, 1), nil, "a stair cell is no area")
  eq(#r.dropped, 0, "nothing contradicts")
  eq(#Levels.errors(r), 0, "no errors")
end

-- A jump ledge: down by its face rows (16 px here); one with no face, 8.
do
  local r = Levels.solve(grid({
    ".....",
    "FFvFF",
    ".....",
    "~~~~~",
  }), DATA)
  eq(r.level(0, 0) - r.level(0, 2), 16, "the ledge cell's two face rows: 16 px")
  eq(r.level(2, 1), r.level(2, 0), "the ledge cell is the floor above: the player stands on it")
  CELL.u = { 0xa3, 0x3a }
  local r2 = Levels.solve(grid({
    "...",
    "#u#",
    "...",
    "~~~",
  }), DATA)
  eq(r2.level(0, 0) - r2.level(0, 2), 8, "a ledge with no face rows: 8 px")
  -- The Yellow Forest's: the drop is drawn in the wall under the ledge row,
  -- and the player lands on the cell after it.
  local r3 = Levels.solve(grid({
    ".....",
    "#uuu#",
    "fffff",
    ".....",
    "~~~~~",
  }), DATA)
  eq(r3.level(0, 0) - r3.level(0, 3), 16, "a ledge over a wall: the wall cell's 16 px")
  eq(r3.level(1, 1), r3.level(0, 0), "its ledge cells are the floor above")
  eq(#r3.dropped, 0, "nothing contradicts")
  -- Mt. Mortar's: a tileset whose ledges jump between floors at one level.
  local flat = { flatLedges = true }
  for k, v in pairs(DATA) do flat[k] = v end
  local r4 = Levels.solve(grid({
    ".....",
    "#uuu#",
    "fffff",
    ".....",
    "~~~~~",
  }), flat)
  local ledges = 0
  for _, c in ipairs(r4.constraints) do if c.why == "ledge" then ledges = ledges + 1 end end
  eq(ledges, 0, "flatLedges: the ledges set no drop")
  eq(r4.level(1, 1), r4.level(0, 0), "flatLedges: the ledge cells are still the floor above")
end

-- Waterfall: 16 px a cell between the upper and the lower water.
do
  local r = Levels.solve(grid({
    "#~#",
    "#W#",
    "#W#",
    "~~~",
  }), DATA)
  eq(r.level(1, 0), 32, "the river above two waterfall cells: 32 px")
  eq(r.level(0, 3), 0, "the pool below is the sea")
end

-- A contradiction: the stairs say 32, the jump ledge beside them 8.
-- Stairs are trusted first; the ledge is dropped and reported.
do
  CELL.u = { 0xa3, 0x3a }
  local rows = {
    ".....",
    "FS.FF",
    "FSuFF",
    ".....",
    "~~~~~",
  }
  local r = Levels.solve(grid(rows), DATA)
  eq(r.level(0, 0) - r.level(0, 3), 32, "stairs win")
  eq(#r.dropped, 1, "the ledge that disagrees is dropped")
  eq(r.dropped[1] and r.dropped[1].why, "ledge", "it is the ledge")
  eq(#Levels.errors(r), 1, "a dropped ledge between land is an error")
  -- a pin on the area settles it
  local r2 = Levels.solve(grid(rows), DATA, { { 0, 0, 32 } })
  eq(r2.level(0, 0), 32, "the pin's level")
  eq(#Levels.errors(r2), 0, "the pinned area's dropped ledge is no error")
  local lines = Levels.report("TEST", r)
  eq(lines[1]:match("^TEST: %d+ areas") ~= nil, true, "the report's first line")
end

-- A bridge: its two ends are one floor, whatever the shores say.
do
  local rows = {
    ".~.",
    ".~.",
    "F~.",
    ".~.",
    "~~~",
  }
  local r = Levels.solve(grid(rows), DATA, { { 0, 0, 16 }, { 2, 0, 16 } })
  eq(r.level(2, 0), 16, "a pin")
  local r2 = Levels.solve(grid(rows), DATA, { { 0, 0, 2, 0 } })
  eq(r2.level(0, 0), r2.level(2, 0), "a bridge between the two banks: one level")
  eq(r2.level(0, 0) - r2.level(0, 3), 16, "and the face still stands between its floors")
end

-- Faces over water: dropped and absorbed (the water takes the art's error).
do
  local r = Levels.solve(grid({
    ".....",
    "FF...",
    "~~...",
    "~~~~~",
  }), DATA)
  eq(r.level(4, 0), 16, "the face over the water is trusted before the shore")
  eq(#r.dropped, 1, "the shore disagrees with the face")
  eq(r.dropped[1].why, "shore", "it is the shore that is dropped")
  eq(#Levels.errors(r), 0, "absorbed by the water: not an error")
end

-- Cave mouth rows count as face rows.
do
  local r = Levels.solve(grid({
    "...",
    "FDF",
    "...",
    "~~~",
  }), DATA)
  eq(r.level(0, 0), 16, "a door in the face is still 16 px of face")
end

-- One-side walls ($b3: the cell's south edge) split two areas.
do
  CELL.b = { 0xb3, 0x3a }
  local r = Levels.solve(grid({
    "bbb",
    "FFS",
    "...",
    "~~~",
  }), DATA)
  eq(r.level(0, 0), 16, "the walled terrace is over the floor")
end

-- A pocket nothing reaches takes the level of the area it borders most.
do
  local r = Levels.solve(grid({
    "......",
    "FFFFSF",
    "......",
    "##.###",
    "##.###",
    "~~~~~~",
  }), DATA)
  eq(r.level(0, 2), 0, "the floor above the sea's corridor")
  CELL.p = { 0x00, 0x3a }
  local r2 = Levels.solve(grid({
    "p#....",
    "###FSF",
    "###...",
    "~~~~~~",
  }), DATA)
  eq(r2.level(0, 0), 16, "the pocket takes the terrace beside it")
  eq(#r2.floating, 1, "and is reported floating")
end

-- Two grids joined: a cell of the second continues the first.
do
  local a = grid({ "...", "FSF", "...", "~~~" })
  local b = grid({ "...", "...", "...", "~~~" })
  local j = Levels.join({ { a, 0, 0 }, { b, 3, 0 } })
  eq(j.W, 6, "joined width")
  eq(j.coll(4, 3), 0x29, "the second grid's water")
  eq(j.tile(0, 2), 0x4a, "the first grid's face tile")
  local r = Levels.solve(j, DATA)
  eq(r.level(4, 0), 0, "the second map's floor is one area with the first's lower floor")
  eq(r.level(0, 0), 0, "and the upper floor joins it across the seam")
end

-- Layout of maps joined by connections, in cells.
do
  local defs = {
    A = { width = 4, height = 3,
      connections = { east = { mapId = "B", offset = 1 }, south = { map = "C", offset = -2 } } },
    B = { width = 2, height = 2, connections = { west = { mapId = "A", offset = -1 } } },
    C = { width = 5, height = 1, connections = {} },
    D = { width = 1, height = 1 },
  }
  local at = Levels.layout({ "A", "B", "C", "D" }, function(id) return defs[id] end)
  eq(at.B[1] .. "," .. at.B[2], "8,2", "east: after A's 8 cells, 1 block down")
  eq(at.C[1] .. "," .. at.C[2], "-4,6", "south: under A's 6 cells, 2 blocks left")
  eq(at.D, nil, "a map nothing connects is left out")
end

-- The data file's lists.
do
  local data = dofile("cart/runtime/voxel/mountain_levels.lua")
  local d = Levels.tileData(data.tilesets.TILESET_JOHTO_OVERCAST)
  eq(d.face[0x4a], true, "overcast face")
  eq(d.stair[0x2c], true, "overcast stairs")
  eq(d.door[0x4e], true, "overcast cave mouth")
  local f = Levels.tileData(data.tilesets.TILESET_FOREST)
  eq(f.door, nil, "the forest has no cave mouth list")
  eq(f.flatLedges, nil, "the forest's ledges drop")
  eq(Levels.tileData(data.tilesets.TILESET_CAVE).flatLedges, true, "the cave's ledges are flat (a flag kept as is)")
  for _, group in ipairs(data.groups) do
    for _, id in ipairs(group) do eq(type(data.maps[id]), "table", id .. " has its map data") end
  end
end

-- Ice Path (playtest 2026-11-26): only the stairs drop; the ice floor
-- (COLL_ICE, $23) is land the stairs can end on.
do
  local ICE = Levels.tileData({ face = {}, stair = { 0x04 }, land = { 0x23 }, caveWalls = true })
  CELL.i = { 0x23, 0x3c }
  CELL.s = { 0x00, 0x04 }
  CELL.r = { 0x07, 0x5c }
  local r = Levels.solve(grid({
    ".....",
    "rrsrr",
    "rrsrr",
    "iiiii",
  }), ICE)
  eq(Levels.kind(grid({ "i" }), ICE, 0, 0), "land", "ice is land with the land list")
  eq(Levels.kind(grid({ "i" }), DATA, 0, 0), "wall", "ice is a wall without it")
  eq(r.level(0, 0) - r.level(0, 3), 32, "the stairs' two cells drop 32 px onto the ice")
  eq(#Levels.errors(r), 0, "no errors on the ice")
  eq(ICE.caveWalls, true, "the cave walls flag is kept")
end

-- The tunnel sheet (playtest 2026-12-02): raised floors drawn with their
-- own tiles (`top`), ringed by rims that draw no face.  A plateau no face
-- reaches stands 16 px over the low floor; a low floor stands at 0 even
-- where it steps onto a top cell; a face from a plateau still lifts the
-- one north of it.
do
  local TUN = Levels.tileData({ face = { 0x58 }, stair = {}, top = { 0x13 } })
  CELL.t = { 0x00, 0x13 }
  CELL.l = { 0x00, 0x10 }
  CELL.g = { 0x07, 0x58 }
  CELL.k = { 0x07, 0x44 }
  local r = Levels.solve(grid({
    "llllll",
    "lkttkl",
    "lkttkl",
    "lkkkkl",
    "llllll",
  }), TUN)
  eq(r.level(2, 1), 16, "a ringed plateau stands 16 px")
  eq(r.level(0, 0), 0, "the low floor is 0")
  eq(#r.floating, 1, "the plateau settled on its own")
  local r2 = Levels.solve(grid({
    "lltt",
    "lltt",
  }), TUN)
  eq(r2.level(0, 0), 0, "low cells beside top cells stay low")
  eq(r2.level(3, 0), 16, "and the top cells stand 16 px")
  local r3 = Levels.solve(grid({
    "ttt",
    "ggg",
    "ttt",
    "ggg",
    "lll",
  }), TUN)
  eq(r3.level(0, 4), 0, "the floor under two faces is 0")
  eq(r3.level(0, 2), 16, "the first plateau is 16")
  eq(r3.level(0, 0), 32, "the one behind it stands a face higher")
  eq(#Levels.errors(r3), 0, "no errors on the tunnel")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
