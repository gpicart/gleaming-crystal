-- The map tiles drawn over people (cart/runtime/BgPriority.lua), and the
-- copied palettes' own bakes (MapPalettes.patchCopies).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BgPriority = require("cart.runtime.BgPriority")
local MapPalettes = require("cart.runtime.MapPalettes")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- ------------------------------------------------------- a flipped tile

local drawn
local TileAttrs = { drawFlippedTile = function(_, _, x, y) drawn = x .. "," .. y end }
BgPriority.patchTiles(TileAttrs)
TileAttrs.drawFlippedTile(nil, nil, 10, 20, { xFlip = true }, 3, 3)
eq(drawn, "18,28", "a flipped tile at scale 3 moves by its scaled half")
TileAttrs.drawFlippedTile(nil, nil, 10, 20, { xFlip = true })
eq(drawn, "10,20", "at scale 1 it was right already")
TileAttrs.drawFlippedTile(nil, nil, 10, 20, {}, 3, 3)
eq(drawn, "10,20", "a plain tile stays")
TileAttrs.drawFlippedTile(nil, nil, 10, 20, nil, 3, 3)
eq(drawn, "10,20", "and one with no attributes")

-- ------------------------------------------------- the priority tiles

local World = { drawBgPriorityOver = function() end }
BgPriority.patchWorld(World, { spriteBBox = function() return 1, 2, 3, 4 end })
local call
local world = { map = { def = "map" }, isCrystal = function() return true end,
  blitBgOverRegion = function(_, ...) call = { ... } end }
World.drawBgPriorityOver(world, {}, 5, 6, 7)
eq(table.concat(call, ",", 1, 8), "map,5,6,7,1,2,3,4", "the tiles over the sprite's box")
eq(call[9], true, "with colour 0 left out")
eq(call[10]({ attr = { priority = true } }), true, "the priority ones")
eq(call[10]({ attr = {} }), nil, "and no other")

-- ------------------------------------------------- the copied palettes

local function shade(v) return { { v, v, v }, { v, v, 0 }, { v, 0, 0 }, { 0, 0, 0 } } end
local sets = { CAVE = shade(1), CITY = shade(9) }
local pal = {}
MapPalettes.bgSet = function(p, def)
  p.currentBg, p.currentBgSig = { def.name }, def.name
  return p.currentBg
end
local Painter = { applySpritePalette = function(self, entity)
  local colors = entity.plain or sets[self.palettes.polished.currentBg[1]]
  entity.sprite:setObjPalette(colors, "gen2:DAY:62")
end }
MapPalettes.patchCopies(Painter)
local function sprite()
  return { setObjPalette = function(self, colors, group) self.objColors, self.objGroup = colors, group end }
end
local function paint(name, plain)
  local entity = { sprite = sprite(), plain = plain }
  Painter.applySpritePalette({ palettes = { polished = pal }, daytime = "DAY",
    map = { id = name, def = { name = name } } }, entity)
  return entity.sprite
end
sets.CAVE.copied, sets.CITY.copied = true, true
local cave, city = paint("CAVE"), paint("CITY")
eq(cave.objGroup ~= city.objGroup, true, "a cut tree in a cave and one in the city are two bakes")
eq(paint("CITY").objGroup, city.objGroup, "the same colours are one")
paint("CITY")
pal.currentBg, pal.currentBgSig = { "CAVE" }, "CAVE" -- a neighbour's bake
eq(paint("CITY").objColors, sets.CITY, "a neighbour's bake does not lend its colours")
eq(paint("CITY", shade(4)).objGroup, "gen2:DAY:62", "a person's palette keeps the engine's key")

print(("polished_cart_bg_priority_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
