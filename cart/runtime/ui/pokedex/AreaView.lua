-- The Pokedex's Area tab, redrawn (docs/dev/pokedex-restyle-plan.md,
-- PR 3).  The map and its nests stay Polished's tilemap, drawn by the tile
-- compositor (pokedex/Area.lua's layout, decision 11); this module answers
-- the frame around it as a draw list in ui/MonCard.lua's format, without
-- LOVE:
--
--   the bar      the entry's (pokedex/EntryView.lua), the Area tab open
--   the footer   a navy strip at the foot: the list's name on a teal pill
--                ("Morning", "Surfing", "Headbutt"), "A Next list" when
--                the region has another list with nests, "SEL Region" at
--                the right when another region has one
--   the label    "Area Unknown" on a card over the map when the region has
--                no nest for the species
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.pokedex.AreaView"):gsub("ui%.pokedex%.AreaView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local EntryView = require(ROOT .. "ui.pokedex.EntryView")

local AreaView = {}

AreaView.FOOT_Y, AreaView.FOOT_H = 134, 10
AreaView.UNKNOWN_Y = 70
AreaView.LABELS = { nextList = "A Next list", region = "SEL Region", unknown = "Area Unknown" }
local TEXT = AreaView.LABELS

local COL = EntryView.COLOURS
AreaView.COLOURS = { pill = { 64, 168, 176 }, label = COL.tabLabel, white = COL.white, ink = COL.ink,
  bar = COL.bar, barRule = COL.barRule, card = COL.paper, rule = COL.rule }
local AC = AreaView.COLOURS

-- The footer: view.typeName (nil while unknown), showA, showSel.
function AreaView.footer(out, view)
  local y = AreaView.FOOT_Y
  out[#out + 1] = { rect = AC.bar, x = 0, y = y, w = EntryView.W, h = AreaView.FOOT_H }
  out[#out + 1] = { rect = AC.barRule, x = 0, y = y, w = EntryView.W, h = 1 }
  local x = 3
  if view.typeName then
    -- A 9 px pill: the map's region label ends at line 133.
    local w = MonCard.pillWidth(view.typeName)
    out[#out + 1] = { rect = AC.pill, x = x, y = y + 1, w = w, h = 9, r = 3 }
    out[#out + 1] = { small = view.typeName, x = x + 4, y = y + 2, colour = MonCard.inkOn(AC.pill) }
    x = x + w + 4
    if view.showA then
      out[#out + 1] = { small = TEXT.nextList, x = x, y = y + 2, colour = AC.label }
    end
  end
  if view.showSel then
    out[#out + 1] = { small = TEXT.region, x = EntryView.W - 4 - SmallFont.width(TEXT.region), y = y + 2,
      colour = AC.label }
  end
end

-- "Area Unknown" on a small card, centred over the map.
function AreaView.unknown(out)
  local w = SmallFont.width(TEXT.unknown) + 12
  local x = math.floor((EntryView.W - w) / 2)
  local y = AreaView.UNKNOWN_Y
  out[#out + 1] = { rect = AC.ink, x = x - 1, y = y - 1, w = w + 2, h = 15, r = 4 }
  out[#out + 1] = { rect = AC.card, x = x, y = y, w = w, h = 13, r = 3 }
  out[#out + 1] = { small = TEXT.unknown, x = x + 6, y = y + 3, colour = AC.ink }
end

-- The frame's draw list, drawn over the map.  view: the entry bar's fields
-- (EntryView.bar) with page "area", plus unknown, typeName, showA, showSel.
function AreaView.list(view)
  local out = {}
  if view.unknown then AreaView.unknown(out) end
  AreaView.footer(out, view)
  EntryView.bar(out, view)
  return out
end

return AreaView
