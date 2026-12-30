-- Polished's Pokemon in Papermon's battle scenes (docs/dev/papermon.md):
-- what its scene asks of a picture, answered from Polished's data.
-- compat/Papermon.lua finds the tables; everything here changes them.
--
--   * sizes: Papermon stands a Pokemon at its Pokedex height, from Crystal's
--     dex.  Polished's new species are not there (a Happiny as big as a
--     Rhyperior), and a form took the plain species' height;
--   * gaps: Papermon leaves a picture that already has its page clear as it
--     is, so the white between a tail and the body stayed on.  They are the
--     gaps already listed for the other 3D mod (VoxelBattle.PIC_GAPS).  The
--     player's own back picture is the other way round: its white was clear;
--   * the animated Black/White sprites: asked by national number, and not
--     asked at all for a form or a species those games do not have, so
--     Polished's picture stays.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local VoxelBattle = require(ROOT .. "compat.VoxelBattle")
local Info = require(ROOT .. "ui.pokedex.Info")
local PapermonPics = {}

PapermonPics.SIDES = { own = "player", foe = "enemy" }

-- ------------------------------------------------------------ sizes

-- A species' height in metres from Polished's dex, the form's own when it
-- has one; nil without an entry.
function PapermonPics.metres(dex, species, form)
  local entry = Info.entry(dex, species, form)
  local decimetres = entry and tonumber(entry.height)
  return decimetres and decimetres > 0 and decimetres / 10 or nil
end

-- `size` is Papermon's: fit(side, species, box) scales a picture and asks
-- height(species), which knows no form.  `monOf(side)` is the battler.
function PapermonPics.installSizes(size, dex, monOf, formOf)
  if size.gleaming then return false end
  size.gleaming = true
  local fit, height = size.fit, size.height
  local form
  size.height = function(species) return PapermonPics.metres(dex, species, form) or height(species) end
  size.fit = function(side, species, box)
    form = species and formOf(monOf(side == size.own and PapermonPics.SIDES.own or PapermonPics.SIDES.foe))
    local ok, scale = pcall(fit, side, species, box)
    form = nil
    if not ok then error(scale, 0) end
    return scale
  end
  return true
end

-- ------------------------------------------------------------ gaps

-- The path the battle screen read `drawable` from, or nil.
function PapermonPics.pathOf(state, drawable)
  for path, image in pairs(state and state.picCache or {}) do
    if image == drawable then return path end
  end
end

-- `data` (an ImageData) with the gaps of `key` clear; false when it lists
-- none, or its page is not clear yet (Papermon cuts it then).
function PapermonPics.cutGaps(data, key)
  local w, h = data:getDimensions()
  local _, _, _, corner = data:getPixel(0, 0)
  if corner > 0 or not VoxelBattle.seedsFor(key, w, h) then return false end
  local mask = VoxelBattle.addGaps({}, w, h, function(x, y) return data:getPixel(x, y) end, key)
  for at in pairs(mask) do data:setPixel(at % w, math.floor(at / w), 1, 1, 1, 0) end
  return next(mask) ~= nil
end

-- The player's own back picture has all its white clear, the face and the
-- hand too: the clear pixels not joined to the top or the sides go white
-- (it is cut at the waist, so what touches the bottom is the body).
function PapermonPics.fillBody(data)
  local w, h = data:getDimensions()
  local page, queue = {}, {}
  local function add(x, y)
    if x < 0 or y < 0 or x >= w or y >= h or page[y * w + x] then return end
    local _, _, _, a = data:getPixel(x, y)
    if a > 0 then return end
    page[y * w + x] = true
    queue[#queue + 1] = { x, y }
  end
  for x = 0, w - 1 do add(x, 0) end
  for y = 0, h - 1 do add(0, y) add(w - 1, y) end
  while #queue > 0 do
    local at = table.remove(queue)
    add(at[1] + 1, at[2]) add(at[1] - 1, at[2]) add(at[1], at[2] + 1) add(at[1], at[2] - 1)
  end
  data:mapPixel(function(x, y, r, g, b, a)
    if a == 0 and not page[y * w + x] then return 1, 1, 1, 1 end
    return r, g, b, a
  end)
end

-- An image's pixels.
local function pixelsOf(image)
  local G = love.graphics
  local w, h = image:getDimensions()
  local canvas = G.newCanvas(w, h, { dpiscale = 1 })
  G.push("all")
  local ok, data = pcall(function()
    G.setCanvas(canvas)
    G.origin()
    G.setScissor()
    G.setShader()
    G.clear(0, 0, 0, 0)
    G.setBlendMode("replace", "premultiplied")
    G.setColor(1, 1, 1, 1)
    G.draw(image, 0, 0)
    G.setCanvas()
    return canvas:newImageData()
  end)
  G.pop()
  canvas:release()
  if not ok then error(data, 0) end
  return data
end

-- `drawable` as the scene should show it, or nil to leave it to Papermon.
function PapermonPics.cut(state, drawable)
  local trainer = state and drawable == state.playerBackImage and not state.playerBackTrueColor
  local key = not trainer and VoxelBattle.picKey(PapermonPics.pathOf(state, drawable)) or nil
  if not trainer and not VoxelBattle.seedsFor(key, drawable:getDimensions()) then return nil end
  local data = pixelsOf(drawable)
  local changed = trainer
  if trainer then PapermonPics.fillBody(data) else changed = PapermonPics.cutGaps(data, key) end
  local image = changed and love.graphics.newImage(data) or nil
  data:release()
  if image then image:setFilter("nearest", "nearest") end
  return image
end

-- Papermon keeps the pictures it cut in cutouts[back][drawable]; one it has
-- not looked at yet is asked here first.  It lets go of what it keeps, and
-- then asks again.
function PapermonPics.installGaps(cutouts, stateOf)
  for _, bucket in pairs(cutouts) do
    setmetatable(bucket, { __index = function(kept, drawable)
      local ok, image = pcall(PapermonPics.cut, stateOf(), drawable)
      if not (ok and image) then return nil end
      rawset(kept, drawable, image)
      return image
    end })
  end
end

-- ------------------------------------------------------------ animated sprites

-- Its animated sprites by national number; `formOf(mon)` names a form.
function PapermonPics.installSprites(animated, formOf)
  for side in pairs(PapermonPics.SIDES) do
    local sprite = animated[side]
    local update = sprite.update
    sprite.update = function(mon, species, frame, data)
      local def = data and data.pokemon and data.pokemon[species]
      local n = VoxelBattle.national(species, def, formOf(mon))
      if not n then return false end
      return update(mon, species, frame, { pokemon = { [species] = { dex = n } } })
    end
  end
end

return PapermonPics
