-- Playtest (2026-11-17): in 3D the carpets' ends came out wrong: the
-- bottom row of a doormat drew its top border again across the middle, a
-- rug's right edge drew its left one.
--
-- Polished draws one tile in several places flipped (a carpet's four
-- corners are one tile), and the cart's tilesets keep the flips in each
-- tile's attributes (Tilesets.lua), as Crystal's, for the renderer to apply.
-- Gmarc's mod textures the 3D map from the sheet as stored
-- (TerrainAtlas.forGoldMap: each tile recoloured through its palette) and
-- never reads the flips, so every flipped tile stood unflipped.
--
-- The cart builds that atlas itself, the same way with each tile's flips
-- applied, for the cart's tilesets (those whose records carry
-- `sources`); every tile id of a cart tileset is one (source tile,
-- attributes) pair, so the atlas holds each tile as the 2D map shows it.
-- The models' voxels take their colours from the same atlas, so the cart's
-- models no longer mirror their pixels by hand (VoxelProps, VoxelHouses),
-- and pick unflipped ids for the plain tiles (VoxelShapes.models).
local VoxelAtlas = {}

-- The pixel of the stored tile that shows at (x, y) of tile `a`'s slot.
function VoxelAtlas.sourcePixel(a, x, y)
  if a and a.xFlip then x = 7 - x end
  if a and a.yFlip then y = 7 - y end
  return x, y
end

local function colorsKey(colors)
  local parts = {}
  for i = 1, 4 do
    local c = colors and colors[i]
    parts[i] = c and (tostring(c[1]) .. "," .. tostring(c[2]) .. "," .. tostring(c[3])) or "-"
  end
  return table.concat(parts, ";")
end

local cache = {}
local animated = {}

local strips
function VoxelAtlas.invalidate() cache, animated, strips = {}, {}, {} end

-- The coloured atlas of `map` under the 8 palettes `bgSet`, flips applied:
-- the image and its pixels, or nil.
function VoxelAtlas.bake(map, bgSet, deps)
  local tset = map and map.tileset
  if not (tset and tset.image and tset.tilePalettes and tset.sources and bgSet) then return nil end
  local GbcPalette, TileRenderer, Assets = deps.GbcPalette, deps.TileRenderer, deps.Assets
  local resolved, parts = {}, {}
  for i = 1, 8 do
    resolved[i] = GbcPalette.resolve(bgSet[i])
    parts[i] = colorsKey(resolved[i])
  end
  local key = tset.image .. "#" .. tostring(GbcPalette.mode or "gbc") .. "#" .. table.concat(parts, "#")
  local hit = cache[key]
  if hit ~= nil then
    if hit then return hit.image, hit.data, key end
    return nil
  end
  local ok, image, data = pcall(function()
    local src = Assets.imageData(tset.image)
    local iw, ih = src:getDimensions()
    local perRow = tset.tilesPerRow or 16
    local out = love.image.newImageData(iw, ih)
    for t = 0, (iw / 8) * (ih / 8) - 1 do
      local colors = resolved[tset.tilePalettes[t + 1] or 1] or resolved[1]
      local a = tset.tileAttrs and tset.tileAttrs[t + 1]
      local sx, sy = (t % perRow) * 8, math.floor(t / perRow) * 8
      for y = 0, 7 do
        for x = 0, 7 do
          local fx, fy = VoxelAtlas.sourcePixel(a, x, y)
          local r, g, b, al = src:getPixel(sx + fx, sy + fy)
          r, g, b, al = TileRenderer.recolorSample(r, g, b, al, colors)
          out:setPixel(sx + x, sy + y, r, g, b, al)
        end
      end
    end
    local img = love.graphics.newImage(out)
    img:setFilter("nearest", "nearest")
    return img, out
  end)
  if not ok then
    cache[key] = false
    return nil
  end
  cache[key] = { image = image, data = data, resolved = resolved }
  return image, data, key
end

-- Polished's tile animations in the 3D atlas (docs/dev/tile-anims-plan.md):
-- a copy of the baked atlas with each animated slot rewritten for the
-- engine's 0-7 timer (World.animTimer, one tick a pass of the program), so
-- the 3D ground moves with the 2D map.  The buffer scrolls (`anim.frames`)
-- roll the slot's own baked pixels, as the mod's TerrainAtlas does for
-- Crystal; the copied tiles (`cartAnim`) draw row `timer` of their 8-row
-- strip (TileAnims.buildStrip: already flipped), coloured like the bake.
local SCROLL_H = { [0] = 0, 1, 2, 3, 2, 1, 0, -1 }

local function patchScroll(out, base, tile, perRow, scroll, timer)
  local dx, dy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
  local ox = ((scroll.h or 0) > 0) and SCROLL_H[timer] or 0
  local oy = timer * (scroll.v or 0)
  for y = 0, 7 do
    for x = 0, 7 do
      out:setPixel(dx + (x + ox) % 8, dy + (y + oy) % 8, base:getPixel(dx + x, dy + y))
    end
  end
end

local function patchStrip(out, strip, tile, perRow, colors, row, recolor)
  local dx, dy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
  for y = 0, 7 do
    for x = 0, 7 do
      local r, g, b, a = strip:getPixel(x, (row - 1) * 8 + y)
      out:setPixel(dx + x, dy + y, recolor(r, g, b, a, colors))
    end
  end
end

-- The animated atlas for `key` (VoxelAtlas.bake's) at `timer`, or nil when
-- the tileset animates nothing.  `stripOf(path)` gives a strip's ImageData;
-- `rowOf(layer, timer)` (optional) the strip row a cart layer shows, the
-- engine's World:animRow with the cart's gates (compat/TileAnimLayers.lua).
function VoxelAtlas.animate(tset, key, timer, deps, stripOf, rowOf)
  local hit = cache[key]
  local scrolls = tset.anim and tset.anim.frames
  if not (hit and hit.data and ((scrolls and #scrolls > 0) or tset.cartAnim)) then return nil end
  local entry = animated[key]
  if not entry then
    local w, h = hit.data:getDimensions()
    local data = love.image.newImageData(w, h)
    data:paste(hit.data, 0, 0, 0, 0, w, h)
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    entry = { data = data, image = image }
    animated[key] = entry
  end
  timer = (timer or 0) % 8
  local rows, sig = {}, { timer }
  for i, layer in ipairs(tset.cartAnim or {}) do
    rows[i] = rowOf and rowOf(layer, timer) or timer + 1
    sig[#sig + 1] = rows[i]
  end
  sig = table.concat(sig, ",")
  if entry.sig == sig then return entry.image end
  local perRow = tset.tilesPerRow or 16
  for _, row in ipairs(scrolls or {}) do
    if row.scroll and row.tile then patchScroll(entry.data, hit.data, row.tile, perRow, row.scroll, timer) end
  end
  local recolor = deps.TileRenderer.recolorSample
  for i, layer in ipairs(tset.cartAnim or {}) do
    local strip = stripOf(layer.sheet)
    local colors = hit.resolved[tset.tilePalettes[layer.tile + 1] or 1] or hit.resolved[1]
    if strip then patchStrip(entry.data, strip, layer.tile, perRow, colors, rows[i], recolor) end
  end
  entry.image:replacePixels(entry.data)
  entry.sig = sig
  return entry.image
end

-- The engine's tile timer (World.animTimer).  The mod binds the running
-- world to its FlowerAnimation before every gold atlas (Gen2.goldAtlas),
-- and FlowerAnimation.timer reads it; src.core.Game is the class, not the
-- running game, so it has no world to read.
function VoxelAtlas.timer(V)
  local ok, Flower = pcall(V.require, "FlowerAnimation")
  if not (ok and type(Flower) == "table" and type(Flower.timer) == "function") then return 0 end
  local okT, t = pcall(Flower.timer)
  return okT and type(t) == "number" and t or 0
end

-- The strip row a cart layer shows on the running world (its animRow, which
-- the cart wraps for the gates), else the timer's.
function VoxelAtlas.rowOf(layer, timer)
  local world = VoxelAtlas.world
  if not (world and world.animRow) then return timer + 1 end
  local ok, row = pcall(world.animRow, world, { kind = "cart-strip", gate = layer.gate, fast = layer.fast, frames = layer.frames or 8 })
  return ok and type(row) == "number" and row or timer + 1
end

strips = {}
function VoxelAtlas.strip(deps)
  return function(path)
    local hit = strips[path]
    if hit == nil then
      local ok, data = pcall(deps.Assets.imageData, path)
      hit = ok and data or false
      strips[path] = hit
    end
    return hit or nil
  end
end

-- Wraps the mod's TerrainAtlas.forGoldMap (V: the mod's exported lib).
function VoxelAtlas.install(V)
  local ok, TerrainAtlas = pcall(V.require, "TerrainAtlas")
  if not (ok and type(TerrainAtlas) == "table" and type(TerrainAtlas.forGoldMap) == "function") then return false end
  if TerrainAtlas.cartFlipsWrapped then return true end
  local okD, deps = pcall(function()
    return { GbcPalette = require("src.render.GbcPalette"), TileRenderer = require("src.render.TileRenderer"),
      Assets = require("src.render.Assets") }
  end)
  if not okD then return false end
  if type(deps.Assets.register) == "function" then pcall(deps.Assets.register, VoxelAtlas.invalidate) end
  local original = TerrainAtlas.forGoldMap
  TerrainAtlas.forGoldMap = function(map, bgSet)
    local tset = map and map.tileset
    if not (tset and tset.sources and love and love.image and love.image.newImageData) then
      return original(map, bgSet)
    end
    local image, _, key = VoxelAtlas.bake(map, bgSet, deps)
    if not image then return original(map, bgSet) end
    -- The cart animates its own tilesets (VoxelAtlas.animate), off the
    -- engine's clock; the mod's TerrainAtlas.animate is not asked.
    local okA, moving = pcall(VoxelAtlas.animate, tset, key, VoxelAtlas.timer(V), deps, VoxelAtlas.strip(deps),
      VoxelAtlas.rowOf)
    return okA and moving or image
  end
  -- The running world, for the cart layers' rows: the mod hands it to
  -- Gen2.goldAtlas right before it asks forGoldMap.
  local okG, Gen2 = pcall(V.require, "Gen2")
  if okG and type(Gen2) == "table" and type(Gen2.goldAtlas) == "function" and not Gen2.cartWorldWrapped then
    local goldAtlas = Gen2.goldAtlas
    Gen2.goldAtlas = function(world, ...)
      VoxelAtlas.world = world
      return goldAtlas(world, ...)
    end
    Gen2.cartWorldWrapped = true
  end
  TerrainAtlas.cartFlipsWrapped = true
  return true
end

return VoxelAtlas
