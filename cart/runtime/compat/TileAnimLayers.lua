-- Polished's copied tiles in the 2D map (docs/dev/tile-anims-plan.md, PR 2).
--
-- The engine draws a tileset's animated cells from World:animLayers, which
-- knows only Crystal's routines.  The converted tilesets list Polished's
-- copied tiles in `cartAnim` ({ tile, sheet }, TileAnims.lua): each sheet is
-- an 8-row strip, one row per value of the engine's 0-7 timer, already
-- flipped.  The wrap adds them as layers of a kind the engine does not
-- name, which World:animRow reads as `timer + 1`: one strip row a pass.
--
-- PR 3: a gated layer (the spinner, Ilex's trees: TileAnims.GATE) has a
-- ninth row, what the tile shows while its gate is shut; the animRow wrap
-- answers that row then.  The 3D atlas asks the same animRow
-- (compat/VoxelAtlas.lua), so both views follow the gate.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local TileAnimLayers = {}

TileAnimLayers.KIND = "cart-strip"

-- The engine's layers for `tileset` with the cart's added: { [tile] = layer }.
function TileAnimLayers.layers(base, tileset)
  local cart = tileset and tileset.cartAnim
  if not cart then return base end
  local out = {}
  for tile, layer in pairs(base or {}) do out[tile] = layer end
  for _, entry in ipairs(cart) do
    out[entry.tile] = { kind = TileAnimLayers.KIND, sheet = entry.sheet, frames = entry.frames or 8,
      gate = entry.gate, fast = entry.fast }
  end
  return out
end

-- Whether a gate is open on `world`: the spinner while the player spins
-- (SpinTiles.lua's `cartSpinning`), the trees while the forest is restless
-- (Polished's ENGINE_HAVE_EXAMINED_GS_BALL, set by Kurt's GS Ball scene and
-- cleared at the shrine), the park's lamps in the evening and at night.
TileAnimLayers.GATES = {
  spinning = function(world) return world.cartSpinning ~= nil end,
  restless = function(world)
    local ok, on = pcall(function() return world:engineFlag(world:engineFlagId("ENGINE_HAVE_EXAMINED_GS_BALL")) end)
    return ok and on and true or false
  end,
  night = function(world)
    local period = world.tod or world.daytime
    return period == "NITE" or period == "EVE"
  end,
}

-- The strip row of a layer that moves within a pass of its program
-- (TileAnims.FAST): the eight rows spread over the engine's clock, which
-- counts the pass's frames.
function TileAnimLayers.fastRow(world)
  local def = world.map and world.map.def
  local tileset = def and world.tilesets and world.tilesets[def.tileset]
  local period = tileset and tileset.anim and tileset.anim.period
  if not period then return 1 end
  return math.floor((world.animClock or 0) * 8 / period) % 8 + 1
end

-- The strip row a layer shows: a shut gate's idle row, else its own.
function TileAnimLayers.row(world, layer, row)
  if not (layer and layer.kind == TileAnimLayers.KIND) then return row end
  if layer.gate then
    local open = TileAnimLayers.GATES[layer.gate]
    if not (open and open(world)) then return layer.frames end
  end
  return layer.fast and TileAnimLayers.fastRow(world) or row
end

-- PR 3: the 2D map border.  The engine animates a border block's water
-- only for Crystal's AnimateWaterTile (World:borderWaterFrame, one tile, a
-- 4-row sheet), so a converted tileset's border stood still beside its
-- moving water.  The wraps hand the engine a border "frame" naming the cart
-- layers the border block draws and the strip row (timer + 1) as its row,
-- which keys the engine's border bakes (eight of them, World:borderRows);
-- BorderFill.bake draws the block as before and the cart draws the layers'
-- rows over their cells.  The row is a token: the strip row (timer + 1)
-- plus 8 for an open gate, so a restless forest's border trees get bakes
-- of their own (TileAnimLayers.borderToken).

-- The cart layers the border block of `def` draws: { { tile, sheet, frames,
-- gate } ... }, or nil.
function TileAnimLayers.borderLayers(def, tileset, BorderFill)
  local cart = tileset and tileset.cartAnim
  if not cart then return nil end
  local fill = BorderFill.fillBlock(def)
  if fill == false then return nil end
  local block = tileset.blocks and tileset.blocks[BorderFill.blockFor(0, fill) + 1]
  if not block then return nil end
  local drawn = {}
  for i = 1, 16 do drawn[block[i] or 0] = true end
  local out = nil
  for _, layer in ipairs(cart) do
    if drawn[layer.tile] then
      out = out or {}
      out[#out + 1] = layer
    end
  end
  return out
end

-- Draws `frame.cart`'s rows over the cells of `canvas` (a 32x32 bake of the
-- block `block`) that hold them.  `slotOf(tile)` the tile's palette slot;
-- `use(set, fn)` draws fn under a palette set (GbcPalette.with).
-- A border bake's row token on `world`: the strip row `row` (1-8), plus 8
-- when a gate one of `layers` sits behind is open.
function TileAnimLayers.borderToken(world, layers, row)
  for _, layer in ipairs(layers) do
    local open = layer.gate and TileAnimLayers.GATES[layer.gate]
    if open and open(world) then return row + 8 end
  end
  return row
end

function TileAnimLayers.drawBorder(canvas, block, frame, image, slotOf, bgSet, use)
  local G = love.graphics
  G.push("all")
  G.setScissor()
  G.setCanvas(canvas)
  G.origin()
  G.setColor(1, 1, 1, 1)
  for _, layer in ipairs(frame.cart) do
    local frames = layer.frames or 8
    local row = (frame.row - 1) % 8 + 1
    if layer.gate and frame.row <= 8 then row = frames end
    local sheet = image(layer.sheet)
    if sheet then
      local quad = G.newQuad(0, (row - 1) * 8, 8, 8, 8, frames * 8)
      local function cells()
        for i = 0, 15 do
          if (block[i + 1] or 0) == layer.tile then G.draw(sheet, quad, (i % 4) * 8, math.floor(i / 4) * 8) end
        end
      end
      local set = bgSet and bgSet[slotOf(layer.tile)]
      if set then use(set, cells) else cells() end
    end
  end
  G.pop()
end

function TileAnimLayers.applyBorder(World)
  local okB, BorderFill = pcall(require, "src.world.gen2.BorderFill")
  if not (okB and type(BorderFill) == "table" and BorderFill.bake and BorderFill.fillBlock
      and BorderFill.blockFor and World.borderWaterFrame and World.borderRows) then
    return false
  end
  local borderWaterFrame = Patch.original(World, "borderWaterFrame")
  Patch.wrap(World, "borderWaterFrame", function(self, def, tileset, row, ...)
    local frame = borderWaterFrame(self, def, tileset, row, ...)
    if frame then return frame end
    local layers = TileAnimLayers.borderLayers(def, tileset, BorderFill)
    if not layers then return nil end
    return { cart = layers, row = row or TileAnimLayers.borderToken(self, layers, (self.animTimer or 0) % 8 + 1) }
  end)
  local borderRows = Patch.original(World, "borderRows")
  Patch.wrap(World, "borderRows", function(self, mapId, ...)
    local def = self.maps and self.maps[mapId]
    local tileset = def and self.tilesets and self.tilesets[def.tileset]
    local frame = tileset and self:borderWaterFrame(def, tileset)
    if not (frame and frame.cart) then return borderRows(self, mapId, ...) end
    local first = (self.animTimer or 0) % 8
    local rows = {}
    for i = 0, 7 do rows[#rows + 1] = TileAnimLayers.borderToken(self, frame.cart, (first + i) % 8 + 1) end
    return rows
  end)
  local bake = Patch.original(BorderFill, "bake")
  Patch.wrap(BorderFill, "bake", function(atlas, tileset, blockId, bgSet, waterFrame, ...)
    local canvas = bake(atlas, tileset, blockId, bgSet, waterFrame, ...)
    if not (canvas and waterFrame and waterFrame.cart) then return canvas end
    local block = tileset.blocks and tileset.blocks[(blockId or 0) + 1]
    local GbcPalette = require("src.render.GbcPalette")
    local Assets = require("src.render.Assets")
    local colored = bgSet and tileset.tilePalettes and GbcPalette.available()
    pcall(TileAnimLayers.drawBorder, canvas, block or {}, waterFrame, function(path)
      local ok, img = pcall(Assets.image, path)
      return ok and img or nil
    end, function(tile) return tileset.tilePalettes[tile + 1] or 1 end, colored and bgSet or nil, GbcPalette.with)
    return canvas
  end)
  return true
end

function TileAnimLayers.apply()
  local World = require("src.world.gen2.World")
  local animLayers = Patch.original(World, "animLayers")
  Patch.wrap(World, "animLayers", function(self, tileset, ...)
    return TileAnimLayers.layers(animLayers(self, tileset, ...), tileset)
  end)
  local animRow = Patch.original(World, "animRow")
  Patch.wrap(World, "animRow", function(self, layer, ...)
    return TileAnimLayers.row(self, layer, animRow(self, layer, ...))
  end)
  TileAnimLayers.applyBorder(World)
  return true
end

return TileAnimLayers
