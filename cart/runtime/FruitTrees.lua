-- Polished's fruit trees as the engine draws them (gpicart's PC test).
--
-- A fruit tree in Polished is a tree block on the map and an object on it
-- (`fruittree_event`: SPRITE_BLANK_FRUIT, SPRITEMOVEDATA_FRUIT, the tree's
-- id - 1 in the radius byte) that draws only the fruit.  Its movement
-- function picks the facing every frame (SetFacingFruit,
-- engine/overworld/map_object_action.asm): FACING_PICKED_FRUIT when the
-- tree's flag in wFruitTreeFlags is set, else FACING_APRICORN for trees
-- before FIRST_BERRY_TREE and FACING_BERRY after.  Each facing is one tile
-- of the sheet's second frame at its own offset (data/sprites/facings.asm):
--
--   FACING_APRICORN      tile $05 at x 4, y 0
--   FACING_BERRY         tile $04 at x 3, y 10
--   FACING_PICKED_FRUIT  tile $07, which is blank: the bare tree
--
-- The engine draws an object as one 16x16 frame per facing and has no
-- per-tree state in the sprite.  So the cart bakes one sheet per facing
-- (Convert, from the cache's blank_fruit.png), gives each fruit object
-- the sheet for its kind on STILL (fixed facing), and swaps in the bare
-- sheet when the tree is picked: on spawn (World.pooledNpc) and right after
-- `fruittree` picks it (ScriptLink calls FruitTrees.refresh).  A patch of
-- an engine module: docs/dev/cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local FruitTrees = {}

FruitTrees.FIRST_BERRY_TREE = 8 -- constants/script_constants.asm
FruitTrees.SOURCE = "blank_fruit.png"
FruitTrees.SPRITE = "SPRITE_BLANK_FRUIT"
FruitTrees.TREE_SPRITE = "SPRITE_BALL_CUT_TREE" -- its second frame is the tree Cut fells
FruitTrees.KINDS = {
  APRICORN = { tile = 0x05, x = 4, y = 0 },
  BERRY = { tile = 0x04, x = 3, y = 10 },
  PICKED = {},
  -- The house's garden (Garden.lua): its plots have no tree
  -- block under them, so their sheets carry the tree: the cut
  -- tree's sheet's second frame, bare while it grows, with the fruit
  -- on it when ripe.
  GROWING = { base = 1, garden = true },
  -- Two fruits, one on each side of the crown, each ringed in the
  -- sheet's lightest shade so it reads against the leaves.
  GARDEN_APRICORN = { base = 1, garden = true, tile = 0x05, at = { { 1, 3 }, { 9, 1 } } },
  GARDEN_BERRY = { base = 1, garden = true, tile = 0x04, at = { { 1, 3 }, { 9, 1 } } },
  -- An empty plot (gpicart 2026-11-23: "the soils to plant are not seen
  -- when there is nothing"): a mound of soft soil, drawn in the sheet's
  -- own shades (FruitTrees.SOIL) and worn in the brown OW palette, so it
  -- reads on the field in 2D and stands as a low heap in 3D.
  SOIL = { soil = true, palette = "PAL_OW_BROWN", paletteId = 4 },
}
FruitTrees.ORDER = { "APRICORN", "BERRY", "PICKED", "GROWING", "GARDEN_APRICORN", "GARDEN_BERRY", "SOIL" }
-- The soft soil mound, bottom-aligned in the 16x16 frame: . is white
-- (colour 0), L the sheet's lightest shade, D its middle one, K its darkest.
FruitTrees.SOIL = {
  "....KKKKKKKK....",
  "..KKDDLDDDLDKK..",
  ".KDLDDDDLDDDDLK.",
  "KDDDDLDDDDDLDDDK",
  "KDLDDDDDLDDDDLDK",
  "KDDDLDDDDDLDDDDK",
  ".KDDDDDLDDDDLDK.",
  "..KKKKKKKKKKKK..",
}
FruitTrees.FRAMES = 3 -- the source sheet's; every frame of a baked sheet is the same

function FruitTrees.file(kind) return ("cart_fruit_%s.png"):format(kind:lower()) end
function FruitTrees.spriteName(kind) return "SPRITE_CART_FRUIT_" .. kind end

function FruitTrees.kindFor(tree)
  return (tree or 0) < FruitTrees.FIRST_BERRY_TREE and "APRICORN" or "BERRY"
end

-- The 8x8 tile `n` of a standing sheet: frame n // 4, laid out as
-- FacingStepDown0's four entries (y, x): (0,0) (0,8) (8,0) (8,8).
function FruitTrees.tileOrigin(n)
  local frame, i = math.floor(n / 4), n % 4
  return (i % 2) * 8, frame * 16 + math.floor(i / 2) * 8
end

-- One baked sheet: 16 x 48, white (the sheets carry no alpha; white is
-- colour 0), the kind's tile in every frame, clipped to the frame.  `tree`
-- is the cut tree's sheet, which the garden's kinds and the soil read.
function FruitTrees.bake(source, kind, newImageData, tree)
  local spec = FruitTrees.KINDS[kind]
  local out = newImageData(16, 16 * FruitTrees.FRAMES)
  out:mapPixel(function() return 1, 1, 1, 1 end)
  if spec.base then
    for frame = 0, FruitTrees.FRAMES - 1 do
      for y = 0, 15 do
        for x = 0, 15 do
          out:setPixel(x, frame * 16 + y, tree:getPixel(x, spec.base * 16 + y))
        end
      end
    end
  end
  if spec.soil then
    FruitTrees.drawSoil(tree, out)
  elseif spec.tile and spec.at then
    FruitTrees.overlay(source, out, spec)
  elseif spec.tile then
    local sx, sy = FruitTrees.tileOrigin(spec.tile)
    for frame = 0, FruitTrees.FRAMES - 1 do
      for dy = 0, 7 do
        for dx = 0, 7 do
          local x, y = spec.x + dx, spec.y + dy
          if x < 16 and y < 16 then
            out:setPixel(x, frame * 16 + y, source:getPixel(sx + dx, sy + dy))
          end
        end
      end
    end
  end
  return out
end

-- The source's non-white shades, lightest first.
function FruitTrees.shades(source)
  local seen, out = {}, {}
  for y = 0, source:getHeight() - 1 do
    for x = 0, source:getWidth() - 1 do
      local r, g, b, a = source:getPixel(x, y)
      local key = ("%.3f,%.3f,%.3f"):format(r, g, b)
      if not (r > 0.99 and g > 0.99 and b > 0.99) and not seen[key] then
        seen[key] = true
        out[#out + 1] = { r, g, b, a }
      end
    end
  end
  table.sort(out, function(p, q) return p[1] + p[2] + p[3] > q[1] + q[2] + q[3] end)
  return out
end

-- The soft soil mound (FruitTrees.SOIL) in every frame.
function FruitTrees.drawSoil(source, out)
  local shades = FruitTrees.shades(source)
  local n = #shades
  if n == 0 then return end
  local pick = { L = shades[1], D = shades[math.max(1, n - 1)], K = shades[n] }
  local top = 16 - #FruitTrees.SOIL
  for frame = 0, FruitTrees.FRAMES - 1 do
    for row, line in ipairs(FruitTrees.SOIL) do
      for x = 0, 15 do
        local c = pick[line:sub(x + 1, x + 1)]
        if c then out:setPixel(x, frame * 16 + top + row - 1, c[1], c[2], c[3], c[4]) end
      end
    end
  end
end

-- The garden's ripe sheets: the fruit tile's own pixels (white is colour
-- 0) at each of `spec.at`, ringed in the source's lightest non-white shade.
function FruitTrees.overlay(source, out, spec)
  local sx, sy = FruitTrees.tileOrigin(spec.tile)
  local function white(r, g, b) return r > 0.99 and g > 0.99 and b > 0.99 end
  local light, lr, lg, lb, la = -1
  local w, h = source:getWidth(), source:getHeight()
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local r, g, b, a = source:getPixel(x, y)
      if not white(r, g, b) and r + g + b > light then light, lr, lg, lb, la = r + g + b, r, g, b, a end
    end
  end
  local fruit = {}
  for dy = 0, 7 do
    for dx = 0, 7 do
      local r, g, b, a = source:getPixel(sx + dx, sy + dy)
      if not white(r, g, b) then fruit[#fruit + 1] = { dx, dy, r, g, b, a } end
    end
  end
  for frame = 0, FruitTrees.FRAMES - 1 do
    for _, at in ipairs(spec.at) do
      local mine = {}
      for _, p in ipairs(fruit) do mine[p[2] * 8 + p[1]] = true end
      for _, p in ipairs(fruit) do
        for oy = -1, 1 do
          for ox = -1, 1 do
            local dx, dy = p[1] + ox, p[2] + oy
            local x, y = at[1] + dx, at[2] + dy
            if not mine[dy * 8 + dx] and x >= 0 and y >= 0 and x < 16 and y < 16 and light >= 0 then
              out:setPixel(x, frame * 16 + y, lr, lg, lb, la)
            end
          end
        end
      end
      for _, p in ipairs(fruit) do
        local x, y = at[1] + p[1], at[2] + p[2]
        if x < 16 and y < 16 then out:setPixel(x, frame * 16 + y, p[3], p[4], p[5], p[6]) end
      end
    end
  end
end

-- Convert's step: the three sheets beside the source in the cache.
function FruitTrees.convert(cache)
  local sprites = cache:data("sprites") or {}
  local def = sprites[FruitTrees.SPRITE]
  local image = def and def.image
  if type(image) ~= "string" then return 0 end
  local source = love.image.newImageData(cache:assetPath(image))
  local tree = love.image.newImageData(cache:assetPath(sprites[FruitTrees.TREE_SPRITE].image))
  local dir = image:match("^(.*/)") or ""
  for _, kind in ipairs(FruitTrees.ORDER) do
    local baked = FruitTrees.bake(source, kind, love.image.newImageData, tree)
    cache:write(dir .. FruitTrees.file(kind), baked:encode("png"):getString())
  end
  return #FruitTrees.ORDER
end

-- The sprite defs (copies of SPRITE_BLANK_FRUIT on the baked sheets)
-- and the fruit objects.  Returns the number of trees.
function FruitTrees.apply(sprites, maps)
  local base = sprites and sprites[FruitTrees.SPRITE]
  if not (base and type(base.image) == "string") then return 0 end
  local treeDef = sprites[FruitTrees.TREE_SPRITE]
  for _, kind in ipairs(FruitTrees.ORDER) do
    local def = {}
    for k, v in pairs(base) do def[k] = v end
    def.id = FruitTrees.spriteName(kind)
    def.image = base.image:gsub(FruitTrees.SOURCE:gsub("%p", "%%%0") .. "$", FruitTrees.file(kind))
    local spec = FruitTrees.KINDS[kind]
    if spec.palette then def.palette, def.paletteId = spec.palette, spec.paletteId end
    if spec.garden and treeDef then def.palette, def.paletteId = treeDef.palette, treeDef.paletteId end
    sprites[def.id] = def
  end
  local trees = 0
  for _, map in pairs(maps or {}) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      local cmd = obj.command
      if obj.polishedMovement == "SPRITEMOVEDATA_FRUIT" and type(cmd) == "table" and cmd.op == "fruittree"
          and obj.cartFruitTree == nil then
        local tree = (cmd.args and cmd.args[1]) or cmd.tree
        obj.cartFruitTree = tree
        obj.cartFruitSprite = FruitTrees.spriteName(FruitTrees.kindFor(tree))
        obj.sprite = obj.cartFruitSprite
        obj.movement = 0x01 -- STILL: fixed facing
        trees = trees + 1
      end
    end
  end
  return trees
end

-- The sheet a tree object should wear now.
function FruitTrees.wanted(obj, picked)
  if picked then return FruitTrees.spriteName("PICKED") end
  return obj.cartFruitSprite
end

-- Puts the right sheet on one npc (World.sprites, the engine's renderer).
function FruitTrees.dress(world, npc, SpriteRenderer)
  local obj = npc and npc.def
  if not (obj and obj.cartFruitTree) then return end
  local picked = world:fruitTreePicked(obj.cartFruitTree)
  local want = FruitTrees.wanted(obj, picked)
  if npc.cartFruitShown == nil then npc.cartFruitShown = obj.cartFruitSprite end
  if npc.cartFruitShown == want then return end
  local def = world.sprites and world.sprites[want]
  if not def then return end
  npc.sprite = SpriteRenderer.new(def, npc.id)
  npc.cartFruitShown = want
  if world.applySpritePalette then world:applySpritePalette(npc) end
end

-- Every fruit tree on the current map.
function FruitTrees.refresh(world)
  local SpriteRenderer = require("src.render.SpriteRenderer")
  for _, npc in ipairs(world and world.npcs or {}) do FruitTrees.dress(world, npc, SpriteRenderer) end
end

-- The patch: a pooled tree is dressed whenever it is handed out.
function FruitTrees.patch(World)
  local pooled = Patch.original(World, "pooledNpc")
  Patch.wrap(World, "pooledNpc", function(self, mapId, obj, ...)
    local npc = pooled(self, mapId, obj, ...)
    if npc and obj and obj.cartFruitTree then
      FruitTrees.dress(self, npc, require("src.render.SpriteRenderer"))
    end
    return npc
  end)
end

return FruitTrees
