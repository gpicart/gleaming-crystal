-- The pieces of a Pokémon's card (docs/dev/party-summary-plan.md,
-- "Shared pieces"): the party menu draws them now, the summary and Bill's
-- PC boxes are meant to reuse them.
--
--   type pill    the type's colour (battle_ui.types), its name in mixed
--                case in the small font, dark or white ink by the colour
--   gender       ♂ or ♀ in the small font, the battle cards' blue and pink
--   status       a badge of three letters (PSN, PAR, SLP, BRN, FRZ, TOX,
--                FNT) on Polished's status colours (BattleCards.STATUS_COL)
--   HP bar       the battle cards' bar: GetHPPal's thresholds (green from
--                25 of 48 pixels, yellow from 10)
--   held item    a 5x7 pouch before the item's name
--   label        a coloured badge in place of the HP numbers (a TM's Able,
--                Not able, Learned; the Battle Tower's own)
--
-- Every piece adds draw entries to a list in ui/BattleCards.lua's format
-- ({ rect }, { small }, { text }, { star }, { hp }), plus this module's
-- own: { glyph = rows, x, y, colour, inks }, { tile = id, x, y, w, open,
-- colour, label } (a bag-style tile, ui/BagIcons.lua), { outline = colour, x, y, w, h }, and
-- { call = name, ... } for what the screen draws itself (the icon, the
-- picture).  Pure but for MonCard.draw.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MonCard"):gsub("ui%.MonCard$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local BattleCards = require(ROOT .. "ui.BattleCards")

local MonCard = {}

local C = BattleCards.COL
MonCard.COL = {
  paper = { 248, 248, 248 }, white = C.white, ink = C.ink, grey = C.grey, rule = C.rule,
  panel = { 236, 240, 246 }, picked = { 255, 232, 160 }, bar = { 32, 36, 56 },
  barRule = { 72, 78, 104 }, tabLabel = BattleCards.TAB_LABEL, track = C.track,
  male = { 64, 136, 232 }, female = { 232, 88, 112 }, gold = C.gold,
  green = C.green, yellow = C.yellow, red = C.red, blue = { 64, 144, 248 },
  outline = { 248, 128, 16 }, moving = { 88, 160, 248 }, faint = { 168, 172, 184 },
  pickedGrey = { 96, 88, 56 },
}
local COL = MonCard.COL

-- ------------------------------------------------------------ text

-- `text` cut to `max` pixels of the small font with ".." at its end.
function MonCard.fit(text, max)
  text = tostring(text or "")
  if SmallFont.width(text) <= max then return text end
  local out = {}
  for c in SmallFont.chars(text) do
    out[#out + 1] = c
    if SmallFont.width(table.concat(out) .. "..") > max then
      out[#out] = nil
      break
    end
  end
  return (table.concat(out):gsub("%s+$", "")) .. ".."
end

-- "FIRE" -> "Fire" (the cache's type names are the constants');
-- UNKNOWN_T is "???" (Hidden Power before the Type Prism).
function MonCard.typeName(t)
  if t == "UNKNOWN_T" then return "???" end
  t = tostring(t or ""):gsub("_TYPE$", ""):gsub("_T$", "")
  return t:sub(1, 1):upper() .. t:sub(2):lower()
end

-- A type's colour from battle_ui.types, or nil: a Pokemon's Psychic is
-- PSYCHIC_TYPE, the table's key PSYCHIC.
function MonCard.typeColour(colours, id)
  if not colours then return nil end
  return colours[id] or colours[(tostring(id):gsub("_TYPE$", ""))]
end

-- Dark ink on a light colour, white on a dark one.
function MonCard.inkOn(c)
  local lum = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]
  return lum > 160 and COL.ink or COL.white
end

-- ------------------------------------------------------------ pieces

MonCard.PILL_H = 11

function MonCard.pillWidth(label)
  return SmallFont.width(label) + 8
end

-- A type pill at (x, y); returns its width.
function MonCard.pill(out, label, x, y, colour)
  local w = MonCard.pillWidth(label)
  out[#out + 1] = { rect = colour, x = x, y = y, w = w, h = MonCard.PILL_H, r = 4 }
  out[#out + 1] = { small = label, x = x + 4, y = y + 2, colour = MonCard.inkOn(colour) }
  return w
end

-- The types' pills from (x, y), a second one on the next line when the
-- two do not fit before `right`.  `colours` by type constant.  Returns the
-- y under the last line, the x after the first line's last pill and the x
-- after the last line's.
function MonCard.typePills(out, types, colours, x, y, right)
  local cx, cy, firstEnd = x, y, x
  for i, t in ipairs(types or {}) do
    local label = MonCard.typeName(t)
    local w = MonCard.pillWidth(label)
    if i > 1 and cx + w > right then cx, cy = x, cy + MonCard.PILL_H end
    MonCard.pill(out, label, cx, cy, MonCard.typeColour(colours, t) or COL.grey)
    cx = cx + w + 2
    if cy == y then firstEnd = cx - 2 end
  end
  return cy + MonCard.PILL_H, firstEnd, cx - 2
end

-- The y of a card's level, `x` its left edge: beside the first line of
-- types; under it when a long type ("Electric" at Lv100) reaches the level
-- and the second line has the room.  `y` is the types' top; the rest is
-- typePills' answer.
function MonCard.levelY(x, y, under, firstEnd, lastEnd)
  local second = y + MonCard.PILL_H
  if firstEnd <= x - 1 then return y + 2 end
  if under <= second or lastEnd <= x - 1 then return second + 2 end
  return y + 2
end

-- The gender's mark and colour, or nil.
function MonCard.gender(gender)
  if gender == "male" then return "♂", COL.male end
  if gender == "female" then return "♀", COL.female end
  return nil
end

-- The engine's status names to the badge's three letters.
local STATUS_KEY = {
  psn = "PSN", poison = "PSN", brn = "BRN", burn = "BRN", frz = "FRZ", freeze = "FRZ",
  par = "PAR", paralysis = "PAR", paralyze = "PAR", slp = "SLP", sleep = "SLP",
  tox = "TOX", toxic = "TOX",
}
-- The badge for a status and the HP: FNT at 0 HP, else the status's, or nil.
function MonCard.statusKey(status, hp)
  if hp ~= nil and hp <= 0 then return "FNT" end
  if not status then return nil end
  return STATUS_KEY[tostring(status):lower()]
end

MonCard.BADGE_H = 9
function MonCard.badgeWidth(key)
  return SmallFont.width(key) + 4
end

-- A badge with its right edge at `right`; returns its left x.
function MonCard.badge(out, key, right, y, colour)
  local w = MonCard.badgeWidth(key)
  local x = right - w
  out[#out + 1] = { rect = colour or BattleCards.STATUS_COL[key] or COL.grey, x = x, y = y, w = w,
    h = MonCard.BADGE_H, r = 3 }
  out[#out + 1] = { small = key, x = x + 2, y = y + 1, colour = COL.white }
  return x
end

-- A label's colour: a TM's or the move reminder's, the Battle Tower's.
MonCard.LABEL_COL = {
  ["Able"] = COL.green, ["Not able"] = COL.grey, ["Learned"] = COL.blue, ["Banned"] = COL.red,
}
function MonCard.labelColour(label)
  return MonCard.LABEL_COL[label] or COL.bar
end

-- GetHPPal: green from 25 of 48 pixels, yellow from 10.
function MonCard.hpColour(pixels)
  return BattleCards.hpColour(pixels)
end

-- The HP bar: its fill is hp/maxHp, its colour by the 48-pixel bar's.
function MonCard.hpBar(out, x, y, w, hp, maxHp, pixels)
  local frac = (maxHp and maxHp > 0) and math.max(0, math.min(1, (hp or 0) / maxHp)) or 0
  out[#out + 1] = { hp = frac, x = x, y = y, w = w, h = 5, colour = MonCard.hpColour(pixels or 0) }
end

-- The held item's pouch, 5x7.
MonCard.POUCH = { ".###.", ".#.#.", "#####", "#...#", "#...#", "#####", "....." }
-- The "can evolve" mark, 5x3.
MonCard.EVOLVE = { "..#..", ".###.", "#####" }

function MonCard.glyph(out, rows, x, y, colour)
  out[#out + 1] = { glyph = rows, x = x, y = y, colour = colour }
end

-- ------------------------------------------------------------ the card

-- The card's places, from its top-left corner (x, y); it is CARD_W wide.
MonCard.CARD_W = 64
MonCard.CARD = {
  inset = 4, pic = 56, types = 63, typesRight = 40, item = 86, rule = 94, moves = 96, moveH = 7,
  name = 3, nameH = 10, eggLineH = 9, eggLines = 6,
}

-- A Pokémon's card at (x, y), 64 px wide (the party menu's right side;
-- meant for Bill's PC too).  `card` = { name, gender, egg, eggText, level,
-- shiny, types, itemName, moves } (made by the screen: Party.card),
-- `colours` the types' colours by constant (battle_ui.types).  Options:
-- `opts.name` puts the name (and gender) on a line over the picture, and
-- moves the rest down by its height.  The picture is a { call = "pic", x,
-- y, egg } entry the screen draws (56x56).  Returns the y under the card.
function MonCard.card(out, card, x, y, colours, opts)
  opts = opts or {}
  -- `opts.layout` replaces MonCard.CARD's places (Bill's PC fits a name
  -- line over the card: pc-boxes-plan.md); a nil `rule` draws no rule.
  local L = opts.layout or MonCard.CARD
  local left, right = x + L.inset, x + MonCard.CARD_W - L.inset
  if opts.name and card.name then
    out[#out + 1] = { small = MonCard.fit(card.name, right - left - 6), x = left, y = y + L.name, colour = COL.ink }
    local mark, colour = MonCard.gender(card.gender)
    if mark then
      out[#out + 1] = { small = mark, x = left + SmallFont.width(MonCard.fit(card.name, right - left - 6)) + 1,
        y = y + L.name, colour = colour }
    end
    y = y + L.nameH
  end
  local px, py, size = left, y + L.inset, L.pic
  out[#out + 1] = { rect = COL.rule, x = px - 1, y = py - 1, w = size + 2, h = size + 2, r = 4 }
  out[#out + 1] = { rect = COL.paper, x = px, y = py, w = size, h = size, r = 3 }
  out[#out + 1] = { call = "pic", x = px, y = py, egg = card.egg }
  if card.egg then
    local BagView = require(ROOT .. "ui.BagView")
    for j, line in ipairs(BagView.wrap(card.eggText or "", right - left)) do
      if j > L.eggLines then break end
      out[#out + 1] = { small = line, x = left, y = y + L.types + 2 + (j - 1) * L.eggLineH, colour = COL.ink }
    end
    return y + L.types + 2 + L.eggLines * L.eggLineH
  end
  if card.shiny then out[#out + 1] = { star = true, x = px + size - 9, y = py + 1 } end
  local level = card.level and ("Lv%d"):format(card.level) or nil
  local levelW = level and SmallFont.width(level) or 0
  -- The level sits at the right of the first line of types; a second type
  -- that does not fit beside the first and the level goes under it.
  local typesRight = math.min(left + L.typesRight, right - levelW - 2)
  local under, firstEnd, lastEnd = MonCard.typePills(out, card.types, colours, left, y + L.types, typesRight)
  if level then
    local levelX = right - levelW
    out[#out + 1] = { small = level, x = levelX, colour = COL.ink,
      y = MonCard.levelY(levelX, y + L.types, under, firstEnd, lastEnd) }
  end
  if card.itemName then
    MonCard.glyph(out, MonCard.POUCH, left, y + L.item, COL.grey)
    out[#out + 1] = { small = MonCard.fit(card.itemName, right - left - 7), x = left + 7, y = y + L.item,
      colour = COL.grey }
  end
  if L.rule then out[#out + 1] = { rect = COL.rule, x = left, y = y + L.rule, w = right - left, h = 1 } end
  for j, move in ipairs(card.moves or {}) do
    if j > 4 then break end
    out[#out + 1] = { small = MonCard.fit(move, right - left + 1), x = left, y = y + L.moves + (j - 1) * L.moveH,
      colour = (card.moveColours or {})[j] or COL.ink }
  end
  return y + L.moves + 4 * L.moveH
end

-- ------------------------------------------------------------ drawing

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- '#' in `colour`, any other letter in `inks[letter]` (when given).
local function pixels(rows, x, y, colour, inks)
  for r, line in ipairs(rows) do
    for q = 1, #line do
      local ch = line:sub(q, q)
      local ink = (ch == "#" and colour) or (inks and inks[ch])
      if ink then
        setColour(ink)
        love.graphics.rectangle("fill", x + q - 1, y + r - 1, 1, 1)
      end
    end
  end
end

-- Draws a list.  `ctx[name](entry)` draws a { call = name } entry.
function MonCard.draw(list, ctx)
  ctx = ctx or {}
  local G = love.graphics
  for _, d in ipairs(list) do
    if d.glyph then
      pixels(d.glyph, d.x, d.y, d.colour or COL.ink, d.inks)
    elseif d.tile then
      require(ROOT .. "ui.BagView").drawTile(d.tile, d.x, d.y, d.w, d.open ~= false, d.colour, d.label)
    elseif d.outline then
      setColour(d.outline)
      G.rectangle("fill", d.x, d.y, d.w, 1)
      G.rectangle("fill", d.x, d.y + d.h - 1, d.w, 1)
      G.rectangle("fill", d.x, d.y, 1, d.h)
      G.rectangle("fill", d.x + d.w - 1, d.y, 1, d.h)
    elseif d.call then
      if ctx[d.call] then ctx[d.call](d) end
    else
      BattleCards.drawList({ d }, ctx)
    end
  end
  G.setColor(1, 1, 1, 1)
end

return MonCard
