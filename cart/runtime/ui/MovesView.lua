-- The move screens (docs/dev/move-screens-plan.md): the forget list
-- when a fifth move is learned, the Move Reminder (and the egg tutor) and
-- the Move Deleter, drawn as the summary's Moves tab.  ui/RelearnList.lua
-- keeps the model and the input and builds the view; this module turns the
-- view into a draw list (ui/MonCard.lua's format):
--
--   the bar     20 px, the summary's dark bar: a lit tile with the mode
--               (Learn green, Remind blue, Forget red; Teach for the egg
--               tutor) and a short prompt; the mon's mini, nickname and
--               level at the right
--   newmove     five rows (SummaryView.moveRow): the four known moves,
--               then the move being learned on a green row with a "+" tab;
--               a footer with the highlighted move's description
--   reminder    five rows from the offset, PP as the move's default, a
--               "3/9" counter in the bar, ▲ under the bar and ▼ on the
--               footer's rule where there is more
--   deleter     four rows; the summary's footer with "A Forget"
--
-- Pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MovesView"):gsub("ui%.MovesView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local SummaryView = require(ROOT .. "ui.SummaryView")
local BagIcons = require(ROOT .. "ui.BagIcons")

local MovesView = {}

local COL = MonCard.COL
MovesView.W, MovesView.H = SummaryView.W, SummaryView.H
MovesView.TILE_X, MovesView.TILE_Y, MovesView.TILE_PAD = 3, 3, 20
MovesView.NAME_RIGHT, MovesView.MINI_X, MovesView.MINI_Y = 139, 141, 2
MovesView.FORGET = { 208, 72, 64 }

-- Per mode: the bar's tile, its prompt (nil: the counter), the rows in
-- view and the footer's top.
MovesView.MODES = {
  newmove = { tile = "M_LEARN", prompt = "Forget which?", rows = 5, foot = 121 },
  reminder = { tile = "M_REMIND", rows = 5, foot = 121 },
  deleter = { tile = "M_FORGET", prompt = "Which move?", rows = 4, foot = 101, hint = "A Forget" },
}
MovesView.ROWS = 5

MovesView.UP = { "...#...", "..###..", ".#####.", "#######" }
MovesView.DOWN = { "#######", ".#####.", "..###..", "...#..." }

local function right(out, text, x, y, colour)
  out[#out + 1] = { small = text, x = x - SmallFont.width(text), y = y, colour = colour }
end

function MovesView.mode(view)
  return MovesView.MODES[view.mode or "reminder"] or MovesView.MODES.reminder
end

-- The tile's width for its label.
function MovesView.tileWidth(id)
  return SmallFont.width(BagIcons.lookup(id).name) + MovesView.TILE_PAD
end

-- "3/9": the highlighted row of the list.
function MovesView.counter(view)
  local n = #(view.moves or {})
  if n == 0 then return "0/0" end
  return ("%d/%d"):format((view.offset or 0) + (view.cursor or 0) + 1, n)
end

function MovesView.bar(out, view)
  local mode = MovesView.mode(view)
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = MovesView.W, h = SummaryView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = SummaryView.BAR_H - 1, w = MovesView.W, h = 1 }
  local tile = view.tile or mode.tile
  local w = MovesView.tileWidth(tile)
  out[#out + 1] = { tile = tile, x = MovesView.TILE_X, y = MovesView.TILE_Y, w = w, open = true }
  out[#out + 1] = { call = "icon", x = MovesView.MINI_X, y = MovesView.MINI_Y }
  local name = MonCard.fit(view.name or "", 60)
  local nameX = MovesView.NAME_RIGHT - SmallFont.width(name)
  out[#out + 1] = { small = name, x = nameX, y = 3, colour = COL.white }
  local lv = SummaryView.LABELS.lv .. tostring(math.floor(tonumber(view.level) or 1))
  right(out, lv, MovesView.NAME_RIGHT, 11, COL.tabLabel)
  -- The prompt, dropped where it would run into the nickname (the tile
  -- already says what is happening).
  local prompt = mode.prompt or MovesView.counter(view)
  local px = MovesView.TILE_X + w + 5
  if px + SmallFont.width(prompt) <= nameX - 3 then
    out[#out + 1] = { small = prompt, x = px, y = 6, colour = COL.tabLabel }
  end
end

-- The footer: the highlighted move's description in two lines, and the
-- deleter's "A Forget" under a rule.
function MovesView.footer(out, view, move, mode)
  local fy = mode.foot
  out[#out + 1] = { rect = COL.panel, x = 0, y = fy, w = MovesView.W, h = MovesView.H - fy }
  out[#out + 1] = { rect = COL.grey, x = 0, y = fy, w = MovesView.W, h = 1 }
  if move and move.desc then
    local BagView = require(ROOT .. "ui.BagView")
    for j, line in ipairs(BagView.describe(move.desc, nil, 2, 148, view.log)) do
      out[#out + 1] = { small = line, x = 6, y = fy + 5 + (j - 1) * 9, colour = COL.ink }
    end
  end
  if mode.hint then
    out[#out + 1] = { rect = COL.rule, x = 4, y = 127, w = 152, h = 1 }
    right(out, mode.hint, SummaryView.RIGHT, 131, MovesView.FORGET)
  end
end

-- The row's PP text: the default as one number for a move not known yet
-- in the reminder; current/max otherwise (the new move's default twice).
function MovesView.ppText(view, move)
  if view.mode == "reminder" then return ("%s %d"):format(SummaryView.LABELS.pp, move.maxPp or move.pp or 0) end
  return nil
end

function MovesView.layout(view)
  local out = {}
  local mode = MovesView.mode(view)
  out[#out + 1] = { rect = COL.paper, x = 0, y = 0, w = MovesView.W, h = MovesView.H }
  MovesView.bar(out, view)
  local moves = view.moves or {}
  local offset, cursor = view.offset or 0, view.cursor or 0
  local known = view.knownCount or 4
  for n = 1, mode.rows do
    local index = offset + n
    local move = moves[index]
    local opts = {
      new = view.mode == "newmove" and move ~= nil and index > known,
      pp = move and MovesView.ppText(view, move) or nil,
    }
    SummaryView.moveRow(out, move, n, n - 1 == cursor, false, view.typeColours, opts)
  end
  MovesView.footer(out, view, moves[offset + cursor + 1], mode)
  if view.mode == "reminder" then
    if offset > 0 then
      MonCard.glyph(out, MovesView.UP, 77, SummaryView.BAR_H + 1, COL.grey)
    end
    if #moves - offset > mode.rows then
      MonCard.glyph(out, MovesView.DOWN, 77, mode.foot - 2, COL.grey)
    end
  end
  return out
end

return MovesView
