-- The battle HUD as cards (docs/dev/battle-hud-plan.md).
--
-- A card for each Pokemon: a navy bar with the name, the gender and the
-- shiny star; under it the level, the HP bar and, on the player's, the HP
-- numbers and a thin line of experience.  The status is a badge hanging on
-- the card's top right corner.  The stat tags sit as pills under the
-- enemy's card and over the player's; a trainer's six balls go on a short
-- card in place of the Pokemon's before the first send-out; the weather is
-- a round chip.
--
-- Drawn on the GB pixel grid, so the same pieces work on the flat screen
-- and in the voxel mod's 3D battle.  PR 1 draws them only in 3D: the mod's
-- HUD draw (lib/GoldBattleHud.lua) is replaced while BATTLE HUD is 3D
-- (BattleCards.installVoxel), and ui/Hud.lua's drawEnemyHud/drawPlayerHud
-- wraps hand over to BattleCards.drawEnemy/drawPlayer while that draw is
-- capturing them.
--
-- In two halves, as ui/Hud.lua: pure layout functions that return lists of
-- draws (checked without LOVE), and a drawer.
local BattleCards = {}

local here = (...):match("^(.-)[^%.]+$")
local SmallFont = require(here .. "SmallFont")
-- The text box's card (PR #380): its paper, outline and shadow.
local BoxCard = require(here .. "BoxCard")

-- The look of the phone, the Pokegear and the bag; the card's own colours
-- are the text box's.
BattleCards.COL = {
  paper = BoxCard.FILL, ink = { 24, 24, 32 }, grey = { 120, 128, 144 }, rule = { 200, 208, 220 },
  bar = BoxCard.OUTLINE, white = { 248, 248, 248 }, shadow = BoxCard.SHADOW,
  track = { 88, 92, 108 }, exp = { 64, 144, 248 }, gold = { 255, 200, 64 },
  male = { 96, 168, 255 }, female = { 255, 120, 136 },
  green = { 48, 184, 72 }, yellow = { 232, 184, 40 }, red = { 224, 72, 56 },
  chip = { 248, 248, 248 },
}
-- Polished's status colours (battle_ui.lua's StatusIconPals) when the cache
-- has none.
BattleCards.STATUS_COL = {
  PSN = { 216, 96, 216 }, TOX = { 168, 64, 168 }, PAR = { 216, 168, 32 }, SLP = { 136, 136, 144 },
  BRN = { 232, 96, 48 }, FRZ = { 72, 160, 224 }, FNT = { 96, 96, 96 },
}

BattleCards.W = 104
BattleCards.ENEMY_H = 24
BattleCards.PLAYER_H = 32
BattleCards.BALLS_H = 14
BattleCards.BAR_H = 12
BattleCards.RADIUS = 4
-- The 3D frame's margin, in GB pixels.
BattleCards.MARGIN = 4
-- The gap between the player's card and the action piece under it.
BattleCards.STACK_GAP = 6
-- The bottom zone: the menu, the move list and the message box (48 px).
BattleCards.BOTTOM_H = 48
-- Where a capture draws its card, so the badge over the top and the
-- shadow under it are not cut by the canvas.
BattleCards.CAPTURE_X, BattleCards.CAPTURE_Y = 8, 12

-- The width of a text in the game's font: 8 px a character unless the
-- drawer has the font (BattleCards.measure).
local function utf8chars(s) return tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") end
function BattleCards.measure(text)
  local n = 0
  for _ in utf8chars(text) do n = n + 1 end
  return n * 8
end

-- ------------------------------------------------------------ pure layout
--
-- Every draw is a table:
--   { rect = colour, x, y, w, h, r }          a filled (rounded) rectangle
--   { text = s, x, y, paper, ink }            the game's 8x8 font
--   { small = s, x, y, colour }               the cart's small font
--   { star = true, x, y }  { ball = true, x, y }
--   { hp = frac, x, y, w, h, colour }         an HP bar (track and fill)
--   { balls = true, x, y, side }              a trainer's six balls
--   { tags = side, x, y, step, up }           the stat tags

-- GetHPPal's thresholds (ui/Hud.lua): green from 25 pixels of 48, yellow
-- from 10.
function BattleCards.hpColour(pixels)
  pixels = pixels or 0
  if pixels >= 25 then return "green" end
  if pixels >= 10 then return "yellow" end
  return "red"
end

local function card(out, x, y, w, h)
  local C = BattleCards.COL
  out[#out + 1] = { rect = C.shadow, x = x + 1, y = y + 2, w = w, h = h, r = BattleCards.RADIUS }
  out[#out + 1] = { rect = C.bar, x = x, y = y, w = w, h = h, r = BattleCards.RADIUS }
  out[#out + 1] = { rect = C.paper, x = x + 1, y = y + 1, w = w - 2, h = h - 2, r = BattleCards.RADIUS - 1 }
end

local function bar(out, x, y, w)
  local C = BattleCards.COL
  -- Rounded on top, square where it meets the body.
  out[#out + 1] = { rect = C.bar, x = x, y = y, w = w, h = BattleCards.BAR_H, r = BattleCards.RADIUS }
  out[#out + 1] = { rect = C.bar, x = x, y = y + BattleCards.BAR_H - 5, w = w, h = 5 }
end

-- The name, gender and star on the bar.  Returns the x after them.
local function title(out, m, x, y)
  local C = BattleCards.COL
  local name = m.name or "?"
  out[#out + 1] = { text = name, x = x + 5, y = y + 2, paper = C.bar, ink = C.white }
  local nx = x + 5 + BattleCards.measure(name)
  if m.gender == "male" or m.gender == "female" then
    out[#out + 1] = { text = m.gender == "male" and "\u{2642}" or "\u{2640}", x = nx, y = y + 2,
      paper = C.bar, ink = C[m.gender], gender = m.gender }
    nx = nx + 8
  end
  if m.shiny then
    out[#out + 1] = { star = true, x = nx + 1, y = y + 2 }
    nx = nx + 9
  end
  return nx
end

-- What the INFO panel's cards are made of too (ui/InfoCards.lua).
BattleCards.parts = { card = card, bar = bar, title = title }

-- The status badge: the three letters in the small font on the status
-- colour, on the card's top right corner, with a rim of the card's paper
-- round it.  It rises BADGE_RISE px over the card.
BattleCards.BADGE_RISE = 8
function BattleCards.badge(out, key, x, y, w, colour)
  if not key or key == "" or key == "OK" then return out end
  local C = BattleCards.COL
  local tw = SmallFont.width(key)
  local bw = tw + 6
  local bx = x + w - 4 - bw
  -- Over the card's top edge, clear of the bar's name, gender and star
  -- (playtest: it covered a nine-letter name's star).
  local by = y - BattleCards.BADGE_RISE
  out[#out + 1] = { rect = C.paper, x = bx - 1, y = by - 1, w = bw + 2, h = 11, r = 4, badge = key }
  out[#out + 1] = { rect = colour or BattleCards.STATUS_COL[key] or C.grey, x = bx, y = by, w = bw, h = 9, r = 3 }
  out[#out + 1] = { small = key, x = bx + 3, y = by + 1, colour = C.white }
  return out
end

-- `m` = { name, level, gender, shiny, status ("BRN"...), statusColour,
-- caught, pixels (of 48), showLevel }.  (x, y) is the card's top left.
function BattleCards.enemyCard(m, x, y)
  local out = {}
  local w, h = BattleCards.W, BattleCards.ENEMY_H
  card(out, x, y, w, h)
  bar(out, x, y, w)
  title(out, m, x, y)
  local by = y + 15
  local lx = x + 5
  if m.caught then
    out[#out + 1] = { ball = true, x = lx, y = by - 1 }
    lx = lx + 10
  end
  if m.showLevel ~= false then
    local level = "Lv" .. tostring(math.floor(tonumber(m.level) or 1))
    out[#out + 1] = { small = level, x = lx, y = by - 1, colour = BattleCards.COL.ink }
    lx = lx + SmallFont.width(level) + 4
  end
  out[#out + 1] = { hp = (m.pixels or 0) / 48, x = lx, y = by, w = x + w - 6 - lx, h = 5,
    colour = BattleCards.hpColour(m.pixels) }
  BattleCards.badge(out, m.status, x, y, w, m.statusColour)
  return out
end

-- `m` adds hp, maxHp and exp (0-1).
function BattleCards.playerCard(m, x, y)
  local out = {}
  local C = BattleCards.COL
  local w, h = BattleCards.W, BattleCards.PLAYER_H
  card(out, x, y, w, h)
  bar(out, x, y, w)
  title(out, m, x, y)
  local by = y + 15
  local lx = x + 5
  if m.showLevel ~= false then
    local level = "Lv" .. tostring(math.floor(tonumber(m.level) or 1))
    out[#out + 1] = { small = level, x = lx, y = by - 1, colour = C.ink }
    lx = lx + SmallFont.width(level) + 4
  end
  local nums = ("%d/%d"):format(math.floor(m.hp or 0), math.floor(m.maxHp or 0))
  local nw = SmallFont.width(nums)
  out[#out + 1] = { hp = (m.pixels or 0) / 48, x = lx, y = by, w = x + w - 5 - nw - 4 - lx, h = 5,
    colour = BattleCards.hpColour(m.pixels) }
  out[#out + 1] = { small = nums, x = x + w - 5 - nw, y = by - 1, colour = C.ink }
  -- The experience line along the bottom.
  local ew = w - 11
  out[#out + 1] = { rect = C.rule, x = x + 5, y = y + h - 8, w = ew, h = 2 }
  local fill = math.floor(ew * math.max(0, math.min(1, m.exp or 0)) + 0.5)
  if fill > 0 then out[#out + 1] = { rect = C.exp, x = x + 5, y = y + h - 8, w = fill, h = 2 } end
  BattleCards.badge(out, m.status, x, y, w, m.statusColour)
  return out
end

-- A trainer's party before the first send-out: a short card with the six
-- balls (the engine's own ball tiles).
function BattleCards.ballsCard(side, x, y)
  local out = {}
  card(out, x, y, BattleCards.W, BattleCards.BALLS_H)
  out[#out + 1] = { balls = true, side = side, x = x + math.floor((BattleCards.W - 48) / 2), y = y + 3 }
  return out
end

-- The stat tags' places: under the enemy's card (left to right), over the
-- player's (left to right, the badge is on the right).  Pixel positions.
function BattleCards.tagCells(side, x, y)
  local cells = {}
  for i = 0, 3 do
    if side == "enemy" then
      cells[#cells + 1] = { x + 4 + i * 16, y + BattleCards.ENEMY_H + 4 }
    else
      cells[#cells + 1] = { x + 4 + i * 16, y - 9 }
    end
  end
  return cells
end

-- The weather chip, 20x20 round: the icon (16x16) in it.
BattleCards.CHIP = 20
function BattleCards.chip(x, y)
  local out = {}
  local C = BattleCards.COL
  out[#out + 1] = { rect = C.shadow, x = x + 1, y = y + 2, w = BattleCards.CHIP, h = BattleCards.CHIP, r = 9 }
  out[#out + 1] = { rect = C.bar, x = x, y = y, w = BattleCards.CHIP, h = BattleCards.CHIP, r = 9 }
  out[#out + 1] = { rect = C.chip, x = x + 1, y = y + 1, w = BattleCards.CHIP - 2, h = BattleCards.CHIP - 2, r = 8 }
  return out
end

-- Where the pieces go in a 3D frame `w` x `h` GB pixels: the enemy's card
-- top left, the player's on the right over the bottom zone, the engine's
-- 160x144 bottom layer centred with its last row on the bottom margin, the
-- weather chip at the top middle.
function BattleCards.layout3d(w, h)
  local m = BattleCards.MARGIN
  local mb = (h >= 144 + 2 * m) and m or 0
  local bottomTop = h - mb - BattleCards.BOTTOM_H
  return {
    w = w, h = h,
    -- The enemy's badge rises over its card: room for it under the edge.
    enemy = { x = m, y = m + BattleCards.BADGE_RISE },
    -- gpicart (playtest, 2026-11-17): the player's card right on top of the
    -- action piece, at the bottom right, away from the enemy Pokemon.  Over
    -- the buttons (and at messages); over the list's tab while it is open.
    player = { x = w - m - BattleCards.W,
      y = h - mb - BattleCards.BUTTONS_H - BattleCards.STACK_GAP - BattleCards.PLAYER_H },
    playerMoves = { x = w - m - BattleCards.W,
      y = h - mb - BattleCards.LIST_H - BattleCards.TAB_LIFT - BattleCards.STACK_GAP - BattleCards.PLAYER_H },
    bottom = { x = math.floor((w - 160) / 2), y = h - mb - 144 },
    bottomTop = bottomTop,
    weather = { x = math.floor((w - BattleCards.CHIP) / 2), y = m },
    buttons = { x = w - m - BattleCards.BUTTONS_W, y = h - mb - BattleCards.BUTTONS_H },
    moves = { x = w - m - BattleCards.LIST_W, y = h - mb - BattleCards.LIST_H },
    -- SELECT's chip: right-aligned QUICK_GAP px left of the buttons, on the
    -- Bag row; `room` from the left margin.
    quick = { right = w - m - BattleCards.BUTTONS_W - BattleCards.QUICK_GAP,
      room = w - m - BattleCards.BUTTONS_W - BattleCards.QUICK_GAP - m,
      row = h - mb - BattleCards.BUTTON_H },
  }
end

-- ------------------------------------------------------------ the menu and the move list

-- Four buttons of 60x19, 4 px apart, in Polished's order (Fight, Pokemon /
-- Bag, Run), coloured as the phone's app tiles.
BattleCards.BUTTON_W, BattleCards.BUTTON_H, BattleCards.BUTTON_GAP = 60, 19, 4
BattleCards.BUTTONS_W = 2 * 60 + 4
BattleCards.BUTTONS_H = 2 * 19 + 4
BattleCards.BUTTON_COL = { { 216, 72, 64 }, { 56, 152, 96 }, { 216, 136, 40 }, { 72, 120, 200 } }
-- The move list: four rows of 10 px on a 150x44 card, a navy tab over its
-- top left with the picked move's category, type, power and accuracy.
BattleCards.LIST_W, BattleCards.LIST_H, BattleCards.ROW_H = 150, 44, 10
BattleCards.TAB_W, BattleCards.TAB_H = 124, 15
-- How far the tab rides over the list's top.
BattleCards.TAB_LIFT = 11
BattleCards.PICKED = { 255, 232, 160 }
BattleCards.TAB_LABEL = { 176, 184, 208 }
-- The engine's cursor glyphs (Chrome.CURSOR, CURSOR_HOLLOW).
BattleCards.CURSOR, BattleCards.CURSOR_HOLLOW = 0xED, 0xEC

local function darker(c, f)
  return { math.floor(c[1] * f), math.floor(c[2] * f), math.floor(c[3] * f) }
end

-- The labels on the buttons: the engine's (menuLabels), "Pokémon" written
-- out for the second outside the contest, and the contest's "PARKBALL×20"
-- as "Ball×20" (it would not fit a button).
function BattleCards.buttonLabels(labels, contest)
  local out = {}
  for i = 1, 4 do out[i] = tostring(labels and labels[i] or "") end
  if contest then
    local n = out[3]:match("(%d+)$")
    if n then out[3] = "Ball\195\151" .. n end
  else
    out[2] = "Pok\195\169mon"
  end
  return out
end

-- The buttons at (x, y), `index` the picked one (a gold outline).
function BattleCards.buttons(labels, index, x, y)
  local out = {}
  local C = BattleCards.COL
  local bw, bh, gap = BattleCards.BUTTON_W, BattleCards.BUTTON_H, BattleCards.BUTTON_GAP
  for i = 1, 4 do
    local bx = x + ((i - 1) % 2) * (bw + gap)
    local by = y + math.floor((i - 1) / 2) * (bh + gap)
    local colour = BattleCards.BUTTON_COL[i]
    if i == index then
      out[#out + 1] = { rect = C.gold, x = bx - 2, y = by - 2, w = bw + 4, h = bh + 4, r = 6, picked = i }
    else
      out[#out + 1] = { rect = C.shadow, x = bx + 1, y = by + 2, w = bw, h = bh, r = 4 }
    end
    out[#out + 1] = { rect = darker(colour, 0.7), x = bx, y = by, w = bw, h = bh, r = 4 }
    out[#out + 1] = { rect = colour, x = bx, y = by, w = bw, h = bh - 2, r = 4, button = i }
    local label = labels[i] or ""
    out[#out + 1] = { text = label, x = bx + math.floor((bw - BattleCards.measure(label)) / 2), y = by + 5,
      paper = colour, ink = C.white }
  end
  return out
end

-- `rows` = { { name, colour (the type's), pp, maxPp, grey, mark = { text,
-- colour } } } in order; `picked` the cursor's row, `swap` the row held for
-- a swap.  (x, y) is the list card's top left; the tab rides 11 px over it.
-- `info` = { category, type, power, accuracy (nil: never misses),
-- disabled } for the picked move, or nil.
function BattleCards.moveList(rows, picked, swap, info, x, y)
  local out = {}
  local C = BattleCards.COL
  local w = BattleCards.LIST_W
  -- The tab first: the card covers its rounded bottom.
  local tx, ty = x + 4, y - BattleCards.TAB_LIFT
  out[#out + 1] = { rect = C.bar, x = tx, y = ty, w = BattleCards.TAB_W, h = BattleCards.TAB_H, r = 4, tab = true }
  if info then
    out[#out + 1] = { category = info.category, x = tx + 4, y = ty + 2, w = 16 }
    out[#out + 1] = { typeIcon = info.type, category = info.category, x = tx + 23, y = ty + 2, w = 32 }
    if info.disabled then
      out[#out + 1] = { small = "Disabled!", x = tx + 59, y = ty + 3, colour = C.white }
    else
      local power = tonumber(info.power) or 0
      local px = tx + 59
      out[#out + 1] = { small = "Pow", x = px, y = ty + 3, colour = BattleCards.TAB_LABEL }
      px = px + SmallFont.width("Pow") + 2
      local pv = power >= 2 and tostring(power) or "--"
      out[#out + 1] = { small = pv, x = px, y = ty + 3, colour = C.white, power = pv }
      px = px + SmallFont.width(pv) + 5
      out[#out + 1] = { small = "Acc", x = px, y = ty + 3, colour = BattleCards.TAB_LABEL }
      px = px + SmallFont.width("Acc") + 2
      local av = info.accuracy and tostring(math.floor(info.accuracy)) or "--"
      out[#out + 1] = { small = av, x = px, y = ty + 3, colour = C.white, accuracy = av }
    end
  end
  card(out, x, y, w, BattleCards.LIST_H)
  for i, row in ipairs(rows) do
    local ry = y + 2 + (i - 1) * BattleCards.ROW_H
    local paper = C.paper
    if i == picked then
      paper = BattleCards.PICKED
      out[#out + 1] = { rect = paper, x = x + 1, y = ry, w = w - 2, h = BattleCards.ROW_H, row = i }
    end
    out[#out + 1] = { rect = row.colour or C.grey, x = x + 3, y = ry + 1, w = 3, h = 8, stripe = i }
    if i == picked then
      out[#out + 1] = { code = BattleCards.CURSOR, x = x + 7, y = ry + 1, paper = paper, ink = C.ink }
    elseif i == swap then
      out[#out + 1] = { code = BattleCards.CURSOR_HOLLOW, x = x + 7, y = ry + 1, paper = paper, ink = C.ink }
    end
    out[#out + 1] = { text = row.name or "?", x = x + 15, y = ry + 1, paper = paper,
      ink = row.grey and C.grey or C.ink, grey = row.grey or nil }
    local pp = ("%d/%d"):format(math.floor(row.pp or 0), math.floor(row.maxPp or 0))
    local ppx = x + w - 5 - SmallFont.width(pp)
    out[#out + 1] = { small = pp, x = ppx, y = ry + 2, colour = (i == picked and not row.grey) and C.ink or C.grey }
    if row.mark then
      out[#out + 1] = { mark = row.mark.text, colour = row.mark.colour, x = ppx - 10, y = ry + 2 }
    end
  end
  return out
end

-- ------------------------------------------------------------ SELECT's item

-- The chip left of the Bag button (docs/dev/quick-item-hint-plan.md): a
-- navy key cap that says SELECT, the item's name and how many are left, in
-- the small font on a white card.  One line, QUICK_H tall; two (the key cap
-- and the count over the name), QUICK_H2 tall, when one is wider than
-- `room`; nil when neither fits.
BattleCards.QUICK_KEY = "SELECT"
BattleCards.QUICK_H, BattleCards.QUICK_H2 = 13, 22
BattleCards.QUICK_GAP = 4

-- The chip's shape for `hint` = { name, count } (QuickItem.hint) in
-- `room` px: "one" or "two", the width and the height; nil when it does
-- not fit.
function BattleCards.quickSize(hint, room)
  local keyW = SmallFont.width(BattleCards.QUICK_KEY) + 8
  local nameW = SmallFont.width(hint.name)
  local countW = SmallFont.width("\195\151" .. tostring(hint.count))
  local one = keyW + 4 + nameW + 4 + countW + 5
  if one <= room then return "one", one, BattleCards.QUICK_H end
  local two = math.max(keyW + 4 + countW + 5, 5 + nameW + 5)
  if two <= room then return "two", two, BattleCards.QUICK_H2 end
  return nil
end

-- The chip's draws with its top left at (x, y), its width and height; nil
-- when it does not fit.
function BattleCards.quickChip(hint, room, x, y)
  if not hint then return nil end
  local shape, w, h = BattleCards.quickSize(hint, room)
  if not shape then return nil end
  local C = BattleCards.COL
  local out = {}
  local keyW = SmallFont.width(BattleCards.QUICK_KEY) + 8
  local count = "\195\151" .. tostring(hint.count)
  card(out, x, y, w, h)
  if shape == "one" then
    out[#out + 1] = { rect = C.bar, x = x, y = y, w = keyW, h = h, r = BattleCards.RADIUS, key = true }
    out[#out + 1] = { small = BattleCards.QUICK_KEY, x = x + 4, y = y + 3, colour = C.white }
    out[#out + 1] = { small = hint.name, x = x + keyW + 4, y = y + 3, colour = C.ink, name = true }
    out[#out + 1] = { small = count, x = x + w - 5 - SmallFont.width(count), y = y + 3, colour = C.grey,
      count = true }
  else
    out[#out + 1] = { rect = C.bar, x = x, y = y, w = keyW, h = 11, r = BattleCards.RADIUS, key = true }
    out[#out + 1] = { small = BattleCards.QUICK_KEY, x = x + 4, y = y + 2, colour = C.white }
    out[#out + 1] = { small = count, x = x + w - 5 - SmallFont.width(count), y = y + 2, colour = C.grey,
      count = true }
    out[#out + 1] = { small = hint.name, x = x + 5, y = y + 12, colour = C.ink, name = true }
  end
  return out, w, h
end

-- Where the chip goes in the 3D layout `L`: its top left, or nil.
function BattleCards.quickAt(L, hint)
  if not hint then return nil end
  local shape, w, h = BattleCards.quickSize(hint, L.quick.room)
  if not shape then return nil end
  -- One line centred on the Bag row; two lines with their bottom on it.
  local y = shape == "one" and L.quick.row + math.floor((BattleCards.BUTTON_H - h) / 2)
    or L.quick.row + BattleCards.BUTTON_H - h
  return L.quick.right - w, y, w, h
end

-- ------------------------------------------------------------ drawing

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The game's font at a pixel position, `ink` on `paper` (ui/BagView.lua).
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local STAR = { "...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##" }
local BALL = { ".#####.", "#rrrrr#", "#rrrrr#", "#######", "#wwwww#", "#wwwww#", ".#####." }

local function pixels(rows, x, y, inks)
  local G = love.graphics
  for r, line in ipairs(rows) do
    for c = 1, #line do
      local ch = line:sub(c, c)
      local ink = inks[ch]
      if ink then
        setColour(ink)
        G.rectangle("fill", x + c - 1, y + r - 1, 1, 1)
      end
    end
  end
end

-- One glyph of the game's font by code (the cursors), `ink` on `paper`.
local function glyph(code, px, py, paper, ink)
  local G = love.graphics
  local Font = require("src.render.Font")
  local GbcPalette = require("src.render.GbcPalette")
  setColour(paper)
  G.rectangle("fill", px, py, 8, 8)
  if GbcPalette.available() then
    local previous = G.getShader()
    G.setColor(1, 1, 1, 1)
    GbcPalette.useRaw({ paper, paper, paper, ink })
    Font.drawCode(code, px, py)
    G.setShader(previous)
  else
    setColour(ink)
    Font.drawCode(code, px, py)
  end
end

-- EFFECTIVENESS's marks (battle/Chevrons.lua) in small pixels: ▲ and ▼ as
-- 3x5 arrows, × as a small x.
local ARROWS = {
  up = { ".#.", "###", ".#.", ".#.", ".#." },
  down = { ".#.", ".#.", ".#.", "###", ".#." },
}
local function mark(str, x, y, colour)
  local C = BattleCards.COL
  local ink = BattleCards.MARK_COL[colour] or C.grey
  for c in utf8chars(str) do
    if c == "\226\150\178" then pixels(ARROWS.up, x, y, { ["#"] = ink }); x = x + 4
    elseif c == "\226\150\188" then pixels(ARROWS.down, x, y, { ["#"] = ink }); x = x + 4
    else x = SmallFont.print("x", x, y, ink) + 1 end
  end
end
BattleCards.MARK_COL = { up = { 0, 168, 0 }, down = { 216, 0, 0 }, none = { 120, 120, 120 } }

-- A mark's width as `mark` draws it (an arrow is 3 px and 1 of air).
function BattleCards.markWidth(str)
  local w = 0
  for c in utf8chars(str or "") do
    if c == "\226\150\178" or c == "\226\150\188" then w = w + 4
    else w = w + SmallFont.width("x") + 1 end
  end
  return math.max(0, w - 1)
end

function BattleCards.drawList(list, ctx)
  local G = love.graphics
  local C = BattleCards.COL
  ctx = ctx or {}
  for _, d in ipairs(list) do
    if d.rect then
      setColour(d.rect)
      if d.r then G.rectangle("fill", d.x, d.y, d.w, d.h, d.r, d.r)
      else G.rectangle("fill", d.x, d.y, d.w, d.h) end
    elseif d.text then
      text(d.text, d.x, d.y, d.paper, d.ink)
    elseif d.small then
      SmallFont.print(d.small, d.x, d.y, d.colour)
    elseif d.star then
      pixels(STAR, d.x, d.y, { ["#"] = C.gold })
    elseif d.ball then
      pixels(BALL, d.x, d.y, { ["#"] = C.ink, r = C.red, w = C.white })
    elseif d.hp then
      setColour(C.ink)
      G.rectangle("fill", d.x, d.y, d.w, d.h, 2, 2)
      setColour(C.track)
      G.rectangle("fill", d.x + 1, d.y + 1, d.w - 2, d.h - 2)
      local fill = math.floor((d.w - 2) * math.max(0, math.min(1, d.hp)) + 0.5)
      if d.hp > 0 and fill < 1 then fill = 1 end
      if fill > 0 then
        setColour(C[d.colour] or C.green)
        G.rectangle("fill", d.x + 1, d.y + 1, fill, d.h - 2)
      end
    elseif d.code then
      glyph(d.code, d.x, d.y, d.paper, d.ink)
    elseif d.mark then
      mark(d.mark, d.x, d.y, d.colour)
    elseif d.typeIcon and ctx.typeIcon then
      ctx.typeIcon(d.typeIcon, d.category, d.x, d.y)
    elseif d.category and ctx.categoryIcon then
      ctx.categoryIcon(d.category, d.typeFor, d.x, d.y)
    elseif d.balls and ctx.balls then
      ctx.balls(d.side, d.x, d.y)
    end
  end
  G.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the battle

-- The option: "3d" (the cards in a battle the voxel mod stages) or
-- "classic" (Polished's HUD, or the mod's own in 3D).
BattleCards.state = { options = nil, capturing = false, failed = false, hud = nil, Log = nil }

function BattleCards.value(save)
  local Options = BattleCards.state.options
  if not Options then return "3d" end
  local v
  if save then v = Options.get(save, "battleHud")
  elseif Options.current then v = Options.current("battleHud") end
  return v or "3d"
end

-- Whether the HUD wraps draw the cards now.  In PR 1 only while the 3D
-- draw is capturing them.
function BattleCards.on(_state)
  return BattleCards.state.capturing == true and BattleCards.state.hud ~= nil
end

local function statusKey(state, mon, side, Hud)
  if not mon then return nil end
  local s = state:hudStatus(mon, side)
  local index = Hud.STATUS_INDEX[s or ""] or 0
  local key = Hud.STATUS_KEY[index]
  if key == "OK" then return nil end
  return key
end

local function statusColour(hud, key)
  local s = hud and hud.ui and hud.ui.status
  return key and s and s[key] or nil
end

local function context(state)
  return {
    balls = function(side, x, y)
      local party = state.battle and (side == "enemy" and state.battle.enemyParty or state.battle.party)
      if state.hud and state.hud.drawBallRow then state.hud:drawBallRow(party, x / 8, y / 8, 1) end
    end,
  }
end

-- The stat tags on the cards' cells (ui/StatTags.lua chooses them); the
-- INFO panel says them itself.
local function tags(state, side, x, y, hud, Hud)
  if state.cartInfoOpen then return end
  local cells = BattleCards.tagCells(side, x, y)
  local tiles = {}
  for i, c in ipairs(cells) do tiles[i] = { c[1] / 8, c[2] / 8 } end
  Hud.StatTags.draw(state, side, hud.ui, tiles)
end

-- The enemy's card (or its trainer's balls) at (x, y).
function BattleCards.drawEnemy(state, x, y)
  local hud = BattleCards.state.hud
  local Hud = require(here .. "Hud")
  local LevelDisplay = require("src.ui.LevelDisplay")
  local enemy = state:activeMon("enemy")
  if not state:statusHUDVisible() then return end
  if enemy and state.showEnemyHud and not state:hudCleared("enemy") then
    local key = statusKey(state, enemy, "enemy", Hud)
    BattleCards.drawList(BattleCards.enemyCard({
      name = state:name(enemy), level = enemy.level, gender = enemy.gender, shiny = enemy.shiny,
      status = key, statusColour = statusColour(hud, key), caught = state:caughtMarkerVisible(),
      pixels = state:hudHpPixels(enemy, "enemy"),
      showLevel = LevelDisplay.visible(enemy, "battle.enemy", state.game),
    }, x, y), context(state))
    tags(state, "enemy", x, y, hud, Hud)
  elseif state.ballRows and state.ballRows.enemy then
    BattleCards.drawList(BattleCards.ballsCard("enemy", x, y), context(state))
  end
end

function BattleCards.drawPlayer(state, x, y)
  local hud = BattleCards.state.hud
  local Hud = require(here .. "Hud")
  local LevelDisplay = require("src.ui.LevelDisplay")
  local BattleHud = require("src.ui.gen2.BattleHud")
  local player = state:activeMon("player")
  if not state:statusHUDVisible() then return end
  if player and state.showPlayerHud and not state:hudCleared("player") then
    local key = statusKey(state, player, "player", Hud)
    BattleCards.drawList(BattleCards.playerCard({
      name = state:name(player), level = state.shownLevel or player.level, gender = player.gender,
      shiny = player.shiny, status = key, statusColour = statusColour(hud, key),
      pixels = state:hudHpPixels(player, "player"), hp = state:hudHp(player, "player"),
      maxHp = player.maxHp or (player.stats and player.stats.hp) or 0,
      exp = (state.shownExp or 0) / BattleHud.EXP_LENGTH_PX,
      showLevel = LevelDisplay.visible(player, "battle.player", state.game),
    }, x, y), context(state))
    tags(state, "player", x, y, hud, Hud)
  elseif state.ballRows and state.ballRows.player then
    BattleCards.drawList(BattleCards.ballsCard("player", x, y + BattleCards.PLAYER_H - BattleCards.BALLS_H),
      context(state))
  end
end

-- The weather chip with its icon, or nothing.
function BattleCards.drawWeather(state, x, y)
  local hud = BattleCards.state.hud
  local Hud = require(here .. "Hud")
  local weather = state.battle and state.battle.weather
  if not (hud and weather and Hud.WEATHER[weather]) then return false end
  BattleCards.drawList(BattleCards.chip(x, y))
  love.graphics.push()
  love.graphics.translate(x + 2 - Hud.WEATHER_X, y + 2 - Hud.WEATHER_Y)
  local ok = hud:drawWeather(weather, state.palettes and state.palettes.battleObjects)
  love.graphics.pop()
  return ok
end

-- SELECT's item on this battle screen (battle/QuickItem.lua), or nil.
function BattleCards.quickHint(state)
  local ok, QuickItem = pcall(require, (here:gsub("ui%.$", "")) .. "battle.QuickItem")
  if not (ok and type(QuickItem) == "table" and QuickItem.hint) then return nil end
  return QuickItem.hint(state)
end

-- The buttons at (x, y), from the engine's labels and cursor.
function BattleCards.drawMenu(state, x, y)
  local labels = BattleCards.buttonLabels(state:menuLabels(), state.contest)
  BattleCards.drawList(BattleCards.buttons(labels, state.menuIndex, x, y))
end

-- A move's type as the battle sees it: Hidden Power by the DVs, or "???"
-- (UNKNOWN_T) before the Type Prism (docs/dev/info-unlocks-plan.md,
-- decision 9).
function BattleCards.moveType(battle, fighter, id, default)
  local engineDef = battle and battle.moveDef and battle:moveDef(id)
  if not (engineDef and engineDef.effect == "EFFECT_HIDDEN_POWER" and battle.hiddenPower) then return default end
  if not require((here:gsub("ui%.$", "")) .. "InfoUnlocks").current("TYPE_PRISM") then return "UNKNOWN_T" end
  local ok, _, t = pcall(battle.hiddenPower, battle, fighter, engineDef)
  return (ok and t) or default
end

-- What the tab says about `move` (ui/Hud.lua's move info record, Hidden
-- Power by the battle's own type).
function BattleCards.moveInfo(state, move, hud)
  local data = state.game and state.game.data
  local def = (hud and hud.moves and hud.moves[move.id]) or (data and data.moves and data.moves[move.id]) or {}
  local battle = state.battle
  local fighter = battle and battle.player
  local typeName = BattleCards.moveType(battle, fighter, move.id, def.type or "NORMAL")
  local never = def.ignoresAccuracy or def.accuracyRaw == 255 or def.accuracy == nil
  return {
    category = def.category and tostring(def.category):upper() or "PHYSICAL",
    type = typeName, power = def.power, accuracy = (not never) and tonumber(def.accuracy) or nil,
    disabled = fighter and battle.moveDisabled and battle:moveDisabled(fighter, move.id) or false,
  }
end

-- The move list at (x, y) (its tab above it).
function BattleCards.drawMoves(state, x, y)
  local hud = BattleCards.state.hud
  local Hud = require(here .. "Hud")
  local Mon = require("src.battle.gen2.Mon")
  local data = state.game and state.game.data
  local battle = state.battle
  local fighter = battle and battle.player
  local types = hud and hud.ui and hud.ui.types or {}
  local moves = state:playerMoves() or {}
  local marks = BattleCards.state.marks
  local rows = {}
  for i, move in ipairs(moves) do
    local info = BattleCards.moveInfo(state, move, hud)
    local def = data and data.moves and data.moves[move.id]
    local row = {
      name = (def and def.name) or move.id, colour = types[info.type],
      pp = move.pp or 0, maxPp = move.maxPp or Mon.maxPpOf(move, data),
      grey = (move.pp or 0) <= 0 or info.disabled,
    }
    if marks and marks.on() and fighter and battle.enemy then
      local ok, sign, colour = pcall(marks.forMove, battle, fighter, battle.enemy, move.id)
      if ok and sign then row.mark = { text = sign, colour = colour } end
    end
    rows[i] = row
  end
  local picked = moves[state.moveIndex]
  local info = picked and BattleCards.moveInfo(state, picked, hud)
  local ctx = {
    categoryIcon = function(category, _, px, py)
      local cats = { PHYSICAL = 0, SPECIAL = 1, STATUS = 2 }
      local c = cats[category or "PHYSICAL"] or 0
      local pals = Hud.typeCatColors(hud.ui, category, info and info.type)
      hud:drawTileOf("CategoryIconGFX", c * 2, 2, px / 8, py / 8, pals)
      hud:drawTileOf("CategoryIconGFX", c * 2 + 1, 2, px / 8 + 1, py / 8, pals)
    end,
    typeIcon = function(typeName, category, px, py)
      local t = (hud.ui.typeIndex or {})[typeName] or 0
      local pals = Hud.typeCatColors(hud.ui, category, typeName)
      for k = 0, 3 do hud:drawTileOf("TypeIconGFX", t * 4 + k, 4, px / 8 + k, py / 8, pals) end
    end,
  }
  BattleCards.drawList(BattleCards.moveList(rows, state.moveIndex, state.moveSwapIndex, info, x, y), ctx)
end

-- The engine's bottom while the cart draws the action piece: at the menu
-- only a message, when there is one (the contest's), in its box.
function BattleCards.drawBottomAround(state, ox)
  if state.phase ~= "menu" or state.message == nil or state.message == "" then return end
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.paletteBox(0, 12, 20 + (ox or 0), 6, state:textboxPalette())
  state:printMessage(ox)
  love.graphics.setColor(1, 1, 1, 1)
end

-- Whether the cart draws the bottom's action piece (the buttons or the
-- move list) in place of the engine's boxes now.
function BattleCards.action(state)
  if not (state.phase == "menu" or state.phase == "moves") then return nil end
  if not state:bottomUIVisible() or state.captureScreen then return nil end
  return state.phase
end

-- ------------------------------------------------------------ the 3D draw

-- The mod's GoldBattleHud.draw(state, e, shot, w, h, capture), replaced.
-- The same three layers through the mod's own `capture`, drawn as they are
-- (no ink shader, no glass), at the mod's whole scale.  Returns the mod's
-- layout record, as its own draw does.
function BattleCards.draw3d(H, state, e, _shot, w, h, capture)
  local Chrome = require("src.ui.gen2.Chrome")
  local x, y, pw, ph = Chrome.playfieldRect(w, h)
  local fit = Chrome.fitScale(w, h)
  local field = require("src.render.Playfield")
  local dpi = type(field.pixelScale) == "function" and field.ratio() or 1
  x, y, pw, ph, fit = x * dpi, y * dpi, pw * dpi, ph * dpi, fit * dpi
  local r = H.layout(x, y, pw, ph, fit)
  local s = r.scale
  local gw, gh = math.floor(pw / s), math.floor(ph / s)
  local ox, oy = x + math.floor((pw - gw * s) / 2), y + math.floor((ph - gh * s) / 2)
  local L = BattleCards.layout3d(gw, gh)
  local cx, cy = BattleCards.CAPTURE_X, BattleCards.CAPTURE_Y

  local st = BattleCards.state
  st.capturing = true
  local layers = {}
  local ok, err = pcall(function()
    layers.enemy = capture(e, "enemyHud", function() state:drawEnemyHud() end)
    layers.player = capture(e, "playerHud", function() state:drawPlayerHud() end)
    if state.phase == "menu" and state.battle and state.battle.weather then
      layers.weather = capture(e, "cartWeather", function() BattleCards.drawWeather(state, cx, cy) end)
    end
    local action = BattleCards.action(state)
    if action == "menu" then
      layers.action = capture(e, "cartAction", function() BattleCards.drawMenu(state, cx, cy) end)
      local hint = BattleCards.quickHint(state)
      local qx, qy = BattleCards.quickAt(L, hint)
      if qx then
        layers.quick = capture(e, "cartQuick", function()
          BattleCards.drawList((BattleCards.quickChip(hint, L.quick.room, cx, cy)))
        end, 256, 48)
        layers.quickAt = { qx, qy }
      end
    elseif action == "moves" then
      layers.action = capture(e, "cartAction", function()
        BattleCards.drawMoves(state, cx, cy + BattleCards.TAB_LIFT)
      end)
    end
    local emptyMenu = state.phase == "menu" and (state.message == nil or state.message == "")
    local oldBox = Chrome.paletteBox
    -- At the action menu the message is blank: no empty full-width frame
    -- under the menu (the mod's own rule).
    Chrome.paletteBox = function(tx, ty, ...)
      if emptyMenu and tx == 0 and ty == 12 then return end
      return oldBox(tx, ty, ...)
    end
    local okB, bottom = pcall(capture, e, "bottomHud", function() state:drawBottom(0) end, 160, 144)
    Chrome.paletteBox = oldBox
    if not okB then error(bottom, 0) end
    layers.bottom = bottom
  end)
  st.capturing = false
  if not ok then error(err, 0) end

  local G = love.graphics
  G.push("all")
  G.scale(1 / dpi, 1 / dpi)
  G.setShader()
  G.setColor(1, 1, 1, 1)
  G.setBlendMode("alpha", "premultiplied")
  local function put(canvas, gx, gy)
    if canvas then G.draw(canvas, ox + gx * s, oy + gy * s, 0, s, s) end
  end
  put(layers.enemy, L.enemy.x - cx, L.enemy.y - cy)
  local at = state.phase == "moves" and layers.action and L.playerMoves or L.player
  put(layers.player, at.x - cx, at.y - cy)
  put(layers.weather, L.weather.x - cx, L.weather.y - cy)
  if state:bottomUIVisible() then put(layers.bottom, L.bottom.x, L.bottom.y) end
  if layers.action and state.phase == "menu" then
    put(layers.action, L.buttons.x - cx, L.buttons.y - cy)
    if layers.quick then put(layers.quick, layers.quickAt[1] - cx, layers.quickAt[2] - cy) end
  elseif layers.action then
    put(layers.action, L.moves.x - cx, L.moves.y - cy - BattleCards.TAB_LIFT)
  end
  G.pop()
  return r
end

-- Replaces the mod's HUD draw while BATTLE HUD is 3D.  Installed only when
-- GoldBattleHud has `draw` and `layout`; an error inside the cart's draw is
-- logged once and the mod's own draws from then on.
function BattleCards.installVoxel(V, Options, Log)
  local ok, H = pcall(V.require, "GoldBattleHud")
  if not (ok and type(H) == "table" and type(H.draw) == "function" and type(H.layout) == "function") then
    return false
  end
  if H.cartCards then return false end
  H.cartCards = true
  local st = BattleCards.state
  st.options = st.options or Options
  st.Log = st.Log or Log
  local modDraw = H.draw
  H.draw = function(state, e, shot, w, h, capture)
    if st.failed or not st.hud or BattleCards.value() ~= "3d" then
      return modDraw(state, e, shot, w, h, capture)
    end
    local good, result = pcall(BattleCards.draw3d, H, state, e, shot, w, h, capture)
    if good then return result end
    st.failed = true
    st.capturing = false
    if st.Log then st.Log.say("battle cards: off for this session, the mod's HUD instead (%s)", tostring(result)) end
    return modDraw(state, e, shot, w, h, capture)
  end
  return true
end

return BattleCards
