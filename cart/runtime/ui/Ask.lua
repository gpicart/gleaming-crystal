-- A yes/no question on a screen of its own.
--
-- Used where the cart has to ask outside a script: the title's CONTINUE
-- (an autosave newer than the save) and a lost boss battle (try again?).
-- The look is the ROM's: the question in a text box at the bottom
-- (Textbox at (0,12), 18x4 inside), and YesNoBox's 6x5 box at (14,7) with
-- YES and NO, the cursor on YES.  A answers the row under the cursor, B is
-- NO (YesNoMenuHeader has no STATICMENU_DISABLE_B).  The screen is opaque
-- and white behind the boxes.  Ask.tell is the text box alone, over the
-- screen it was called from: A or B closes it.
local Ask = {}
Ask.__index = Ask
Ask.isOpaque = true

function Ask:wantsFillScale() return true end
function Ask:drawsWidescreen() return true end

-- opts: text (lines split by "\n", at most four of eighteen columns),
-- onAnswer(yes), delay (frames before input is read, default 20), notice (no
-- YES and NO: any answer closes it).
function Ask.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, Ask)
  self.game = game
  self.text = opts.text or ""
  self.onAnswer = opts.onAnswer
  self.notice = opts.notice
  self.isOpaque = not opts.notice
  self.index = 1
  self.delay = opts.delay or 20
  self.screenId = "GleamingAsk"
  return self
end

-- The text's lines (wrapped at eighteen columns, at most four).
function Ask.lines(text)
  local out = {}
  for para in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
    local line = ""
    for word in para:gmatch("%S+") do
      if line == "" then
        line = word
      elseif #line + 1 + #word <= 18 then
        line = line .. " " .. word
      else
        out[#out + 1] = line
        line = word
      end
    end
    out[#out + 1] = line
  end
  while #out > 4 do table.remove(out) end
  return out
end

-- One input step: answers true (YES), false (NO) or nil (still asking).
function Ask.step(state, pressed)
  if state.notice then return (pressed("a") or pressed("b")) and true or nil end
  if pressed("up") or pressed("down") then
    state.index = state.index == 1 and 2 or 1
    return nil
  end
  if pressed("a") then return state.index == 1 end
  if pressed("b") then return false end
  return nil
end

function Ask:update(_dt)
  if self.answered then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if not input then return end
  local answer = Ask.step(self, function(k) return input:wasPressed(k) end)
  if answer == nil then return end
  self.answered = true
  local stack = self.game.stack
  if stack and stack:top() == self then stack:pop() end
  if self.onAnswer then self.onAnswer(answer) end
end

function Ask:drawPanel()
  local Chrome = require("src.ui.gen2.Chrome")
  local Strings = require("src.core.Strings")
  if not self.notice then Chrome.clear() end
  Chrome.textbox(0, 12, 18, 4)
  -- Two lines on the text box's rows 14 and 16, as the ROM prints; three
  -- or four on every row.
  local lines = Ask.lines(self.text)
  for i, line in ipairs(lines) do
    Chrome.print(line, 1, #lines <= 2 and (12 + i * 2) or (12 + i))
  end
  if self.notice then return end
  Chrome.box(14, 7, 6, 5)
  Chrome.print(Strings("YES"), 16, 8)
  Chrome.print(Strings("NO"), 16, 10)
  Chrome.cursorThrough(15, self.index == 1 and 8 or 10, Chrome.DEFAULT_BOX_PALETTE)
end

function Ask:draw()
  self:drawPanel()
end

function Ask:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  local G = love.graphics
  if not self.notice then Chrome.letterbox(winW, winH, 1, 1, 1) end
  local scale = Chrome.fitScale(winW, winH)
  G.push()
  G.translate(Chrome.fitOrigin(winW, winH, scale))
  G.scale(scale, scale)
  self:drawPanel()
  G.pop()
end

-- Pushes the question over whatever is up.
function Ask.push(game, text, onAnswer)
  local ask = Ask.new(game, { text = text, onAnswer = onAnswer })
  game.stack:push(ask)
  return ask
end

-- Pushes a notice: the text alone.
function Ask.tell(game, text, onClose)
  local ask = Ask.new(game, { text = text, onAnswer = onClose, notice = true })
  game.stack:push(ask)
  return ask
end

return Ask
