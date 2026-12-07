-- Polished's seam twins (cart/runtime/SeamTwins.lua), in the running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/seamtwins.lua
--
-- Route 38's Beauty Olivia is written into Route 38 (object 7, (5, 8)) and
-- Route 39 (object 14, (25, 22)), the same cell across the seam.  On both
-- maps the live copy is drawn and the neighbour's ghost of her is not; the
-- other ghosts stay; Route 25 by Cerulean Cape the same.  With Gmarc's Gen 2 Voxel Mod installed the 3D mode is
-- on for the shots (seamtwins-route38.png, seamtwins-route39.png).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- Ghosts of `world` that stand on a live person's home cell with its sprite.
local function twins(world)
  local live, out = {}, {}
  for _, npc in ipairs(world.npcs or {}) do
    local d = npc.def
    if d and d.x then live[tostring(d.sprite) .. "@" .. d.x .. "," .. d.y] = npc end
  end
  for _, g in ipairs(world.ghosts or {}) do
    local d = g.npc.def
    local key = tostring(d.sprite) .. "@" .. (d.x + math.floor(g.ox / 16)) .. "," .. (d.y + math.floor(g.oy / 16))
    if live[key] then out[#out + 1] = g.npc.id end
  end
  return out
end

local function ghostOf(world, id)
  for _, g in ipairs(world.ghosts or {}) do
    if g.npc.id == id then return g end
  end
end

local function liveOf(world, id)
  for _, npc in ipairs(world.npcs or {}) do
    if npc.id == id then return npc end
  end
end

return function(game)
  L.open("seamtwins")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up")
  local Voxel = cartModule(game, "compat.Voxel")
  local voxel = Voxel.state.api ~= nil
  if voxel then require("src.render.Pipelines").setLevel("voxel", 1) end
  L.say("3D: %s", voxel and "on" or ("no voxel mod: " .. tostring(Voxel.state.reason)))

  -- Route 38, south of Olivia: her Route 39 copy is not a ghost here.
  world:warpToMapId("ROUTE_38", 5, 10, "up")
  settle(game)
  L.U.wait(20)
  L.check(world.map.id == "ROUTE_38", "on Route 38")
  L.check(liveOf(world, "ROUTE_38_obj_7") ~= nil, "Olivia is live on Route 38")
  L.check(ghostOf(world, "ROUTE_39_obj_14") == nil, "Route 39's copy of her is not drawn")
  L.check(#(world.ghosts or {}) > 0, "Route 39's other people are still ghosts (%d)", #(world.ghosts or {}))
  L.U.wait(60)
  L.U.shot(game, L.out .. "/seamtwins-route38.png")

  -- Route 39, at its east edge: her copy is live here only within the
  -- screen's reach of the player at map load (World:objectSpawnable, the
  -- ROM's out-of-bounds rule), and her Route 38 self is not a ghost over it.
  world:warpToMapId("ROUTE_39", 19, 22, "right")
  settle(game)
  L.U.wait(20)
  L.check(world.map.id == "ROUTE_39", "on Route 39")
  L.check(liveOf(world, "ROUTE_39_obj_14") ~= nil, "Olivia's copy is live on Route 39")
  L.check(ghostOf(world, "ROUTE_38_obj_7") == nil, "Route 38's Olivia is not drawn over her")
  L.check(ghostOf(world, "ROUTE_38_obj_3") ~= nil, "Route 38's Bird Keeper is still a ghost")
  L.U.wait(60)
  L.U.shot(game, L.out .. "/seamtwins-route39.png")

  -- Route 25's Ace Trainer by Cerulean Cape's seam, the other way round.
  world:warpToMapId("ROUTE_25", 30, 10, "up")
  settle(game)
  L.U.wait(20)
  local left = twins(world)
  L.check(#left == 0, "Route 25: no ghost on a live twin's cell (%s)", table.concat(left, " "))
  if voxel then require("src.render.Pipelines").setLevel("voxel", 0) end
  L.pass("Olivia drawn once on both sides of the seam, Route 25's Ace Trainer too")
end
