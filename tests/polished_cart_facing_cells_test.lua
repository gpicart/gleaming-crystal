-- The objects that are not one 16x16 frame (cart/runtime/FacingCells.lua):
-- the facings' tiles as the engine's cells, the objects on defs of their
-- own, and what a def cannot say on the object.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local FacingCells = require("cart.runtime.FacingCells")
local Objects = require("cart.runtime.Objects")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function cells(def, frame)
  local out = {}
  for _, c in ipairs(def.cells[frame]) do
    out[#out + 1] = ("%d@%d,%d%s"):format(c.tile, c.dx, c.dy, c.flipX and "x" or "")
  end
  return table.concat(out, " ")
end

local sprites = {}
for _, id in ipairs({ "SPRITE_BIG_SNORLAX", "SPRITE_BIG_HO_OH", "SPRITE_SAILBOAT", "SPRITE_CHRIS" }) do
  sprites[id] = { id = id, image = id .. ".png", frames = 3, walker = true, paletteId = 7 }
end
local function object(sprite, movement, radius)
  return { sprite = sprite, polishedMovement = "SPRITEMOVEDATA_" .. movement, movement = 1, radius = radius }
end
local maps = { A = { objects = {
  object("SPRITE_BIG_SNORLAX", "ARCH_TREE_LEFT"), object("SPRITE_BIG_SNORLAX", "ARCH_TREE_RIGHT"),
  object("SPRITE_BIG_HO_OH", "BIG_HO_OH"), object("SPRITE_SAILBOAT", "TINY_WINDOWS", { x = 1, y = 0 }),
  object("SPRITE_SAILBOAT", "SAILBOAT_BOTTOM"), object("SPRITE_CHRIS", "WANDER"),
} } }
eq(FacingCells.apply(sprites, maps), 5, "five objects drawn in cells")
eq(FacingCells.apply(sprites, maps), 0, "running it twice changes nothing")
local o = maps.A.objects
eq(o[6].sprite, "SPRITE_CHRIS", "a person is left alone")
eq(cells(sprites[o[1].sprite], 1), "8@0,0 10@0,8", "an arch's left half: the third frame's left column")
eq(cells(sprites[o[2].sprite], 1), "9@8,0 11@8,8", "and its right half")
eq(o[1].movement, 0x01, "one frame stands still")
eq(cells(sprites[o[4].sprite], 1), "16@0,8 16@8,8", "the radius picks the windows")
eq(cells(sprites[o[5].sprite], 1), "8@0,16 9@8,16 10@0,24 11@8,24 12@16,16 13@24,16 14@16,24 15@24,24",
  "tiles from $80 count from the sheet's second half")
eq(sprites.SPRITE_BIG_SNORLAX.cells, nil, "the sheet's own def stays whole")

local bird = sprites[o[3].sprite]
eq(o[3].movement, 0x16, "two frames flap as a bouncing icon")
eq(bird.frames, 2, "Ho-Oh's two frames")
eq(cells(bird, 1):match("^0@0,8 0@24,8x") ~= nil, true, "its right half is the left one mirrored")
eq(bird.cartUnder.paletteId, 2, "its body in the second palette")
eq(cells(bird.cartUnder, 2), "18@4,16 18@20,16x 19@4,24 19@20,24x", "the body's own tiles")

-- On the object: the arch is walked through, the bird is two by two.
local renderer = { new = function(def) return { def = def, draw = function() end } end, draw = function() end }
local function spawn(obj)
  local npc = { id = "x", def = obj, spriteDef = sprites[obj.sprite], sprite = { anchorY = 16 }, cellX = 4, cellY = 5 }
  FacingCells.dress(npc, renderer)
  return npc
end
local NPC = { covers = function(self, x, y) return self.cellX == x and self.cellY == y end }
FacingCells.patchCovers(NPC)
eq(NPC.covers(spawn(o[1]), 4, 5), false, "an arch stops nobody")
eq(NPC.covers(spawn(o[3]), 5, 6), true, "the bird fills two cells by two")
eq(NPC.covers(spawn(o[3]), 6, 6), false, "and no more")
eq(NPC.covers(spawn(o[6]), 4, 5), true, "a person stands on one cell")
eq(NPC.covers(spawn(object("SPRITE_CHRIS", "PAGODA_LEFT")), 4, 5), false, "the pagoda's tip stops nobody")
eq(spawn(o[3]).cartUnder.def, bird.cartUnder, "the second palette's sprite goes with the bird")

eq(spawn(o[1]).sprite.anchorY, 12, "an arch's tree is drawn on its cell, 4 px under people")
eq(spawn(o[6]).sprite.anchorY, 16, "a person is not")
local twice = spawn(o[1])
FacingCells.dress(twice, renderer)
eq(twice.sprite.anchorY, 12, "and dressing it again does not drop it further")

-- Every movement of 3.3.0 has a row.
for _, name in ipairs({ "BIG_HO_OH", "BIG_LUGIA", "ADMIN_MEOWTH", "SPINARAK_CART", "RATTATA_BACK", "AQUARIUM_TOP",
  "AQUARIUM_BOTTOM", "PAGODA_LEFT", "PAGODA_RIGHT", "RADIO_DISH", "LILYPAD" }) do
  local _, how = Objects.movementFor("SPRITEMOVEDATA_" .. name)
  eq(how, "nearest", name .. " has a row")
end

print(("polished_cart_facing_cells_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
