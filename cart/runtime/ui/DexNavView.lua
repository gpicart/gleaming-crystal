-- The DexNav's area, drawn in pixels (docs/dev/dexnav-plan.md, PR 2).
-- ui/DexNavMenu.lua keeps the state and builds the view; this draws it:
--
--   the bar     20 px, the bag's dark bar: the place's name in the small
--               font, a pill with the time of day shown (yellow when it is
--               now, grey otherwise), the count ("6/12") and a ball; when
--               the map is complete the count is gold and the ball a gold
--               star (docs/dev/dexnav-complete-plan.md)
--   the lines   four of 20 px from y 22: the way's tile (ui/DexNavIcons.lua)
--               and up to seven cells of 18 px, each the species' mini in
--               its colours (a grey shape when never seen), a ball on the
--               corner when caught, an orange mark when WILD SCALING evolved
--               it, a star when chained, a "!" on the day's outbreak; the
--               picked cell in the bag grid's orange outline
--   the footer  from y 102: the name in the game's font ("?????" when
--               never seen), "Lv 27-28", the share's bar and percent, "Met
--               ×3", one state line and the keys
--
-- The species card (PR 3) keeps the bar, with the way's pill on its right:
--   the picture 56x56 on a panel at (4, 24), a grey shape when never seen
--   the facts   from x 68: the name and the orange mark, the type pills, the
--               levels and "Met ×3", "Caught" or "Not caught yet", "Evolved
--               by Wild Scaling"
--   Where       from y 90: the land's four times of day (the one shown in
--               yellow) or one bar for the way
--   the chain   at y 117: "Chain ×7" or "No chain" and the four rewards
--   the button  at y 131: "A Call" in orange, or the reason in grey; on a
--               row WILD SCALING evolved, split in two: "A Call" and
--               "SEL Base: Mareep" in green (docs/dev/base-forms-plan.md)
--
-- DexNavView.layout (the positions) works without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.DexNavView"):gsub("ui%.DexNavView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local DexNavIcons = require(ROOT .. "ui.DexNavIcons")
local MonCard = require(ROOT .. "ui.MonCard")

local DexNavView = {}

DexNavView.W, DexNavView.H = 160, 144
DexNavView.BAR_H = 20
DexNavView.LINE_Y, DexNavView.LINE_H = 22, 20
DexNavView.TILE_X, DexNavView.TILE = 3, 14
DexNavView.CELL_X, DexNavView.CELL_STEP, DexNavView.CELL = 21, 20, 18
DexNavView.FOOT_Y = 102
DexNavView.PLACE_W = 86
DexNavView.PIC_X, DexNavView.PIC_Y = 4, 24
DexNavView.FACTS_X, DexNavView.FACTS_W = 68, 88
DexNavView.WHERE_Y, DexNavView.CHAIN_Y, DexNavView.BUTTON_Y = 90, 117, 131

DexNavView.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 }, rule = { 200, 208, 220 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 }, panel = { 236, 240, 246 },
  outline = { 248, 128, 16 }, now = { 248, 208, 88 }, other = { 150, 156, 172 }, gold = { 232, 184, 40 },
  red = { 216, 56, 48 }, green = { 40, 152, 96 }, shape = { 150, 156, 172 }, star = { 248, 200, 40 },
  darkGold = { 168, 112, 0 },
}
local COL = DexNavView.COLOURS
DexNavView.STATE_COLOURS = { refusal = COL.red, outbreak = COL.red, chain = COL.ink, evolved = COL.outline,
  complete = COL.darkGold }

-- ------------------------------------------------------------ pure parts

-- A line's top (k from 1) and a cell's left (c from 1).
function DexNavView.lineY(k) return DexNavView.LINE_Y + (k - 1) * DexNavView.LINE_H end
function DexNavView.cellX(c) return DexNavView.CELL_X + (c - 1) * DexNavView.CELL_STEP end

-- The count's text and whether it is complete.
function DexNavView.count(caught, total)
  if not total or total == 0 then return nil, false end
  return ("%d/%d"):format(caught or 0, total), (caught or 0) >= total
end

-- The share bar's filled width (at least one pixel for a row that has one).
function DexNavView.barFill(share, width)
  if not share or share <= 0 then return 0 end
  return math.max(1, math.min(width, math.floor(share * width + 0.5)))
end

-- A text cut into lines no wider than `width` at its spaces.
function DexNavView.wrap(str, width, measure)
  measure = measure or SmallFont.width
  local lines, line = {}, nil
  for word in tostring(str or ""):gmatch("%S+") do
    local try = line and (line .. " " .. word) or word
    if line and measure(try) > width then
      lines[#lines + 1] = line
      line = word
    else
      line = try
    end
  end
  if line then lines[#lines + 1] = line end
  return lines
end

-- A type's pill label: "NORMAL" -> "Normal".
function DexNavView.typeName(t)
  t = tostring(t or ""):gsub("_TYPE$", ""):gsub("_T$", "")
  return t:sub(1, 1):upper() .. t:sub(2):lower()
end

-- Dark ink on a light pill, white on a dark one.
function DexNavView.inkOn(c)
  local lum = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]
  return lum > 160 and DexNavView.COLOURS.ink or DexNavView.COLOURS.white
end

-- ------------------------------------------------------------ drawing

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function fill(c, x, y, w, h, r)
  setColour(c)
  if r then love.graphics.rectangle("fill", x, y, w, h, r, r)
  else love.graphics.rectangle("fill", x, y, w, h) end
end

local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function textWidth(str)
  return require("src.render.Font").width(str)
end

local BALL = { "..###..", ".#rrr#.", "#rrrrr#", "###.###", "#..#..#", ".#...#.", "..###.." }
local function ball(x, y, colour)
  for r, row in ipairs(BALL) do
    for q = 1, #row do
      local ch = row:sub(q, q)
      if ch == "#" then fill(COL.ink, x + q - 1, y + r - 1, 1, 1)
      elseif ch == "r" then fill(colour or COL.red, x + q - 1, y + r - 1, 1, 1)
      elseif r > 1 and r < 7 and q > 1 and q < 7 and (r > 3) then fill(COL.white, x + q - 1, y + r - 1, 1, 1) end
    end
  end
end

-- The scaling's mark: an orange triangle, 5 wide.
local function evolvedMark(x, y)
  setColour(COL.outline)
  love.graphics.polygon("fill", x, y + 4, x + 5, y + 4, x + 2.5, y)
end

local STAR = { "..#..", ".###.", "#####", ".###.", ".#.#." }
local function star(x, y)
  for r, row in ipairs(STAR) do
    for q = 1, #row do
      if row:sub(q, q) == "#" then fill(COL.star, x + q - 1, y + r - 1, 1, 1) end
    end
  end
end

-- The complete area's star in the bar, 7x7.
local BIG_STAR = { "...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##" }
local function bigStar(x, y)
  for r, row in ipairs(BIG_STAR) do
    for q = 1, #row do
      if row:sub(q, q) == "#" then fill(COL.star, x + q - 1, y + r - 1, 1, 1) end
    end
  end
end

local function pill(label, x, y, colour, ink)
  local w = SmallFont.width(label) + 8
  fill(colour, x, y, w, 11, 4)
  SmallFont.print(label, x + 4, y + 2, ink or COL.ink)
  return w
end

-- The way's tile at (x, y).
function DexNavView.drawTile(id, x, y)
  local def = DexNavIcons.WAYS[id] or DexNavIcons.WAYS.grass
  local c = def.colour
  local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
  fill(dark, x, y, DexNavView.TILE, DexNavView.TILE, 3)
  fill(c, x, y, DexNavView.TILE, DexNavView.TILE - 1, 3)
  local img = DexNavIcons.image(id)
  if img then
    setColour(COL.white)
    love.graphics.draw(img, x + 2, y + 2)
  end
end

-- A mini cut out by its mask (ui/MiniKey.lua): its ground clear, the white
-- inside kept.
local quads = {}
local function miniImage(ctx, path)
  local MiniKey = require(ROOT .. "ui.MiniKey")
  return MiniKey.image(function(p) return ctx.cache:assetPath(p) end, path)
end

-- The species' mini at (x, y): its colours, or one grey when never seen.
function DexNavView.drawMini(ctx, cell, x, y)
  if not (ctx and ctx.cache and ctx.icons) then return end
  local Pokedex = require(ROOT .. "ui.Pokedex")
  local path = Pokedex.miniPath(ctx, cell.species, cell.form)
  local img = path and miniImage(ctx, path)
  if not img then return end
  local colours
  if cell.seen then
    local c = Pokedex.colors(ctx, cell.species, cell.form, false)
    colours = { Pokedex.WHITE, c[1], c[2], Pokedex.BLACK }
  else
    colours = { Pokedex.WHITE, COL.shape, COL.shape, COL.shape }
  end
  local iw, ih = img:getDimensions()
  quads[path] = quads[path] or love.graphics.newQuad(0, 0, 16, 16, iw, ih)
  love.graphics.setColor(1, 1, 1, 1)
  local GbcPalette = require("src.render.GbcPalette")
  local function body() love.graphics.draw(img, quads[path], x, y) end
  if GbcPalette.available() then GbcPalette.with(colours, body) else body() end
end

function DexNavView.drawCell(ctx, cell, x, y, picked)
  local n = DexNavView.CELL
  fill(COL.rule, x, y, n, n, 3)
  fill(COL.paper, x + 1, y + 1, n - 2, n - 2, 2)
  DexNavView.drawMini(ctx, cell, x + 1, y + 1)
  if cell.caught then ball(x + 11, y + 11) end
  if cell.evolved then evolvedMark(x + 12, y + 1) end
  if cell.chained then star(x + 1, y + 1) end
  if cell.outbreak then SmallFont.print("!", x + 2, y + 10, COL.red) end
  if picked then
    setColour(COL.outline)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x - 0.5, y - 0.5, n + 1, n + 1, 3, 3)
    love.graphics.setLineWidth(1)
  end
end

function DexNavView.drawBar(v)
  local W = DexNavView.W
  fill(COL.bar, 0, 0, W, DexNavView.BAR_H)
  fill(COL.barRule, 0, DexNavView.BAR_H - 1, W, 1)
  SmallFont.print(SmallFont.fit(v.place or "", DexNavView.PLACE_W), 5, 6, COL.white)
  pill(v.tod or "", 96, 4, v.now and COL.now or COL.other)
  local label, complete = DexNavView.count(v.caught, v.total)
  if label then
    SmallFont.print(label, 146 - SmallFont.width(label), 6, complete and COL.gold or COL.white)
    if complete then bigStar(149, 5) else ball(149, 5, COL.red) end
  end
end

local function arrow(x, y, up)
  setColour(COL.ink)
  if up then love.graphics.polygon("fill", x, y + 3, x + 6, y + 3, x + 3, y)
  else love.graphics.polygon("fill", x, y, x + 6, y, x + 3, y + 3) end
end

function DexNavView.drawLines(v, ctx)
  fill(COL.panel, 0, DexNavView.BAR_H, DexNavView.W, DexNavView.FOOT_Y - DexNavView.BAR_H)
  if v.empty then
    local t = "Nothing lives here."
    SmallFont.print(t, math.floor((DexNavView.W - SmallFont.width(t)) / 2), 56, COL.grey)
    return
  end
  for k, line in ipairs(v.lines) do
    local y = DexNavView.lineY(k)
    if line.tile then DexNavView.drawTile(line.tile, DexNavView.TILE_X, y + 2) end
    for c, cell in ipairs(line.cells) do
      local picked = v.cursor.line == k and v.cursor.col == c
      DexNavView.drawCell(ctx, cell, DexNavView.cellX(c), y, picked)
    end
  end
  if v.up then arrow(152, DexNavView.BAR_H + 2, true) end
  if v.down then arrow(152, DexNavView.FOOT_Y - 5, false) end
end

function DexNavView.drawFooter(v)
  local y0 = DexNavView.FOOT_Y
  fill(COL.paper, 0, y0, DexNavView.W, DexNavView.H - y0)
  fill(COL.grey, 0, y0, DexNavView.W, 1)
  local f = v.footer
  if not f then return end
  if f.name then
    text(f.name, 6, y0 + 4, COL.paper, COL.ink)
    if f.evolved and f.name ~= "?????" then evolvedMark(6 + textWidth(f.name) + 2, y0 + 5) end
    SmallFont.print(f.levels or "", 6, y0 + 15, COL.grey)
    fill(COL.rule, 44, y0 + 17, 60, 3)
    local w = DexNavView.barFill(f.share, 60)
    if w > 0 then fill(COL.green, 44, y0 + 17, w, 3) end
    SmallFont.print(f.percent or "", 108, y0 + 15, COL.ink)
    if f.met then SmallFont.print(f.met, 154 - SmallFont.width(f.met), y0 + 15, COL.grey) end
  end
  if f.state then
    SmallFont.print(SmallFont.fit(f.state, 148), 6, y0 + 24, DexNavView.STATE_COLOURS[f.stateKind] or COL.ink)
  end
  fill(COL.rule, 6, y0 + 32, 148, 1)
  SmallFont.print(f.keys or "", 6, y0 + 34, COL.grey)
end

-- ------------------------------------------------------------ the card

-- The way's pill at the bar's right: the tile's drawing and the way's name.
local function wayPill(way)
  local def = DexNavIcons.WAYS[way.tile] or DexNavIcons.WAYS.grass
  local name = way.name or def.name
  local w = 10 + 3 + SmallFont.width(name) + 8
  local x = DexNavView.W - 4 - w
  fill(def.colour, x, 3, w, 14, 4)
  local img = DexNavIcons.image(way.tile) or DexNavIcons.image("grass")
  if img then
    setColour(COL.white)
    love.graphics.draw(img, x + 3, 5)
  end
  SmallFont.print(name, x + 16, 7, COL.white)
end

-- The front picture through the Pokedex's loader (Pokedex.lua drawPic).
local picHost
function DexNavView.drawPic(v, ctx, game, x, y)
  if not (ctx and ctx.pokemon and game) then return end
  local Pokedex = require(ROOT .. "ui.Pokedex")
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  if not picHost or picHost.game ~= game then
    picHost = { game = game, pokemon = game.data and game.data.pokemon, picCache = {} }
  end
  local mon = { species = v.species }
  local name = Pokedex.formName(ctx, v.species, v.form)
  if v.species == "UNOWN" then mon.unownLetter = v.form end
  if name then mon.form = name; mon.dvs = { form = name } end
  local ok, path, trueColor = pcall(SummaryMenu.picPath, picHost, mon)
  local image = ok and SummaryMenu.picImage(picHost, path) or nil
  if not image then return end
  local colours
  if v.seen then
    local c = Pokedex.colors(ctx, v.species, v.form, false)
    colours = { COL.panel, c[1], c[2], Pokedex.BLACK }
  else
    colours = { COL.panel, COL.shape, COL.shape, COL.shape }
    trueColor = false
  end
  love.graphics.push()
  love.graphics.translate(x, y)
  SummaryMenu.drawPicBlock(picHost, image, colours, nil, nil, trueColor)
  love.graphics.pop()
end

local function typePills(types, ctx, x, y)
  local ui = ctx and ctx.battleUi
  for _, t in ipairs(types) do
    local c = MonCard.typeColour(ui and ui.types, t) or COL.grey
    local label = DexNavView.typeName(t)
    local w = SmallFont.width(label) + 8
    fill(c, x, y, w, 10, 4)
    SmallFont.print(label, x + 4, y + 2, DexNavView.inkOn(c))
    x = x + w + 2
  end
end

local function drawFacts(v, ctx)
  local x, right = DexNavView.FACTS_X, DexNavView.W - 4
  local y = DexNavView.PIC_Y + 1
  text(v.name, x, y, COL.paper, COL.ink)
  if v.evolved and v.seen then evolvedMark(x + textWidth(v.name) + 2, y + 1) end
  if v.types and #v.types > 0 then typePills(v.types, ctx, x, y + 11) end
  SmallFont.print(v.levels or "", x, y + 25, COL.ink)
  if v.met then SmallFont.print(v.met, right - SmallFont.width(v.met), y + 25, COL.grey) end
  SmallFont.print(v.caughtText or "", x, y + 35, v.caught and COL.green or COL.grey)
  if v.evolvedText then
    for i, line in ipairs(DexNavView.wrap(v.evolvedText, DexNavView.FACTS_W)) do
      SmallFont.print(line, x, y + 45 + (i - 1) * 9, COL.outline)
    end
  end
end

local function drawWhere(v)
  local y = DexNavView.WHERE_Y
  fill(COL.rule, 4, y - 3, DexNavView.W - 8, 1)
  local n = #v.where
  if n == 0 then return end
  local colW = math.floor((DexNavView.W - 12) / math.max(n, 1))
  for i, w in ipairs(v.where) do
    local x = 6 + (i - 1) * colW
    local barW = n == 1 and 110 or colW - 8
    SmallFont.print(w.label, x, y, w.shown and COL.ink or COL.grey)
    fill(COL.rule, x, y + 9, barW, 3)
    local f = DexNavView.barFill(w.share, barW)
    if f > 0 then fill((w.shown and n > 1) and COL.now or COL.green, x, y + 9, f, 3) end
    if n == 1 then SmallFont.print(w.percent, x + barW + 4, y + 7, COL.ink)
    else SmallFont.print(w.percent, x, y + 14, w.shown and COL.ink or COL.grey) end
  end
end

local function drawChain(c)
  local y = DexNavView.CHAIN_Y
  fill(COL.rule, 4, y - 4, DexNavView.W - 8, 1)
  SmallFont.print(c.text, 6, y + 2, COL.ink)
  local total = 0
  for _, p in ipairs(c.pills) do total = total + SmallFont.width(p.label) + 8 + 2 end
  local x = DexNavView.W - 4 - (total - 2)
  for _, p in ipairs(c.pills) do
    local w = SmallFont.width(p.label) + 8
    fill(p.lit and COL.green or COL.rule, x, y, w, 10, 4)
    SmallFont.print(p.label, x + 4, y + 2, p.lit and COL.white or COL.grey)
    x = x + w + 2
  end
end

-- The buttons' boxes: one across, or two when the base form's shows
-- (only while the call is open: a refusal takes the whole row).
function DexNavView.buttonBoxes(v)
  local x, w = 4, DexNavView.W - 8
  if not (v.base and v.button and v.button.ok) then return { { x = x, w = w } } end
  local left = 50
  return { { x = x, w = left }, { x = x + left + 2, w = w - left - 2 } }
end

local function buttonAt(box, label, colour, ink)
  local y = DexNavView.BUTTON_Y
  fill(colour, box.x, y, box.w, 11, 4)
  label = SmallFont.fit(label, box.w - 6)
  SmallFont.print(label, box.x + math.floor((box.w - SmallFont.width(label)) / 2), y + 2, ink)
end

local function drawButton(v)
  local b = v.button
  local boxes = DexNavView.buttonBoxes(v)
  buttonAt(boxes[1], b.label, b.ok and COL.outline or COL.rule, b.ok and COL.white or COL.grey)
  if boxes[2] then buttonAt(boxes[2], v.base.label, COL.green, COL.white) end
end

function DexNavView.drawCard(v, ctx, game)
  local W = DexNavView.W
  fill(COL.bar, 0, 0, W, DexNavView.BAR_H)
  fill(COL.barRule, 0, DexNavView.BAR_H - 1, W, 1)
  SmallFont.print(SmallFont.fit(v.place or "", 80), 5, 6, COL.white)
  wayPill(v.way)
  fill(COL.paper, 0, DexNavView.BAR_H, W, DexNavView.H - DexNavView.BAR_H)
  local px, py = DexNavView.PIC_X, DexNavView.PIC_Y
  fill(COL.rule, px, py, 60, 60, 3)
  fill(COL.panel, px + 1, py + 1, 58, 58, 2)
  DexNavView.drawPic(v, ctx, game, px + 2, py + 2)
  drawFacts(v, ctx)
  drawWhere(v)
  if v.chain then drawChain(v.chain) end
  drawButton(v)
end

-- The whole screen.
function DexNavView.draw(v, ctx, game)
  if v.card then
    DexNavView.drawCard(v, ctx, game)
    love.graphics.setColor(1, 1, 1, 1)
    return
  end
  DexNavView.drawBar(v)
  DexNavView.drawLines(v, ctx)
  DexNavView.drawFooter(v)
  love.graphics.setColor(1, 1, 1, 1)
end

return DexNavView
