-- The text box as a card (docs/dev/text-box-plan.md, PR 1).
--
-- Every bordered box the engine draws (the dialogue box, yes/no, the lists,
-- the marts, the PC, the battle's boxes) goes through one function,
-- Font.drawBox, straight or through Chrome.box / Chrome.paletteBox.  With
-- the FRAME option on "Gleaming" (stored as 0, the default) that function
-- draws a card instead of Polished's frame tiles: white, rounded corners, a
-- thin navy outline and a soft shadow, all inside the box's tile rectangle,
-- with the world showing at the corners.  FRAME 1-8 keep Polished's frames.
--
-- The cart's tile screens (Party, the relearner, the EV editor...) paint
-- their frame from tiles: on "Gleaming" they get the card's outline as
-- eight tiles (BoxCard.frameImage), through ui/Gbc.lua's "frame" source.
--
-- The "more" arrow of the dialogue box is the card's blue triangle.
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")

local BoxCard = {}

-- The card's colours (the mock-ups of the plan; the outline is the phone
-- bar's navy).  The fill is pure white, not the mock-ups' 248: the engine
-- prints most boxes' text through the box palette, which paints its colour
-- 0 (white) behind every string, and a 248 card showed those as white
-- rectangles (seen in the battle's boxes).
BoxCard.FILL = { 255, 255, 255 }
BoxCard.OUTLINE = { 32, 36, 56 }
BoxCard.SHADOW = { 150, 156, 176 }
BoxCard.ARROW = { 40, 80, 184 }

-- save.options.frame: 0 is the card, 1-8 Polished's frames.
BoxCard.GLEAMING = 0
BoxCard.FRAMES = 8

-- The rounded corner, radius 4, row by row from the card's edge: how many
-- pixels are clear before the outline starts (OUTER) and before the fill
-- starts inside the outline (INNER, counted from the outline's inside).
BoxCard.OUTER = { 3, 1, 1 }
BoxCard.INNER = { 2, 1 }

BoxCard.state = { game = nil, palette = nil }

-- ------------------------------------------------------------ pure parts

-- The frame option, 0-8 (nil and junk read as the card).
function BoxCard.frame(options)
  local f = type(options) == "table" and tonumber(options.frame) or nil
  if not f then return BoxCard.GLEAMING end
  f = math.floor(f)
  if f < 0 or f > BoxCard.FRAMES then return BoxCard.GLEAMING end
  return f
end

function BoxCard.isCard(options) return BoxCard.frame(options) == BoxCard.GLEAMING end

-- The next frame value, wrapping 0..8.
function BoxCard.step(frame, delta)
  local n = BoxCard.FRAMES + 1
  return ((math.floor(tonumber(frame) or 0) + (delta or 1)) % n + n) % n
end

-- The option's value as OPTIONS shows it.
function BoxCard.label(frame)
  if frame == BoxCard.GLEAMING then return "Gleaming" end
  return ("Type %d"):format(frame)
end

-- The card in a box's tile rectangle, in pixels: inset 2 from the top and
-- left, 4 from the right and bottom (1 of them is the shadow).
function BoxCard.rect(tx, ty, tw, th)
  return tx * 8 + 2, ty * 8 + 2, tw * 8 - 5, th * 8 - 5
end

-- The rows of a rounded shape (x, y, w, h) as rectangles {x, y, w, h}:
-- `insets` says how far in each corner row starts.
function BoxCard.rows(x, y, w, h, insets)
  local out = {}
  local n = #insets
  if w <= 2 * n or h <= 2 * n then
    out[1] = { x, y, w, h }
    return out
  end
  for r = 1, n do
    local i = insets[r]
    out[#out + 1] = { x + i, y + r - 1, w - 2 * i, 1 }
    out[#out + 1] = { x + i, y + h - r, w - 2 * i, 1 }
  end
  out[#out + 1] = { x, y + n, w, h - 2 * n }
  return out
end

-- The colours of a card drawn over `palette` (a box's GBC palette, colour
-- 0 the paper, 3 the ink) or `fill`, in COLOR mode `mode`: the card's own
-- white and navy unless the screen tints its boxes, and the four shades in
-- the grey modes.
local function same(a, b)
  return type(a) == "table" and type(b) == "table" and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end
function BoxCard.colours(palette, fill, mode, resolved)
  if mode and mode ~= "gbc" and type(resolved) == "table" and resolved[4] then
    return { fill = resolved[1], outline = resolved[4], shadow = resolved[2] }
  end
  local paper = (type(palette) == "table" and palette[1]) or (type(fill) == "table" and fill) or nil
  local ink = type(palette) == "table" and palette[4] or nil
  local out = { fill = BoxCard.FILL, outline = BoxCard.OUTLINE, shadow = BoxCard.SHADOW }
  if paper and paper[1] and not same(paper, { 255, 255, 255 }) then out.fill = paper end
  if ink and ink[1] and not same(ink, { 0, 0, 0 }) then out.outline = ink end
  return out
end

-- The eight frame tiles (┌ ─ ┐ │ ┃ └ ━ ┘, Polished's order) of the card's
-- outline, as rows of 64 characters: '#' outline, '.' fill, ' ' clear.
-- Drawn as a 24x24 card cut into its corners and edges.
function BoxCard.frameRows()
  local grid = {}
  for y = 0, 23 do
    grid[y] = {}
    for x = 0, 23 do grid[y][x] = " " end
  end
  local function paint(rects, ch)
    for _, r in ipairs(rects) do
      for y = r[2], r[2] + r[4] - 1 do
        for x = r[1], r[1] + r[3] - 1 do grid[y][x] = ch end
      end
    end
  end
  -- The 3x3-tile box's card, without its shadow (a tile screen's palette
  -- has no shadow colour).
  local x, y, w, h = BoxCard.rect(0, 0, 3, 3)
  paint(BoxCard.rows(x, y, w, h, BoxCard.OUTER), "#")
  paint(BoxCard.rows(x + 1, y + 1, w - 2, h - 2, BoxCard.INNER), ".")
  local cells = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 2, 1 }, { 0, 2 }, { 1, 2 }, { 2, 2 } }
  local rows = {}
  for r = 0, 7 do
    local line = {}
    for _, c in ipairs(cells) do
      for q = 0, 7 do line[#line + 1] = grid[c[2] * 8 + r][c[1] * 8 + q] end
    end
    rows[r + 1] = table.concat(line)
  end
  return rows
end

-- ------------------------------------------------------------ LOVE

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function paintRows(rects)
  for _, r in ipairs(rects) do love.graphics.rectangle("fill", r[1], r[2], r[3], r[4]) end
end

-- The card in tile rectangle (tx, ty, tw, th), in colours `c`.
function BoxCard.drawCard(tx, ty, tw, th, c)
  local x, y, w, h = BoxCard.rect(tx, ty, tw, th)
  if w < 3 or h < 3 then return end
  setColour(c.shadow)
  paintRows(BoxCard.rows(x + 1, y + 1, w, h, BoxCard.OUTER))
  setColour(c.outline)
  paintRows(BoxCard.rows(x, y, w, h, BoxCard.OUTER))
  setColour(c.fill)
  paintRows(BoxCard.rows(x + 1, y + 1, w - 2, h - 2, BoxCard.INNER))
end

function BoxCard.options()
  local game = BoxCard.state.game
  return game and (game.options or (game.save and game.save.options)) or nil
end

-- No game (a unit test, the boot before the options): the engine's frame.
function BoxCard.on()
  local options = BoxCard.options()
  return type(options) == "table" and BoxCard.isCard(options)
end

-- The card in place of Font.drawBox's frame.  The caller's shader (the
-- palette Chrome.paletteBox set) is put aside: the card is drawn in the
-- palette's own colours, read from BoxCard.state.palette.
function BoxCard.drawBox(tx, ty, tw, th, fill)
  local G = love.graphics
  local r, g, b, a = G.getColor()
  local shader = G.getShader and G.getShader() or nil
  if shader then G.setShader() end
  local GbcPalette = require("src.render.GbcPalette")
  local palette = BoxCard.state.palette
  local resolved = GbcPalette.resolve(palette or require("src.ui.gen2.Chrome").DEFAULT_BOX_PALETTE)
  local mode = GbcPalette.customRamp and "custom" or GbcPalette.mode
  BoxCard.drawCard(tx, ty, tw, th, BoxCard.colours(palette, fill, mode, resolved))
  if shader then G.setShader(shader) end
  G.setColor(r, g, b, a)
end

-- The arrow at the engine's arrow cell (ax, ay): a 7x4 triangle.
function BoxCard.drawArrow(ax, ay)
  local x, y = ax + 2, ay - 1
  setColour(BoxCard.ARROW)
  for row = 0, 3 do love.graphics.rectangle("fill", x + row, y + row, 7 - 2 * row, 1) end
  love.graphics.setColor(1, 1, 1, 1)
end

-- The tile sheet of BoxCard.frameRows (shade 3 the outline, white the rest:
-- ui/Gbc.lua reads clear pixels as colour 0), as PNG data.
local frameData
function BoxCard.frameImage()
  if frameData then return frameData end
  local rows = BoxCard.frameRows()
  local data = love.image.newImageData(64, 8)
  for y = 0, 7 do
    for x = 0, 63 do
      local ch = rows[y + 1]:sub(x + 1, x + 1)
      if ch == "#" then data:setPixel(x, y, 0, 0, 0, 1)
      elseif ch == "." then data:setPixel(x, y, 1, 1, 1, 1)
      else data:setPixel(x, y, 1, 1, 1, 0) end
    end
  end
  frameData = data:encode("png")
  return frameData
end

-- ------------------------------------------------------------ the patches

function BoxCard.patch(Font, Chrome, TextBox)
  local drawBox = Patch.original(Font, "drawBox")
  Patch.wrap(Font, "drawBox", function(tx, ty, tw, th, fill, ...)
    if not BoxCard.on() then return drawBox(tx, ty, tw, th, fill, ...) end
    return BoxCard.drawBox(tx, ty, tw, th, fill)
  end)
  -- Chrome.paletteBox draws Font.drawBox under its palette's shader: the
  -- palette is kept for the card's colours.
  local paletteBox = Patch.original(Chrome, "paletteBox")
  Patch.wrap(Chrome, "paletteBox", function(tx, ty, tw, th, palette, ...)
    local outer = BoxCard.state.palette
    BoxCard.state.palette = palette or Chrome.DEFAULT_BOX_PALETTE
    local ok, err = pcall(paletteBox, tx, ty, tw, th, palette, ...)
    BoxCard.state.palette = outer
    if not ok then error(err, 0) end
  end)
  -- The "more" arrow: the engine's black ▼ sits on the box's bottom edge,
  -- over the card's outline; the card's is a blue triangle inside it.
  local draw = Patch.original(TextBox, "draw")
  Patch.wrap(TextBox, "draw", function(self, ...)
    if not BoxCard.on() then return draw(self, ...) end
    local own = rawget(self, "arrowVisible")
    local shows = self:arrowVisible()
    self.arrowVisible = function() return false end
    local ok, a, b = pcall(draw, self, ...)
    self.arrowVisible = own
    if not ok then error(a, 0) end
    local UIVisibility = require("src.battle.UIVisibility")
    if shows and self.blink % 32 < 16 and UIVisibility.bottomVisible(self, true) then
      BoxCard.drawArrow(self:arrowPos())
    end
    return a, b
  end)
end

-- OPTIONS' FRAME row: 0-8, "Gleaming" first.
function BoxCard.frameRow(row)
  row.frame = nil
  row.cycle = function(options, delta)
    options.frame = BoxCard.step(BoxCard.frame(options), delta)
    require("src.render.Font").setFrame(options.frame)
  end
  row.text = function(options) return BoxCard.label(BoxCard.frame(options)) end
  return row
end

function BoxCard.apply(mod, Log)
  BoxCard.state.game = mod.game
  mod.events:on("game.ready", function() BoxCard.state.game = mod.game end)
  BoxCard.patch(require("src.render.Font"), require("src.ui.gen2.Chrome"), require("src.render.TextBox"))
  -- The card is the default.  The options outlive a new game (the engine
  -- keeps them in options.lua), so the first boot with the cart turns the
  -- frame to the card once; after that the row is the player's.
  local options = BoxCard.options()
  if type(options) == "table" and not options.gleamingFrame then
    options.gleamingFrame = true
    options.frame = BoxCard.GLEAMING
    local game = BoxCard.state.game
    if game and game.persistOptions then pcall(game.persistOptions, game) end
  end
  if type(options) == "table" then require("src.render.Font").setFrame(BoxCard.frame(options)) end
  mod.hooks:wrap("ui.options.rows", function(nextFn, game, rows)
    rows = nextFn(game, rows) or rows
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      if type(row) == "table" and (row.key == "frame" or row.id == "frame") and row.frame then
        BoxCard.frameRow(row)
      end
    end
    return rows
  end, HookOrder.of("ui.options.rows", "BoxCard"))
  if Log then Log.say("box card: Font.drawBox as a card on FRAME Gleaming (the default), the blue arrow") end
end

return BoxCard
