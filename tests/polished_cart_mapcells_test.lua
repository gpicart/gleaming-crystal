-- The Pokégear map's free cursor (docs/dev/pokegear-free-cursor-plan.md,
-- PR 1) without the ROM: the coverage table (ui/MapCells.lua) on a small
-- made-up map, the cursor's moves and repeat (ui/Pokegear.lua), the bar's
-- "1/3" (ui/MapBar.lua).  With POKEPORT_POLISHED_CACHE, the three real
-- regions too.  The real run is cart/tests/drivers/pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MapCells = require("cart.runtime.ui.MapCells")
local PG = require("cart.runtime.ui.Pokegear")
local MapBar = require("cart.runtime.ui.MapBar")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ a made-up map
-- A 20 x 18 tilemap of sea ($0a); `draw(x, y, tile)` on map squares.
local ROAD, TOWN, SEA, LAND = 0x25, 0x0b, 0x0a, 0x11
local function blank()
  local m = {}
  for i = 1, 360 do m[i] = SEA end
  return m
end
local function draw(m, x, y, tile)
  m[(y + MapCells.ROW0) * MapCells.STRIDE + x + MapCells.COL0 + 1] = tile
end
-- A landmark on square (x, y): its point at the square's centre.
local function mark(key, x, y, index)
  local px, py = MapCells.centre(x, y)
  return { key = key, x = px, y = py, index = index }
end

-- Two towns on row 5, x 2 and x 9, a road between; a branch north from
-- x 4 to a cave at (4, 1); a lone island road at (15, 12) nobody reaches;
-- a place with no drawing at (12, 3).
local m = blank()
draw(m, 2, 5, TOWN)
for x = 3, 8 do draw(m, x, 5, ROAD) end
draw(m, 9, 5, TOWN)
for y = 2, 4 do draw(m, 4, y, 0x15) end
draw(m, 4, 1, 0x0e)
draw(m, 15, 12, ROAD)
draw(m, 12, 3, LAND)
local lms = { mark("WEST", 2, 5, 1), mark("ROAD", 5, 5, 2), mark("EAST", 9, 5, 3), mark("CAVE", 4, 1, 4),
  mark("LONE", 12, 3, 5), mark("TOWER", 9, 5, 6), mark("BELL", 9, 5, 7) }

eq(select(1, MapCells.cellOf(MapCells.centre(0, 0))), 0, "a square's centre is in it (x)")
eq(select(2, MapCells.cellOf(MapCells.centre(17, 13))), 13, "a square's centre is in it (y)")
check(MapCells.cellOf(4, 100) == nil, "off the map's left")
check(MapCells.cellOf(160, 100) == nil, "off the map's right")

local t = MapCells.build(m, lms, nil)
local function at(x, y) return table.concat(t.cells[y][x], ",") end
eq(at(2, 5), "WEST", "a town's square")
eq(at(3, 5), "WEST", "the road next to the west town is the town's")
eq(at(4, 5), "ROAD", "the road's own neighbour is the road's")
eq(at(5, 5), "ROAD", "the road's point")
eq(at(7, 5), "ROAD", "the road takes its squares up to the middle")
eq(at(8, 5), "EAST", "the last square before the east town is the town's")
eq(at(9, 5), "EAST,TOWER,BELL", "a stack, in the table's order")
eq(at(10, 5), "", "the sea is nobody's")
eq(at(4, 1), "CAVE", "the cave")
eq(at(4, 2), "CAVE", "the branch next to the cave is the cave's")
eq(at(4, 4), "ROAD", "the branch next to the road is the road's")
eq(at(15, 12), "", "a drawn square no landmark reaches is empty")
eq(at(12, 3), "LONE", "a landmark with no drawing keeps its square")
eq(t.home.ROAD.x .. "," .. t.home.ROAD.y, "5,5", "a home is the point's square")

-- Overrides: a square moved to another landmark, a stack split, a square
-- emptied, and an unknown key left out.
local o = MapCells.build(m, lms, { { 8, 5, "ROAD" }, { 9, 5, "EAST", "BELL" }, { 9, 4, "TOWER" },
  { 3, 5 }, { 6, 5, "NOBODY" } })
local function oat(x, y) return table.concat(o.cells[y][x], ",") end
eq(oat(8, 5), "ROAD", "an override moves a square")
eq(oat(9, 5), "EAST,BELL", "an override replaces a stack")
eq(oat(9, 4), "TOWER", "a place moved to the square it is drawn on")
eq(o.home.TOWER.x .. "," .. o.home.TOWER.y, "9,4", "its home follows it")
eq(o.home.BELL.x .. "," .. o.home.BELL.y, "9,5", "the rest of the stack keeps its home")
eq(oat(3, 5), "", "an override with no landmark empties a square")
eq(oat(6, 5), "", "an unknown key is left out")

-- The visible filter and the pick.
local hidden = function(k) return k ~= "TOWER" end
eq(table.concat(MapCells.visible(t, 9, 5, hidden), ","), "EAST,BELL", "a hidden place leaves the stack")
eq(#MapCells.visible(t, 9, 5), 3, "no filter: all")
eq(MapCells.pickOf(t, "BELL", hidden), 2, "the pick counts the visible ones")
eq(MapCells.pickOf(t, "BELL"), 3, "and every one without a filter")

-- forRegion: only the range's landmarks.
local entries = {}
for _, l in ipairs(lms) do entries[l.key] = { index = l.index, x = l.x, y = l.y } end
local r = MapCells.forRegion({ maps = { johto = m } }, entries, "johto", 1, 3)
check(r.home.CAVE == nil and r.home.WEST ~= nil, "forRegion keeps the range's landmarks")
eq(table.concat(r.cells[1][4], ","), "ROAD", "the cave out of range: the road's fill takes its drawing")

-- The dump.
local grid, legend = MapCells.dump(m, t, { "WEST", "ROAD", "EAST", "CAVE", "LONE", "TOWER", "BELL" })
check(grid:find("a a b", 1, true) ~= nil, "the dump's grid")
check(legend:find("stack (9,5): EAST, TOWER, BELL", 1, true) ~= nil, "the dump's stacks")
check(grid:find("?", 1, true) ~= nil, "the dump marks a drawn square nobody reaches")

-- ------------------------------------------------------------ the cursor
local function cell(x, y, pick) return { x = x, y = y, pick = pick or 1 } end
local function xy(c) return c.x .. "," .. c.y .. "," .. c.pick end
eq(xy(PG.moveCell(cell(5, 5, 2), 1, 0)), "6,5,1", "right: a square, the pick back to 1")
eq(xy(PG.moveCell(cell(5, 5), 0, -1)), "5,4,1", "up")
eq(xy(PG.moveCell(cell(0, 0), -1, 0)), "0,0,1", "the left edge stops it")
eq(xy(PG.moveCell(cell(0, 0), 0, -1)), "0,0,1", "the top edge stops it")
eq(xy(PG.moveCell(cell(17, 13), 1, 0)), "17,13,1", "the right edge stops it")
eq(xy(PG.moveCell(cell(17, 13), 0, 1)), "17,13,1", "the bottom edge stops it")

-- The repeat: a step on the press, the next after 16 frames, then every 4.
local steps = {}
for f = 0, 30 do
  if PG.repeatStep(f) then steps[#steps + 1] = f end
end
eq(table.concat(steps, ","), "0,16,20,24,28", "the repeat's timing")

-- heldStep: the press steps, holding repeats, letting go stops.
local function run(frames, held)
  local hold, moves = nil, 0
  for f = 1, frames do
    local dx, dy
    dx, dy, hold = PG.heldStep(function(b) return f == 1 and b == "right" end,
      function(b) return held and b == "right" end, hold)
    if dx ~= 0 or dy ~= 0 then moves = moves + 1 end
  end
  return moves
end
eq(run(1, true), 1, "a press: one square")
eq(run(16, true), 1, "held 15 frames more: still one")
eq(run(17, true), 2, "held 16: the second")
eq(run(25, true), 4, "then every 4 frames")
eq(run(30, false), 1, "let go: no repeat")
local dx, dy = PG.heldStep(function(b) return b == "up" end, function() return false end, nil)
eq(dx .. "," .. dy, "0,-1", "up is y - 1")
dx, dy = PG.heldStep(function(b) return b == "left" end, function() return false end, nil)
eq(dx .. "," .. dy, "-1,0", "left is x - 1")

-- ------------------------------------------------------------ the card's state
-- PG.applyCursor over a stand-in Pokegear: the made-up map as a region of
-- its own (no overrides; PG.limits gives it Johto's), the landmarks 1 to 7
-- its range, TOWER (6) hidden as Navel Rock is.
do
  local keys = { "WEST", "ROAD", "EAST", "CAVE", "LONE", "NAVEL_ROCK", "BELL" }
  local lmEntries = {}
  for i, l in ipairs(lms) do lmEntries[keys[i]] = { index = l.index, x = l.x, y = l.y } end
  local marks = { NEW_BARK_TOWN = 1, SILVER_CAVE = 7, PALLET_TOWN = 50, ROUTE_27 = 60, ROUTE_28 = 70,
    SHAMOUTI_ISLAND = 80, NAVEL_ROCK = 6, FARAWAY_ISLAND = 90 }
  local visited = {}
  local state = { visited = function(_, name) return visited[name] == true end }
  local paged
  local Fake = { mapCursorIndex = function() return "engine" end,
    switchCard = function(_, first) paged = first return true end,
    flyRow = function() return "engine row" end, updateFlyMap = function() end }
  local saved = PG.state
  PG.state = state
  PG.applyCursor({ ui = { maps = { made = m } }, marks = marks, state = state, Pokegear = Fake,
    landmarks = { landmarks = lmEntries } })
  local gear = setmetatable({ currentLandmark = "ROAD", save = {} }, { __index = Fake })
  function gear.polishedRegion() return "made" end
  eq(gear:mapCursorIndex(), 2, "the cursor starts on the player's place")
  eq(gear.mapCell.x .. "," .. gear.mapCell.y, "5,5", "on its square")
  local stack = state.cell(gear)
  check(PG.cursorTo(gear, "BELL"), "cursorTo by key")
  eq(gear.mapCell.x .. "," .. gear.mapCell.y .. "," .. gear.mapCell.pick, "9,5,2",
    "the stack's pick, the hidden left out")
  eq(#state.cellKeys(gear, gear.mapCell), 2, "a hidden place is not counted")
  visited.NAVEL_ROCK = true
  eq(#state.cellKeys(gear, gear.mapCell), 3, "once visited it is")
  check(PG.cursorTo(gear, 1), "cursorTo by index")
  eq(gear:mapCursorIndex(), 1, "on WEST")
  -- START wraps the pick; the directions move the square.
  local function input(pressed)
    return { wasPressed = function(_, b) return b == pressed end, isDown = function() return false end }
  end
  PG.cursorTo(gear, "EAST")
  local seen = {}
  for _ = 1, 4 do
    seen[#seen + 1] = gear:mapCursorIndex()
    state.mapButtons(gear, input("start"))
  end
  eq(table.concat(seen, ","), "3,6,7,3", "START cycles the stack and wraps")
  state.mapButtons(gear, input("right"))
  eq(gear.mapCell.x .. "," .. gear.mapCell.pick, "10,1", "right: the next square, the pick back to 1")
  eq(gear:mapCursorIndex(), nil, "the sea: no place")
  state.mapButtons(gear, input("start"))
  eq(gear.mapCell.pick, 1, "START on a square of one place or none does nothing")
  -- A jump written to the engine's field.
  gear.mapCursor = 4
  eq(gear:mapCursorIndex(), 4, "gear.mapCursor moves the cursor once")
  check(gear.mapCursor == nil, "and is used up")
  -- The edge.
  gear.mapCell = { x = 0, y = 3, pick = 1 }
  state.mapButtons(gear, input("left"))
  eq(gear.mapCell.x, 0, "the edge stops it")
  eq(paged, "clock", "a press against the left edge pages to the clock")
  paged = nil
  gear.mapCell = { x = 17, y = 3, pick = 1 }
  state.mapButtons(gear, input("right"))
  eq(paged, "phone", "against the right edge: the phone")
  paged = nil
  gear.polishedHold = { dir = "right", frames = 15 }
  state.mapButtons(gear, { wasPressed = function() return false end, isDown = function(_, b) return b == "right" end })
  check(paged == nil and gear.mapCell.x == 17, "held against the edge: no paging")
  gear.mapCell = { x = 5, y = 0, pick = 1 }
  state.mapButtons(gear, input("up"))
  check(paged == nil and gear.mapCell.y == 0, "the top edge never pages")
  -- The wall's Town Map keeps the engine's cursor.
  gear.townMap = true
  eq(gear:mapCursorIndex(), "engine", "the Town Map: the engine's")
  gear.townMap = nil
  check(stack ~= nil, "a cell")

  -- Fly (PR 2): the same cursor; A flies over a ring only.
  local flown, closed, sfx
  local function flyGear(region, current)
    local g = setmetatable({ currentLandmark = current, save = {}, flyRegion = region, flyIndex = 1,
      fly = { { landmark = "EAST", spawn = "SPAWN_EAST", index = 3 },
        { landmark = "CAVE", spawn = "SPAWN_CAVE", index = 4 } },
      onFly = function(spawn) flown = spawn end, onClose = function() closed = true end,
      game = { world = { playSfxNamed = function(_, name) sfx = name end } } }, { __index = Fake })
    function g.polishedRegion() return "made" end
    return g
  end
  local fly = flyGear("made", "ROAD")
  eq(fly:mapCursorIndex(), 2, "Fly: the cursor starts on the player's place")
  check(fly:flyRow() == nil, "Fly: no ring on the player's road")
  fly:updateFlyMap(input("a"))
  check(flown == nil and sfx == "Sfx_Wrong", "Fly: A off a ring does not fly, the refusal sound")
  PG.cursorTo(fly, "CAVE")
  local row, i = fly:flyRow()
  check(row and row.spawn == "SPAWN_CAVE" and i == 2, "Fly: the cave's ring")
  fly:updateFlyMap(input("down"))
  eq(fly.mapCell.y, 2, "Fly: down moves the cursor")
  check(fly:flyRow() ~= nil, "Fly: the cave's next square flies there too")
  fly:updateFlyMap(input("up"))
  fly:updateFlyMap(input("right"))
  check(fly.mapCell.x == 5 and fly:flyRow() == nil, "Fly: off the ring")
  fly:updateFlyMap(input("left"))
  eq(fly.flyIndex, 2, "Fly: back on the ring, the engine's row follows")
  fly:updateFlyMap(input("a"))
  eq(flown, "SPAWN_CAVE", "Fly: A over a ring flies there")
  paged = nil
  fly.mapCell = { x = 0, y = 3, pick = 1 }
  fly:updateFlyMap(input("left"))
  check(paged == nil, "Fly: the edge never pages")
  fly:updateFlyMap(input("b"))
  check(closed, "Fly: B leaves")
  -- A stacked square on Fly picks its flypoint; START does nothing there
  -- (docs/dev/super-fly-plan.md, PR 0).
  local bell = flyGear("made", "ROAD")
  bell.fly = { { landmark = "BELL", spawn = "SPAWN_BELL", index = 7 } }
  PG.cursorTo(bell, "NAVEL_ROCK")
  eq(bell:mapCursorIndex(), 7, "Fly: a stacked square picks its flypoint")
  local pick = bell.mapCell.pick
  bell:updateFlyMap(input("start"))
  check(bell.mapCell.pick == pick and bell:mapCursorIndex() == 7, "Fly: START does not cycle the stack")
  check(bell:flyRow() ~= nil, "Fly: the stacked square flies")
  -- Super Fly: START swaps in the next region's rows and re-seeds the
  -- cursor (state.flyNext and flyRows come from PG.applyFly; stand-ins
  -- here, the made-up map standing for both regions).
  local sf = flyGear("made", "ROAD")
  local nextCalls = 0
  state.flyNext = function() nextCalls = nextCalls + 1 return "made" end
  state.flyRows = function() return { { landmark = "CAVE", spawn = "SPAWN_CAVE", index = 4 } } end
  PG.cursorTo(sf, "EAST")
  sf:updateFlyMap(input("start"))
  eq(nextCalls, 1, "Super Fly: START asks for the next region")
  eq(#sf.fly == 1 and sf.fly[1].spawn, "SPAWN_CAVE", "Super Fly: its rows")
  eq(sf:mapCursorIndex(), 2, "Super Fly: back in the player's region, on the player's square")
  state.flyNext = function() return nil end
  sf:updateFlyMap(input("start"))
  eq(sf.fly[1].spawn, "SPAWN_CAVE", "Super Fly: no next region, START does nothing")
  state.flyNext, state.flyRows = nil, nil
  -- Another region's Fly screen opens on the place the engine's list did.
  local other = flyGear("made", "ROAD")
  function other.polishedRegion() return "kanto" end
  eq(other:mapCursorIndex(), 3, "Fly elsewhere: on the list's first place")
  PG.state = saved
end

-- ------------------------------------------------------------ the bar
local v = MapBar.view("Lavender Town", {}, nil, false, { index = 1, count = 3 })
eq(v.stack and v.stack.text, "1/3", "the bar's 1/3")
eq(v.stack and v.stack.x, MapBar.LEFT, "at the second line's left")
local events = { { icon = "sun", word = "Sunny" } }
local plain = MapBar.view("Route 30", events, nil, false)
local stacked = MapBar.view("Route 30", events, nil, false, { index = 2, count = 2 })
check(plain.stack == nil, "one place: no count")
check(stacked.events[1].iconX > plain.events[1].iconX, "the events start after the count")
check(MapBar.view("Route 30", events, nil, false, { index = 1, count = 1 }).stack == nil, "1/1 is not shown")
local empty = MapBar.view("", {}, nil, false)
eq(empty.name, "", "an empty square: an empty bar")
check(#empty.events == 0 and #empty.counts == 0 and not empty.star and not empty.fly, "nothing else on it")

-- ------------------------------------------------------------ the real regions
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokegear_ui.lua")
if f then
  f:close()
  local ui = dofile(root .. "/data/generated/pokegear_ui.lua")
  local lm = dofile(root .. "/data/generated/landmarks.lua").landmarks
  local function index(key) return lm[key].index end
  local ranges = {
    johto = { index("NEW_BARK_TOWN"), index("SILVER_CAVE") },
    kanto = { index("PALLET_TOWN"), index("ROUTE_28") },
    orange = { index("SHAMOUTI_ISLAND"), index("FARAWAY_ISLAND") },
  }
  for region, range in pairs(ranges) do
    local rt = MapCells.forRegion(ui, lm, region, range[1], range[2])
    local reached, foreign, stacks = {}, 0, 0
    for y = 0, MapCells.H - 1 do
      for x = 0, MapCells.W - 1 do
        local keys = rt.cells[y][x]
        if #keys > 1 then stacks = stacks + 1 end
        for _, k in ipairs(keys) do
          local i = lm[k].index
          if i < range[1] or i > range[2] then foreign = foreign + 1 end
          reached[k] = true
        end
      end
    end
    local missing = {}
    for key, e in pairs(lm) do
      if e.index >= range[1] and e.index <= range[2] then
        local h = rt.home[key]
        if not (reached[key] and h) then missing[#missing + 1] = key end
        -- Its home names it, so the "Today" panel and the AGENDA land on it.
        local named = false
        for _, k in ipairs(h and rt.cells[h.y][h.x] or {}) do named = named or k == key end
        check(named, region .. ": " .. key .. "'s home names it")
      end
    end
    eq(#missing, 0, region .. ": every landmark is on a square (" .. table.concat(missing, ",") .. ")")
    eq(foreign, 0, region .. ": no square names another region's place")
    -- Every override names a square of the map and its own region's places.
    for _, ov in ipairs(MapCells.OVERRIDES[region]) do
      check(ov[1] >= 0 and ov[1] < MapCells.W and ov[2] >= 0 and ov[2] < MapCells.H,
        region .. ": override on the map")
      for i = 3, #ov do
        local e = lm[ov[i]]
        check(e and e.index >= range[1] and e.index <= range[2], region .. ": override's " .. tostring(ov[i]))
      end
    end
    print(("  %s: %d stacked squares"):format(region, stacks))
  end
else
  print("  (no POKEPORT_POLISHED_CACHE: the real regions skipped)")
end

print(("polished cart mapcells: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
