-- The summary, drawn in pixels (docs/dev/party-summary-plan.md,
-- PR 2).  The engine's SummaryMenu keeps the model (the pic and its
-- animation, the cry, the mon switch, the move swap); ui/Summary.lua builds
-- the view (Summary.view) and this module turns it into a draw list
-- (ui/MonCard.lua's format):
--
--   the bar    20 px, the bag's dark bar: three tabs in Polished's page
--              colours (Info pink, Stats blue, Moves green), the open one
--              44 px with its name; the mon's icon, nickname and level at
--              the right
--   Info       the picture in a white box (status, Pokérus and "can
--              evolve" badges on it); the nickname with gender and star,
--              the species and its number, the types, OT, ID and the ball;
--              under a rule the nature with the stats it moves, the
--              characteristic, the met line, the experience bar
--   Stats      the picture; the six stats coloured by the nature with
--              their IVs and EVs on the same row, the EV total; under a
--              rule the ability (a Hidden pill for the hidden slot) and its
--              description, the held item and its description
--   Moves      four rows of 20 px: the type's stripe, the name in the
--              game's font, PP; the type, category, power and accuracy in
--              the small font; a footer with the picked move's description
--              and the item.  The cursor and "A Swap" only after A
--   the egg    no tabs: the egg's picture, "Egg", OT and ID unknown, the
--              hatch line
--
-- Every label is in SummaryView.LABELS (small-font labels, not text-box
-- lines), for a later translation.  Pure:
-- tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.SummaryView"):gsub("ui%.SummaryView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local BattleCards = require(ROOT .. "ui.BattleCards")

local SummaryView = {}

SummaryView.W, SummaryView.H, SummaryView.BAR_H = 160, 144, 20
SummaryView.INFO, SummaryView.STATS, SummaryView.MOVES = 0, 1, 2
SummaryView.TABS = { "S_INFO", "S_STATS", "S_MOVES" }
SummaryView.TAB_X, SummaryView.TAB_Y, SummaryView.TAB_W, SummaryView.OPEN_W = 3, 3, 14, 44
SummaryView.PORTRAIT = { x = 4, y = 24, size = 60, pic = 2 }
SummaryView.COLUMN = 68
SummaryView.RIGHT = 156

SummaryView.LABELS = {
  info = "Info", stats = "Stats", moves = "Moves", stat = "Stat", iv = "IV", ev = "EV", pow = "Pow",
  acc = "Acc", pp = "PP", ot = "OT", id = "ID", no = "No.", nature = "nature", hidden = "Hidden",
  hiddenPower = "H.Power",
  noItem = "No item", evTotal = "EV total", swap = "A Swap", dex = "START Dex", egg = "Egg", unknown = "?????",
  toLv = "to Lv", none = "---", lv = "Lv", pokerus = "PKRS",
  met = "Met in the %s", metAt = " at Lv%d", hatched = "Hatched in the %s", trade = " by trade",
  physical = "Physical", special = "Special", status = "Status",
}
local TEXT = SummaryView.LABELS

SummaryView.STAT_ROWS = {
  { key = "hp", name = "HP" }, { key = "attack", name = "Attack" }, { key = "defense", name = "Defense" },
  { key = "specialAttack", name = "Sp.Atk" }, { key = "specialDefense", name = "Sp.Def" },
  { key = "speed", name = "Speed" },
}
SummaryView.NATURE_SHORT = { attack = "Atk", defense = "Def", specialAttack = "Sp.Atk",
  specialDefense = "Sp.Def", speed = "Spe" }

local COL = MonCard.COL
SummaryView.UP, SummaryView.DOWN = COL.red, COL.male
SummaryView.HIDDEN = { 112, 88, 152 }
SummaryView.POKERUS = { 168, 64, 168 }

-- "ADAMANT" -> "Adamant"; a name already in mixed case is kept.
function SummaryView.mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("^%l", string.upper))
end

-- ------------------------------------------------------------ the bar

function SummaryView.barLayout(page)
  local out, x = {}, SummaryView.TAB_X
  for i, id in ipairs(SummaryView.TABS) do
    local open = (i - 1) == page
    local w = open and SummaryView.OPEN_W or SummaryView.TAB_W
    out[#out + 1] = { id = id, x = x, w = w, open = open }
    x = x + w + 2
  end
  return out
end

function SummaryView.bar(out, view)
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = SummaryView.W, h = SummaryView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = SummaryView.BAR_H - 1, w = SummaryView.W, h = 1 }
  if not view.egg then
    for _, t in ipairs(SummaryView.barLayout(view.page or 0)) do
      out[#out + 1] = { tile = t.id, x = t.x, y = SummaryView.TAB_Y, w = t.w, open = t.open }
    end
  end
  out[#out + 1] = { call = "icon", x = 141, y = 2 }
  local name = MonCard.fit(view.egg and TEXT.egg or view.nickname or "", 60)
  out[#out + 1] = { small = name, x = 139 - SmallFont.width(name), y = 3, colour = COL.white }
  if not view.egg then
    local lv = TEXT.lv .. tostring(view.level or 1)
    out[#out + 1] = { small = lv, x = 139 - SmallFont.width(lv), y = 11, colour = COL.tabLabel }
  end
end

-- ------------------------------------------------------------ pieces

local function right(out, text, x, y, colour)
  out[#out + 1] = { small = text, x = x - SmallFont.width(text), y = y, colour = colour }
end

-- The picture's box, the picture, and the badges on it.
function SummaryView.portrait(out, view)
  local p = SummaryView.PORTRAIT
  out[#out + 1] = { rect = COL.rule, x = p.x, y = p.y, w = p.size, h = p.size, r = 4 }
  out[#out + 1] = { rect = COL.paper, x = p.x + 1, y = p.y + 1, w = p.size - 2, h = p.size - 2, r = 3 }
  out[#out + 1] = { call = "pic", x = p.x + p.pic, y = p.y + p.pic, egg = view.egg }
  if view.egg then return end
  local bottom = p.y + p.size - MonCard.BADGE_H - 2
  local status = (view.hp or 1) <= 0 and "FNT" or view.statusKey
  if status then MonCard.badge(out, status, p.x + 3 + MonCard.badgeWidth(status), bottom) end
  if view.pokerus then
    MonCard.badge(out, TEXT.pokerus, p.x + p.size - 3, bottom,
      view.pokerus == "immune" and COL.grey or SummaryView.POKERUS)
  end
  if view.canEvolve then MonCard.glyph(out, MonCard.EVOLVE, p.x + 4, p.y + 4, COL.outline) end
end

SummaryView.BALL = { "..###..", ".#rrr#.", "#rrrrr#", "###.###", "#..#..#", ".#...#.", "..###.." }

-- ------------------------------------------------------------ Info

function SummaryView.metLines(view)
  local met = view.met
  if not met then return {} end
  local time = tostring(met.time or ""):lower()
  local first
  if type(met.how) == "number" then
    first = TEXT.met:format(time) .. TEXT.metAt:format(met.how)
  elseif met.how == "from Egg" then
    first = TEXT.hatched:format(time)
  elseif met.how == "by trade" then
    first = TEXT.met:format(time) .. TEXT.trade
  else
    first = TEXT.met:format(time)
  end
  local lines = { first .. (view.metPlace and "," or ".") }
  if view.metPlace then lines[2] = view.metPlace .. "." end
  return lines
end

function SummaryView.info(out, view)
  SummaryView.portrait(out, view)
  local x = SummaryView.COLUMN
  out[#out + 1] = { text = view.nickname or "", x = x, y = 24, paper = COL.paper, ink = COL.ink }
  local nx = x + BattleCards.measure(view.nickname or "")
  local mark, markColour = MonCard.gender(view.gender)
  if mark then
    out[#out + 1] = { small = mark, x = nx + 1, y = 25, colour = markColour }
    nx = nx + 1 + SmallFont.width(mark)
  end
  if view.shiny then out[#out + 1] = { star = true, x = nx + 2, y = 24 } end
  out[#out + 1] = { small = MonCard.fit(view.speciesName or "", 56), x = x, y = 35, colour = COL.grey }
  right(out, TEXT.no .. ("%03d"):format(view.dex or 0), SummaryView.RIGHT, 35, COL.grey)
  MonCard.typePills(out, view.types, view.typeColours, x, 45, SummaryView.RIGHT)
  out[#out + 1] = { small = TEXT.ot, x = x, y = 61, colour = COL.grey }
  out[#out + 1] = { small = MonCard.fit(view.ot or "", 60), x = x + 16, y = 61, colour = COL.ink }
  out[#out + 1] = { small = TEXT.id, x = x, y = 70, colour = COL.grey }
  out[#out + 1] = { small = ("%05d"):format(view.id or 0), x = x + 16, y = 70, colour = COL.ink }
  local ball = view.ballColours or {}
  out[#out + 1] = { glyph = SummaryView.BALL, x = 149, y = 62, colour = COL.ink,
    inks = { r = ball[2] or ball[1] or COL.red } }
  out[#out + 1] = { rect = COL.rule, x = 4, y = 88, w = 152, h = 1 }
  -- The nature and what it moves.
  local nature = view.natureName and (SummaryView.mixed(view.natureName) .. " " .. TEXT.nature) or ""
  out[#out + 1] = { small = nature, x = 6, y = 93, colour = COL.ink }
  local nxt = 6 + SmallFont.width(nature) + 6
  if view.natureUp then
    local s = "+" .. SummaryView.NATURE_SHORT[view.natureUp]
    out[#out + 1] = { small = s, x = nxt, y = 93, colour = SummaryView.UP }
    nxt = nxt + SmallFont.width(s) + 4
  end
  if view.natureDown then
    out[#out + 1] = { small = "-" .. SummaryView.NATURE_SHORT[view.natureDown], x = nxt, y = 93,
      colour = SummaryView.DOWN }
  end
  if view.characteristic then
    out[#out + 1] = { small = MonCard.fit(view.characteristic, 150), x = 6, y = 102, colour = COL.ink }
  end
  for j, line in ipairs(SummaryView.metLines(view)) do
    out[#out + 1] = { small = MonCard.fit(line, 150), x = 6, y = 111 + (j - 1) * 9, colour = COL.grey }
  end
  SummaryView.expLine(out, view)
  SummaryView.dexHint(out, view)
end

-- The experience bar and what is left to the next level; with START's
-- hint at the right, a shorter bar and the numbers before the hint.
function SummaryView.expLine(out, view)
  local hint = view.dexHint
  if (view.level or 1) < 100 then
    local barW = hint and SummaryView.HINT_BAR_W or 91
    out[#out + 1] = { rect = COL.rule, x = 6, y = 133, w = barW, h = 4, r = 1 }
    local fill = math.floor(barW * math.max(0, math.min(56, view.expPixels or 0)) / 56)
    if fill > 0 then out[#out + 1] = { rect = COL.blue, x = 6, y = 133, w = fill, h = 4 } end
    right(out, ("%d %s%d"):format(view.expToNext or 0, TEXT.toLv, view.nextLevel or 2),
      hint and SummaryView.HINT_X - 4 or SummaryView.RIGHT, 131, COL.ink)
  end
end

-- START's hint at the foot's right (ui/Summary.lua's view.dexHint: START
-- opens the species' Pokédex entry).  HINT_X is where it starts; the
-- foot's other text stops before it.
SummaryView.HINT_X = SummaryView.RIGHT - SmallFont.width(TEXT.dex)
SummaryView.HINT_BAR_W = 40
function SummaryView.dexHint(out, view)
  if view.dexHint then right(out, TEXT.dex, SummaryView.RIGHT, 131, COL.grey) end
end

-- ------------------------------------------------------------ Stats

-- One stat's row: its name, value (by the nature's colour), IV and EV.
function SummaryView.statRow(out, view, row, y, evsOn)
  local rv, ri, re = 120, 138, SummaryView.RIGHT
  if view.statsHidden then rv = re end
  local stats, ivs, evs, hyper = view.stats or {}, view.ivs or {}, view.evs or {}, view.hyper or {}
  out[#out + 1] = { small = row.name, x = SummaryView.COLUMN, y = y, colour = COL.ink }
  local value, colour
  if row.key == "hp" then
    value, colour = ("%d/%d"):format(view.hp or 0, view.maxHp or 0), COL.ink
  else
    value = tostring(stats[row.key] or 0)
    colour = (view.natureUp == row.key and SummaryView.UP) or (view.natureDown == row.key and SummaryView.DOWN)
      or COL.ink
  end
  right(out, value, rv, y, colour)
  if view.statsHidden then return end
  local iv = ivs[row.key] or 0
  -- Hyper Training's mark: a trained IV (31) in orange; a natural 31 in gold.
  right(out, tostring(iv), ri, y, (hyper[row.key] and COL.outline) or (iv >= 31 and COL.gold) or COL.grey)
  if evsOn then
    local ev = evs[row.key] or 0
    right(out, tostring(ev), re, y, ev == 0 and COL.grey or COL.ink)
  else
    right(out, "--", re, y, COL.grey)
  end
end

function SummaryView.stats(out, view)
  SummaryView.portrait(out, view)
  local rv, ri, re = 120, 138, SummaryView.RIGHT
  -- Without the Stat Scope (view.statsHidden): the stats alone, at the
  -- right edge, no IV and EV columns, no EV total.
  if view.statsHidden then rv = re end
  right(out, TEXT.stat, rv, 24, COL.grey)
  if not view.statsHidden then
    right(out, TEXT.iv, ri, 24, COL.grey)
    right(out, TEXT.ev, re, 24, COL.grey)
  end
  local evsOn = view.evMode ~= "off"
  for i, row in ipairs(SummaryView.STAT_ROWS) do SummaryView.statRow(out, view, row, 33 + (i - 1) * 9, evsOn) end
  if evsOn and not view.statsHidden then
    local total = TEXT.evTotal .. " " .. tostring(view.evTotal or 0)
    if view.evMode == "modern" then total = total .. "/510" end
    right(out, total, re, 88, COL.grey)
  end
  SummaryView.hiddenPowerLine(out, view, 6, 85)
  out[#out + 1] = { rect = COL.rule, x = 4, y = 97, w = 152, h = 1 }
  out[#out + 1] = { text = view.abilityName or "", x = 6, y = 100, paper = COL.paper, ink = COL.ink }
  local slot = view.abilitySlot or 1
  if slot ~= 1 and slot ~= 2 then
    MonCard.pill(out, TEXT.hidden, re - MonCard.pillWidth(TEXT.hidden), 99, SummaryView.HIDDEN)
  end
  local BagView = require(ROOT .. "ui.BagView")
  local lines = BagView.describe(view.abilityDesc or "", nil, 2, 150, view.log)
  for j, line in ipairs(lines) do
    out[#out + 1] = { small = line, x = 6, y = 110 + (j - 1) * 8, colour = COL.grey }
  end
  out[#out + 1] = { rect = COL.rule, x = 4, y = 127, w = 152, h = 1 }
  SummaryView.itemLine(out, view, 131, true, view.dexHint and SummaryView.HINT_X - 6 or nil)
  SummaryView.dexHint(out, view)
end

-- Hidden Power's type under the picture: its label and the type's pill
-- (UNKNOWN_T, "???", before the Type Prism).
function SummaryView.hiddenPowerLine(out, view, x, y)
  if not view.hiddenPower then return end
  out[#out + 1] = { small = TEXT.hiddenPower, x = x, y = y + 2, colour = COL.grey }
  local colour = (view.typeColours or {})[view.hiddenPower] or COL.grey
  MonCard.pill(out, MonCard.typeName(view.hiddenPower), x + SmallFont.width(TEXT.hiddenPower) + 4, y, colour)
end

-- The held item's line: the pouch and the name, and (`desc`) its
-- description in the room left.
function SummaryView.itemLine(out, view, y, desc, rightEdge)
  rightEdge = rightEdge or SummaryView.RIGHT
  if not view.itemName then
    out[#out + 1] = { small = TEXT.noItem, x = 6, y = y, colour = COL.grey }
    return
  end
  MonCard.glyph(out, MonCard.POUCH, 6, y, COL.grey)
  local name = MonCard.fit(view.itemName, rightEdge - 13)
  out[#out + 1] = { small = name, x = 13, y = y, colour = COL.ink }
  if desc and view.itemDesc then
    local BagView = require(ROOT .. "ui.BagView")
    local dx = 13 + SmallFont.width(name) + 6
    if rightEdge - dx > 20 then
      out[#out + 1] = { small = MonCard.fit(BagView.plain(view.itemDesc, "HELD"), rightEdge - dx), x = dx, y = y,
        colour = COL.grey }
    end
  end
end

-- ------------------------------------------------------------ Moves

SummaryView.MOVE_Y, SummaryView.MOVE_H, SummaryView.FOOT_Y = 21, 20, 101

function SummaryView.categoryName(category)
  local key = tostring(category or "PHYSICAL"):lower()
  return TEXT[key] or SummaryView.mixed(category)
end

-- Darker, for a type's name on the highlight.
local function darker(c)
  return { math.floor(c[1] * 2 / 3), math.floor(c[2] * 2 / 3), math.floor(c[3] * 2 / 3) }
end

-- "Pow 60  Acc 100"; "---" for no power (under 2) or a move that never misses.
function SummaryView.powAcc(move)
  local power = tonumber(move.power) or 0
  local pow = power < 2 and TEXT.none or tostring(power)
  local acc = (move.neverMiss or move.accuracy == nil) and TEXT.none or tostring(move.accuracy)
  return ("%s %s  %s %s"):format(TEXT.pow, pow, TEXT.acc, acc)
end

-- The "+" on the new move's tab (ui/MovesView.lua).
SummaryView.PLUS = { "..##..", "..##..", "######", "######", "..##..", "..##.." }
SummaryView.NEW_TAB, SummaryView.NEW_DX = 10, 6
SummaryView.NEW_ROW, SummaryView.NEW_COLOUR = { 226, 244, 232 }, { 40, 152, 96 }

-- A move's name: the ink, or its mark's colour.
function SummaryView.nameInk(move)
  return move.mark and BattleCards.MARK_COL[move.markColour] or COL.ink
end

-- A move's arrows: after its name (at `x`), or after the category (which
-- ends at `categoryRight`) when they would run into the PP (at `ppLeft`).
function SummaryView.moveMark(out, move, x, y, ppLeft, categoryRight)
  if not (move.mark and BattleCards.MARK_COL[move.markColour]) then return end
  local mx, my = x + BattleCards.measure(move.name or "") + 3, y + 4
  if mx + BattleCards.markWidth(move.mark) > ppLeft - 3 then
    mx, my = categoryRight + 4, y + 12
  end
  out[#out + 1] = { mark = move.mark, x = mx, y = my, colour = move.markColour }
end

-- One move's row, the n-th from SummaryView.MOVE_Y.  `opts` (the move
-- screens, docs/dev/move-screens-plan.md): `new` paints the move being
-- learned (a green row, a green tab with a "+" in place of the type's
-- stripe, the text 6 px further right); `pp` replaces the PP text.
-- A move with a `mark` (EFFECTIVENESS in battle, battle/Chevrons.lua) has
-- its name in the mark's colour and the arrows after it, or after the
-- category when the name leaves them no room before the PP.
function SummaryView.moveRow(out, move, n, picked, swapping, colours, opts)
  opts = opts or {}
  local y = SummaryView.MOVE_Y + (n - 1) * SummaryView.MOVE_H
  local paper = (picked and COL.picked) or (opts.new and SummaryView.NEW_ROW) or COL.paper
  if picked or opts.new then
    out[#out + 1] = { rect = paper, x = 0, y = y, w = SummaryView.W, h = SummaryView.MOVE_H }
  elseif n > 1 then
    out[#out + 1] = { rect = COL.rule, x = 8, y = y, w = 144, h = 1 }
  end
  if swapping then
    out[#out + 1] = { outline = COL.moving, x = 0, y = y, w = SummaryView.W, h = SummaryView.MOVE_H }
  end
  if not move then
    out[#out + 1] = { text = "-", x = 8, y = y + 2, paper = paper, ink = COL.grey }
    return
  end
  local colour = (colours or {})[move.typeName or "NORMAL"] or COL.grey
  local x = 8
  if opts.new then
    out[#out + 1] = { rect = SummaryView.NEW_COLOUR, x = 0, y = y, w = SummaryView.NEW_TAB, h = SummaryView.MOVE_H }
    MonCard.glyph(out, SummaryView.PLUS, 2, y + 7, COL.white)
    x = x + SummaryView.NEW_DX
  else
    out[#out + 1] = { rect = colour, x = 0, y = y + 1, w = 4, h = SummaryView.MOVE_H - 1 }
  end
  out[#out + 1] = { text = move.name or "", x = x, y = y + 2, paper = paper, ink = SummaryView.nameInk(move) }
  local pp = opts.pp or ("%s %d/%d"):format(TEXT.pp, move.pp or 0, move.maxPp or 0)
  right(out, pp, SummaryView.RIGHT, y + 2, COL.ink)
  local sub = picked and COL.pickedGrey or COL.grey
  local tname = MonCard.typeName(move.typeName or "NORMAL")
  local category = SummaryView.categoryName(move.category)
  local cx = x + SmallFont.width(tname) + 6
  out[#out + 1] = { small = tname, x = x, y = y + 11, colour = picked and darker(colour) or colour }
  out[#out + 1] = { small = category, x = cx, y = y + 11, colour = sub }
  SummaryView.moveMark(out, move, x, y, SummaryView.RIGHT - SmallFont.width(pp), cx + SmallFont.width(category))
  right(out, SummaryView.powAcc(move), SummaryView.RIGHT, y + 11, sub)
end

function SummaryView.moves(out, view)
  local info = view.moveInfo
  local index = info and (info.index or 0) + 1 or 1
  local moves = view.moves or {}
  for n = 1, 4 do
    SummaryView.moveRow(out, moves[n], n, info ~= nil and n == index,
      info ~= nil and info.swap ~= nil and info.swap + 1 == n and info.swap ~= info.index, view.typeColours)
  end
  local fy = SummaryView.FOOT_Y
  out[#out + 1] = { rect = COL.panel, x = 0, y = fy, w = SummaryView.W, h = SummaryView.H - fy }
  out[#out + 1] = { rect = COL.grey, x = 0, y = fy, w = SummaryView.W, h = 1 }
  local move = moves[index]
  if move and move.desc then
    local BagView = require(ROOT .. "ui.BagView")
    for j, line in ipairs(BagView.describe(move.desc, nil, 2, 148, view.log)) do
      out[#out + 1] = { small = line, x = 6, y = fy + 6 + (j - 1) * 9, colour = COL.ink }
    end
  end
  out[#out + 1] = { rect = COL.rule, x = 4, y = 127, w = 152, h = 1 }
  -- The move cursor's "A Swap", else START's hint.
  local swap = info ~= nil and not view.inBattle
  local hint = info == nil and view.dexHint
  SummaryView.itemLine(out, view, 131, false, swap and 110 or hint and SummaryView.HINT_X - 6 or nil)
  if swap then right(out, TEXT.swap, SummaryView.RIGHT, 131, COL.outline)
  elseif hint then SummaryView.dexHint(out, view) end
end

-- ------------------------------------------------------------ the egg

function SummaryView.egg(out, view)
  SummaryView.portrait(out, view)
  local x = SummaryView.COLUMN
  out[#out + 1] = { text = TEXT.egg, x = x, y = 24, paper = COL.paper, ink = COL.ink }
  out[#out + 1] = { small = TEXT.no .. "???", x = x, y = 35, colour = COL.grey }
  out[#out + 1] = { small = TEXT.ot, x = x, y = 61, colour = COL.grey }
  out[#out + 1] = { small = TEXT.unknown, x = x + 16, y = 61, colour = COL.ink }
  out[#out + 1] = { small = TEXT.id, x = x, y = 70, colour = COL.grey }
  out[#out + 1] = { small = TEXT.unknown, x = x + 16, y = 70, colour = COL.ink }
  out[#out + 1] = { rect = COL.rule, x = 4, y = 88, w = 152, h = 1 }
  local BagView = require(ROOT .. "ui.BagView")
  for j, line in ipairs(BagView.wrap(BagView.plain(view.eggStatus or ""), 148)) do
    if j > 4 then break end
    out[#out + 1] = { small = line, x = 6, y = 93 + (j - 1) * 9, colour = COL.ink }
  end
end

-- ------------------------------------------------------------ the screen

function SummaryView.layout(view)
  local out = {}
  out[#out + 1] = { rect = COL.paper, x = 0, y = 0, w = SummaryView.W, h = SummaryView.H }
  SummaryView.bar(out, view)
  if view.egg then
    SummaryView.egg(out, view)
  elseif view.page == SummaryView.STATS then
    SummaryView.stats(out, view)
  elseif view.page == SummaryView.MOVES then
    SummaryView.moves(out, view)
  else
    SummaryView.info(out, view)
  end
  return out
end

return SummaryView
