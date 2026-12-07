-- Polished's breakable rocks and Strength boulders as the engine draws them.
--
-- Playtest (2026-11-18): in 3D the rocks Rock Smash breaks looked like the
-- Strength boulders.  Polished draws both (and the museum's fossil) from one
-- sheet, SPRITE_BOULDER_ROCK_FOSSIL, three standing frames: the boulder
-- (down), the rock (up) and the fossil (left).  Its movement rows pick the
-- frame: SPRITEMOVEDATA_SMASHABLE_ROCK faces UP, STRENGTH_BOULDER DOWN
-- (data/sprites/map_objects.asm).  The cart writes Crystal's numbers for
-- those rows (Objects.lua), and Crystal's rows both face down, because
-- Crystal has a sheet per object.  So every rock drew the boulder frame, in
-- 2D and in 3D.
--
-- The cart gives each its own sprite def, under Crystal's names:
--
--   * SPRITE_ROCK on a sheet baked from the rock frame (every frame the
--     rock, so the fixed down facing draws it);
--   * SPRITE_BOULDER on Polished's sheet as it is (its down frame is the
--     boulder).
--
-- The movement rows stay as they are: the push, the smash and DexNav read
-- the movement, not the sprite.  Gmarc's Gen 2 Voxel Mod builds a solid
-- model for objects on those two names (his StaticProps: a round boulder, a
-- lower rock with a cleft), so in 3D they stop being flat cards too.
local FieldRocks = {}

FieldRocks.SPRITE = "SPRITE_BOULDER_ROCK_FOSSIL"
FieldRocks.SOURCE = "boulder_rock_fossil.png"
FieldRocks.ROCK_FILE = "cart_rock.png"
FieldRocks.ROCK_FRAME = 1 -- the up frame
FieldRocks.FRAMES = 3 -- the source sheet's
-- Polished movement -> the sprite def the object wears.
FieldRocks.BY_MOVEMENT = {
  SPRITEMOVEDATA_SMASHABLE_ROCK = "SPRITE_ROCK",
  SPRITEMOVEDATA_STRENGTH_BOULDER = "SPRITE_BOULDER",
}

-- The rock sheet: 16 x 48, the source's rock frame in every frame.
function FieldRocks.bake(source, newImageData)
  local out = newImageData(16, 16 * FieldRocks.FRAMES)
  local top = FieldRocks.ROCK_FRAME * 16
  for frame = 0, FieldRocks.FRAMES - 1 do
    for y = 0, 15 do
      for x = 0, 15 do
        out:setPixel(x, frame * 16 + y, source:getPixel(x, top + y))
      end
    end
  end
  return out
end

-- The image path of a def copied from `base` onto `file` (beside the source).
local function beside(image, file)
  return (image:gsub(FieldRocks.SOURCE:gsub("%p", "%%%0") .. "$", file))
end

-- The two sprite defs (copies of Polished's) and the objects on them.
-- Returns the number of objects moved.  Running it twice changes nothing.
function FieldRocks.apply(sprites, maps)
  local base = sprites and sprites[FieldRocks.SPRITE]
  if not (base and type(base.image) == "string") then return 0 end
  local images = { SPRITE_ROCK = beside(base.image, FieldRocks.ROCK_FILE), SPRITE_BOULDER = base.image }
  for id, image in pairs(images) do
    local def = {}
    for k, v in pairs(base) do def[k] = v end
    def.id, def.image = id, image
    def.source = "cart:FieldRocks"  -- the cart's own entry (drivers/data.lua counts them apart)
    sprites[id] = def
  end
  local moved = 0
  for _, map in pairs(maps or {}) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      local want = FieldRocks.BY_MOVEMENT[obj.polishedMovement]
      if want and obj.sprite == FieldRocks.SPRITE then
        obj.sprite = want
        moved = moved + 1
      end
    end
  end
  return moved
end

-- Convert's step: the rock sheet beside the source in the cache.
function FieldRocks.convert(cache)
  local def = (cache:data("sprites") or {})[FieldRocks.SPRITE]
  local image = def and def.image
  if type(image) ~= "string" then return 0 end
  local source = love.image.newImageData(cache:assetPath(image))
  local baked = FieldRocks.bake(source, love.image.newImageData)
  cache:write((image:match("^(.*/)") or "") .. FieldRocks.ROCK_FILE, baked:encode("png"):getString())
  return 1
end

return FieldRocks
