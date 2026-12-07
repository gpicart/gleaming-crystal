-- The party menu, drawn in pixels (docs/dev/party-summary-plan.md,
-- PR 1).  The engine's PartyMenu keeps the model (the cursor, the switch,
-- the submenu, the item and TM modes); ui/Party.lua builds the view and
-- this module turns it into a draw list (ui/MonCard.lua's format):
--
--   the bar    20 px, the bag's dark bar: the red Party tile and the
--              prompt at the right in the small font (no prompt box, no
--              Cancel row: B leaves)
--   the list   six rows of 20 px from y 21, 96 px wide: the icon, the
--              name and gender in the small font, the status badge at the
--              right; the HP bar and the HP in numbers under them (a TM's,
--              the move reminder's or the Battle Tower's label on a badge
--              in place of the numbers).  The picked row in the bag's
--              highlight, the switch's held row outlined, a fainted one in
--              grey
--   the card   x 96 to 159: the picked Pokémon's picture in a white box
--              with the shiny star, its types with the level at their
--              right, its held item, a rule, its four moves; an egg's
--              card is its picture and the hatch line
--
-- Pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PartyView"):gsub("ui%.PartyView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local PartyView = {}

PartyView.W, PartyView.H = 160, 144
PartyView.BAR_H = 20
PartyView.TILE_X, PartyView.TILE_Y, PartyView.TILE_W = 3, 3, 46
PartyView.PROMPT_RIGHT, PartyView.PROMPT_Y = 155, 6
PartyView.PROMPT_W = PartyView.PROMPT_RIGHT - (PartyView.TILE_X + PartyView.TILE_W + 4)

PartyView.ROW_Y, PartyView.ROW_H, PartyView.LIST_W = 21, 20, 96
PartyView.ICON_X, PartyView.ICON_DY = 3, 2
PartyView.NAME_X = 20
PartyView.RIGHT = 93
PartyView.BAR_X, PartyView.BAR_W = 20, 37

PartyView.CARD_X = 96
-- Where MonCard.card puts the moves from the panel's top (y 20).
PartyView.MOVES_Y, PartyView.MOVE_H = 20 + 96, 7

local COL = MonCard.COL

-- A prompt for the bar: one line, no final period, the ROM's <PK><MN>
-- spelled out.
function PartyView.prompt(text)
  local s = tostring(text or "")
  s = s:gsub("<PK><MN>", "Pokémon"):gsub("#MON", "Pokémon"):gsub("<PKMN>", "Pokémon")
  s = s:gsub("[\n\v\f]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return (s:gsub("%.$", ""))
end

-- Logged once each: a prompt cut to the bar.
PartyView.cut = {}

function PartyView.bar(out, view, log)
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = PartyView.W, h = PartyView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = PartyView.BAR_H - 1, w = PartyView.W, h = 1 }
  out[#out + 1] = { tile = "PARTY", x = PartyView.TILE_X, y = PartyView.TILE_Y, w = PartyView.TILE_W }
  local prompt = PartyView.prompt(view.prompt)
  if SmallFont.width(prompt) > PartyView.PROMPT_W then
    if log and not PartyView.cut[prompt] then
      PartyView.cut[prompt] = true
      log("party: a prompt longer than the bar, cut: %q", prompt)
    end
    prompt = MonCard.fit(prompt, PartyView.PROMPT_W)
  end
  if prompt ~= "" then
    out[#out + 1] = { small = prompt, x = PartyView.PROMPT_RIGHT - SmallFont.width(prompt),
      y = PartyView.PROMPT_Y, colour = COL.tabLabel }
  end
end

function PartyView.rowY(n)
  return PartyView.ROW_Y + (n - 1) * PartyView.ROW_H
end

-- One row.  `n` its place, `picked` and `held` whether the cursor or the
-- switch's first pick is on it.
function PartyView.row(out, row, n, picked, held)
  local y = PartyView.rowY(n)
  if picked then
    out[#out + 1] = { rect = COL.picked, x = 0, y = y, w = PartyView.LIST_W, h = PartyView.ROW_H }
  elseif n > 1 then
    out[#out + 1] = { rect = COL.rule, x = 4, y = y, w = PartyView.LIST_W - 8, h = 1 }
  end
  if held then
    out[#out + 1] = { outline = COL.moving, x = 0, y = y, w = PartyView.LIST_W, h = PartyView.ROW_H }
  end
  out[#out + 1] = { call = "icon", slot = n, x = PartyView.ICON_X, y = y + PartyView.ICON_DY }
  local ink = row.fainted and COL.grey or COL.ink
  if row.egg then
    out[#out + 1] = { small = row.name or "Egg", x = PartyView.NAME_X, y = y + 2, colour = ink }
    return
  end
  -- The badge first: the name is cut to the room it leaves.
  local badgeX = PartyView.RIGHT + 1
  if row.status then
    badgeX = MonCard.badge(out, row.status, PartyView.RIGHT, y + 1)
  end
  local mark, markColour = MonCard.gender(row.gender)
  local room = badgeX - 1 - PartyView.NAME_X - (mark and SmallFont.width(mark) + 1 or 0)
  -- The "can evolve" mark gives way to a long name before the name is cut.
  local evolve = row.canEvolve and SmallFont.width(row.name or "?") + 6 <= room
  local name = MonCard.fit(row.name or "?", room)
  out[#out + 1] = { small = name, x = PartyView.NAME_X, y = y + 2, colour = ink }
  local x = PartyView.NAME_X + SmallFont.width(name) + 1
  if mark then
    out[#out + 1] = { small = mark, x = x, y = y + 2, colour = markColour }
    x = x + SmallFont.width(mark) + 1
  end
  if evolve then MonCard.glyph(out, MonCard.EVOLVE, x, y + 4, COL.outline) end
  if row.tmhm then
    -- The bar ends short of a long label ("Not able").
    local labelX = MonCard.badge(out, row.tmhm, PartyView.RIGHT, y + 10, MonCard.labelColour(row.tmhm))
    MonCard.hpBar(out, PartyView.BAR_X, y + 12, math.min(PartyView.BAR_W, labelX - 2 - PartyView.BAR_X),
      row.hp, row.maxHp, row.hpPixels)
  else
    MonCard.hpBar(out, PartyView.BAR_X, y + 12, PartyView.BAR_W, row.hp, row.maxHp, row.hpPixels)
    local hp = ("%d/%d"):format(row.hp or 0, row.maxHp or 0)
    out[#out + 1] = { small = hp, x = PartyView.RIGHT - SmallFont.width(hp), y = y + 11, colour = ink }
  end
end

-- The card's panel and the picked Pokémon's card (MonCard.card).
function PartyView.card(out, card, colours)
  local x0 = PartyView.CARD_X
  out[#out + 1] = { rect = COL.panel, x = x0, y = PartyView.BAR_H, w = PartyView.W - x0,
    h = PartyView.H - PartyView.BAR_H }
  out[#out + 1] = { rect = COL.rule, x = x0, y = PartyView.BAR_H, w = 1, h = PartyView.H - PartyView.BAR_H }
  if card then MonCard.card(out, card, x0, PartyView.BAR_H, colours) end
end

-- The whole screen but the engine's boxes (the messages, the submenu).
-- `view` = Party.view's: rows, cursor, held, prompt, card, typeColours.
function PartyView.layout(view, log)
  local out = {}
  out[#out + 1] = { rect = COL.paper, x = 0, y = 0, w = PartyView.W, h = PartyView.H }
  PartyView.bar(out, view, log)
  PartyView.card(out, view.card, view.typeColours)
  for n, row in ipairs(view.rows or {}) do
    if n > 6 then break end
    PartyView.row(out, row, n, n == view.cursor, n == view.held and n ~= view.cursor)
  end
  return out
end

-- The submenu's box in tiles: { left, top, w, h, labelX, firstY }.  The
-- field's is right-aligned over the card, as narrow as its longest label
-- lets it, bottom-aligned at row 17 (the engine's .GetTopCoord); the
-- battle's (10, 11, Polished's BattleMonMenu) and a header of its own (the Battle Tower's) as they
-- are.
PartyView.SUBMENU_RIGHT, PartyView.SUBMENU_BOTTOM = 19, 17
PartyView.BATTLE_LEFT, PartyView.BATTLE_TOP = 10, 11
PartyView.CARD_COLUMN = 12
function PartyView.submenuBox(menu)
  local items = menu.items or {}
  local left, top, step
  if menu.left then
    left, top, step = menu.left, menu.top, 1
  elseif menu.battle then
    left, top, step = PartyView.BATTLE_LEFT, PartyView.BATTLE_TOP, 1
  else
    local longest = 0
    for _, item in ipairs(items) do
      local n = 0
      for _ in SmallFont.chars(item.label or "") do n = n + 1 end
      longest = math.max(longest, n)
    end
    left = math.min(PartyView.CARD_COLUMN, PartyView.SUBMENU_RIGHT - 2 - longest)
    left = math.max(0, left)
    top = math.max(0, 1 + PartyView.SUBMENU_BOTTOM - 2 * (#items + 1))
    step = 2
  end
  return { left = left, top = top, w = PartyView.SUBMENU_RIGHT - left + 1,
    h = PartyView.SUBMENU_BOTTOM - top + 1, labelX = left + 2, firstY = top + step }
end

return PartyView
