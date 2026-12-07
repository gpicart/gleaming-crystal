-- The trainer card, drawn in pixels (docs/dev/trainer-card-plan.md).
-- ui/TrainerCardScreen.lua builds a view from the save when the screen
-- opens and this module turns it into a draw list (ui/MonCard.lua's
-- format, plus { call = name } for the pictures the screen draws itself).
--
--   the licence   a card with a blue band: the player's picture, the name
--                 in the game's font, the ID, then Money, Pokédex, Play
--                 time and (randomizer on) Seed; three buttons under it,
--                 Badges, Records and Stats, each in its colour with its
--                 number
--   Badges        a row per region shown (Johto always, Kanto once a Kanto
--                 badge is won, Orange once an Orange one is), a cursor on
--                 one badge and that badge's leader in the footer: face,
--                 name, gym, badge and the gym's type
--   Records       the sixteen records and the eight challenges, a check on
--                 the ones met, Summit's star when won answering NO; A opens
--                 the Nuzlocke's memorial when the run has one
--   memorial      the fallen, newest first, ten at a time (up and down)
--   Stats         the counters on the left, Completion on the right with a
--                 bar per part, gold and a star once full
--
-- Every label is in CardView.LABELS (small-font labels), for a later
-- translation.  Pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.CardView"):gsub("ui%.CardView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local CardView = {}

CardView.W, CardView.H = 160, 144

CardView.COL = {
  night = { 44, 50, 78 }, shadow = { 24, 28, 46 }, paper = { 248, 248, 248 }, ink = { 24, 24, 32 },
  grey = { 120, 128, 144 }, rule = { 200, 208, 220 }, panel = { 236, 240, 246 }, white = { 248, 248, 248 },
  picked = { 255, 232, 160 }, pickedEdge = { 224, 176, 64 }, gold = { 255, 200, 64 },
  hint = { 176, 184, 208 }, unmet = { 168, 174, 188 }, met = { 40, 160, 96 }, track = { 212, 218, 228 },
  blue = { 56, 120, 216 }, amber = { 216, 152, 32 }, green = { 40, 160, 96 }, purple = { 136, 96, 208 },
}
local COL = CardView.COL

CardView.LABELS = {
  title = "TRAINER CARD", badges = "BADGES", records = "RECORDS", stats = "STATS",
  badgesButton = "Badges", recordsButton = "Records", statsButton = "Stats",
  idNo = "ID No. %05d", money = "Money", dex = "Pokédex", playTime = "Play time", seed = "Seed",
  recordsTitle = "Records", challengesTitle = "Challenges", counters = "Counters", completion = "Completion",
  open = "Open", close = "Close", back = "Back", unknown = "???", gymSuffix = " Gym", badgeSuffix = " Badge",
  memorial = "MEMORIAL", memorialHint = "Memorial %d", lv = "Lv%d",
}
local TEXT = CardView.LABELS

-- The band glyphs, 10x10 ('#' white).
CardView.GLYPHS = {
  card = { "..........", "#########.", "#.......#.", "#.##.##.#.", "#.##....#.", "#....##.#.", "#.......#.",
    "#########.", "..........", ".........." },
  badges = { "....#.....", "...###....", "..#####...", ".#######..", "#########.", ".#######..", "..#####...",
    "...###....", "....#.....", ".........." },
  records = { "#########.", "#.#####.#.", "#.#####.#.", ".#.###.#..", "..#####...", "...###....", "....#.....",
    "....#.....", "..#####...", ".........." },
  stats = { "..........", "......##..", "......##..", "...##.##..", "...##.##..", "##.##.##..", "##.##.##..",
    "##.##.##..", "########..", ".........." },
}
CardView.CHECK = { "....#", "...#.", "#.#..", ".#...", "....." }
CardView.UP = { "..#..", ".###.", "#####" }
-- A rank star, 7x7.
CardView.STAR = { "...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##" }
CardView.DOWN = { "#####", ".###.", "..#.." }
CardView.DOT = { ".....", ".....", "..#..", ".....", "....." }

-- The three buttons, left to right.
CardView.BUTTONS = {
  { key = "badges", label = "badgesButton", colour = "amber", glyph = "badges" },
  { key = "records", label = "recordsButton", colour = "green", glyph = "records" },
  { key = "stats", label = "statsButton", colour = "purple", glyph = "stats" },
}

-- The licence's lines: from y 50, 10 apart, the value right-aligned at 151.
CardView.LINE_Y, CardView.LINE_STEP, CardView.VALUE_RIGHT = 50, 10, 151
CardView.LICENCE_END = 88
CardView.CARD_END = 133
CardView.HINT_Y = 136

-- The badges: rows 26 apart from y 24, badges 19 apart from x 6 and 8 under
-- the row's label; the footer from y 103.
CardView.BADGE_Y, CardView.BADGE_PITCH, CardView.BADGE_X, CardView.BADGE_STEP = 24, 26, 6, 19
CardView.FOOTER_Y = 103

-- "48350" -> "¥48,350".
function CardView.money(n)
  local s = tostring(math.max(0, math.floor(tonumber(n) or 0)))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return "¥" .. out:gsub("^,", "")
end

-- The play time, "31:07" (the colon left out every other half second, as
-- the engine's card blinks it).
function CardView.playTime(hours, minutes, colon)
  return ("%d%s%02d"):format(math.floor(tonumber(hours) or 0), colon == false and " " or ":",
    math.floor(tonumber(minutes) or 0))
end

-- ------------------------------------------------------------ pieces

-- A button's lower edge: its colour two thirds as bright.
function CardView.darker(c)
  return { math.floor(c[1] * 2 / 3), math.floor(c[2] * 2 / 3), math.floor(c[3] * 2 / 3) }
end

local function right(out, text, x, y, colour)
  out[#out + 1] = { small = text, x = x - SmallFont.width(text), y = y, colour = colour }
end

local function glyph(out, rows, x, y, colour)
  out[#out + 1] = { glyph = rows, x = x, y = y, colour = colour }
end

-- The dark ground, a card from y 3 to `bottom` with a band in `band`, its
-- glyph and title, and a number at the band's right.
function CardView.card(out, bottom, band, title, glyphRows, number, paint)
  out[#out + 1] = { rect = COL.night, x = 0, y = 0, w = CardView.W, h = CardView.H }
  out[#out + 1] = { rect = COL.shadow, x = 2, y = 5, w = 158, h = bottom - 2, r = 6 }
  out[#out + 1] = { rect = band, x = 1, y = 3, w = 158, h = bottom - 2, r = 6 }
  if paint then paint(out) end
  out[#out + 1] = { rect = COL.paper, x = 2, y = 19, w = 156, h = bottom - 19, r = 5 }
  out[#out + 1] = { rect = COL.paper, x = 2, y = 19, w = 156, h = 6 }
  local x = 8
  -- On a painted band the title gets a dark drop shadow to stay readable.
  local shade = paint and CardView.darker(CardView.darker(band)) or nil
  if glyphRows then
    if shade then glyph(out, glyphRows, x + 1, 7, shade) end
    glyph(out, glyphRows, x, 6, COL.white)
    x = x + 13
  end
  if shade then out[#out + 1] = { small = title, x = x + 1, y = 8, colour = shade } end
  out[#out + 1] = { small = title, x = x, y = 7, colour = COL.white }
  if number then right(out, number, 152, 7, COL.white) end
end

-- The hints on the dark ground: { key, text } pairs, the key in gold.
function CardView.hints(out, pairs)
  local x = 6
  for _, p in ipairs(pairs) do
    out[#out + 1] = { small = p[1], x = x, y = CardView.HINT_Y, colour = COL.gold }
    x = x + SmallFont.width(p[1]) + 3
    out[#out + 1] = { small = p[2], x = x, y = CardView.HINT_Y, colour = COL.hint }
    x = x + SmallFont.width(p[2]) + 8
  end
end

-- A bar `w` wide: the track, the part done in `colour`, gold when full.
function CardView.bar(out, x, y, w, done, all, colour, h)
  h = h or 2
  out[#out + 1] = { rect = COL.track, x = x, y = y, w = w, h = h }
  local fill = (all or 0) > 0 and math.floor(w * math.min(done, all) / all + 0.5) or 0
  if (done or 0) > 0 and fill < 2 then fill = math.min(w, 2) end
  if fill > 0 then
    out[#out + 1] = { rect = (all > 0 and done >= all) and COL.gold or colour, x = x, y = y, w = fill, h = h }
  end
end

-- ------------------------------------------------------------ numbers

function CardView.badgesNumber(view)
  local b = view.badges or {}
  return ("%d/%d"):format(b.won or 0, b.all or 0)
end

function CardView.recordsNumber(view)
  local r = view.records or {}
  return ("%d/%d"):format((r.met1 or 0) + (r.met2 or 0), #(r.list or {}) + #(r.list2 or {}))
end

function CardView.statsNumber(view)
  return ("%d%%"):format((view.stats or {}).total or 0)
end

-- ------------------------------------------------------------ the licence

-- The licence's lines: { label, value }.
function CardView.lines(view)
  local lines = {
    { TEXT.money, CardView.money(view.money) },
    { TEXT.dex, tostring(view.dex or 0) },
    { TEXT.playTime, CardView.playTime(view.hours, view.minutes, view.colon) },
  }
  if view.seed then lines[#lines + 1] = { TEXT.seed, tostring(view.seed) } end
  return lines
end

-- The rank stars (the plan's PR 3), in Polished's own trainer card star
-- colours (gfx/trainer_card/trainer_card.pal): bronze for the Hall of Fame,
-- silver for the sixteen badges, gold for the full Pokédex, crystal for
-- Completion at 100%.  A star not earned is a pale one in the band's colour,
-- and the band itself takes one colour per rank: blue with none, then bronze,
-- silver and gold as the stars add up, and a rainbow with all four.
CardView.RANKS = {
  { key = "hof", colour = { 222, 140, 58 } }, { key = "badges", colour = { 173, 189, 206 } },
  { key = "dex", colour = { 255, 206, 74 } }, { key = "completion", colour = { 148, 214, 222 } },
}
CardView.BANDS = {
  [0] = COL.blue, { 176, 96, 40 }, { 112, 128, 152 }, { 208, 152, 32 }, { 64, 56, 112 },
}

-- The top rank's band is a rainbow: one column per pixel, the hue running
-- left to right, the top corners kept round.  Soft enough for white text.
function CardView.rainbow(out)
  local r, left, w, top, h = 6, 1, 158, 3, 16
  for i = 0, w - 1 do
    local hue = i / w * 5 / 6
    local k = hue * 6
    local f = k - math.floor(k)
    local seg = math.floor(k) % 6
    local v, lo = 224, 72
    local up, down = lo + (v - lo) * f, v - (v - lo) * f
    local rgb = ({ { v, up, lo }, { down, v, lo }, { lo, v, up }, { lo, down, v }, { up, lo, v }, { v, lo, down } })[seg + 1]
    local d = math.min(i, w - 1 - i)
    local inset = 0
    if d < r then inset = math.ceil(r - math.sqrt(r * r - (r - d - 0.5) ^ 2)) end
    out[#out + 1] = { rect = { math.floor(rgb[1]), math.floor(rgb[2]), math.floor(rgb[3]) },
      x = left + i, y = top + inset, w = 1, h = h - inset }
  end
end

-- A pale tint of a colour, for the stars not earned yet.
function CardView.paler(c)
  local function up(v) return math.floor(v + (255 - v) * 0.35) end
  return { up(c[1]), up(c[2]), up(c[3]) }
end

-- How many of the four the view has.
function CardView.rankCount(view)
  local n = 0
  for _, r in ipairs(CardView.RANKS) do if (view.rank or {})[r.key] then n = n + 1 end end
  return n
end

function CardView.licence(out, view)
  local band = CardView.BANDS[CardView.rankCount(view)]
  local full = CardView.rankCount(view) == #CardView.RANKS
  CardView.card(out, CardView.LICENCE_END, band, TEXT.title, CardView.GLYPHS.card, nil,
    full and CardView.rainbow or nil)
  local shadow = CardView.darker(band)
  for i, r in ipairs(CardView.RANKS) do
    local x = 117 + (i - 1) * 9
    if (view.rank or {})[r.key] then
      -- A dark outline, so a star still reads on a band of its own colour.
      for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 1, 1 } }) do
        glyph(out, CardView.STAR, x + o[1], 6 + o[2], shadow)
      end
      glyph(out, CardView.STAR, x, 6, r.colour)
    else
      glyph(out, CardView.STAR, x, 6, CardView.paler(band))
    end
  end
  out[#out + 1] = { call = "portrait", x = 8, y = 27 }
  out[#out + 1] = { text = view.name or "", x = 70, y = 26, paper = COL.paper, ink = COL.ink }
  out[#out + 1] = { small = TEXT.idNo:format(view.id or 0), x = 70, y = 37, colour = COL.grey }
  for i, line in ipairs(CardView.lines(view)) do
    local y = CardView.LINE_Y + (i - 1) * CardView.LINE_STEP
    out[#out + 1] = { small = line[1], x = 70, y = y, colour = COL.grey }
    right(out, line[2], CardView.VALUE_RIGHT, y, COL.ink)
  end
  local numbers = { CardView.badgesNumber(view), CardView.recordsNumber(view), CardView.statsNumber(view) }
  for i, b in ipairs(CardView.BUTTONS) do
    local x = 2 + (i - 1) * 53
    local colour = COL[b.colour]
    if i == (view.pick or 1) then
      out[#out + 1] = { rect = COL.picked, x = x - 1, y = 94, w = 52, h = 36, r = 6 }
    end
    out[#out + 1] = { rect = colour, x = x + 1, y = 96, w = 48, h = 32, r = 5 }
    out[#out + 1] = { rect = CardView.darker(colour),
      x = x + 5, y = 127, w = 40, h = 1 }
    glyph(out, CardView.GLYPHS[b.glyph], x + 6, 100, COL.white)
    out[#out + 1] = { small = TEXT[b.label], x = x + 6, y = 113, colour = COL.white }
    right(out, numbers[i], x + 44, 101, COL.white)
  end
  CardView.hints(out, { { "A", TEXT.open }, { "B", TEXT.close } })
end

-- ------------------------------------------------------------ Badges

-- The cursor moved by `dir` ("left", "right", "up", "down") over rows of
-- `counts[r]` badges: left and right wrap in the row, up and down wrap over
-- the rows and keep the column, clamped to the row's last badge.  Returns a
-- new { row, col }.
function CardView.move(cursor, counts, dir)
  local row, col = cursor and cursor.row or 1, cursor and cursor.col or 1
  local rows = #counts
  if rows == 0 then return { row = 1, col = 1 } end
  row = math.max(1, math.min(rows, row))
  col = math.max(1, math.min(counts[row], col))
  if dir == "left" then
    col = col > 1 and col - 1 or counts[row]
  elseif dir == "right" then
    col = col < counts[row] and col + 1 or 1
  elseif dir == "up" or dir == "down" then
    row = dir == "up" and (row > 1 and row - 1 or rows) or (row < rows and row + 1 or 1)
    col = math.min(col, counts[row])
  end
  return { row = row, col = col }
end

-- The badge under the cursor, or nil.
function CardView.picked(view)
  local rows = (view.badges or {}).rows or {}
  local c = view.cursor or { row = 1, col = 1 }
  local row = rows[c.row]
  return row and row.slots[c.col] or nil
end

-- The footer: the leader of the badge under the cursor.
function CardView.footer(out, slot, typeColours)
  local y = CardView.FOOTER_Y
  out[#out + 1] = { rect = COL.rule, x = 4, y = y, w = 152, h = 1 }
  out[#out + 1] = { rect = COL.rule, x = 4, y = y + 1, w = 28, h = 28, r = 3 }
  out[#out + 1] = { rect = COL.panel, x = 5, y = y + 2, w = 26, h = 26, r = 3 }
  if not slot then return end
  if slot.won then
    out[#out + 1] = { call = "face", x = 6, y = y + 3, slot = slot }
    out[#out + 1] = { text = slot.leader or "", x = 36, y = y + 1, paper = COL.paper, ink = COL.ink }
    out[#out + 1] = { small = MonCard.fit(slot.gym or "", 118), x = 36, y = y + 12, colour = COL.grey }
    local badge = slot.badge or ""
    if slot.type then
      local label = MonCard.typeName(slot.type)
      local w = MonCard.pillWidth(label)
      MonCard.pill(out, label, 156 - w, y + 19, (typeColours or {})[slot.type] or COL.grey)
      badge = MonCard.fit(badge, 156 - w - 4 - 36)
    end
    out[#out + 1] = { small = badge, x = 36, y = y + 21, colour = COL.ink }
  else
    out[#out + 1] = { text = TEXT.unknown, x = 36, y = y + 1, paper = COL.paper, ink = COL.grey }
    out[#out + 1] = { small = MonCard.fit(slot.town or "", 118), x = 36, y = y + 12, colour = COL.grey }
  end
end

function CardView.badgesCard(out, view)
  CardView.card(out, CardView.CARD_END, COL.amber, TEXT.badges, CardView.GLYPHS.badges, CardView.badgesNumber(view))
  local cursor = view.cursor or { row = 1, col = 1 }
  for r, row in ipairs((view.badges or {}).rows or {}) do
    local y = CardView.BADGE_Y + (r - 1) * CardView.BADGE_PITCH
    out[#out + 1] = { small = row.label, x = 6, y = y, colour = COL.grey }
    local all = #row.slots
    right(out, ("%d/%d"):format(row.won or 0, all), 156, y, (row.won or 0) >= all and COL.gold or COL.grey)
    for i, slot in ipairs(row.slots) do
      local x = CardView.BADGE_X + (i - 1) * CardView.BADGE_STEP
      local by = y + 8
      if r == cursor.row and i == cursor.col then
        out[#out + 1] = { rect = COL.pickedEdge, x = x - 2, y = by - 1, w = 20, h = 18, r = 3 }
        out[#out + 1] = { rect = COL.picked, x = x - 1, y = by, w = 18, h = 16, r = 3 }
      end
      if slot.won then
        out[#out + 1] = { call = "badge", x = x, y = by, slot = slot }
      else
        out[#out + 1] = { rect = COL.rule, x = x + 3, y = by + 3, w = 10, h = 10, r = 5 }
        out[#out + 1] = { rect = COL.panel, x = x + 4, y = by + 4, w = 8, h = 8, r = 4 }
      end
    end
  end
  CardView.footer(out, CardView.picked(view), view.typeColours)
  CardView.hints(out, { { "B", TEXT.back } })
end

-- ------------------------------------------------------------ Records

-- One block of marks: the title and count at y0, then the names in
-- columns of `rows`, 52 apart, rows 9 apart.  Returns its height.
function CardView.marks(out, y0, title, list, met, rows)
  out[#out + 1] = { small = title, x = 6, y = y0, colour = COL.ink }
  right(out, ("%d/%d"):format(met or 0, #list), 156, y0, COL.grey)
  for i, entry in ipairs(list) do
    local x = 6 + math.floor((i - 1) / rows) * 52
    local y = y0 + 10 + ((i - 1) % rows) * 9
    if entry.met then
      glyph(out, CardView.CHECK, x, y + 1, COL.met)
      out[#out + 1] = { small = entry.label, x = x + 7, y = y, colour = COL.ink }
      if entry.star then
        out[#out + 1] = { small = "★", x = x + 8 + SmallFont.width(entry.label), y = y, colour = COL.gold }
      end
    else
      glyph(out, CardView.DOT, x, y + 1, COL.unmet)
      out[#out + 1] = { small = entry.label, x = x + 7, y = y, colour = COL.unmet }
    end
  end
  return 10 + rows * 9
end

function CardView.recordsCard(out, view)
  local r = view.records or {}
  CardView.card(out, CardView.CARD_END, COL.green, TEXT.records, CardView.GLYPHS.records, CardView.recordsNumber(view))
  local y = 25
  local h = CardView.marks(out, y, TEXT.recordsTitle, r.list or {}, r.met1, 6)
  out[#out + 1] = { rect = COL.rule, x = 4, y = y + h + 2, w = 152, h = 1 }
  CardView.marks(out, y + h + 5, TEXT.challengesTitle, r.list2 or {}, r.met2, 3)
  local fallen = #(r.fallen or {})
  if fallen > 0 then
    CardView.hints(out, { { "A", TEXT.memorialHint:format(fallen) }, { "B", TEXT.back } })
  else
    CardView.hints(out, { { "B", TEXT.back } })
  end
end

-- The memorial: ten fallen at a time from y 26, the name and its level.
CardView.MEMORIAL_ROWS, CardView.MEMORIAL_Y, CardView.MEMORIAL_STEP = 10, 26, 10

-- The scroll clamped: 0 .. count - the rows shown.
function CardView.clampScroll(scroll, count)
  return math.max(0, math.min(math.max(0, (count or 0) - CardView.MEMORIAL_ROWS), scroll or 0))
end

function CardView.memorialCard(out, view)
  local fallen = (view.records or {}).fallen or {}
  CardView.card(out, CardView.CARD_END, COL.green, TEXT.memorial, CardView.GLYPHS.records, tostring(#fallen))
  local scroll = CardView.clampScroll(view.scroll, #fallen)
  for k = 1, CardView.MEMORIAL_ROWS do
    local f = fallen[scroll + k]
    if not f then break end
    local y = CardView.MEMORIAL_Y + (k - 1) * CardView.MEMORIAL_STEP
    out[#out + 1] = { small = MonCard.fit(tostring(f.name or "?"), 100), x = 10, y = y, colour = COL.ink }
    right(out, TEXT.lv:format(tonumber(f.level) or 0), 144, y, COL.grey)
  end
  if scroll > 0 then glyph(out, CardView.UP, 149, CardView.MEMORIAL_Y + 2, COL.grey) end
  if scroll + CardView.MEMORIAL_ROWS < #fallen then
    glyph(out, CardView.DOWN, 149, CardView.MEMORIAL_Y + (CardView.MEMORIAL_ROWS - 1) * CardView.MEMORIAL_STEP + 2,
      COL.grey)
  end
  CardView.hints(out, { { "B", TEXT.back } })
end

-- ------------------------------------------------------------ Stats

function CardView.statsCard(out, view)
  local s = view.stats or {}
  CardView.card(out, CardView.CARD_END, COL.purple, TEXT.stats, CardView.GLYPHS.stats, CardView.statsNumber(view))
  local y0 = 24
  local counters = s.counters or {}
  out[#out + 1] = { rect = COL.rule, x = 79, y = y0, w = 1, h = 11 + math.max(#counters, 8) * 9 }
  out[#out + 1] = { small = TEXT.counters, x = 6, y = y0, colour = COL.ink }
  out[#out + 1] = { small = TEXT.completion, x = 84, y = y0, colour = COL.ink }
  for i, c in ipairs(counters) do
    local y = y0 + 11 + (i - 1) * 9
    out[#out + 1] = { small = c.label, x = 6, y = y, colour = COL.grey }
    right(out, tostring(c.value), 75, y, COL.ink)
  end
  for i, p in ipairs(s.parts or {}) do
    local y = y0 + 11 + (i - 1) * 11
    out[#out + 1] = { small = p.label, x = 84, y = y, colour = COL.grey }
    local count = ("%d/%d"):format(p.done or 0, p.all or 0)
    right(out, count, 156, y, COL.ink)
    if p.full then
      out[#out + 1] = { small = "★", x = 156 - SmallFont.width(count) - 3 - SmallFont.width("★"), y = y,
        colour = COL.gold }
    end
    CardView.bar(out, 84, y + 8, 72, p.done or 0, p.all or 0, COL.purple)
  end
  CardView.hints(out, { { "B", TEXT.back } })
end

-- ------------------------------------------------------------ the screen

function CardView.layout(view)
  local out = {}
  local screen = view.screen or "hub"
  if screen == "badges" then CardView.badgesCard(out, view)
  elseif screen == "records" then CardView.recordsCard(out, view)
  elseif screen == "memorial" then CardView.memorialCard(out, view)
  elseif screen == "stats" then CardView.statsCard(out, view)
  else CardView.licence(out, view) end
  return out
end

return CardView
