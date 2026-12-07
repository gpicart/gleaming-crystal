-- The 3D suspects' pictures (docs/dev/auto-audits-plan.md, PR 3).
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelaudit.lua
--   SUSPECTS_TSV=<dir>/voxel-suspects.tsv SUSPECTS_FROM=1 SUSPECTS_COUNT=20 \
--     POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelsuspects.lua
--
-- Reads voxelaudit.lua's voxel-suspects.tsv, keeps the cases with one of
-- SUSPECTS_REASONS (default "walkable room": the walkable floors drawn as a
-- block and the furniture in rooms) that tools/voxel_suspects_allow.txt does
-- not mark as fine, and takes a slice of them (SUSPECTS_FROM, 1-based in that
-- filtered order, and SUSPECTS_COUNT).  A driver that warps through many maps
-- runs out of memory, so the wrapper runs one slice per process.
--
-- For each case: a warp to its map with the player a few cells below the
-- case's middle tile, then a 2D and a 3D shot, case-<n>-2d.png and
-- case-<n>-3d.png, <n> being the case's number in the tsv.  tools/
-- voxel_sheets.py lays them out in contact sheets with the case's key.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- Playtest (2026-12-02): Rock Tunnel's cases were judged from black
-- pictures (the cave is dark until Flash) and passed.  Every shot is lit
-- as after Flash (World:runFlash's flag; a map that is not dark ignores it).
local function light(world)
  world.flashUsed = true
  if world:applyPalettes() then world:refreshMapImages() end
end

-- The full-game 2D vs 3D audit (2026-12-01): a shot taken while the mod
-- still builds the map's chunks shows them flat.
local function waitMesh(game)
  local Voxel = cartModule(game, "compat.Voxel")
  local lib = Voxel.state.exports and Voxel.state.exports.lib
  local ok, CM = pcall(function() return lib.require("ChunkMesher") end)
  for _ = 1, 600 do
    if not (ok and CM.pending) or CM.pending() == 0 then break end
    L.U.wait(5)
  end
  L.U.wait(30)
end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- Maps whose arrival opens a screen of their own (a battle, the Hall of
-- Fame, the Battle Factory's pick): every shot after it would be that screen.
local SKIP = { BATTLE_TOWER_BATTLE_ROOM = true, HALL_OF_FAME = true, BATTLE_FACTORY_HALLWAY = true,
  SHAMOUTI_HOTEL_RESTAURANT = true }

local function readCases(path, reasons)
  local f = assert(io.open(path, "r"), "no suspects tsv at " .. tostring(path))
  local header = f:read("*l")
  local names = {}
  for name in header:gmatch("[^\t]+") do names[#names + 1] = name end
  local cases = {}
  for line in f:lines() do
    local row, i = {}, 0
    for value in (line .. "\t"):gmatch("([^\t]*)\t") do
      i = i + 1
      row[names[i] or i] = value
    end
    local keep = row.allowed ~= "yes"
    if keep then
      keep = false
      for reason in reasons:gmatch("%S+") do
        if (row.reasons or ""):find(reason .. "=", 1, true) then keep = true end
      end
    end
    if keep then cases[#cases + 1] = row end
  end
  f:close()
  return cases
end

return function(game)
  L.open("voxelsuspects")
  L.game = game
  L.U.wait(30)
  local world = game.world
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then return L.pass("no voxel mod (%s): no pictures", tostring(Voxel.state.reason)) end
  local Pipelines = require("src.render.Pipelines")
  local cases = readCases(os.getenv("SUSPECTS_TSV") or (L.out .. "/voxel-suspects.tsv"),
    os.getenv("SUSPECTS_REASONS") or "walkable room")
  local from = tonumber(os.getenv("SUSPECTS_FROM") or "1")
  local count = tonumber(os.getenv("SUSPECTS_COUNT") or "20")
  L.say("%d cases to picture; this slice %d..%d", #cases, from, math.min(#cases, from + count - 1))
  -- Scenes that would start a script on arrival.
  world.mapScenes = world.mapScenes or {}
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  local home = game.stack:top()
  local index = io.open(L.out .. "/voxel-suspects-shots.tsv", from == 1 and "w" or "a")
  local taken = 0
  for i = from, math.min(#cases, from + count - 1) do
    local row = cases[i]
    local tx, ty = (row.tile or "0,0"):match("(%d+),(%d+)")
    local def = game.data.gen2Maps[row.map]
    if SKIP[row.map] then
      L.say("case %s: %s is skipped (its arrival opens a screen)", row.case, row.map)
    elseif def and tx then
      local W, H = (def.width or 0) * 2, (def.height or 0) * 2
      local cx = math.max(0, math.min(W - 1, math.floor(tonumber(tx) / 2)))
      local cy = math.max(0, math.min(H - 1, math.floor(tonumber(ty) / 2) + 3))
      world:warpToMapId(row.map, cx, cy, "up")
      settle(game)
      light(world)
      L.U.wait(10)
      if game.stack:top() ~= home then
        L.say("case %s: %s opened a screen; the slice stops here (rerun from %d)", row.case, row.map, i + 1)
        break
      elseif world.map and world.map.id == row.map then
        local base = ("%s/case-%s"):format(L.out, row.case)
        Pipelines.setLevel("voxel", 0); L.U.wait(10)
        L.U.shot(game, base .. "-2d.png")
        Pipelines.setLevel("voxel", 1); L.U.wait(60)
        waitMesh(game)
        L.U.shot(game, base .. "-3d.png")
        Pipelines.setLevel("voxel", 0)
        taken = taken + 1
        if index then
          index:write(("%s\t%s\t%s\t%s\t%s\n"):format(row.case, row.key, row.map, row.tile, row.reasons))
        end
      else
        L.say("case %s: the warp to %s ended in %s", row.case, row.map, tostring(world.map and world.map.id))
      end
    end
  end
  if index then index:close() end
  L.pass("%d cases pictured", taken)
end
