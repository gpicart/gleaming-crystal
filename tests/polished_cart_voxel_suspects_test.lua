-- The 3D suspects' filter and grouping (cart/tests/drivers/suspects_lib.lua,
-- docs/dev/auto-audits-plan.md PR 3) on a fixture, without the mod.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Suspects = dofile("cart/tests/drivers/suspects_lib.lua")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A 12x12-tile (6x6-cell) map.  `B` a box tile, `.` flat; the cells' walkability
-- is its own grid.
local function world(rows, walk, opts)
  opts = opts or {}
  return {
    id = opts.id or "M", tileset = opts.tileset or "TS", width = #rows[1], height = #rows,
    indoor = opts.indoor,
    tile = function(tx, ty)
      local ch = rows[ty + 1]:sub(tx + 1, tx + 1)
      if ch == "." then return { kind = "flat", source = 0 } end
      return { kind = "box", source = ch:byte() }
    end,
    walkable = function(cx, cy) return walk[cy + 1]:sub(cx + 1, cx + 1) == "w" end,
    person = function(cx, cy) return opts.person and opts.person[1] == cx and opts.person[2] == cy end,
    inherited = function(source) return source ~= ("N"):byte() end,
  }
end

local walls = { "------", "------", "------", "------", "------", "------" }

-- A lone 1x3 column outdoors, nothing walkable: a tower.
local cases = Suspects.forMap(world({
  "............", "....A.......", "....A.......", "....A.......", "............", "............",
  "............", "............", "............", "............", "............", "............",
}, walls))
eq(#cases, 1, "a 1-wide column of 3 is a case")
eq(cases[1] and cases[1].reasons.tower, 3, "for its height")
eq(cases[1] and cases[1].key, "TS:041", "keyed by tileset and source")

-- A 3-wide block of the same height is a wall, not a tower; nothing else holds.
cases = Suspects.forMap(world({
  "............", "....AAA.....", "....AAA.....", "....AAA.....", "............", "............",
  "............", "............", "............", "............", "............", "............",
}, walls))
eq(#cases, 0, "a 3-wide block is not a tower")

-- A box on a walkable cell: the rock floor drawn as a mesa.
cases = Suspects.forMap(world({
  "............", "............", "............", "............", "....CC......", "....CC......",
  "............", "............", "............", "............", "............", "............",
}, { "------", "------", "--w---", "------", "------", "------" }))
eq(cases[1] and cases[1].reasons.walkable, 4, "a box standing on a walkable cell")

-- Indoors: the back wall (top two cell rows) is fine, a table below it is not;
-- and a box next to a person.
cases = Suspects.forMap(world({
  "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "............", "............",
  "....NN......", "....NN......", "............", "............", "............", "............",
}, walls, { indoor = true, person = { 1, 3 } }))
eq(#cases, 1, "only the table is a case")
eq(cases[1] and cases[1].reasons.room, 4, "furniture below the back wall")
eq(cases[1] and cases[1].newArt, 4, "with no Crystal tile it came from")
eq(cases[1] and cases[1].at[1], 5, "its middle tile")

-- A big mass with no walkable tile is terrain: dropped.
local big = {}
for ty = 1, 12 do big[ty] = ty <= 10 and "TTTTTTTTTTTT" or "............" end
eq(#Suspects.forMap(world(big, { "w-----", "------", "------", "------", "------", "------" })), 1,
  "a mass with walkable tiles stays")
eq(#Suspects.forMap(world(big, walls, { indoor = true })), 0, "a mass with none goes")

-- Merge: the same furniture on two maps is one case, pictured on the bigger.
local a = { key = "K", tileset = "TS", sources = { 1 }, reasons = { room = 2 }, tiles = 2, newArt = 0,
  map = "A", at = { 1, 1 } }
local b = { key = "K", tileset = "TS", sources = { 1 }, reasons = { room = 4, beside = 1 }, tiles = 4, newArt = 0,
  map = "B", at = { 2, 2 } }
local merged = Suspects.merge({ a, b })
eq(#merged, 1, "one case for both maps")
eq(merged[1].tiles, 6, "tiles summed")
eq(merged[1].map, "B", "pictured where it is biggest")
local allow = Suspects.parseAllow("# c\nK\tthe Pokecenter's back wall\nbroken\n")
eq(allow.K, "the Pokecenter's back wall", "the allow list's reason")
local line = Suspects.line(1, merged[1], allow)
check(line:find("\tyes\t", 1, true) and line:find("room=6 beside=1", 1, true), "the tsv line: reasons and allowed")

print(("polished cart voxel suspects: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
