-- A mini (icons.lua's `mini`) cut out so it sits on any colour.
--
-- Polished's minis are drawn white inside: Togekiss's face, Lapras's shell,
-- the egg's spots are shade 0, the same white as the ground around them.
-- The ROM keeps them white with the 1bpp mask stored next to each mini
-- (MiniIconPointers' `dbas mini, mask, icon`; the importer writes it as
-- minis/polished/<name>_mask.png, src/polished/Dex.lua).  Clearing every
-- white pixel, as the cards used to, made those parts see-through, which
-- shows on the dark cards (the summary's header, the Pokedex, DexNav).
--
-- The cut: a pixel is opaque where the mask is set.  Without a mask (a
-- missing file, an `icon` used as the mini) only the white reached from the
-- 16x16 frame's edge is cleared (a 4-way flood fill), so the white the
-- outline encloses stays.
local MiniKey = {}

MiniKey.FRAME = 16

-- The mask's path for a mini's path ("…/minis/polished/x.png" ->
-- "…/minis/polished/x_mask.png"), nil for anything else.
function MiniKey.maskPath(path)
  if type(path) ~= "string" or not path:find("/minis/", 1, true) then return nil end
  if path:find("_mask%.png$") then return nil end
  local base = path:match("^(.*)%.png$")
  return base and (base .. "_mask.png") or nil
end

-- Which pixels of a w x h picture are opaque: opaque[y][x] (0-based).
--   white(x, y)  true where the mini is shade 0 (or already clear)
--   mask(x, y)   true where the mask is set, or nil without a mask
function MiniKey.opaque(w, h, white, mask)
  local out = {}
  for y = 0, h - 1 do
    local row = {}
    for x = 0, w - 1 do row[x] = mask and mask(x, y) or not white(x, y) end
    out[y] = row
  end
  if mask then return out end
  -- No mask: every frame is flooded from its own edge.
  local frame = MiniKey.FRAME
  for top = 0, h - 1, frame do
    local bottom = math.min(top + frame, h) - 1
    local stack = {}
    local function seed(x, y) if out[y][x] == false then out[y][x] = nil stack[#stack + 1] = { x, y } end end
    for x = 0, w - 1 do seed(x, top) seed(x, bottom) end
    for y = top, bottom do seed(0, y) seed(w - 1, y) end
    while #stack > 0 do
      local p = table.remove(stack)
      local x, y = p[1], p[2]
      if x > 0 then seed(x - 1, y) end
      if x < w - 1 then seed(x + 1, y) end
      if y > top then seed(x, y - 1) end
      if y < bottom then seed(x, y + 1) end
    end
    -- nil marked "reached from the edge": clear.  The white still false is
    -- enclosed: opaque.
    for y = top, bottom do
      for x = 0, w - 1 do
        if out[y][x] == nil then out[y][x] = false elseif out[y][x] == false then out[y][x] = true end
      end
    end
  end
  return out
end

-- The ImageData of `path` (resolved with `assetPath`) cut out, or nil.
function MiniKey.imageData(assetPath, path)
  local ok, pixels = pcall(love.image.newImageData, assetPath(path))
  if not ok then return nil end
  local w, h = pixels:getDimensions()
  local maskPath = MiniKey.maskPath(path)
  local maskData
  if maskPath then
    local okMask, m = pcall(love.image.newImageData, assetPath(maskPath))
    if okMask then
      local mw, mh = m:getDimensions()
      if mw >= w and mh >= h then maskData = m end
    end
  end
  local function white(x, y)
    local r, _, _, a = pixels:getPixel(x, y)
    return a < 0.5 or r > 0.99
  end
  local mask = maskData and function(x, y)
    local r, _, _, a = maskData:getPixel(x, y)
    return a >= 0.5 and r < 0.5
  end or nil
  local opaque = MiniKey.opaque(w, h, white, mask)
  pixels:mapPixel(function(x, y, r, g, b)
    if opaque[y][x] then return r, g, b, 1 end
    return 1, 1, 1, 0
  end)
  return pixels
end

-- The cut-out mini as an Image, cached per path (false when it won't load).
local cache = {}
function MiniKey.image(assetPath, path)
  if not path then return nil end
  local hit = cache[path]
  if hit ~= nil then return hit or nil end
  local data = MiniKey.imageData(assetPath, path)
  local img = data and love.graphics.newImage(data) or false
  if img then img:setFilter("nearest", "nearest") end
  cache[path] = img
  return img or nil
end

return MiniKey
