-- Phase 25, PR 3: the house's decorations in the running game
-- (docs/dev/phase25-plan.md, cart/runtime/HouseDecor.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housedecor.lua
--
--   1. A layout set by hand: the bed, two plants, two posters and a carpet
--      painted as blocks on their anchors; twelve floor pieces (a console,
--      a big doll, ten species dolls) standing as objects.
--   2. The dolls are their species' icons; the big doll is one 2x2 object.
--   3. A on a doll names it with Polished's line; a doll blocks the way.
--   4. The frame time with twelve objects in the room.
--
-- Stand-ins, all logged: the house owned, the layout and the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "housedecor")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("housedecor")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  L.check(House and HD, "the cart's modules are loaded")
  local Deco = require("src.core.gen2.Decorations")
  local attrOf = HD.attrOf

  -- The rows by kind, from the registry.
  local byAction = {}
  for id = 1, 62 do
    local a = attrOf(id)
    if a and a.action then
      byAction[a.action] = byAction[a.action] or {}
      table.insert(byAction[a.action], id)
    end
  end
  local function first(action, n) return byAction[action] and byAction[action][n or 1] end

  -- ------------------------------------------------ 1: the layout
  save[House.KEY] = { owned = true, plots = {} }
  local layout = House.decor(save)
  layout.pieces = {}
  local function put(id, x, y, what)
    local ok, why = HD.place(layout, attrOf, id, x, y)
    L.check(ok, "%s (%s) at (%d,%d) %s", what, Deco.name(id), x, y, why or "")
  end
  put(first("SET_UP_BED"), 0, 4, "the bed")
  put(first("SET_UP_PLANT", 1), 0, 6, "a plant south-west")
  put(first("SET_UP_PLANT", 2), 10, 6, "a plant south-east")
  put(first("SET_UP_POSTER", 1), 8, 0, "a poster")
  put(first("SET_UP_POSTER", 2), 10, 0, "another poster")
  put(first("SET_UP_CARPET"), 4, 0, "the carpet")
  put(25, 11, 1, "the Wii")
  put(first("SET_UP_BIG_DOLL"), 8, 1, "a big doll")
  local dolls, cells = {}, { { 0, 1 }, { 4, 1 }, { 5, 1 }, { 6, 3 }, { 7, 1 }, { 4, 2 }, { 5, 2 }, { 4, 5 }, { 11, 4 }, { 9, 7 } }
  local d = 0
  for _, id in ipairs(byAction.SET_UP_DOLL or {}) do
    if d == #cells then break end
    d = d + 1
    put(id, cells[d][1], cells[d][2], "a doll")
    dolls[#dolls + 1] = id
  end
  L.check(HD.count(layout, attrOf, "floor") == 12, "twelve floor pieces (%d)", HD.count(layout, attrOf, "floor"))
  local blocked = HD.solid(layout, attrOf)
  local ok, missing = HD.reachable(blocked)
  L.check(ok, "the door still reaches the PC, the bed and the table (%s)", table.concat(missing, ","))
  L.say("stand-in: the house owned and the layout set by hand")

  game.world:warpToMapId(House.ROOM, House.DOOR_IN[1], House.DOOR_IN[2] - 1, "up")
  P.settle(game)
  local world = game.world
  local room = world.map
  L.check(room.id == House.ROOM, "in the room (%s)", room.id)
  local function blockAt(bx, by) return room.blocks[by * room.width + bx + 1] end
  for _, b in ipairs(HD.blocks(layout, attrOf)) do
    L.check(blockAt(b.x, b.y) == b.block, "block (%d,%d) = 0x%02x (%s)", b.x, b.y, b.block, tostring(blockAt(b.x, b.y)))
  end
  P.shot(game, "room")

  -- ------------------------------------------------ 2: the objects
  local deco = {}
  for _, npc in ipairs(world.npcs or {}) do
    if not npc.hidden and npc.def and npc.def.cartDaily == "housedecor" then deco[#deco + 1] = npc end
  end
  if #deco == 0 then
    for _, npc in ipairs(world.npcs or {}) do
      if not npc.hidden and npc.def and tostring(npc.def.scriptKey or npc.def.script or ""):find(HD.PREFIX, 1, true) then
        deco[#deco + 1] = npc
      end
    end
  end
  L.check(#deco == 12, "twelve objects in the room (%d)", #deco)
  local icons, big, wii, surf = 0, false, false, false
  for _, npc in ipairs(deco) do
    local s = npc.def.sprite
    local r = world:resolveSprite(s)
    if s == "SPRITE_MON_ICON" or (type(r) == "table" and r.species) then icons = icons + 1 end
    if s == "SPRITE_WII" then wii = true end
    if s == "SPRITE_SURFING_PIKACHU" then surf = true end
    if npc.bigObject then big = npc end
  end
  -- The species dolls (SPRITE_MON_DOLL_1/2) are icons; the surfing Pikachu
  -- has a sprite of its own.
  local species = 0
  for _, id in ipairs(dolls) do
    local s = attrOf(id).sprite
    if s == 0xf0 or s == 0xf1 then species = species + 1 end
  end
  L.check(icons == species and species > 0, "the species dolls as their icons (%d of %d)", icons, species)
  L.check(wii, "the Wii stands")
  L.check(surf, "the surfing Pikachu as its own sprite")
  L.check(big and big:covers(9, 2) and not big:covers(10, 2), "the big doll is one 2x2 object")

  -- ------------------------------------------------ 3: A on a doll, and the way
  local doll = dolls[1]
  local text = P.joined(P.talkAt(game, cells[1][1], cells[1][2], "a doll"))
  P.settle(game)
  local name = Deco.name(doll)
  L.check(text:find(name, 1, true) ~= nil, "A on the doll names it (%s): %s", name, text)
  -- Walk up into the doll at (4,2) from (4,3).
  world = game.world
  world:warpToMapId(House.ROOM, 4, 3, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  local p = game.world.player
  L.check(p.cellX == 4 and p.cellY == 3, "a doll blocks the way (%d,%d)", p.cellX, p.cellY)
  -- The big doll's bottom-right cell, from below.
  game.world:warpToMapId(House.ROOM, 9, 3, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  p = game.world.player
  L.check(p.cellX == 9 and p.cellY == 3, "the big doll blocks all four cells (%d,%d)", p.cellX, p.cellY)

  -- ------------------------------------------------ 4: the frame time
  -- CPU per driver frame (a frame runs the driver's speed of updates),
  -- with the twelve objects and with the room bare, the same way.
  local function timed()
    game.world:warpToMapId(House.ROOM, 2, 5, "up")
    P.settle(game)
    L.U.wait(30)
    local t0 = os.clock()
    L.U.wait(240)
    return (os.clock() - t0) * 1000 / 240
  end
  local full = timed()
  local kept = layout.pieces
  layout.pieces = {}
  local bare = timed()
  layout.pieces = kept
  L.say("CPU per driver frame: %.2f ms with twelve objects, %.2f ms bare", full, bare)
  L.check(full < bare * 1.5 + 1, "twelve objects cost little (%.2f vs %.2f ms)", full, bare)

  L.pass("the house's decorations: blocks on anchors, twelve objects, icons, the big doll, A, the way")
end
