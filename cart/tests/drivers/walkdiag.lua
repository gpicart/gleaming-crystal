-- Phase 33, PR 1: why a walk the route finder cannot make stops where it
-- does.  Not a test: it prints, for each place named, the map as the walk
-- sees it (docs/dev/phase33.md, "The four walks").
--
--   WALKDIAG="ROUTE_30:7,48;OLIVINE_LIGHTHOUSE_4F:9,3" \
--   WALKDIAG_FROM=violet-start \
--     POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/walkdiag.lua
--
-- WALKDIAG_FROM is a story save (lib.lua's checkpoints) to load first, so the
-- objects and events stand as they do at that point of the game; without
-- it the driver's own new game is used.  For each "MAP:x,y" the player is
-- put on that cell ("MAP" alone: on its first warp; "HERE": where the save
-- left them; "GOTO>MAP" or "REACH>MAP": route.lua's walk there, its
-- stand-ins logged) and the map is written to <SHOT_DIR>/walkdiag-MAP.txt:
--
--   @ the player      o a cell the walk reaches (walking.lua's W.reach)
--   . walkable, not reached          # not walkable
--   N an object (it blocks the walk)  w a warp tile
--   ~ water    v ^ < > a ledge (the way it hops)    T a cut tree    W a waterfall
--
-- followed by the objects (cell, sprite, whether a trainer) and the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "walkdiag")
local Permissions = require("src.world.gen2.Permissions")

local function dump(game, label)
  local world = game.world
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local reached = W.reach(world)
  local warps = {}
  for _, wp in ipairs(map.def.warps or {}) do warps[wp.x .. "," .. wp.y] = wp end
  local p = world.player
  local lines = { ("%s (group %s, map %s)  %dx%d cells, player at (%d,%d)  [%s]"):format(map.id,
    tostring(map.def.group), tostring(map.def.map), w, h, p.cellX, p.cellY, label) }
  local header = { "    " }
  for x = 0, w - 1 do header[#header + 1] = tostring(x % 10) end
  lines[#lines + 1] = table.concat(header)
  local count = 0
  for y = 0, h - 1 do
    local row = { ("%3d "):format(y) }
    for x = 0, w - 1 do
      local key = x .. "," .. y
      local coll = map:cellCollision(x, y)
      local c
      if x == p.cellX and y == p.cellY then c = "@"
      elseif world:npcAt(x, y) then c = "N"
      elseif warps[key] and Permissions.isWarpCollision(coll) then c = "w"
      elseif reached[key] then c = "o"; count = count + 1
      elseif Permissions.isCutTree(coll) then c = "T"
      elseif Permissions.isWaterfall(coll) then c = "W"
      elseif Permissions.isWater(coll) then c = "~"
      elseif Permissions.ledgeFacings(coll) then
        local f = Permissions.ledgeFacings(coll)
        c = f.down and "v" or f.up and "^" or f.left and "<" or f.right and ">" or "L"
      elseif map:isWalkableCell(x, y) then c = "."
      else c = "#" end
      row[#row + 1] = c
    end
    lines[#lines + 1] = table.concat(row)
  end
  lines[#lines + 1] = ("reached: %d cells"):format(count)
  lines[#lines + 1] = "objects:"
  for i, obj in ipairs(map.def.objects or {}) do
    local flag = obj.eventFlag
    local shown = world.events:objectVisible(flag)
    local tail = ""
    for k, v in pairs(obj) do
      if type(v) ~= "table" and k ~= "x" and k ~= "y" and k ~= "eventFlag" and k ~= "sprite" then
        tail = tail .. " " .. tostring(k) .. "=" .. tostring(v)
      end
    end
    lines[#lines + 1] = ("  %d (%d,%d) %s flag=%s %s%s"):format(i, obj.x or -1, obj.y or -1,
      tostring(obj.sprite), tostring(flag), shown and "shown" or "hidden", tail)
  end
  lines[#lines + 1] = "warps:"
  for _, wp in ipairs(map.def.warps or {}) do
    lines[#lines + 1] = ("  (%d,%d) -> %s%s"):format(wp.x, wp.y, tostring(wp.map or wp.destMap),
      reached[wp.x .. "," .. wp.y] and " (reached)" or "")
  end
  local path = L.out .. "/walkdiag-" .. map.id .. ".txt"
  local f = io.open(path, "w")
  if f then f:write(table.concat(lines, "\n"), "\n"); f:close() end
  L.say("%s: %d cells reached from (%d,%d), map in %s", map.id, count, p.cellX, p.cellY, path)
end

return function(game)
  L.open("walkdiag")
  L.game = game
  L.U.wait(30)
  local from = os.getenv("WALKDIAG_FROM")
  if from and from ~= "" then
    L.check(L.loadCheckpoint(game, from, W.settle), "the save %s in %s", from, L.checkpoints)
  end
  for spec in (os.getenv("WALKDIAG") or ""):gmatch("[^;]+") do
    local verb, target = spec:match("^(%u+)>([%w_]+)$")
    if verb then
      -- The walk itself (DRIVER_CHAIN=1 for the chain's sea and detours):
      -- GOTO>MAP is route.lua's P.goTo, REACH>MAP its P.reach (the journey).
      local before = #P.standIns
      if verb == "GOTO" then P.goTo(game, target) else P.reach(game, target) end
      for i = before + 1, #P.standIns do L.say("stand-in on the way: %s", P.standIns[i]) end
      L.say("%s %s: %s new stand-ins", verb, target, #P.standIns - before)
    elseif spec ~= "HERE" then
      local map, x, y = spec:match("^([%w_]+):(%d+),(%d+)$")
      if not map then
        -- A map alone: on its first warp's cell, as if just come in by it.
        map = spec:match("^([%w_]+)$")
        local def = map and game.data.gen2Maps[map]
        local w = def and (def.warps or {})[1]
        x, y = w and w.x, w and w.y
      end
      L.check(map ~= nil and x ~= nil, "a place as MAP:x,y, MAP or HERE (%s)", spec)
      game.world:warpToMapId(map, tonumber(x), tonumber(y), "down")
      L.U.wait(30)
      W.settle(game.world)
    end
    dump(game, spec)
  end
  L.pass("walkdiag")
end
