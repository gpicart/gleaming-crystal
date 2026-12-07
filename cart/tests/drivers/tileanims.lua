-- Polished's tile animations (docs/dev/tile-anims-plan.md): PR 1's
-- waterfalls and side-to-side water, and PR 2's copied tiles (water,
-- flowers, whirlpools, lava, fountain, LCD, pillars...).
--
--   tools/voxel_mod.sh                      # optional: the 3D half
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/tileanims.lua
--   TILE_ANIM_PART=copies ...   # only PR 2's half (waterfalls: TILE_ANIM_PART=falls)
--   TILE_ANIM_PART=gates ...    # only PR 3's: Ilex's trees, the spinner, the border
--
-- The converted tilesets carry an `anim` with Polished's buffer scrolls; on
-- each map of TILE_ANIM_MAPS (default: the first map of each tileset that
-- draws a waterfall) the player stands south of a waterfall, the engine's
-- tile clock runs, the map has animated cells, and two
-- shots 24 frames apart are taken in 2D (<map>-2d-a/b.png).  With Gmarc's
-- mod: its WaterAnimation reads the same rows, and the same two shots in 3D
-- (<map>-3d-a/b.png).  The shots differ only by the animation when nobody
-- walks in view, so their checksums are printed for comparison.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local WATERFALL = 0x33
local gates

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- The southmost waterfall cell with a walkable or water cell two below it.
local function belowWaterfall(map)
  local best
  for cy = 0, map.heightCells - 1 do
    for cx = 0, map.widthCells - 1 do
      if map:cellCollision(cx, cy) == WATERFALL and map:cellCollision(cx, cy + 1) ~= WATERFALL then
        best = { cx, cy }
      end
    end
  end
  return best
end

local function checksum(path)
  local f = io.open(path, "rb")
  if not f then return "missing" end
  local data = f:read("*a")
  f:close()
  local h = 0
  for i = 1, #data, 7 do h = (h * 31 + data:byte(i)) % 2147483647 end
  return ("%d bytes, %08x"):format(#data, h)
end

-- The first map (by name) whose tileset has a cart layer behind `gate`, and
-- the block that draws it.
local function gatedMap(world, gate, first)
  local ids = {}
  for id in pairs(world.maps or {}) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b)
    if (a == first) ~= (b == first) then return a == first end
    return a < b
  end)
  for _, id in ipairs(ids) do
    local def = world.maps[id]
    local ts = type(def) == "table" and def.tileset and world.tilesets[def.tileset]
    local wanted = {}
    for _, layer in ipairs(ts and ts.cartAnim or {}) do
      if layer.gate == gate then wanted[layer.tile] = layer end
    end
    if next(wanted) then
      for i, block in ipairs(def.blocks or {}) do
        for _, tile in ipairs(ts.blocks and ts.blocks[(block or 0) + 1] or {}) do
          if wanted[tile] then return id, i - 1, wanted[tile], def, ts end
        end
      end
    end
  end
end

local function shots(game, Pipelines, voxel, name, between)
  Pipelines.setLevel("voxel", 0)
  L.U.wait(30)
  L.U.shot(game, L.out .. "/" .. name .. "-2d-a.png")
  L.U.wait(between)
  L.U.shot(game, L.out .. "/" .. name .. "-2d-b.png")
  L.say("%s 2D: a %s, b %s", name, checksum(L.out .. "/" .. name .. "-2d-a.png"),
    checksum(L.out .. "/" .. name .. "-2d-b.png"))
  if voxel then
    Pipelines.setLevel("voxel", 1)
    L.U.wait(120)
    L.U.shot(game, L.out .. "/" .. name .. "-3d-a.png")
    L.U.wait(between)
    L.U.shot(game, L.out .. "/" .. name .. "-3d-b.png")
    L.say("%s 3D: a %s, b %s", name, checksum(L.out .. "/" .. name .. "-3d-a.png"),
      checksum(L.out .. "/" .. name .. "-3d-b.png"))
    Pipelines.setLevel("voxel", 0)
  end
end

-- PR 3: the gated tiles follow their gates, and a border block's cart
-- layers animate in 2D.
gates = function(game, world, Pipelines, voxel)
  local TileAnimLayers = cartModule(game, "compat.TileAnimLayers")
  local KIND = TileAnimLayers.KIND
  -- Ilex's trees: still while the forest is calm, moving while it is restless.
  local id, block, layer, def, tts = gatedMap(world, "restless", os.getenv("TILE_ANIM_TREE_MAP") or "ILEX_FOREST")
  L.check(id, "a map draws a restless tree")
  L.say("restless trees: %s, block %d, tile %d, strip %s", tostring(id), block or -1, layer and layer.tile or -1,
    layer and layer.sheet or "-")
  local flag = world:engineFlagId("ENGINE_HAVE_EXAMINED_GS_BALL")
  local was = world:engineFlag(flag)
  local cx, cy = (block % def.width) * 2, math.floor(block / def.width) * 2
  world:warpToMapId(id, cx, math.min(cy + 2, def.height * 2 - 1), "up")
  settle(game)
  local spec = { kind = KIND, gate = "restless", frames = layer.frames }
  world:setEngineFlag(flag, false)
  L.check(world:animRow(spec) == layer.frames, "calm: the trees' idle row (%s)", tostring(world:animRow(spec)))
  -- One tick of the clock between the two shots: the trees' frame flips
  -- every pass (TileAnims.FRAME.ForestTree*).
  local tick = tts.anim and tts.anim.period or 25
  shots(game, Pipelines, voxel, id:lower() .. "-calm", tick)
  world:setEngineFlag(flag, true)
  local rows, seen = {}, {}
  for _ = 1, 8 * tick + 8 do
    L.U.wait(1)
    local row = world:animRow(spec)
    if not rows[row] then rows[row] = true; seen[#seen + 1] = row end
  end
  L.say("restless rows seen: %s (the strip's rows are the timer's, 1-8)", table.concat(seen, ","))
  L.check(#seen >= 2 and not rows[layer.frames], "restless: the trees leave their idle row")
  shots(game, Pipelines, voxel, id:lower() .. "-restless", tick)
  world:setEngineFlag(flag, was)

  -- The spinner: its first frame unless the player spins.
  local sid, _, slayer = gatedMap(world, "spinning")
  L.check(sid, "a map draws a spinner")
  if sid then
    local sspec = { kind = KIND, gate = "spinning", frames = slayer.frames }
    local spinning = world.cartSpinning
    world.cartSpinning = nil
    L.check(world:animRow(sspec) == slayer.frames, "still: the spinner's idle row")
    world.cartSpinning = spinning or "up"
    L.check(world:animRow(sspec) ~= slayer.frames, "spinning: the spinner's own rows")
    world.cartSpinning = spinning
    L.say("spinner: %s, tile %d", sid, slayer.tile)
  end

  -- The border: the first outdoor map whose border block draws a cart layer.
  local ids = {}
  for mid in pairs(world.maps or {}) do ids[#ids + 1] = mid end
  table.sort(ids)
  local bid = os.getenv("TILE_ANIM_BORDER_MAP")
  for _, mid in ipairs(bid and {} or ids) do
    local d = world.maps[mid]
    local ts = type(d) == "table" and d.tileset and world.tilesets[d.tileset]
    local frame = ts and ts.cartAnim and world:borderWaterFrame(d, ts)
    if frame and frame.cart then bid = mid break end
  end
  L.check(bid, "a map's border draws a cart layer")
  if bid then
    local d = world.maps[bid]
    world:warpToMapId(bid, 0, 0, "down")
    settle(game)
    local frame = world:borderWaterFrame(d, world.tilesets[d.tileset])
    L.check(frame and frame.cart, "%s: the border frame names the cart layers", bid)
    L.check(#world:borderRows(bid) == 8, "%s: eight border bakes", bid)
    L.say("border: %s, %d layers", bid, frame and frame.cart and #frame.cart or 0)
    shots(game, Pipelines, voxel, bid:lower() .. "-border", 40)
  end
  return L.pass("the gated tiles and the border animate")
end

return function(game)
  L.open("tileanims")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1

  -- The data: Johto's records carry the waterfall's scroll.
  local animated, rows = 0, 0
  for id, ts in pairs(world.tilesets or {}) do
    if type(ts) == "table" and ts.anim and ts.anim.frames then
      animated = animated + 1
      rows = rows + #ts.anim.frames
      if id == "TILESET_JOHTO_1" or id:match("^TILESET_JOHTO_1@") then
        L.check(ts.anim.period == 22, "%s: a pass is 22 frames (%s)", id, tostring(ts.anim.period))
      end
    end
  end
  L.say("%d tileset records animate, %d rows", animated, rows)
  L.check(animated > 0, "some tileset animates")

  local Voxel = cartModule(game, "compat.Voxel")
  local voxel = Voxel.state.api ~= nil
  local Pipelines = require("src.render.Pipelines")
  local maps = {}
  local list = os.getenv("TILE_ANIM_MAPS")
  if list then
    for m in list:gmatch("[^,]+") do maps[#maps + 1] = m end
  else
    -- The first map (by name) of each tileset that draws a waterfall.
    local byBase, ids = {}, {}
    for id in pairs(world.maps or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
      local def = world.maps[id]
      local ts = type(def) == "table" and def.tileset and world.tilesets[def.tileset]
      local base = ts and (ts.base or def.tileset)
      if base and not byBase[base] and ts.collision then
        for _, block in ipairs(def.blocks or {}) do
          local quad = ts.collision[(block or 0) + 1]
          local fall = quad and (quad[1] == WATERFALL or quad[2] == WATERFALL
            or quad[3] == WATERFALL or quad[4] == WATERFALL)
          if fall then
            byBase[base] = id
            maps[#maps + 1] = id
            break
          end
        end
      end
    end
    L.say("maps with a waterfall, one per tileset: %s", table.concat(maps, ", "))
  end

  local part = os.getenv("TILE_ANIM_PART")
  if part == "copies" or part == "gates" then maps = {} end
  for _, mapId in ipairs(maps) do
    world:warpToMapId(mapId, 4, 4, "down")
    settle(game)
    local map = world.map
    local at = map and belowWaterfall(map)
    if at then
      world:warpToMapId(mapId, at[1], math.min(at[2] + 3, map.heightCells - 1), "up")
      settle(game)
      L.say("%s: standing below the waterfall at (%d,%d)", mapId, at[1], at[2])
    else
      L.say("%s: no waterfall cell", mapId)
    end
    local def = world.maps[mapId]
    local ts = def and world.tilesets[def.tileset]
    L.check(ts and ts.anim, "%s (%s) has an anim", mapId, tostring(def and def.tileset))
    local t0, moved = world.animTimer or 0, false
    for _ = 1, 90 do
      L.U.wait(1)
      if (world.animTimer or 0) ~= t0 then moved = true end
    end
    L.check(moved, "%s: the tile clock runs", mapId)
    local cells = world.animCells and world.animCells[world:mapCacheKey(def and def.id or mapId)]
    if at then L.check(cells and next(cells) ~= nil, "%s: the map has animated cells", mapId) end
    local name = mapId:lower()
    Pipelines.setLevel("voxel", 0)
    L.U.wait(30)
    L.U.shot(game, L.out .. "/" .. name .. "-2d-a.png")
    L.U.wait(24)
    L.U.shot(game, L.out .. "/" .. name .. "-2d-b.png")
    L.say("%s 2D: a %s, b %s", mapId, checksum(L.out .. "/" .. name .. "-2d-a.png"),
      checksum(L.out .. "/" .. name .. "-2d-b.png"))
    if voxel then
      Pipelines.setLevel("voxel", 1)
      L.U.wait(120)
      -- (WaterAnimation is bound to the world by the 3D pass's first atlas.)
      local specs = Voxel.state.exports.lib.require("WaterAnimation").specs(ts)
      local scrolls = 0
      for _, spec in ipairs(specs or {}) do if spec.kind == "scroll" then scrolls = scrolls + 1 end end
      L.check(scrolls > 0, "%s: the voxel mod reads %d scrolled tiles", mapId, scrolls)
      L.U.shot(game, L.out .. "/" .. name .. "-3d-a.png")
      L.U.wait(24)
      L.U.shot(game, L.out .. "/" .. name .. "-3d-b.png")
      L.say("%s 3D: a %s, b %s", mapId, checksum(L.out .. "/" .. name .. "-3d-a.png"),
        checksum(L.out .. "/" .. name .. "-3d-b.png"))
      Pipelines.setLevel("voxel", 0)
    end
  end
  if part == "falls" then
    return L.pass("the waterfalls animate%s", voxel and " in 2D and 3D" or " (2D only, no voxel mod)")
  end

  if part == "gates" then return gates(game, world, Pipelines, voxel) end

  -- PR 2: the copied tiles.  For each base tileset with cart layers, the
  -- first map (by name, or TILE_ANIM_COPY_MAPS) with a block drawing one of
  -- them; the player stands on that block.
  local strips = 0
  for _, ts in pairs(world.tilesets or {}) do
    if type(ts) == "table" and ts.cartAnim then strips = strips + #ts.cartAnim end
  end
  L.say("%d cart layers in all", strips)
  L.check(strips > 0, "some converted id has a cart strip")
  local copyMaps = {}
  local function animatedBlock(def, ts)
    local moving = {}
    for _, layer in ipairs(ts.cartAnim or {}) do moving[layer.tile] = true end
    for i, block in ipairs(def.blocks or {}) do
      local tiles = ts.blocks and ts.blocks[(block or 0) + 1]
      for _, id in ipairs(tiles or {}) do
        if moving[id] then return i - 1 end
      end
    end
  end
  local copyList = os.getenv("TILE_ANIM_COPY_MAPS")
  local ids = {}
  for id in pairs(world.maps or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  local byBase = {}
  for _, id in ipairs(ids) do
    local def = world.maps[id]
    local ts = type(def) == "table" and def.tileset and world.tilesets[def.tileset]
    local base = ts and (ts.base or def.tileset)
    local wanted = copyList and ("," .. copyList .. ","):find("," .. id .. ",", 1, true)
    if ts and ts.cartAnim and (wanted or (not copyList and base and not byBase[base])) then
      local at = animatedBlock(def, ts)
      if at then
        if base then byBase[base] = true end
        copyMaps[#copyMaps + 1] = { id = id, block = at, width = def.width }
      end
    end
  end
  local names = {}
  for _, m in ipairs(copyMaps) do names[#names + 1] = m.id end
  L.say("maps with copied tiles, one per tileset: %s", table.concat(names, ", "))
  L.check(#copyMaps > 0, "some map draws a copied tile")

  local TileAnimLayers = cartModule(game, "compat.TileAnimLayers")
  for _, m in ipairs(copyMaps) do
    local cx = (m.block % m.width) * 2
    local cy = math.floor(m.block / m.width) * 2
    world:warpToMapId(m.id, cx, math.min(cy + 2, (world.maps[m.id].height or 1) * 2 - 1), "up")
    settle(game)
    local def = world.maps[m.id]
    local ts = world.tilesets[def.tileset]
    L.check(ts.anim, "%s: the tileset runs the clock", m.id)
    local layers = world:animLayers(ts)
    local cart = 0
    for _, layer in pairs(layers or {}) do
      if layer.kind == TileAnimLayers.KIND then cart = cart + 1 end
    end
    L.check(cart > 0, "%s: the engine draws %d cart layers", m.id, cart)
    -- (Sampled every frame: over a fixed wait the 0-7 timer can wrap back
    -- to where it started, as National Park's 11-row pass does in 90.)
    local t0, moved = world.animTimer or 0, false
    for _ = 1, 90 do
      L.U.wait(1)
      if (world.animTimer or 0) ~= t0 then moved = true end
    end
    L.check(moved, "%s: the tile clock runs (period %s)", m.id, tostring(ts.anim and ts.anim.period))
    L.say("%s: standing on block %d (%d,%d)", m.id, m.block, cx, cy)
    local name = m.id:lower()
    Pipelines.setLevel("voxel", 0)
    L.U.wait(30)
    L.U.shot(game, L.out .. "/" .. name .. "-2d-a.png")
    L.U.wait(40)
    L.U.shot(game, L.out .. "/" .. name .. "-2d-b.png")
    L.say("%s 2D: a %s, b %s", m.id, checksum(L.out .. "/" .. name .. "-2d-a.png"),
      checksum(L.out .. "/" .. name .. "-2d-b.png"))
    if voxel then
      Pipelines.setLevel("voxel", 1)
      L.U.wait(120)
      L.U.shot(game, L.out .. "/" .. name .. "-3d-a.png")
      L.U.wait(40)
      L.U.shot(game, L.out .. "/" .. name .. "-3d-b.png")
      L.say("%s 3D: a %s, b %s", m.id, checksum(L.out .. "/" .. name .. "-3d-a.png"),
        checksum(L.out .. "/" .. name .. "-3d-b.png"))
      Pipelines.setLevel("voxel", 0)
    end
  end
  return L.pass("Polished's tile animations run%s", voxel and " in 2D and 3D" or " (2D only, no voxel mod)")
end
