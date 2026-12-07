-- The six-stat panel the EV editor and the Wing Case share
-- (docs/dev/extras-plan.md, decision 2):
--
--   heads      the two columns' names in the small font, grey, at y 22
--   rows       six of 13 px from y 30, in the panel's order (HP, Attack,
--              Defense, Sp.Atk, Sp.Def, Speed): the stat's name in the game's
--              font, its EVs as a 38 px bar (gold at 252) and a number, and
--              the screen's own last column (the EV editor's stat, green with
--              its gain while it differs, in a column of its own between
--              the EVs and the stat; the Wing Case's wings)
--   the total  under a rule: the EVs' sum as a bar of the limit, "N/510"
--
-- The picked row is highlighted; the EV editor puts orange arrows around
-- its EVs, the Wing Case a quantity in its last column.  Pure.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.EVPanel"):gsub("ui%.EVPanel$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")

local EVPanel = {}

EVPanel.ORDER = { "hp", "attack", "defense", "specialAttack", "specialDefense", "speed" }
EVPanel.LABELS = { hp = "HP", attack = "Attack", defense = "Defense", specialAttack = "Sp.Atk",
  specialDefense = "Sp.Def", speed = "Speed" }
EVPanel.TOTAL = "Total"
-- What an EV reads without the Stat Scope (view.hidden,
-- docs/dev/info-unlocks-plan.md, decision 6): no bar, no number, no gain.
EVPanel.HIDDEN = "??"
EVPanel.MAX = 252
EVPanel.HEAD_Y, EVPanel.ROW_Y, EVPanel.ROW_H = 22, 30, 13
EVPanel.LABEL_X, EVPanel.BAR_X, EVPanel.BAR_W = 10, 70, 40
EVPanel.EV_RIGHT = 127
-- With a gain column (the EV editor) the bar is shorter and the EVs move
-- left, so "-35" sits in its own column between the EVs' right arrow and
-- the stat, never glued to either.
EVPanel.GAIN = { barW = 24, evRight = 116, gainRight = 137 }
EVPanel.TOTAL_Y = 108

local COL = ExtrasBar.COL
EVPanel.COLOURS = { bar = { 112, 96, 216 }, full = COL.gold, total = COL.outline, gain = { 40, 160, 72 },
  loss = COL.red }

-- view: { evs (by key), cursor (1-6), total, limit (nil: no limit),
-- heads = { ev, right }, right = { [key] = { text, colour } }, gains = {
-- [key] = text } (shown on every row that has one), arrows (the picked
-- row's EVs between arrows), qty (a quantity in the picked row's last
-- column), hollow, hidden (no EV numbers: the Stat Scope is missing) }
function EVPanel.layout(out, view)
  local heads = view.heads or {}
  local evs = view.evs or {}
  local right = ExtrasBar.right
  local withGains = view.gains ~= nil
  local barW = withGains and EVPanel.GAIN.barW or EVPanel.BAR_W
  local evRight = withGains and EVPanel.GAIN.evRight or EVPanel.EV_RIGHT
  if heads.ev then right(out, heads.ev, evRight, EVPanel.HEAD_Y, COL.grey) end
  if heads.right then right(out, heads.right, ExtrasBar.RIGHT, EVPanel.HEAD_Y, COL.grey) end
  for i, key in ipairs(EVPanel.ORDER) do
    local y = EVPanel.ROW_Y + (i - 1) * EVPanel.ROW_H
    local hot = i == view.cursor
    if hot then
      ExtrasBar.hot(out, y, EVPanel.ROW_H, view.hollow)
    elseif i > 1 and i - 1 ~= view.cursor then
      ExtrasBar.rule(out, y)
    end
    local paper = hot and COL.picked or COL.paper
    out[#out + 1] = { text = EVPanel.LABELS[key], x = EVPanel.LABEL_X, y = y + 3, paper = paper, ink = COL.ink }
    local ev = tonumber(evs[key]) or 0
    local evText = view.hidden and EVPanel.HIDDEN or tostring(ev)
    if not view.hidden then
      ExtrasBar.meter(out, EVPanel.BAR_X, y + 5, barW, ev, EVPanel.MAX,
        ev >= EVPanel.MAX and EVPanel.COLOURS.full or EVPanel.COLOURS.bar)
    end
    right(out, evText, evRight, y + 4, view.hidden and COL.grey or COL.ink)
    if hot and view.arrows then
      out[#out + 1] = { glyph = ExtrasBar.LEFT, x = evRight - SmallFont.width(evText) - 6, y = y + 4,
        colour = COL.outline }
      out[#out + 1] = { glyph = ExtrasBar.RIGHT_ARROW, x = evRight + 2, y = y + 4, colour = COL.outline }
    end
    local cell = (view.right or {})[key]
    if hot and view.qty then
      ExtrasBar.quantity(out, view.qty, ExtrasBar.RIGHT, y + 1)
    elseif cell then
      right(out, cell.text, ExtrasBar.RIGHT, y + 4, cell.colour or COL.ink)
    end
    local gain = (view.gains or {})[key]
    if gain and not (hot and view.qty) and not view.hidden then
      right(out, gain.text, EVPanel.GAIN.gainRight, y + 4, gain.colour or EVPanel.COLOURS.gain)
    end
  end
  local y = EVPanel.TOTAL_Y
  out[#out + 1] = { rect = COL.rule, x = 0, y = y, w = ExtrasBar.W, h = 1 }
  out[#out + 1] = { small = EVPanel.TOTAL, x = EVPanel.LABEL_X, y = y + 3, colour = COL.grey }
  local total = tonumber(view.total) or 0
  local limit = view.limit
  if view.hidden then
    right(out, EVPanel.HIDDEN, ExtrasBar.RIGHT, y + 3, COL.grey)
    return out
  end
  ExtrasBar.meter(out, EVPanel.BAR_X, y + 4, barW, total, limit or (EVPanel.MAX * 6),
    EVPanel.COLOURS.total)
  right(out, limit and ("%d/%d"):format(total, limit) or tostring(total), ExtrasBar.RIGHT, y + 3, COL.ink)
  return out
end

-- The gain text and colour of a stat: "+3" green, "-2" red, nil when equal.
function EVPanel.gain(now, before)
  now, before = tonumber(now) or 0, tonumber(before) or 0
  if now == before then return nil end
  if now > before then return { text = "+" .. (now - before), colour = EVPanel.COLOURS.gain } end
  return { text = "-" .. (before - now), colour = EVPanel.COLOURS.loss }
end

return EVPanel
