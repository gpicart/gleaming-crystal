-- Prof. Oak's Route 38 aide gives a Soothe Bell (cart/runtime/OaksAides.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/aides.lua
--
-- 1. The data: the aide's gift row gives Polished's Soothe Bell and no
--    script gives the Linking Cord; the explanation names the Soothe Bell;
--    Celadon Dept. Store 4F's list has no Linking Cord.
-- 2. The gate: with 29 kinds caught the aide sends the player away; with
--    30 the Soothe Bell is in the bag, with its explanation, and no Cord.
--
-- Stand-ins, all logged: the warp into the gate, the Pokedex marks.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "aides")

local MAP = "ROUTE_38_ECRUTEAK_GATE"
local AIDE_SCRIPT = L.PLACE.ProfOaksAide2Script

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

-- 1. The data.
local function checkData(data, Items)
  local numbering = Items.state.numbering or {}
  local regular = numbering.regular or numbering
  local bell, cord
  for n, id in pairs(regular) do
    if id == "SOOTHE_BELL" then bell = n elseif id == "LINKING_CORD" then cord = n end
  end
  L.check(bell and cord, "the two items' numbers (Soothe Bell %s, Linking Cord %s)", tostring(bell), tostring(cord))
  local bells, cords = 0, 0
  for _, list in pairs(data.gen2Scripts or {}) do
    if type(list) == "table" then
      for _, row in ipairs(list) do
        if type(row) == "table" and (row.op == "verbosegiveitem" or row.op == "giveitem") then
          if row.item == bell then bells = bells + 1 elseif row.item == cord then cords = cords + 1 end
        end
      end
    end
  end
  L.check(bells >= 1, "a script gives the Soothe Bell (%d rows)", bells)
  L.check(cords == 0, "no script gives the Linking Cord (%d rows)", cords)
  local line = data.gen2Text and data.gen2Text[L.PLACE["ProfOaksAide2Script.Explain#1"]] or ""
  L.check(line:find("Soothe Bell", 1, true) and not line:find("Linking", 1, true),
    "the aide's explanation names the Soothe Bell: %q", line)
  local sold = false
  for _, list in pairs(Items.state.lists or {}) do
    for _, id in ipairs(list) do if id == "LINKING_CORD" then sold = true end end
  end
  L.check(not sold, "no mart sells the Linking Cord")
end

return function(game)
  L.open("aides")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Items = runtimeModule("runtime.Items")
  L.check(Items and Items.state, "the cart's Items is loaded")
  if Items and Items.state then checkData(data, Items) end

  -- 2. The gate.
  local aide
  for _, obj in ipairs(data.gen2Maps[MAP].objects or {}) do
    if obj.scriptKey == AIDE_SCRIPT or obj.script == AIDE_SCRIPT then aide = obj end
  end
  L.check(aide, "the aide on %s", MAP)
  if not aide then return L.pass("aides") end
  L.say("the aide at (%d,%d)", aide.x, aide.y)
  local land = data.gen2Maps[MAP].warps and data.gen2Maps[MAP].warps[1]
  game.world:warpToMapId(MAP, land and land.x or 4, land and land.y or 6, "up")
  P.settle(game)
  P.standIn("the warp into the Route 38 gate")
  save.pokedex = save.pokedex or {}
  save.pokedex.caught = {}
  local species = {}
  for id in pairs(data.pokemon or {}) do species[#species + 1] = id end
  table.sort(species)
  for i = 1, 29 do save.pokedex.caught[species[i]] = true end
  P.standIn("29 Pokedex entries marked caught")
  local said = P.joined(P.talkAt(game, aide.x, aide.y, "the aide at 29"))
  L.check(said:find("caught 29 kinds", 1, true) ~= nil, "29: \"caught 29 kinds\"")
  L.check(not P.has(game, "SOOTHE_BELL"), "29: no Soothe Bell")
  save.pokedex.caught[species[30]] = true
  P.standIn("a 30th Pokedex entry marked caught")
  said = P.joined(P.talkAt(game, aide.x, aide.y, "the aide at 30"))
  L.U.still(game, L.out .. "/aides-gate.png")
  L.check(P.has(game, "SOOTHE_BELL"), "30: the Soothe Bell is in the bag")
  L.check(not P.has(game, "LINKING_CORD"), "30: no Linking Cord")
  L.check(said:find("Soothe Bell", 1, true) ~= nil, "30: the aide explains the Soothe Bell")
  L.say("the aide said: %s", said)
  L.pass("Prof. Oak's Route 38 aide gives a Soothe Bell")
end
