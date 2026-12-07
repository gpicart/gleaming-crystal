-- The card asked after losing to a boss with RETRY BOSSES on
-- (docs/dev/last-screens-plan.md, "The retry"), in place of the
-- white "Try again?" screen (ui/Ask.lua).
--
--   the bar      the moment screens' bar (ui/MomentView.lua): a red
--                "Defeated" tile, "Boss battle" at the right
--   the card     the boss's picture, name, class and the place, a rule,
--                how many Pokemon they had left and the one that was out
--                with its HP bar
--   the buttons  "Try again" / "Back to before the battle" and "Give up" /
--                "Black out as usual" ("Keep the loss" after a battle the
--                story lets the player lose), the cursor on "Try again"
--
-- Up and down move, A answers; B does nothing (giving up costs money and a
-- walk, so it has to be chosen).  Input waits 20 frames as Ask did.  The
-- card shows what the player saw a moment ago, read while the battle is
-- still alive (Retry.lua builds it).  Pure but for the drawing.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.RetryCard"):gsub("ui%.RetryCard$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local RetryCard = {}
RetryCard.__index = RetryCard
RetryCard.isOpaque = true

RetryCard.BUTTONS = {
  { label = "Try again", detail = "Back to before the battle", yes = true },
  { label = "Give up", detail = "Black out as usual", yes = false },
}
-- A battle the story lets the player lose (Prof. Elm's): no blackout.
RetryCard.KEEP_LOSS = "Keep the loss"
RetryCard.NOTE = "Boss battle"
RetryCard.CURSOR = { "#...", "##..", "###.", "##..", "#..." }
RetryCard.COL = {
  back = { 32, 36, 56 }, red = { 200, 56, 56 }, button = { 64, 72, 104 }, buttonInk = { 236, 240, 246 },
  buttonDim = { 176, 184, 204 }, lit = { 255, 232, 160 }, outline = { 248, 128, 16 }, ink = MonCard.COL.ink,
  grey = MonCard.COL.grey, rule = MonCard.COL.rule, paper = MonCard.COL.paper, panel = MonCard.COL.panel,
}
-- Pixels.
RetryCard.CARD = { x = 4, y = 24, w = 152, h = 66 }
RetryCard.PIC = { x = 8, y = 28, box = 58 }
RetryCard.TEXT_X = 70
RetryCard.BUTTON_Y, RetryCard.BUTTON_H, RetryCard.BUTTON_GAP = 95, 22, 3

-- "CLAIR" -> "Clair", "BLACKTHORN GYM" -> "Blackthorn Gym"; mixed case kept.
function RetryCard.mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

-- The boss's own name: the class in front of it taken off ("Leader
-- Falkner" under "Leader" is "Falkner"), at most `max` tiles of the game's
-- font.
function RetryCard.name(name, class, max)
  name, class = RetryCard.mixed(name), RetryCard.mixed(class)
  if class ~= "" and name:sub(1, #class + 1):lower() == (class .. " "):lower() then name = name:sub(#class + 2) end
  local chars = {}
  for c in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = c end
  if max and #chars > max then name = table.concat(chars, "", 1, max) end
  return name
end

-- The line over the active Pokemon: "Last Pokemon left", "3 Pokemon left".
function RetryCard.leftLine(left)
  left = left or 0
  if left <= 1 then return "Last Pok\xc3\xa9mon left" end
  return ("%d Pok\xc3\xa9mon left"):format(left)
end

-- One input step: true (Try again), false (Give up) or nil.
function RetryCard.step(state, pressed)
  if pressed("up") or pressed("down") then
    state.index = state.index == 1 and 2 or 1
    return nil
  end
  if pressed("a") then return RetryCard.BUTTONS[state.index].yes end
  return nil
end

-- The draw list (ui/MonCard.lua's format, MomentView's calls).  `card`:
-- { name, class, place, left, active = { name, hp, max } }; `index` the
-- lit button.
function RetryCard.list(card, index)
  local C = RetryCard.COL
  card = card or {}
  local out = {}
  out[#out + 1] = { rect = C.back, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  local label = "Defeated"
  out[#out + 1] = { rect = MomentView.COL.barRule, x = 0, y = MomentView.BAR_H - 1, w = MomentView.W, h = 1 }
  out[#out + 1] = { tile = "RETRY", x = MomentView.TILE_X, y = MomentView.TILE_Y, w = MomentView.tileWidth(label),
    open = true, colour = C.red, label = label }
  out[#out + 1] = { small = RetryCard.NOTE, x = MomentView.NOTE_RIGHT - SmallFont.width(RetryCard.NOTE),
    y = MomentView.NOTE_Y, colour = MomentView.COL.note }
  local K, P = RetryCard.CARD, RetryCard.PIC
  MomentView.card(out, K.x, K.y, K.w, K.h, C.paper, C.rule, false)
  out[#out + 1] = { rect = C.rule, x = P.x, y = P.y, w = P.box, h = P.box, r = 4 }
  out[#out + 1] = { rect = C.panel, x = P.x + 1, y = P.y + 1, w = P.box - 2, h = P.box - 2, r = 3 }
  out[#out + 1] = { call = "pic", x = P.x + 1, y = P.y + 1, w = 56, h = 56 }
  local tx, right = RetryCard.TEXT_X, K.x + K.w - 5
  local width = right - tx
  out[#out + 1] = { text = RetryCard.name(card.name, card.class, math.floor(width / 8)), x = tx, y = K.y + 4,
    paper = C.paper, ink = C.ink }
  out[#out + 1] = { small = MonCard.fit(RetryCard.mixed(card.class or ""), width), x = tx, y = K.y + 15,
    colour = C.grey }
  out[#out + 1] = { small = MonCard.fit(RetryCard.mixed(card.place or ""), width), x = tx, y = K.y + 24,
    colour = C.grey }
  out[#out + 1] = { rect = C.rule, x = tx, y = K.y + 35, w = width, h = 1 }
  out[#out + 1] = { small = MonCard.fit(RetryCard.leftLine(card.left), width), x = tx, y = K.y + 39, colour = C.grey }
  local active = card.active
  if active then
    local name = MonCard.fit(RetryCard.mixed(active.name or ""), 44)
    out[#out + 1] = { small = name, x = tx, y = K.y + 50, colour = C.ink }
    local barX = tx + 46
    local frac = (active.max or 0) > 0 and (active.hp or 0) / active.max or 0
    MonCard.hpBar(out, barX, K.y + 51, right - barX, active.hp, active.max, math.floor(frac * 48 + 0.5))
  end
  -- The buttons.
  for i, b in ipairs(RetryCard.BUTTONS) do
    local y = RetryCard.BUTTON_Y + (i - 1) * (RetryCard.BUTTON_H + RetryCard.BUTTON_GAP)
    local lit = i == index
    out[#out + 1] = { rect = lit and C.outline or C.button, x = 4, y = y, w = 152, h = RetryCard.BUTTON_H, r = 3 }
    out[#out + 1] = { rect = lit and C.lit or C.button, x = 5, y = y + 1, w = 150, h = RetryCard.BUTTON_H - 2, r = 2 }
    local ink = lit and C.ink or C.buttonInk
    out[#out + 1] = { text = b.label, x = 14, y = y + 2, paper = lit and C.lit or C.button, ink = ink }
    local detail = (card.canLose and not b.yes) and RetryCard.KEEP_LOSS or b.detail
    out[#out + 1] = { small = detail, x = 14, y = y + 12, colour = lit and C.grey or C.buttonDim }
    if lit then out[#out + 1] = { glyph = RetryCard.CURSOR, x = 7, y = y + 7, colour = C.ink } end
  end
  return out
end

-- ------------------------------------------------------------ the screen

function RetryCard.wantsFillScale() return true end

-- opts: card (above), pic (a function (x, y) or nil), onAnswer(yes), delay.
function RetryCard.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, RetryCard)
  self.game = game
  self.card = opts.card or {}
  self.pic = opts.pic
  self.onAnswer = opts.onAnswer
  self.index = 1
  self.delay = opts.delay or 20
  self.screenId = "GleamingRetry"
  return self
end

function RetryCard:update(_dt)
  if self.answered then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if not input then return end
  local answer = RetryCard.step(self, function(k) return input:wasPressed(k) end)
  if answer == nil then return end
  self.answered = true
  local stack = self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onAnswer then self.onAnswer(answer) end
end

function RetryCard:draw()
  local pic = self.pic
  MomentView.draw(RetryCard.list(self.card, self.index), {
    pic = function(d) if pic then MomentView.clipped(d.x, d.y, d.w, d.h, function() pic(d.x, d.y) end) end end,
  })
  love.graphics.setColor(1, 1, 1, 1)
end

function RetryCard.push(game, opts)
  local card = RetryCard.new(game, opts)
  game.stack:push(card)
  return card
end

return RetryCard
