-- The tiles Polished reads when faced (cart/runtime/Collision.lua, found by
-- tools/coverage.lua's collision section), and the shrine's awning.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/facingtiles.lua
--
-- For each collision Polished's TileCollisionStdScripts has and Crystal's
-- had not, one map that uses it: the first such cell with a free cell beside
-- it, A pressed facing it, its std script run (and its line, for those that
-- print one).  Then Ecruteak Shrine's gate: in from the city, the player
-- walks up off the awning, facing up, as Polished does.
--
-- Stand-in, logged: the warps to each map.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "facingtiles")

local ScriptMenu = require("src.ui.gen2.ScriptMenu")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- coll, map, a word of its line (nil: it prints none)
local CASES = {
  { 0x9b, "CHERRYGROVE_EVOLUTION_SPEECH_HOUSE", "fridge" },
  { 0x9c, "CHERRYGROVE_EVOLUTION_SPEECH_HOUSE", "sink" },
  { 0x9e, "CHERRYGROVE_EVOLUTION_SPEECH_HOUSE", "stove" },
  { 0x92, "BLACKTHORN_DRAGON_SPEECH_HOUSE", "nothing in" },
  { 0x98, "CHERRYGROVE_CITY", "Pok" },
  { 0x99, "CHERRYGROVE_CITY", "Mart" },
  { 0x9a, "CELADON_DEPT_STORE_ROOF", "vending", menu = true },
  { 0xd1, "GOLDENROD_DEPT_STORE_1F" },
}
local SIDES = { { 0, 1, "up" }, { 0, -1, "down" }, { 1, 0, "left" }, { -1, 0, "right" } }

-- The first cell of the map with collision `coll` and a free cell beside it.
local function find(world, coll)
  local map = world.map
  for cy = 0, map.heightCells - 1 do
    for cx = 0, map.widthCells - 1 do
      if map:cellCollision(cx, cy) == coll then
        for _, s in ipairs(SIDES) do
          local nx, ny = cx + s[1], cy + s[2]
          if map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and not world:bgEventAt(cx, cy) then
            return cx, cy, nx, ny, s[3]
          end
        end
      end
    end
  end
end

local function words(s) return (s:gsub("[\n\f\v]", " "):gsub("{DONE}", ""):gsub("%s+", " ")) end

return function(game)
  L.open("facingtiles")
  L.game = game
  L.U.wait(30)
  local Collision = cartModule(game, "Collision")
  local world = game.world
  -- Every key the VM is started on, to see the std script run.
  local started = {}
  local vm = world.vm
  local start = vm.start
  vm.start = function(self, key, ...)
    started[#started + 1] = key
    return start(self, key, ...)
  end
  local std = world.stdScripts and world.stdScripts.scripts or {}

  for _, c in ipairs(CASES) do
    local coll, mapId, word = c[1], c[2], c[3]
    local label = Collision.STD_SCRIPTS[coll]
    L.check(label ~= nil, "$%02x has Polished's %s", coll, tostring(label))
    world:warpToMapId(mapId, 1, 1, "down")
    P.settle(game)
    L.say("stand-in: the warp to %s", mapId)
    local cx, cy, nx, ny, face = find(world, coll)
    L.check(cx ~= nil, "%s has a $%02x cell with a free side", mapId, coll)
    world:warpToMapId(mapId, nx, ny, face)
    P.settle(game)
    L.U.wait(20)
    world.player.facing = face
    local before = #started
    local since = world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(10)
    -- The vending machine opens its menu after its line: B leaves it
    -- (through's A would buy drinks round and round).
    P.input = function(top) if c.menu and top and getmetatable(top) == ScriptMenu then return "b" end end
    local pages = P.through(game, label, since) or {}
    P.input = nil
    local said = words(P.joined(pages))
    L.say("%s at (%d,%d) on %s: %s", label, cx, cy, mapId, said)
    local key = std[label] and std[label].key
    local ran = false
    for i = before + 1, #started do ran = ran or started[i] == key end
    L.check(ran, "facing $%02x runs %s (%s)", coll, label, tostring(key))
    if word then
      L.check(said:lower():find(word:lower(), 1, true) ~= nil, "%s says its line (%q)", label, word)
    end
    P.settle(game)
  end
  L.U.still(game, L.out .. "/facingtiles-last.png")

  -- The shrine's gate, from Ecruteak City: the warp lands on an awning.
  local city = game.data.gen2Maps.ECRUTEAK_CITY
  local gate
  for _, w in ipairs(city.warps or {}) do
    if w.destMap == "ECRUTEAK_SHRINE_OUTSIDE" and not gate then gate = w end
  end
  L.check(gate ~= nil, "Ecruteak City has the shrine's gate")
  world:warpToMapId("ECRUTEAK_CITY", gate.x, gate.y + 1, "up")
  P.settle(game)
  L.say("stand-in: the warp below the shrine's gate (%d,%d)", gate.x, gate.y)
  W.step(game, "up", true)
  L.U.wait(150)
  P.settle(game)
  L.U.wait(30)
  local p = world.player
  L.say("through the gate: %s (%d,%d) facing %s, under foot $%02x", world.map.id, p.cellX, p.cellY,
    tostring(p.facing), world.map:cellCollision(p.cellX, p.cellY) or -1)
  L.check(world.map.id == "ECRUTEAK_SHRINE_OUTSIDE", "at the shrine")
  L.check(world.map:cellCollision(p.cellX, p.cellY + 1) == 0x73, "walked up off the awning (%d,%d)",
    p.cellX, p.cellY)
  L.check(p.facing == "up", "facing up, into the courtyard, as Polished does")
  L.U.still(game, L.out .. "/facingtiles-shrine.png")
  L.pass("the faced tiles run Polished's std scripts; the shrine's awning walks up")
end
