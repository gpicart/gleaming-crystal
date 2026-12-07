-- The Pokedex's list, redrawn (docs/dev/pokedex-restyle-plan.md, PR 1).
--
-- ui/Pokedex.lua keeps the model (the list, the cursor, the modes, the
-- search) and builds a view (Pokedex.listView); this module turns it into a
-- draw list in ui/MonCard.lua's format, without LOVE:
--
--   the bar    20 px, the bag's dark bar: the Pokedex's red tile (52 px at
--              x 3, a ball and "Pokédex"), the mode on a pill at x 58
--              (Johto, National, or "Search n" on a results list), "Seen n"
--              and "Own n" right-aligned at x 155 on two lines
--   the grid   five columns of 19 px by six rows 20 px apart from y 22 (the
--              PC boxes' grid): a caught species is its mini in its colours
--              with a ball on the cell's corner, a seen one is washed grey,
--              a slot nobody took is a grey dot; the picked cell is the bag
--              grid's yellow outlined in orange; a scroll mark on x 95
--   the card   x 96 to 159, Bill's PC card: a navy name line (the name, the
--              number at the right), the picture, the type pills and the
--              ball (caught), the category, the height and the weight
--              (all "?????" when only seen, as Polished's Info), "A Entry"; an empty slot shows the
--              question mark, "?????" and its number
--   Unown Dex  the same shape (restyle decision 10): the bar with "Unown"
--              and "n/28", the letters caught in a grid of seven by four in
--              the Unown font (a dot for one not caught), the card with the
--              letter's picture and its word
--
-- The minis and the picture are { call = ... } entries the screen draws.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.pokedex.ListView"):gsub("ui%.pokedex%.ListView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local ListView = {}

ListView.W, ListView.H = 160, 144
ListView.BAR_H = 20
ListView.TILE_X, ListView.TILE_Y, ListView.TILE_W = 3, 3, 52
ListView.PILL_X, ListView.PILL_Y = 58, 4
ListView.COUNT_RIGHT = 155

ListView.COLS, ListView.ROWS = 5, 6
ListView.GRID_X, ListView.GRID_Y, ListView.CELL, ListView.ROW_H = 0, 22, 19, 20
ListView.TRACK_X = 95
ListView.MARK_H = 12

ListView.CARD_X, ListView.CARD_RIGHT = 96, 159
ListView.NAME_Y, ListView.NAME_H = 20, 11
ListView.PIC_X, ListView.PIC_Y, ListView.PIC = 100, 34, 56
ListView.TYPES_Y = 93
ListView.BALL_X = 149
ListView.TEXT_X = 100
ListView.LINE_H = 8
ListView.UNKNOWN = "?????"
ListView.ENTRY_HINT = "A Entry"

ListView.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 }, rule = { 200, 208, 220 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 }, tabLabel = { 176, 184, 208 },
  pill = { 72, 78, 104 }, search = { 216, 56, 48 }, picked = { 255, 232, 160 }, outline = { 248, 128, 16 },
  panel = { 236, 240, 246 }, nameLine = { 32, 36, 56 }, dot = { 200, 208, 220 }, orange = { 248, 128, 16 },
  red = { 224, 72, 56 },
  -- A seen species' mini (the mock-up's washed grey).
  seen1 = { 208, 208, 212 }, seen2 = { 144, 144, 152 },
}
local COL = ListView.COLOURS

-- The ball on a caught cell's corner (5x5) and on the card (7x7): '#' ink,
-- 'r' red, 'w' white.
ListView.TINY_BALL = { ".###.", "#rrr#", "##w##", "#www#", ".###." }
ListView.BALL = { "..###..", ".#rrr#.", "#rrrrr#", "###w###", "#ww#ww#", ".#www#.", "..###.." }
ListView.BALL_INKS = { r = COL.red, w = COL.white }

-- ------------------------------------------------------------ pure parts

-- A cell's top left (row and column from 0).
function ListView.cellXY(row, col)
  return ListView.GRID_X + col * ListView.CELL, ListView.GRID_Y + row * ListView.ROW_H
end

-- The mode pill's label: the results' count on a search list.
function ListView.modeLabel(view)
  if view.results then return ("Search %d"):format(view.results) end
  if view.mode == "national" then return "National" end
  if view.mode == "alpha" then return "A-Z" end
  return "Johto"
end

-- The scroll mark's y, or nil when the list fits.
function ListView.markY(view)
  local rows = view.rows or 0
  local span = rows - ListView.ROWS
  if span <= 0 then return nil end
  local track = ListView.ROWS * ListView.ROW_H - 2 - ListView.MARK_H
  return ListView.GRID_Y + math.floor((view.offset or 0) * track / span)
end

-- Height in decimetres as the card prints it: "0.9 m", or feet and inches
-- rounded as the ROM does (x 1000 / 127, +1, / 2).
function ListView.height(dm, metric)
  dm = dm or 0
  if metric then return ("%d.%d m"):format(math.floor(dm / 10), dm % 10) end
  local inches = math.floor((math.floor(dm * 1000 / 127) + 1) / 2)
  return ("%d'%02d\""):format(math.floor(inches / 12), inches % 12)
end

-- Weight in hectograms: "19.0 kg", or tenths of a pound as the ROM rounds
-- them (((hg * 43 * 35 * 192) + (hg * 4)) >> 17, rounded up).
function ListView.weight(hg, metric)
  hg = hg or 0
  local tenths = hg
  if not metric then
    local high = math.floor((hg * 43 * 35 * 192 + hg * 4) / 65536)
    tenths = math.floor((high + 1) / 2)
  end
  return ("%d.%d %s"):format(math.floor(tenths / 10), tenths % 10, metric and "kg" or "lb")
end

-- ------------------------------------------------------------ the draw list

function ListView.bar(out, view)
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = ListView.W, h = ListView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = ListView.BAR_H - 1, w = ListView.W, h = 1 }
  out[#out + 1] = { tile = "DEX", x = ListView.TILE_X, y = ListView.TILE_Y, w = ListView.TILE_W, open = true }
  local label = ListView.modeLabel(view)
  local w = SmallFont.width(label) + 8
  out[#out + 1] = { rect = view.results and COL.search or COL.pill, x = ListView.PILL_X, y = ListView.PILL_Y,
    w = w, h = MonCard.PILL_H, r = 4 }
  out[#out + 1] = { small = label, x = ListView.PILL_X + 4, y = ListView.PILL_Y + 2,
    colour = view.results and COL.white or COL.tabLabel }
  local seen, own = ("Seen %d"):format(view.seen or 0), ("Own %d"):format(view.owned or 0)
  out[#out + 1] = { small = seen, x = ListView.COUNT_RIGHT - SmallFont.width(seen), y = 3, colour = COL.white }
  out[#out + 1] = { small = own, x = ListView.COUNT_RIGHT - SmallFont.width(own), y = 11, colour = COL.tabLabel }
end

-- The grid: the cursor's cell, then each cell (view.cells[row][col]: nil
-- past the list, { number } for a blank slot, { species, caught, mini,
-- colors } for a mon).
function ListView.grid(out, view)
  out[#out + 1] = { rect = COL.paper, x = 0, y = ListView.BAR_H, w = ListView.CARD_X, h = ListView.H - ListView.BAR_H }
  local pick = view.pick
  if pick then
    local x, y = ListView.cellXY(pick.row, pick.col)
    out[#out + 1] = { rect = COL.outline, x = x, y = y, w = ListView.CELL, h = ListView.CELL, r = 3 }
    out[#out + 1] = { rect = COL.picked, x = x + 1, y = y + 1, w = ListView.CELL - 2, h = ListView.CELL - 2, r = 2 }
  end
  for row = 0, ListView.ROWS - 1 do
    for col = 0, ListView.COLS - 1 do
      local cell = view.cells and view.cells[row] and view.cells[row][col]
      local x, y = ListView.cellXY(row, col)
      if cell and cell.species then
        local c1, c2 = (cell.colors or {})[1], (cell.colors or {})[2]
        if not cell.caught then c1, c2 = COL.seen1, COL.seen2 end
        out[#out + 1] = { call = "mini", path = cell.mini, x = x + 1, y = y + 1,
          colors = { COL.white, c1 or COL.white, c2 or COL.ink, COL.ink } }
        if cell.caught then
          out[#out + 1] = { glyph = ListView.TINY_BALL, x = x + 13, y = y + 13, colour = COL.ink,
            inks = ListView.BALL_INKS }
        end
      elseif cell then
        out[#out + 1] = { rect = COL.dot, x = x + 8, y = y + 8, w = 2, h = 2 }
      end
    end
  end
  local markY = ListView.markY(view)
  if markY then
    out[#out + 1] = { rect = COL.rule, x = ListView.TRACK_X, y = ListView.GRID_Y, w = 1,
      h = ListView.ROWS * ListView.ROW_H - 2 }
    out[#out + 1] = { rect = COL.grey, x = ListView.TRACK_X, y = markY, w = 1, h = ListView.MARK_H }
  end
end

-- The card: view.current = { name, number, caught, kind, height, weight,
-- types, pic = { species, form, colors } } for a mon, { number } for a
-- blank slot, nil past the list.
-- The card's frame: the panel, the name line (`name`, `right` at its
-- right), the picture's frame and `pic` in it (a { call } entry, placed).
function ListView.cardTop(out, name, right, pic)
  local x0, x1 = ListView.CARD_X, ListView.CARD_RIGHT
  out[#out + 1] = { rect = COL.panel, x = x0, y = ListView.BAR_H, w = x1 - x0 + 1, h = ListView.H - ListView.BAR_H }
  out[#out + 1] = { rect = COL.rule, x = x0, y = ListView.BAR_H, w = 1, h = ListView.H - ListView.BAR_H }
  out[#out + 1] = { rect = COL.nameLine, x = x0 + 1, y = ListView.NAME_Y, w = x1 - x0, h = ListView.NAME_H }
  if not name then return end
  local rightX = x1 - 2 - SmallFont.width(right)
  out[#out + 1] = { small = right, x = rightX, y = ListView.NAME_Y + 2, colour = COL.tabLabel }
  out[#out + 1] = { small = MonCard.fit(name, rightX - ListView.TEXT_X - 3), x = ListView.TEXT_X,
    y = ListView.NAME_Y + 2, colour = COL.white }
  local px, py, size = ListView.PIC_X, ListView.PIC_Y, ListView.PIC
  out[#out + 1] = { rect = COL.rule, x = px - 1, y = py - 1, w = size + 2, h = size + 2, r = 4 }
  out[#out + 1] = { rect = COL.paper, x = px, y = py, w = size, h = size, r = 3 }
  pic.x, pic.y = px, py
  out[#out + 1] = pic
end

function ListView.card(out, view, colours)
  local x1 = ListView.CARD_RIGHT
  local cur = view.current
  if not cur then return ListView.cardTop(out) end
  local number = ("%03d"):format((cur.number or 0) % 1000)
  if not cur.species then
    ListView.cardTop(out, ListView.UNKNOWN, number, { call = "question" })
    return
  end
  ListView.cardTop(out, cur.name or "", number, { call = "pic", species = cur.species, form = cur.form,
    colors = cur.pic and cur.pic.colors })
  local y = ListView.TYPES_Y
  local hint = true
  if cur.caught then
    local under = MonCard.typePills(out, cur.types, colours, ListView.TEXT_X, y, ListView.BALL_X - 2)
    out[#out + 1] = { glyph = ListView.BALL, x = ListView.BALL_X, y = y + 2, colour = COL.ink,
      inks = ListView.BALL_INKS }
    -- A second line of pills pushes the lines down and leaves no room for
    -- the hint.
    if under > y + MonCard.PILL_H then hint = false end
    y = under + 3
  else
    y = y + MonCard.PILL_H + 3
  end
  local lineH = hint and 9 or ListView.LINE_H
  local kind = MonCard.fit(cur.caught and cur.kind or ListView.UNKNOWN, x1 - ListView.TEXT_X - 2)
  out[#out + 1] = { small = kind, x = ListView.TEXT_X, y = y, colour = COL.grey }
  local ht = cur.caught and ListView.height(cur.height, view.metric) or ListView.UNKNOWN
  local wt = cur.caught and ListView.weight(cur.weight, view.metric) or ListView.UNKNOWN
  out[#out + 1] = { small = "Ht " .. ht, x = ListView.TEXT_X, y = y + lineH, colour = COL.ink }
  out[#out + 1] = { small = "Wt " .. wt, x = ListView.TEXT_X, y = y + lineH + ListView.LINE_H, colour = COL.ink }
  if hint then
    out[#out + 1] = { small = ListView.ENTRY_HINT, x = ListView.TEXT_X, y = y + lineH + 2 * ListView.LINE_H + 2,
      colour = COL.orange }
  end
end

-- ------------------------------------------------------------ the Unown Dex

ListView.UNOWN_COLS, ListView.UNOWN_ROWS = 7, 4
ListView.UNOWN_X, ListView.UNOWN_Y, ListView.UNOWN_W, ListView.UNOWN_H, ListView.UNOWN_STEP = 2, 24, 13, 17, 20
ListView.UNOWN_FORMS = 28
ListView.UNOWN_LABELS = { title = "Unown", shiny = "SEL Shiny", back = "B Back" }

-- A letter's cell (form 1-28) and its glyph in the Unown font (A-Z, then
-- "!" and "?", the font's last two).
function ListView.unownCell(form)
  local i = form - 1
  local col, row = i % ListView.UNOWN_COLS, math.floor(i / ListView.UNOWN_COLS)
  return ListView.UNOWN_X + col * ListView.UNOWN_W, ListView.UNOWN_Y + row * ListView.UNOWN_STEP
end

function ListView.unownGlyph(form)
  if form <= 26 then return form - 1 end
  return form == 27 and 31 or 30
end

-- The letter's name in the small font ("A", "!", "?").
function ListView.unownLetter(form)
  if form <= 26 then return string.char(64 + form) end
  return form == 27 and "!" or "?"
end

-- view: caught (form -> true), form (the cursor's, 1-28), word, pic =
-- { colors }, charm.
function ListView.unown(view)
  local out = {}
  local U = ListView.UNOWN_LABELS
  local caught, count = view.caught or {}, 0
  for f = 1, ListView.UNOWN_FORMS do if caught[f] then count = count + 1 end end
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = ListView.W, h = ListView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = ListView.BAR_H - 1, w = ListView.W, h = 1 }
  out[#out + 1] = { tile = "DEX", x = ListView.TILE_X, y = ListView.TILE_Y, w = ListView.TILE_W, open = true }
  MonCard.pill(out, U.title, ListView.PILL_X, ListView.PILL_Y, COL.pill)
  local n = ("%d/%d"):format(count, ListView.UNOWN_FORMS)
  out[#out + 1] = { small = n, x = ListView.COUNT_RIGHT - SmallFont.width(n), y = 7, colour = COL.white }
  out[#out + 1] = { rect = COL.paper, x = 0, y = ListView.BAR_H, w = ListView.CARD_X, h = ListView.H - ListView.BAR_H }
  local form = view.form or 1
  for f = 1, ListView.UNOWN_FORMS do
    local x, y = ListView.unownCell(f)
    if f == form then
      out[#out + 1] = { rect = COL.outline, x = x, y = y, w = ListView.UNOWN_W, h = ListView.UNOWN_H, r = 3 }
      out[#out + 1] = { rect = COL.picked, x = x + 1, y = y + 1, w = ListView.UNOWN_W - 2, h = ListView.UNOWN_H - 2,
        r = 2 }
    end
    if caught[f] then
      out[#out + 1] = { call = "unown", index = ListView.unownGlyph(f), x = x + 3, y = y + 5, colour = COL.ink }
    else
      out[#out + 1] = { rect = COL.dot, x = x + 6, y = y + 8, w = 2, h = 2 }
    end
  end
  if view.charm then out[#out + 1] = { small = U.shiny, x = 6, y = 125, colour = COL.grey } end
  out[#out + 1] = { small = U.back, x = 6, y = 134, colour = COL.grey }
  local letter = ListView.unownLetter(form)
  local pic = caught[form] and { call = "pic", species = "UNOWN", form = form, colors = view.pic and view.pic.colors }
    or { call = "question" }
  ListView.cardTop(out, caught[form] and U.title or ListView.UNKNOWN, letter, pic)
  local word = caught[form] and (view.word or "") or ListView.UNKNOWN
  word = word:sub(1, 1) .. word:sub(2):lower()
  out[#out + 1] = { small = MonCard.fit(word, ListView.CARD_RIGHT - ListView.TEXT_X - 2), x = ListView.TEXT_X,
    y = ListView.TYPES_Y + 2, colour = COL.ink }
  return out
end

-- The whole page's draw list.  `colours` are the types' (battle_ui.types).
function ListView.list(view, colours)
  local out = {}
  ListView.bar(out, view)
  ListView.grid(out, view)
  ListView.card(out, view, colours or {})
  return out
end

return ListView
