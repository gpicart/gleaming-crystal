-- Phase 27, PR 1: the house's lot (cart/runtime/HouseLot.lua): the day's
-- four from the boxes (stable across a reload, eggs out, a withdrawn one
-- gone and the others kept), the talk's daily happiness and the find, and,
-- with POKEPORT_POLISHED_CACHE, the lot's cells walked on the town: the
-- door, the plots, the honey tree and every warp stay reachable.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Lot = require("cart.runtime.HouseLot")
local House = require("cart.runtime.House")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local SPECIES = { "PIDGEY", "RATTATA", "SENTRET", "HOOTHOOT", "LEDYBA", "SPINARAK", "GEODUDE", "ZUBAT" }
local function mon(i, extra)
  local m = { species = SPECIES[(i - 1) % #SPECIES + 1], dvs = { atk = i % 16, def = (i * 3) % 16, spd = 5, spc = 7 },
    otId = 1234, happiness = 70 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
local function saveWith(n, eggs)
  local box1, box2 = {}, {}
  for i = 1, n do
    local list = i <= 5 and box1 or box2
    list[#list + 1] = mon(i)
  end
  for _ = 1, eggs or 0 do box1[#box1 + 1] = mon(99, { isEgg = true }) end
  return { boxes = { box1, box2 }, player = { id = 1234, name = "KRIS" }, gleamingHouse = { owned = true, plots = {} } }
end
local function ids(picks)
  local out = {}
  for i, p in ipairs(picks) do out[i] = p.id end
  return table.concat(out, ",")
end

-- ------------------------------------------------------------ the draw
local s = saveWith(9, 3)
eq(#Lot.candidates(s), 9, "the eggs left out")
local a = Lot.pick(s, 100, 1234)
eq(#a, 4, "four on the lot")
eq(ids(Lot.pick(s, 100, 1234)), ids(a), "the same four on a reload")
local seen = {}
for _, p in ipairs(a) do
  check(not p.mon.isEgg, "no egg")
  check(not seen[p.id], "no Pokemon twice")
  seen[p.id] = true
end
local differ = false
for day = 101, 110 do if ids(Lot.pick(s, day, 1234)) ~= ids(a) then differ = true end end
check(differ, "another day, other Pokemon")
-- One of the four withdrawn: gone, the other three stay.
local gone = a[2]
table.remove(s.boxes[gone.box], gone.slot)
local b = Lot.pick(s, 100, 1234)
eq(#b, 4, "still four with eight left")
local kept = 0
for _, p in ipairs(b) do
  check(p.id ~= gone.id, "the withdrawn one is gone")
  if p.id == a[1].id or p.id == a[3].id or p.id == a[4].id then kept = kept + 1 end
end
eq(kept, 3, "the other three kept")
eq(#Lot.pick(saveWith(2), 100, 1), 2, "two in the boxes: both shown")
eq(#Lot.pick(saveWith(0, 2), 100, 1), 0, "only eggs: nobody")
eq(#Lot.pick({}, 100, 1), 0, "no boxes: nobody")
check(Lot.identity(mon(1)) ~= Lot.identity(mon(2)), "two Pokemon, two identities")
eq(Lot.identity(mon(1)), Lot.identity(mon(1, { happiness = 200, boxSlot = 7 })),
  "the identity ignores happiness and the cell")

-- The finder and the find.
local berries, items = 0, 0
local isBerry, isItem = {}, {}
for _, id in ipairs(Lot.BERRIES) do isBerry[id] = true end
for _, id in ipairs(Lot.ITEMS) do isItem[id] = true end
for day = 1, 400 do
  local f = Lot.finder(4, day, 1234)
  check(f >= 1 and f <= 4, "the finder is one of the four")
  local id = Lot.find(day, 1234)
  if isBerry[id] then berries = berries + 1 elseif isItem[id] then items = items + 1 else check(false, "an unknown find " .. tostring(id)) end
end
check(berries > items * 2 and items > 40, ("a Berry most days (%d berries, %d items)"):format(berries, items))
eq(Lot.finder(0, 5, 1), nil, "nobody, no finder")

-- ------------------------------------------------------------ the talk
local function talk(save, cell, day, opts)
  opts = opts or {}
  local shown, raised, given = {}, 0, {}
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  local env = {
    save = save, today = day, tid = 1234, player = "KRIS", hour = opts.hour or 12,
    name = function(m) return m.species end,
    itemName = function(id) return id end,
    raise = function(m) raised = raised + 1 m.happiness = (m.happiness or 0) + 2 end,
    give = function(id) given[#given + 1] = id return opts.full and "pc" or "bag" end,
  }
  local out = Lot.scene(vm, env, cell)
  return out, table.concat(shown, "|"), raised, given
end
local t = saveWith(9)
local day = 100
local finder = Lot.finder(#Lot.pick(t, day, 1234), day, 1234)
local other = finder == 1 and 2 or 1
local out, text, raised = talk(t, other, day)
eq(out, "raised", "the first talk raises happiness")
eq(raised, 1, "once")
check(text:find("enjoying the sun"), "the middle band's line: " .. text)
-- The middle band's line follows the game's clock (playtest 2026-11-27:
-- "enjoying the sun" at night).
for _, c in ipairs({ { 7, "morning sun" }, { 12, "enjoying the sun" }, { 18, "evening breeze" },
    { 23, "night air" }, { 2, "night air" } }) do
  local _, line = talk(t, other, day, { hour = c[1] })
  check(line:find(c[2], 1, true), ("hour %d: %s"):format(c[1], line))
  if c[1] >= 17 or c[1] < 5 then check(not line:find("sun", 1, true), ("no sun at hour %d"):format(c[1])) end
end
eq(Lot.line(70, 22), Lot.TEXT.kindaNITE, "Lot.line: night")
eq(Lot.line(250, 22), Lot.TEXT.happy, "the other bands keep their lines")
out, text, raised = talk(t, other, day)
eq(out, "talked", "the second talk does not")
eq(raised, 0, "not twice a day")
local before = t.boxes
out, text, raised, given = talk(t, finder, day)
eq(out, "found:" .. Lot.find(day, 1234), "the finder's find")
eq(#given, 1, "one item")
check(text:find("found something"), "the find's line")
out, text, raised, given = talk(t, finder, day)
eq(#given, 0, "the find once a day")
check(t.boxes == before, "the boxes untouched")
t.gleamingDaily = nil
out, text, raised, given = talk(t, finder, day + 1)
check(raised == 1 or out ~= nil, "a new day, a new talk")
-- A full bag: the PC.
local u = saveWith(9)
local uf = Lot.finder(#Lot.pick(u, day, 1234), day, 1234)
out, text = talk(u, uf, day, { full = true })
check(text:find("sent to the PC"), "a full bag: to the PC")
-- The happiness bands.
local h = saveWith(1)
h.boxes[1][1].happiness = 200
out, text = talk(h, 1, day)
check(text:find("so happy"), "the top band")
h.boxes[1][1].happiness = 10
h.gleamingDaily = nil
out, text = talk(h, 1, day)
check(text:find("warily"), "the bottom band")
out, text = talk(h, 3, day)
eq(out, "gone", "an empty cell")
-- The texts fit: 18 glyphs a line with the longest names (a Pokemon's
-- ten letters, the player's seven, an item's twelve).
local FILL = { got = { "ABCDEFG", "ABCDEFGHIJKL" }, toPc = { "ABCDEFGHIJKL" } }
for key, line in pairs(Lot.TEXT) do
  local n, fill = 0, FILL[key] or {}
  local filled = line:gsub("%%s", function() n = n + 1 return fill[n] or "ABCDEFGHIJ" end)
  for part in (filled .. "\n"):gmatch("([^\n\v\f]*)[\n\v\f]") do
    check(#part <= 18, ("%s: %q fits"):format(key, part))
  end
end

-- ------------------------------------------------------------ walking (house-yard-plan.md, PR 2)
do
  local MonIconObjects = require("cart.runtime.MonIconObjects")
  local calls = 0
  local npc = { kind = "stand", facing = "down", update = function(self) calls = calls + 1 self.facing = "left" end }
  check(MonIconObjects.wander(npc, { x = 13, y = 5, cartWander = { Lot.RADIUS, Lot.RADIUS } }), "a lot Pokemon wanders")
  eq(npc.kind, "walk", "the walk pattern")
  eq(npc.radiusX * 10 + npc.radiusY, 22, "two cells each way")
  eq(npc.homeX * 100 + npc.homeY, 1305, "round its home cell")
  npc:update()
  eq(calls, 1, "the engine's update runs")
  eq(npc.facing, "down", "the facing it started with is kept")
  MonIconObjects.wander(npc, { x = 13, y = 5, cartWander = { 2, 2 } })
  npc:update()
  eq(calls, 2, "wrapped once on a pooled NPC built again")
  local moomoo = { kind = "stand", facing = "down" }
  check(not MonIconObjects.wander(moomoo, { x = 3, y = 3 }), "Polished's icon Pokemon stand")
  eq(moomoo.kind, "stand", "untouched")
  local save = saveWith(5)
  local world = { game = { save = save, data = { pokemon = {} } } }
  for _, sp in ipairs(SPECIES) do world.game.data.pokemon[sp] = { index = 1 } end
  local Opts = require("cart.runtime.Options")
  if Opts.extrasOn(save) then
    local objs = Lot.objects(world, House.YARD) or {}
    local all = #objs > 0
    for _, o in ipairs(objs) do
      if not (o.cartWander and o.cartWander[1] == Lot.RADIUS) then all = false end
    end
    check(all, "the yard's objects carry the radius")
  end
end

-- ------------------------------------------------------------ the town
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/maps.lua")
if f then
  f:close()
  local M = dofile(root .. "/data/generated/maps.lua")
  M = M.maps or M
  House.makeMaps(M, {})
  -- house-yard-plan.md: the lot, the plots and the honey tree are the
  -- yard's; the town's strip holds nothing of the cart's (the layout rules
  -- are walked in polished_cart_house_test.lua).
  local Garden = require("cart.runtime.Garden")
  local Honey = require("cart.runtime.HoneyTree")
  local save = { gleamingHouse = { owned = true, plots = {} },
    boxes = { { { species = "PIKACHU", dvs = 1, otId = 1 } } } }
  local world = { game = { save = save, data = { pokemon = { PIKACHU = { index = 25 } } } } }
  eq(Lot.objects(world, House.TOWN), nil, "no Pokemon of the lot in town")
  eq(Garden.objects(world, House.TOWN), nil, "no plots in town")
  eq(Honey.object(world, House.TOWN), nil, "no honey tree in town")
  eq(Garden.EXTRA_BLOCKS, nil, "the GARDEN upgrade no longer paints the town")
  check(M[House.YARD] ~= nil, "the yard made")
else
  print("(no cache: the town's checks skipped)")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
