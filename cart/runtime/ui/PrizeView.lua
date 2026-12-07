-- The Game Corners' prize screen (docs/dev/prize-corner-plan.md, PR 1),
-- drawn on the shop's cards (ui/MartView.lua) in the bag's look:
--
--   the bar     the shelves as tabs (the open one on the counter's purple
--               pill), the coins in gold at the right after a coin sign
--   the cards   four rows of 24 px from y 21: a TM's disc, its move, "TM35"
--               at the top right, the move's description, the price (or
--               "Owned"); a Pokemon's party icon, its name (a small ball
--               after it when the species is caught), "Lv5" at the top
--               right, its types and kind, the price.  A price the coins do
--               not reach is red.  An item's card is the shop's: its
--               icon, name, how many are in the bag (blue, top right), its
--               description and the price.
--   the footer  "LEFT - RIGHT: change shelf"
--
-- The model is the engine's MartMenu with PrizeCorner's patches.  The pure
-- parts (the tabs, a card) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PrizeView"):gsub("ui%.PrizeView$", "")
local BagView = require(ROOT .. "ui.BagView")
local MartView = require(ROOT .. "ui.MartView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local PrizeView = {}

PrizeView.ROWS = 4
PrizeView.FOOT_Y = 133
PrizeView.FOOTER = "LEFT - RIGHT: change shelf"
PrizeView.TAB_Y, PrizeView.TAB_H, PrizeView.TAB_PAD, PrizeView.TAB_GAP = 3, 14, 5, 2
PrizeView.COIN_W = 9
PrizeView.BALL_GAP = 3

local COL = BagView.COLOURS
local MC = MartView.COLOURS
PrizeView.PILL = MC.purple
PrizeView.TAB = { 64, 70, 100 }
PrizeView.TAB_TEXT = { 150, 158, 184 }
PrizeView.BALL = { 208, 56, 48 }

local function prizeCorner() return require(ROOT .. "PrizeCorner") end

-- The tabs: { key, label, x, w, open }.
function PrizeView.tabs(menu)
  local p = menu.cartPrize or {}
  local names = prizeCorner().SHELF_NAMES
  local out, x = {}, 3
  for _, key in ipairs(p.shelves or {}) do
    local label = names[key] or key
    local w = SmallFont.width(label) + 2 * PrizeView.TAB_PAD
    out[#out + 1] = { key = key, label = label, x = x, w = w, open = key == p.shelf }
    x = x + w + PrizeView.TAB_GAP
  end
  return out
end

-- "Lv5", the Pokemon's types and kind.
local function typeName(t)
  local s = tostring(t):gsub("_TYPE$", ""):lower()
  return (s:gsub("^%l", string.upper))
end
PrizeView.typeName = typeName

-- What a card shows: { name, corner, lines, price, tag, poor, dim, caught }.
-- `ctx.pokedex` is the cache's pokedex entries by species.
function PrizeView.card(menu, entry, ctx, log)
  local PC = prizeCorner()
  ctx = ctx or {}
  local save = menu.save
  local card = { name = entry.name or tostring(entry.id), price = tostring(entry.price or 0) }
  local text, pocket
  if entry.kind == "tm" then
    card.corner = entry.label
    if PC.owned(save, entry) then card.tag = { label = MartView.OWNED, colour = MC.green } end
    text, pocket = BagView.rowText(menu, entry), "TM_HM"
  elseif entry.kind == "item" then
    local count = MartView.count(menu, entry)
    if count > 0 then card.held = count end
    local def = menu.items and menu.items[entry.id]
    text, pocket = BagView.rowText(menu, entry), def and def.pocket
  else
    card.corner = "Lv" .. tostring(entry.level or "")
    card.caught = PC.caught(save, entry)
    local data = menu.game and menu.game.data or {}
    local def = data.pokemon and data.pokemon[entry.species]
    text = PC.monLine(def, ctx.pokedex and ctx.pokedex[entry.species], typeName)
  end
  card.poor = not card.tag and (entry.price or 0) > PC.coins(save)
  card.dim = card.poor or card.tag ~= nil
  local width = card.tag and MartView.tagWidth(card.tag.label) or (PrizeView.COIN_W + #card.price * 8)
  local secondW = MartView.RIGHT - MartView.PRICE_GAP - width - MartView.TEXT_X
  card.lines = MartView.lines(text or "", pocket, secondW, log)
  return card
end

-- The cards in view: { index, entry, y, picked }.
function PrizeView.cards(menu)
  local out = {}
  for k = 1, PrizeView.ROWS do
    local i = (menu.scroll or 0) + k
    local entry = (menu.entries or {})[i]
    if not entry then break end
    out[#out + 1] = { index = i, entry = entry, y = MartView.CARD_Y + (k - 1) * MartView.CARD_H,
      picked = i == menu.index }
  end
  return out
end

-- ------------------------------------------------------------ drawing

local function P() return BagView.paint end

local function pixels(art, x, y, colour)
  P().colour(colour)
  for r, row in ipairs(art) do
    for q = 1, #row do
      if row:sub(q, q) == "#" then love.graphics.rectangle("fill", x + q - 1, y + r - 1, 1, 1) end
    end
  end
end

-- The coin sign (7x7) and the small ball of a caught species (7x7).
PrizeView.COIN = { "..###..", ".#####.", "###.###", "###.###", "###.###", ".#####.", "..###.." }
PrizeView.CAUGHT = { "..###..", ".#####.", "#######", "#..#..#", "#.....#", ".#...#.", "..###.." }

-- Coins: the sign, then the number in the game's font, its right edge at
-- `right`.
local function coinText(n, right, y, paper, ink)
  local p = P()
  local s = tostring(n)
  local x = right - p.textWidth(s)
  pixels(PrizeView.COIN, x - PrizeView.COIN_W, y, ink)
  p.text(s, x, y, paper, ink)
end

function PrizeView.drawBar(menu)
  local p = P()
  p.fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  p.fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  for _, t in ipairs(PrizeView.tabs(menu)) do
    local c = t.open and PrizeView.PILL or PrizeView.TAB
    local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
    p.fill(dark, t.x, PrizeView.TAB_Y, t.w, PrizeView.TAB_H, 3)
    p.fill(c, t.x, PrizeView.TAB_Y, t.w, PrizeView.TAB_H - 1, 3)
    SmallFont.print(t.label, t.x + PrizeView.TAB_PAD, PrizeView.TAB_Y + 3, t.open and COL.white or PrizeView.TAB_TEXT)
  end
  coinText(prizeCorner().coins(menu.save), MartView.RIGHT, 6, COL.bar, MC.gold)
end

function PrizeView.drawCard(menu, entry, ctx, first)
  local p = P()
  local y = entry.y
  local picked = entry.picked
  local paper = picked and COL.picked or COL.paper
  if picked then p.fill(COL.picked, 0, y, BagView.W, MartView.CARD_H)
  elseif not first then p.fill(COL.rule, 8, y, BagView.W - 16, 1) end
  local e = entry.entry
  if e.kind == "tm" or e.kind == "item" then
    local def = menu.items and menu.items[e.id]
    if ctx.icon then ctx.icon(def, MartView.ICON_X, y, paper, e) end
  elseif ctx.party then
    local Party = require(ROOT .. "ui.Party")
    local data = menu.game and menu.game.data or {}
    Party.drawMini(ctx.party, { species = e.species, dvs = {} }, data.gen2Palettes, data,
      MartView.ICON_X + 4, y + 4)
  end
  local card = PrizeView.card(menu, e, ctx, ctx.log)
  local soft = picked and COL.pickedGrey or COL.grey
  p.text(card.name, MartView.TEXT_X, y + 1, paper, card.dim and COL.grey or COL.ink)
  if card.caught then
    pixels(PrizeView.CAUGHT, MartView.TEXT_X + p.textWidth(card.name) + PrizeView.BALL_GAP, y + 1, PrizeView.BALL)
  end
  if card.corner then
    SmallFont.print(card.corner, MartView.RIGHT - SmallFont.width(card.corner), y + MartView.CORNER_DY, soft)
  elseif card.held then
    local held = "x" .. tostring(card.held)
    SmallFont.print(held, MartView.RIGHT - SmallFont.width(held), y + MartView.CORNER_DY, MartView.HELD_COLOUR)
  end
  for j, line in ipairs(card.lines) do
    local dy = j == 1 and MartView.LINE1_DY or MartView.LINE2_DY
    SmallFont.print(line, MartView.TEXT_X, y + dy, soft)
  end
  if card.tag then
    local w = MartView.tagWidth(card.tag.label)
    p.fill(card.tag.colour, MartView.RIGHT - w, y + MartView.TAG_DY, w, MartView.TAG_H, 2)
    SmallFont.print(card.tag.label, MartView.RIGHT - w + 3, y + MartView.TAG_DY + 1, COL.white)
  else
    coinText(e.price or 0, MartView.RIGHT, y + MartView.PRICE_DY, paper, card.poor and MC.red or COL.ink)
  end
  if picked then p.cursor(0, y + 8, MartView.hollow(menu)) end
end

function PrizeView.drawFooter()
  local p = P()
  p.fill(COL.rule, 0, PrizeView.FOOT_Y - 1, BagView.W, 1)
  p.fill(COL.well, 0, PrizeView.FOOT_Y, BagView.W, BagView.H - PrizeView.FOOT_Y)
  local w = SmallFont.width(PrizeView.FOOTER)
  SmallFont.print(PrizeView.FOOTER, math.floor((BagView.W - w) / 2), PrizeView.FOOT_Y + 3, COL.grey)
end

function PrizeView.draw(menu, ctx)
  local p = P()
  ctx = ctx or {}
  PrizeView.drawBar(menu)
  p.fill(COL.paper, 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  for k, entry in ipairs(PrizeView.cards(menu)) do PrizeView.drawCard(menu, entry, ctx, k == 1) end
  if (menu.scroll or 0) > 0 then p.arrow(0, MartView.CARD_Y + 1, true) end
  if (menu.scroll or 0) + PrizeView.ROWS < #(menu.entries or {}) then p.arrow(0, PrizeView.FOOT_Y - 5, false) end
  if #((menu.cartPrize or {}).shelves or {}) > 1 then PrizeView.drawFooter() end
  love.graphics.setColor(1, 1, 1, 1)
end

return PrizeView
