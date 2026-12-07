-- Shamouti's Alolan Exeggutor, as tall as Polished draws it.
--
-- Playtest (2026-12-03): the Exeggutor blocking Shamouti Tunnel stood as a
-- 16x16 trunk without its crown, all green, in 2D and in 3D.  Polished draws
-- it with SPRITEMOVEDATA_ALOLAN_EXEGGUTOR (data/sprites/facings.asm,
-- FacingAlolanExeggutor0-3): seven tiles, the body's four ($00-$03, $04-$07
-- or $08-$0b, the sway's three poses) in the NEXT palette, the crown's
-- leaves ($0c $0d) a row of tiles over it and $0e behind the body's top
-- right, in the object's own.  CheckAlolanExeggutorPals
-- (engine/gfx/dynamic_pals.asm) loads PAL_OW_GREEN and PAL_OW_BROWN into
-- those two slots: green leaves on a brown trunk.  The cart drew the
-- sheet's first frame (Objects.NEAREST: STILL) in the object's green.
--
-- The cart builds the 16x24 frames from Polished's sheet (frame f at
-- y = 24 f, in the order of the facings: 0 and 2 the same) and hands the
-- engine the def with `frameHeight = 24`, so both the 2D renderer and
-- Gmarc's billboards draw it a tile taller, its feet where they were.  The
-- engine bakes one OBJ palette per sheet, so the def is `gbaArt` (drawn as
-- it is) and World:applySpritePalette is wrapped to bake the two
-- palettes, of the clock's period, into the sprite's image itself.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local AlolanExeggutor = {}

AlolanExeggutor.SPRITE = "SPRITE_ALOLAN_EXEGGUTOR"
AlolanExeggutor.W, AlolanExeggutor.H = 16, 24
AlolanExeggutor.IMAGE = "cart/alolan_exeggutor_tall.png"

-- Each facing: the body's first tile, and the crown's two tiles left to
-- right with their X flip.  $0e goes behind the body's top right only in
-- the facings that list it.
AlolanExeggutor.FACINGS = {
  { body = 0x00, crown = { { 0x0c }, { 0x0d } }, back = 0x0e },
  { body = 0x04, crown = { { 0x0c }, { 0x0d } } },
  { body = 0x00, crown = { { 0x0c }, { 0x0d } }, back = 0x0e },
  { body = 0x08, crown = { { 0x0d, true }, { 0x0c, true } } },
}

-- A source tile's pixel: tile t of a 16-wide sheet sits at ((t % 2) * 8,
-- floor(t / 2) * 8).
local function tileOrigin(t) return (t % 2) * 8, math.floor(t / 2) * 8 end

-- The frames as two layers: `shade[f][y][x]` the source's grey (nil where
-- nothing is drawn: OBJ colour 0) and `leaf[f][y][x]` true for the crown's
-- pixels.  `get(x, y)` reads the source sheet's grey (0..1, alpha 0 = nil).
function AlolanExeggutor.layers(get)
  local frames = {}
  for f, facing in ipairs(AlolanExeggutor.FACINGS) do
    local shade, leaf = {}, {}
    for y = 0, AlolanExeggutor.H - 1 do shade[y], leaf[y] = {}, {} end
    local function put(t, ox, oy, flip, isLeaf, under)
      local sx, sy = tileOrigin(t)
      for y = 0, 7 do
        for x = 0, 7 do
          local v = get(sx + (flip and 7 - x or x), sy + y)
          if v and v <= 0.83 and not (under and shade[oy + y][ox + x]) then
            shade[oy + y][ox + x] = v
            leaf[oy + y][ox + x] = isLeaf or nil
          end
        end
      end
    end
    -- OAM order: the body first, so it wins over $0e behind it.
    for i = 0, 3 do put(facing.body + i, (i % 2) * 8, 8 + math.floor(i / 2) * 8, false, false) end
    if facing.back then put(facing.back, 8, 8, false, true, true) end
    for i, c in ipairs(facing.crown) do put(c[1], (i - 1) * 8, 0, c[2], true) end
    frames[f] = { shade = shade, leaf = leaf }
  end
  return frames
end

-- The OBJ shade of a grey (SpriteRenderer's getObpImage): 2, 3 or 4.
local function slot(v) return v > 0.5 and 2 or v > 0.17 and 3 or 4 end

-- The baked sheet's pixels: `set(x, y, r, g, b, a)` over W x (H * frames),
-- body pixels in `body`'s colours, the crown's in `leaves`' (0-255 triples).
function AlolanExeggutor.bake(frames, body, leaves, set)
  for f, fr in ipairs(frames) do
    for y = 0, AlolanExeggutor.H - 1 do
      for x = 0, AlolanExeggutor.W - 1 do
        local v = fr.shade[y][x]
        local oy = (f - 1) * AlolanExeggutor.H + y
        if v then
          local col = (fr.leaf[y][x] and leaves or body)[slot(v)]
          set(x, oy, col[1] / 255, col[2] / 255, col[3] / 255, 1)
        else
          set(x, oy, 0, 0, 0, 0)
        end
      end
    end
  end
end

-- The def handed to the engine: Polished's, a tile taller, drawn as baked.
function AlolanExeggutor.tallDef(def, image)
  def.frameHeight = AlolanExeggutor.H
  def.frames = #AlolanExeggutor.FACINGS
  def.gbaArt = true
  def.image = image
  def.cartTallExeggutor = true
  return def
end

local function imageData(w, h, frames, body, leaves)
  local out = love.image.newImageData(w, h)
  AlolanExeggutor.bake(frames, body, leaves, function(x, y, ...) out:setPixel(x, y, ...) end)
  return out
end

function AlolanExeggutor.apply(mod, Log, cache)
  local data = mod.game and mod.game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local def = sprites and sprites[AlolanExeggutor.SPRITE]
  if not (def and type(def.image) == "string" and love and love.image and love.graphics) then
    return false, "no " .. AlolanExeggutor.SPRITE
  end
  local path = cache and cache.assetPath and cache:assetPath(def.image) or def.image
  local ok, src = pcall(love.image.newImageData, path)
  if not ok then ok, src = pcall(require("src.render.Assets").imageData, def.image) end
  if not (ok and src) then return false, "no sheet for " .. AlolanExeggutor.SPRITE end
  local sw, sh = src:getDimensions()
  local frames = AlolanExeggutor.layers(function(x, y)
    if x >= sw or y >= sh then return nil end
    local r, _, _, a = src:getPixel(x, y)
    if a == 0 then return nil end
    return r
  end)
  local W, H = AlolanExeggutor.W, AlolanExeggutor.H * #frames
  -- Before any palette: the plain greys (the engine bakes on spawn).
  -- (a composed asset: the engine's image cache takes a path)
  local grey = { { 255, 255, 255 }, { 168, 168, 168 }, { 88, 88, 88 }, { 0, 0, 0 } }
  local Assets = require("src.render.Assets")
  Assets.compose(AlolanExeggutor.IMAGE, function() return imageData(W, H, frames, grey, grey) end)
  AlolanExeggutor.tallDef(def, AlolanExeggutor.IMAGE)

  local World = require("src.world.gen2.World")
  local Palettes = require("src.world.gen2.Palettes")
  local okGbc, GbcPalette = pcall(require, "src.render.GbcPalette")
  local baked = {}
  local applySpritePalette = Patch.original(World, "applySpritePalette")
  Patch.wrap(World, "applySpritePalette", function(self, entity, ...)
    local r = applySpritePalette(self, entity, ...)
    local sd = entity and entity.spriteDef
    if not (sd and sd.cartTallExeggutor and entity.sprite and self.palettes) then return r end
    local daytime = self.daytime
      or Palettes.daytimeFor(self.map and self.map.def, self:hour(), self.flashUsed)
    local leaves = Palettes.spritePalette(self.palettes, daytime, sd, entity.def)
    -- the sprite's own palette (Polished's sprite header: PAL_OW_BROWN)
    local body = Palettes.spritePalette(self.palettes, daytime, sd, nil)
    if not (leaves and body) then return r end
    local mode = okGbc and GbcPalette.mode or "gbc"
    if okGbc and GbcPalette.resolve then leaves, body = GbcPalette.resolve(leaves), GbcPalette.resolve(body) end
    local key = ("%s|%s|%s"):format(tostring(daytime), tostring(Palettes.objectPaletteId(entity.def)), tostring(mode))
    if not baked[key] then baked[key] = love.graphics.newImage(imageData(W, H, frames, body, leaves)) end
    entity.sprite.image = baked[key]
    return r
  end)
  if Log then Log.say("alolan exeggutor: Shamouti's Exeggutor stands 16x24, green crown on a brown trunk") end
  return true
end

return AlolanExeggutor
