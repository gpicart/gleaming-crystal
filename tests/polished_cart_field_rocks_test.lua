-- The breakable rocks and the Strength boulders (cart/runtime/FieldRocks.lua):
-- each on a sprite def of its own, so the rock stops drawing the boulder's
-- frame and Gmarc's voxel mod builds its solid model for each.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local FieldRocks = dofile("cart/runtime/FieldRocks.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A stand-in for love's ImageData: pixel (x, y) of the source holds its row.
local function image(w, h, fill)
  local px = {}
  return {
    w = w, h = h,
    getPixel = function(_, x, y) return fill and fill(x, y) or px[y * w + x] or 1 end,
    setPixel = function(_, x, y, r) assert(x >= 0 and x < w and y >= 0 and y < h, "inside") px[y * w + x] = r end,
  }
end
local source = image(16, 48, function(_, y) return y end)
local baked = FieldRocks.bake(source, function(w, h) return image(w, h) end)
eq(baked.w .. "x" .. baked.h, "16x48", "the rock sheet is the source's size")
eq(baked:getPixel(0, 0), 16, "frame 0 (the fixed down facing) is the rock: the source's row 16")
eq(baked:getPixel(5, 15), 31, "down to the rock frame's last row")
eq(baked:getPixel(3, 2 * 16 + 7), 23, "every frame is the rock")

local sprites = { SPRITE_BOULDER_ROCK_FOSSIL = { id = "SPRITE_BOULDER_ROCK_FOSSIL", frames = 3,
  image = "assets/generated/sprites/boulder_rock_fossil.png" } }
local maps = {
  CIANWOOD_CITY = { objects = {
    { sprite = "SPRITE_BOULDER_ROCK_FOSSIL", polishedMovement = "SPRITEMOVEDATA_SMASHABLE_ROCK", movement = 0x18 },
    { sprite = "SPRITE_BOULDER_ROCK_FOSSIL", polishedMovement = "SPRITEMOVEDATA_STRENGTH_BOULDER", movement = 0x19 },
    { sprite = "SPRITE_BOULDER_ROCK_FOSSIL", polishedMovement = "SPRITEMOVEDATA_STANDING_LEFT" },
    { sprite = "SPRITE_ICE_BOULDER", polishedMovement = "SPRITEMOVEDATA_STRENGTH_BOULDER" },
  } },
}
eq(FieldRocks.apply(sprites, maps), 2, "one rock and one boulder moved")
local objs = maps.CIANWOOD_CITY.objects
eq(objs[1].sprite, "SPRITE_ROCK", "the smashable rock wears SPRITE_ROCK (the voxel mod's 'smash' model)")
eq(objs[1].movement, 0x18, "and keeps its movement: the smash reads it")
eq(objs[2].sprite, "SPRITE_BOULDER", "the Strength boulder wears SPRITE_BOULDER (his 'strength' model)")
eq(objs[2].movement, 0x19, "and keeps its movement: the push reads it")
eq(objs[3].sprite, "SPRITE_BOULDER_ROCK_FOSSIL", "anything else on the sheet (the fossil) keeps it")
eq(objs[4].sprite, "SPRITE_ICE_BOULDER", "the Ice Path's boulders keep theirs")
eq(sprites.SPRITE_ROCK.image, "assets/generated/sprites/cart_rock.png", "the rock's sheet beside the source")
eq(sprites.SPRITE_ROCK.id, "SPRITE_ROCK", "its def's id is its name (the mod keys on it)")
eq(sprites.SPRITE_BOULDER.image, sprites.SPRITE_BOULDER_ROCK_FOSSIL.image, "the boulder draws Polished's sheet")
eq(sprites.SPRITE_BOULDER.frames, 3, "the copies keep the source's fields")
eq(FieldRocks.apply(sprites, maps), 0, "running it twice changes nothing")
eq(FieldRocks.apply({}, maps), 0, "no source sheet: nothing")

print(("polished_cart_field_rocks_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
