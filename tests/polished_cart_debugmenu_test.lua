-- The debug menu, PR 1 (docs/dev/debug-menu-plan.md; cart/debug/).
--
-- 1. The gate (decision 2): no file under cart/runtime/ names the debug
--    modules, cart/main.lua names them in one row, and cart/build.sh puts
--    debug/ in a --dev build only.
-- 2. The save (decision 3): the slot's copy is written once and never
--    overwritten; the mark is set; the file card shows DEBUG.
-- 3. The warp (decision 5): names, regions, every map in one row, the
--    landing (the fly spot, beside the first warp and off NPCs, the middle).
-- 4. The list screen: the cursor, the page jump, the bar and the rows.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local function lines(cmd)
  local p = io.popen(cmd)
  local out = {}
  for l in p:lines() do out[#out + 1] = l end
  p:close()
  return out
end

-- ------------------------------------------------------------ 1. the gate

-- A file names the debug modules: a require of debug.<Module>, or the
-- debug/ folder.  The Lua library's debug.getinfo / debug.traceback are
-- lower case and do not count.
local function namesDebug(src)
  return src:find("debug%.%u") ~= nil or src:find("[\"'/%.]debug/") ~= nil
end

check(namesDebug('require(base .. "debug.Debug")'), "the scan sees a require of debug.Debug")
check(not namesDebug('local info = debug.getinfo(1, "S")'), "the scan lets debug.getinfo be")
local named = {}
for _, path in ipairs(lines("find cart/runtime -name '*.lua' | sort")) do
  local src = read(path) or ""
  if namesDebug(src) then named[#named + 1] = path end
end
check(#named == 0, "no file under cart/runtime names the debug modules: " .. table.concat(named, ", "))
do
  local main = read("cart/main.lua") or ""
  local n = 0
  for _ in main:gmatch("%.debug%.Debug") do n = n + 1 end
  eq(n, 1, "cart/main.lua names the debug menu once")
  check(main:find('row%("debug"'), "the row is called debug")
end

-- The build: debug/ only with --dev.
if read(".upstream/src/link/Json.lua") and os.execute("command -v luajit >/dev/null 2>&1") then
  local tmp = os.tmpname()
  os.remove(tmp)
  os.execute("mkdir -p " .. tmp .. "/rel " .. tmp .. "/dev")
  os.execute("ENGINE=.upstream cart/build.sh " .. tmp .. "/rel >/dev/null 2>&1")
  os.execute("ENGINE=.upstream cart/build.sh --dev " .. tmp .. "/dev >/dev/null 2>&1")
  check(read(tmp .. "/rel/gleaming_crystal/main.lua") ~= nil, "the release build is there")
  check(read(tmp .. "/rel/gleaming_crystal/debug/Debug.lua") == nil, "the release build has no debug/")
  eq(#lines("find " .. tmp .. "/rel -path '*debug*'"), 0, "nothing named debug in the release tree")
  check(read(tmp .. "/dev/gleaming_crystal/debug/Debug.lua") ~= nil, "the dev build has debug/Debug.lua")
  check(read(tmp .. "/dev/gleaming_crystal/debug/Warp.lua") ~= nil, "the dev build has debug/Warp.lua")
  os.execute("rm -rf " .. tmp)
else
  print("skip: the build check needs .upstream and luajit")
end
do
  local rel = read("tools/release.sh") or ""
  check(rel:find('build.sh" "$WORK/mods"', 1, true), "the release zip is built without --dev")
  check(rel:find("the release tree holds debug/", 1, true), "the release refuses a tree with debug/")
  check(rel:find("-dev.zip", 1, true), "--dev writes the -dev zip")
  local up = read("tools/upstream.sh") or ""
  check(up:find("build.sh\" --dev", 1, true), "the drivers' build is a dev build")
end

-- ------------------------------------------------------------ 2. the save

local Debug = require("cart.debug.Debug")

local function fakeFs(files)
  local fs = { files = files, writes = 0 }
  function fs.getInfo(p) return files[p] and { type = "file" } or nil end
  function fs.read(p) return files[p] end
  function fs.write(p, body) files[p] = body fs.writes = fs.writes + 1 return true end
  return fs
end

do
  local fs = fakeFs({ ["saves/cart_gleaming_crystal/slot1.lua"] = "before" })
  local path = "saves/cart_gleaming_crystal/slot1.lua"
  eq(Debug.copyOnce(fs, path), "copied", "the first action copies the slot")
  eq(fs.files[path .. ".pre-debug"], "before", "the copy holds the file as it was")
  fs.files[path] = "after"
  eq(Debug.copyOnce(fs, path), "kept", "a later action keeps the copy")
  eq(fs.files[path .. ".pre-debug"], "before", "the copy is never overwritten")
  eq(fs.writes, 1, "one write in all")
  eq(Debug.copyOnce(fakeFs({}), "saves/x/slot2.lua"), "none", "no file (never saved): no copy")

  local save = {}
  local fs2 = fakeFs({ ["slot3.lua"] = "s3" })
  eq(Debug.protect(save, fs2, "slot3.lua"), "copied", "protect copies")
  eq(save.gleamingDebug, true, "and marks the save")
  eq(Debug.protect(save, fs2, "slot3.lua"), "marked", "a marked save is not copied again")
  eq(fs2.writes, 1, "one copy for a save")
end

do
  local FileCard = require("cart.runtime.ui.FileCard")
  local summary = { name = "KRIS", badges = 3, caught = 20, hours = 1, minutes = 2 }
  local plain = FileCard.view({ party = {} }, summary)
  local marked = FileCard.view({ party = {}, gleamingDebug = true }, summary)
  eq(plain.debug, false, "an unmarked save's card")
  eq(marked.debug, true, "a marked save's card")
  local function hasDebug(list)
    for _, d in ipairs(list) do if d.small == "DEBUG" then return true end end
    return false
  end
  check(not hasDebug(FileCard.layout(plain, {})), "no DEBUG on an unmarked save")
  check(hasDebug(FileCard.layout(marked, {})), "DEBUG on a marked save")
  check(hasDebug(FileCard.layout(marked, { lit = true, saved = true })), "DEBUG beside A Play and Saved")
end

-- ------------------------------------------------------------ 3. the warp

local Warp = require("cart.debug.Warp")

eq(Warp.mapName("GOLDENROD_DEPT_STORE_B1F"), "Goldenrod Dept Store B1F", "a map's name")
eq(Warp.mapName("ROUTE_32_POKECENTER_1F"), "Route 32 Pokecenter 1F", "a route's name")

do
  local order = { "SPECIAL_MAP", "NEW_BARK_TOWN", "ROUTE_29", "PALLET_TOWN", "ROUTE_1", "SHAMOUTI_ISLAND" }
  local landmarks = {
    order = order,
    landmarks = { NEW_BARK_TOWN = { name = "New Bark\nTown" }, PALLET_TOWN = { name = "Pallet Town" } },
  }
  eq(Warp.regionOf(1, order), "johto", "New Bark is Johto")
  eq(Warp.regionOf(3, order), "kanto", "Pallet is Kanto")
  eq(Warp.regionOf(5, order), "islands", "Shamouti is the islands")
  eq(Warp.regionOf(0, order), "other", "SPECIAL_MAP is other")
  local maps = {
    NEW_BARK_TOWN = { landmark = 1, environment = "TOWN" },
    ELMS_LAB = { landmark = 1, environment = "INDOOR" },
    PLAYERS_HOUSE_1F = { landmark = 1, environment = "INDOOR" },
    ROUTE_29 = { landmark = 2, environment = "ROUTE" },
    ROUTE_1 = { landmark = 4, environment = "ROUTE" },
    PALLET_TOWN = { landmark = 3, environment = "TOWN" },
    SHAMOUTI_ISLAND = { landmark = 5, environment = "TOWN" },
    BATTLE_TOWER_HALLWAY = { landmark = 0, environment = "INDOOR" },
  }
  local g = Warp.groups(maps, landmarks)
  eq(Warp.count(g), 8, "every map in one row")
  local seen = {}
  for _, region in ipairs(Warp.REGIONS) do
    for _, entry in ipairs(g[region]) do
      for _, id in ipairs(entry.maps) do
        check(not seen[id], "once: " .. id)
        seen[id] = true
      end
    end
  end
  eq(#g.johto, 2, "Johto's landmarks")
  eq(g.johto[1].name, "New Bark Town", "the sign's name, on one line")
  eq(g.johto[1].maps[1], "NEW_BARK_TOWN", "the town before its houses")
  eq(#g.johto[1].maps, 3, "New Bark's three maps")
  eq(g.johto[2].name, "Route 29", "the Town Map's order")
  eq(g.kanto[1].name, "Pallet Town", "Kanto in order (Pallet)")
  eq(g.kanto[2].name, "Route 1", "Kanto in order (Route 1)")
  eq(#g.islands, 1, "the islands")
  eq(#g.other, 1, "a map with no landmark")
  eq(g.other[1].name, "Battle Tower Hallway", "is its own row")
end

do
  -- A 10x8-cell map: '.' walkable, '#' wall, 'W' a warp tile (walkable).
  local grid = {
    "##########",
    "#........#",
    "#........#",
    "#........#",
    "#........#",
    "#...#....#",
    "#...W....#",
    "##########",
  }
  local map = {}
  function map.inBounds(_, x, y) return x >= 0 and y >= 0 and x < 10 and y < 8 end
  local function at(x, y) return grid[y + 1]:sub(x + 1, x + 1) end
  function map:isWalkableCell(x, y) return self:inBounds(x, y) and at(x, y) ~= "#" end
  function map:isWarpTileCell(x, y) return self:inBounds(x, y) and at(x, y) == "W" end
  local def = { width = 5, height = 4, warps = { { x = 4, y = 6 } }, objects = {} }
  local x, y, how = Warp.landing(map, def, nil)
  eq(how, "warp", "beside the warp")
  check(map:isWalkableCell(x, y) and not map:isWarpTileCell(x, y), "on a walkable cell, not the warp tile")
  eq(math.abs(x - 4) + math.abs(y - 6), 1, "next to the warp")
  def.objects = { { x = x, y = y } }
  local x2, y2 = Warp.landing(map, def, nil)
  check(not (x2 == x and y2 == y), "not where an NPC stands")
  check(map:isWalkableCell(x2, y2), "still walkable")
  x, y, how = Warp.landing(map, def, { x = 2, y = 2 })
  eq(how, "spawn", "the fly spot first")
  eq(x * 100 + y, 202, "at the fly spot")
  x, y, how = Warp.landing(map, { width = 5, height = 4, warps = {}, objects = {} }, nil)
  eq(how, "middle", "no warp: the middle")
  check(map:isWalkableCell(x, y), "a walkable middle")
  check(Warp.landing({ inBounds = function() return true end, isWalkableCell = function() return false end,
    isWarpTileCell = function() return false end }, { width = 2, height = 2, warps = {} }, nil) == nil,
    "no walkable cell: no landing")
  -- The ring covers each distance once.
  local cells = {}
  for _, c in ipairs(Warp.ring(0, 0, 3)) do
    local k = c[1] .. "," .. c[2]
    check(not cells[k], "a ring cell once: " .. k)
    cells[k] = true
    eq(math.abs(c[1]) + math.abs(c[2]), 3, "a ring cell at distance 3")
  end
  eq(#Warp.ring(0, 0, 3), 12, "twelve cells at distance 3")
  eq(Warp.ring(5, 5, 1)[1][2], 6, "down first")
end

-- ------------------------------------------------------------ 4. the list

local DebugList = require("cart.debug.DebugList")

do
  local i, s = DebugList.move(1, 0, 20, 9, "up")
  eq(i * 100 + s, 100, "up at the top stays")
  i, s = DebugList.move(9, 0, 20, 9, "down")
  eq(i * 100 + s, 1001, "down past the view scrolls")
  i, s = DebugList.move(1, 0, 20, 9, "right")
  eq(i * 100 + s, 1009, "right is a page")
  i = DebugList.move(20, 11, 20, 9, "left")
  eq(i, 11, "left is a page up")
  local y0, n = DebugList.area(false)
  eq(n, 9, "nine rows without tabs")
  eq(y0, 21, "under the bar")
  local _, n2 = DebugList.area(true)
  eq(n2, 8, "eight with the tabs")
  local list = DebugList.layout({ title = "Warp", tabs = { "Johto", "Kanto" }, tab = 1, index = 2, scroll = 0,
    rows = { { label = "New Bark Town" }, { label = "Goldenrod City", value = "22 maps" } }, hint = "A Go" })
  local texts = {}
  for _, d in ipairs(list) do if d.small then texts[d.small] = true end end
  check(texts.DEBUG and texts["DEV BUILD"] and texts.Warp, "the bar: DEBUG, the page, DEV BUILD")
  check(texts.Johto and texts.Kanto, "the tabs")
  check(texts["Goldenrod City"] and texts["22 maps"], "a row and its value")
  check(texts["A Go"], "the hint")
end

do
  -- The screen: A runs the row, B closes, Select (or L/R) changes the tab.
  local pressedKey
  local ran, closed, tabbed = 0, 0, nil
  local list = DebugList.new(nil, {
    tabs = { "A", "B", "C" },
    rows = function(l) return { { label = "x" .. l.tab, action = function() ran = ran + 1 end } } end,
    onTab = function(t) tabbed = t end,
    onClose = function() closed = closed + 1 end,
  })
  local function press(k) pressedKey = k list:step(function(q) return q == pressedKey end) end
  press("a")
  eq(ran, 1, "A runs the row")
  press("l")
  eq(tabbed, 3, "L from the first tab wraps to the last")
  eq(list.rows[1].label, "x3", "the rows follow the tab")
  press("r")
  eq(tabbed, 1, "R wraps back")
  press("select")
  eq(tabbed, 2, "Select steps to the next tab")
  press("select") press("select")
  eq(tabbed, 1, "Select wraps from the last tab to the first")
  press("left")
  eq(tabbed, 1, "Left pages the list, the tab stays")
  press("b")
  eq(closed, 1, "B closes")
end

do
  -- The root's rows: warp, heal, then the three switches, off.
  Debug.switches.noWild, Debug.switches.walls, Debug.switches.blind = false, false, false
  local game = { save = { party = { {}, {} } }, data = {}, world = nil }
  local rows = Debug.rootRows(game)
  eq(rows[1].label, "Warp to map", "the warp first")
  eq(rows[2].label, "Heal party", "then the heal")
  eq(rows[2].value, "2 Pok\xc3\xa9mon", "the party's size")
  eq(rows[3].label, "No wild encounters", "the switches last")
  eq(rows[3].value, "Off", "off at boot")
  rows[4].action()
  eq(Debug.switches.walls, true, "a switch turns on")
  eq(Debug.rootRows(game)[4].value, "On", "and says so")
  Debug.switches.walls = false
  -- The collision link: only the player, only inside the map.
  local player = {}
  Debug.world = function() return { player = player } end
  local map = { inBounds = function(_, x, y) return x >= 0 and y >= 0 and x < 4 and y < 4 end }
  local function nextFn(allowed) return allowed end
  eq(Debug.collision(nextFn, false, { mover = player, map = map, toX = 1, toY = 1 }), false, "walls off: a wall")
  Debug.switches.walls = true
  eq(Debug.collision(nextFn, false, { mover = player, map = map, toX = 1, toY = 1 }), true, "walls on: through")
  eq(Debug.collision(nextFn, false, { mover = {}, map = map, toX = 1, toY = 1 }), false, "an NPC still bumps")
  eq(Debug.collision(nextFn, false, { mover = player, map = map, toX = 4, toY = 1, reason = "bounds" }), false,
    "the edge still asks the connection")
  Debug.switches.walls = false
  local row = Debug.startRow()
  eq(row.label, "Debug", "the START row")
  eq(#row.icon.rows, 16, "its icon is 16 rows")
  for _, r in ipairs(row.icon.rows) do eq(#r, 16, "an icon row is 16 wide") end
end

do
  -- The forced-movement link: walls on, nothing underfoot moves the player.
  -- Stand-ins for the three engine modules, whose stepBody reads the tile
  -- the way World:stepBody does (whirlpool, then the current, then the ice
  -- latch) and whose pollInput reads the downhill roll.
  local saved = {}
  for _, k in ipairs({ "src.world.gen2.Permissions", "src.world.gen2.World", "src.world.gen2.Bike" }) do
    saved[k] = package.loaded[k]
  end
  local P = {
    currentDirection = function(coll) if coll == 0x31 then return "left" end return nil end,
    isWhirlpool = function(coll) return coll == 0x24 end,
  }
  local B = { forcedDirection = function(dir, downhill) return dir or (downhill and "down") or nil end }
  local W = {}
  function W.stepBody(self)
    if P.isWhirlpool(self.coll) then return "whirlpool" end
    local cur = P.currentDirection(self.coll)
    if cur then return cur end
    if self.turningDirection and self.coll == 0x23 then return self.turningDirection end
    return self.held
  end
  package.loaded["src.world.gen2.Permissions"] = P
  package.loaded["src.world.gen2.World"] = W
  package.loaded["src.world.gen2.Bike"] = B
  Debug.applyForced()
  local w = { coll = 0x31, held = "up" }
  Debug.switches.walls = false
  eq(W.stepBody(w), "left", "walls off: the current pushes")
  w.coll = 0x24
  eq(W.stepBody(w), "whirlpool", "walls off: the whirlpool spins")
  w.coll, w.turningDirection = 0x23, "right"
  eq(W.stepBody(w), "right", "walls off: the ice slides")
  eq(B.forcedDirection(nil, true), "down", "walls off: the Cycling Road rolls")
  Debug.switches.walls = true
  w.coll = 0x31
  eq(W.stepBody(w), "up", "walls on: the d-pad wins over the current")
  w.coll = 0x24
  eq(W.stepBody(w), "up", "walls on: no whirlpool")
  w.coll, w.turningDirection, w.cartSpinning = 0x23, "right", "down"
  eq(W.stepBody(w), "up", "walls on: no ice slide")
  eq(w.turningDirection, nil, "the ice latch is cleared")
  eq(w.cartSpinning, nil, "the spin slide is cleared")
  w.held = nil
  eq(W.stepBody(w), nil, "walls on: standing on ice, nothing moves")
  eq(B.forcedDirection(nil, true), nil, "walls on: no downhill roll")
  eq(B.forcedDirection("left", true), "left", "walls on: a held direction still goes")
  eq(P.currentDirection(0x31), "left", "outside the step the current still reads (3D, HMs)")
  eq(P.isWhirlpool(0x24), true, "outside the step the whirlpool still reads")
  eq(Debug.stepping, nil, "the step's world is let go")
  Debug.switches.walls = false
  for k, v in pairs(saved) do package.loaded[k] = v end
end

print(("polished cart debug menu: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
