-- The Pokedex's search page, redrawn (docs/dev/pokedex-restyle-plan.md,
-- PR 3).  pokedex/Search.lua keeps the fields, the walk and the results;
-- ui/Pokedex.lua builds the view (Pokedex.searchView); this module turns it
-- into a draw list in ui/MonCard.lua's format, without LOVE:
--
--   the bar     the list's bar: the Pokedex's tile and a "Search" pill
--   the rows    seven of 14 px (Order, Type 1, Type 2, Egg group 1, Egg
--               group 2, Color, Shape): the label in grey at the left, the
--               value at the right ("Any" in grey for none, a type as its
--               pill, a colour with its swatch, the shape as its icon in
--               the colour's ink); the picked row on the bag's yellow with
--               ◀ ▶ round the value
--   the foot    the "START Search" button (the cursor's eighth place),
--               "SEL Clear", or "No results" in red after a search that
--               found nothing; the Slowpoke in the corner, reading while
--               the results are built
--
-- The shape and the Slowpoke are { call = ... } entries the screen draws.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.pokedex.SearchView"):gsub("ui%.pokedex%.SearchView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local ListView = require(ROOT .. "ui.pokedex.ListView")

local SearchView = {}

SearchView.W, SearchView.H = 160, 144
SearchView.ROW_Y, SearchView.ROW_H, SearchView.ROWS = 22, 14, 7
SearchView.LABEL_X, SearchView.VALUE_RIGHT = 8, 146
SearchView.BUTTON = { x = 4, y = 124, h = 13 }
SearchView.SLOWPOKE = { x = 134, y = 120, size = 24, frames = 5, frameTime = 3 }
SearchView.LABELS = {
  title = "Search", any = "Any", button = "START Search", clear = "SEL Clear", none = "No results",
  rows = { "Order", "Type 1", "Type 2", "Egg group 1", "Egg group 2", "Color", "Shape" },
}
local TEXT = SearchView.LABELS

local L = ListView.COLOURS
SearchView.COLOURS = { paper = L.paper, ink = L.ink, grey = L.grey, rule = L.rule, picked = L.picked,
  outline = L.outline, panel = L.panel, pill = L.pill, tabLabel = L.tabLabel, white = L.white, red = L.search }
local COL = SearchView.COLOURS

SearchView.ARROW_L = { "..#", ".##", "###", ".##", "..#" }
SearchView.ARROW_R = { "#..", "##.", "###", "##.", "#.." }

-- ------------------------------------------------------------ pure parts

-- A row's top (0-based).
function SearchView.rowY(row)
  return SearchView.ROW_Y + row * SearchView.ROW_H
end

-- The Slowpoke's frame on VBlank `tick` of a search (nil: standing).
function SearchView.frame(tick)
  local s = SearchView.SLOWPOKE
  if not tick then return 0 end
  return math.floor(tick / s.frameTime) % s.frames
end

-- A value's width as drawn: a pill's, a swatch and its text's, the shape's.
function SearchView.valueWidth(value)
  if not value or value.kind == "any" then return SmallFont.width(TEXT.any) end
  if value.kind == "type" then return MonCard.pillWidth(value.text) end
  if value.kind == "color" then return SmallFont.width(value.text) + 9 end
  if value.kind == "shape" then return 16 end
  return SmallFont.width(value.text or "")
end

-- ------------------------------------------------------------ the draw list

function SearchView.bar(out)
  out[#out + 1] = { rect = L.bar, x = 0, y = 0, w = SearchView.W, h = ListView.BAR_H }
  out[#out + 1] = { rect = L.barRule, x = 0, y = ListView.BAR_H - 1, w = SearchView.W, h = 1 }
  out[#out + 1] = { tile = "DEX", x = ListView.TILE_X, y = ListView.TILE_Y, w = ListView.TILE_W, open = true }
  local w = SmallFont.width(TEXT.title) + 8
  out[#out + 1] = { rect = COL.red, x = ListView.PILL_X, y = ListView.PILL_Y, w = w, h = MonCard.PILL_H, r = 4 }
  out[#out + 1] = { small = TEXT.title, x = ListView.PILL_X + 4, y = ListView.PILL_Y + 2, colour = COL.white }
end

local function value(out, v, right, y, colours)
  local x = right - SearchView.valueWidth(v)
  if not v or v.kind == "any" then
    out[#out + 1] = { small = TEXT.any, x = x, y = y + 4, colour = COL.grey }
  elseif v.kind == "type" then
    MonCard.pill(out, v.text, x, y + 2, colours[v.key] or COL.grey)
  elseif v.kind == "color" then
    out[#out + 1] = { rect = COL.ink, x = x, y = y + 4, w = 7, h = 7, r = 1 }
    out[#out + 1] = { rect = v.ink or COL.grey, x = x + 1, y = y + 5, w = 5, h = 5 }
    out[#out + 1] = { small = v.text, x = x + 9, y = y + 4, colour = COL.ink }
  elseif v.kind == "shape" then
    out[#out + 1] = { call = "shape", path = v.path, ink = v.ink, x = x, y = y - 1 }
  else
    out[#out + 1] = { small = v.text, x = x, y = y + 4, colour = COL.ink }
  end
  return x
end

-- The seven rows: view.values[i] = { kind = "any" | "text" | "type" |
-- "color" | "shape", text, key, ink, path }; view.cursor 0-7.
function SearchView.rows(out, view, colours)
  local cursor = view.cursor or 0
  for i = 1, SearchView.ROWS do
    local y = SearchView.rowY(i - 1)
    local picked = cursor == i - 1
    if picked then
      out[#out + 1] = { rect = COL.outline, x = 3, y = y, w = 154, h = SearchView.ROW_H, r = 3 }
      out[#out + 1] = { rect = COL.picked, x = 4, y = y + 1, w = 152, h = SearchView.ROW_H - 2, r = 2 }
    elseif i > 1 then
      out[#out + 1] = { rect = COL.rule, x = 6, y = y, w = 148, h = 1 }
    end
    out[#out + 1] = { small = TEXT.rows[i], x = SearchView.LABEL_X, y = y + 4, colour = picked and COL.ink or COL.grey }
    local x = value(out, (view.values or {})[i], SearchView.VALUE_RIGHT, y, colours)
    if picked then
      out[#out + 1] = { glyph = SearchView.ARROW_L, x = x - 6, y = y + 4, colour = COL.outline }
      out[#out + 1] = { glyph = SearchView.ARROW_R, x = SearchView.VALUE_RIGHT + 3, y = y + 4, colour = COL.outline }
    end
  end
end

-- The foot: the button, SEL Clear or No results, the Slowpoke.
function SearchView.foot(out, view)
  local b = SearchView.BUTTON
  local w = SmallFont.width(TEXT.button) + 10
  if (view.cursor or 0) >= SearchView.ROWS then
    out[#out + 1] = { rect = COL.outline, x = b.x, y = b.y, w = w, h = b.h, r = 4 }
    out[#out + 1] = { rect = COL.picked, x = b.x + 1, y = b.y + 1, w = w - 2, h = b.h - 2, r = 3 }
  else
    out[#out + 1] = { rect = COL.rule, x = b.x, y = b.y, w = w, h = b.h, r = 4 }
    out[#out + 1] = { rect = COL.panel, x = b.x + 1, y = b.y + 1, w = w - 2, h = b.h - 2, r = 3 }
  end
  out[#out + 1] = { small = TEXT.button, x = b.x + 5, y = b.y + 3, colour = COL.outline }
  local x = b.x + w + 6
  if view.none then
    out[#out + 1] = { small = TEXT.none, x = x, y = b.y + 3, colour = COL.red }
  else
    out[#out + 1] = { small = TEXT.clear, x = x, y = b.y + 3, colour = COL.grey }
  end
  local s = SearchView.SLOWPOKE
  out[#out + 1] = { call = "slowpoke", frame = SearchView.frame(view.tick), x = s.x, y = s.y }
end

-- The whole page's draw list; `colours` are the types' (battle_ui.types).
function SearchView.list(view, colours)
  local out = {}
  out[#out + 1] = { rect = COL.paper, x = 0, y = ListView.BAR_H, w = SearchView.W, h = SearchView.H - ListView.BAR_H }
  SearchView.bar(out)
  SearchView.rows(out, view, colours or {})
  SearchView.foot(out, view)
  return out
end

return SearchView
