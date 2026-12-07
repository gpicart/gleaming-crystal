-- The record player's song list (docs/dev/record-player-plan.md, PR 2).
--
-- Not Polished's: A on the house's record player opens it.  Drawn in the
-- extras' look (ui/ExtrasBar.lua):
--
--   the bar     the music tile, "Record player", at the right the row's
--               number of all ("12/194")
--   the rows    eight of 12 px from y 21, each a song's title in the small
--               font ("Normal" first: the house's own song); the cursor's
--               row picked, the song the house plays marked with a note
--   the footer  "Now playing" and the title under the cursor, then the keys
--
-- The song under the cursor plays after a short pause (PREVIEW frames
-- without a move), so scrolling fast does not start every song.  A keeps
-- it (onChoose(label)); B leaves and puts back what was playing before
-- (onCancel()).  Up and down move a row, left and right a page.
--
-- `press(key)` and `tick()` are the whole behaviour, so the unit test
-- drives it without a window; `opts.play(label)` plays a row's song.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.RecordPlayer"):gsub("ui%.RecordPlayer$", "")
local ExtrasBar = require(ROOT .. "ui.ExtrasBar")
local MonCard = require(ROOT .. "ui.MonCard")

local RecordPlayer = {}
RecordPlayer.__index = RecordPlayer
RecordPlayer.isOpaque = true

RecordPlayer.ROWS = 8
RecordPlayer.ROW_Y, RecordPlayer.ROW_H = 21, 12
RecordPlayer.TEXT_X = 8
RecordPlayer.TITLE = "Record player"
RecordPlayer.NOW = "Now playing: %s"
RecordPlayer.KEYS = "A: keep it   B: back"
-- Frames without a move before the row's song plays (half a second).
RecordPlayer.PREVIEW = 30
RecordPlayer.NOTE = { "..##", "..#.", "..#.", "###.", "##.." }

-- The window's first row after `index` moved: the cursor stays in view.
function RecordPlayer.scrollFor(index, offset, n)
  local rows = RecordPlayer.ROWS
  if index <= offset then offset = index - 1 end
  if index > offset + rows then offset = index - rows end
  return math.max(0, math.min(offset, math.max(0, n - rows)))
end

-- The cursor after `key` on `n` rows (wrapping on up/down, stopping at the
-- ends on left/right).
function RecordPlayer.step(index, n, key)
  if n <= 0 then return 1 end
  if key == "up" then return index > 1 and index - 1 or n end
  if key == "down" then return index < n and index + 1 or 1 end
  if key == "left" then return math.max(1, index - RecordPlayer.ROWS) end
  if key == "right" then return math.min(n, index + RecordPlayer.ROWS) end
  return index
end

-- view: { rows ({ label, title }), index, offset, chosen (the house's
-- label, nil for Normal), playing (the title now playing) }.  The draw
-- list (ui/MonCard.lua's format).
function RecordPlayer.layout(view)
  local out = {}
  local COL = ExtrasBar.COL
  local rows = view.rows or {}
  local offset = view.offset or 0
  ExtrasBar.paper(out, ExtrasBar.FOOT_Y)
  for k = 1, RecordPlayer.ROWS do
    local i = offset + k
    local r = rows[i]
    if not r then break end
    local y = RecordPlayer.ROW_Y + (k - 1) * RecordPlayer.ROW_H
    if i == view.index then ExtrasBar.hot(out, y, RecordPlayer.ROW_H) end
    out[#out + 1] = { small = MonCard.fit(r.title, ExtrasBar.W - RecordPlayer.TEXT_X - 14),
      x = RecordPlayer.TEXT_X, y = y + 2, colour = COL.ink }
    if r.label == view.chosen then
      out[#out + 1] = { glyph = RecordPlayer.NOTE, x = ExtrasBar.RIGHT - 5, y = y + 3, colour = COL.outline }
    end
  end
  if offset > 0 then out[#out + 1] = { glyph = ExtrasBar.UP, x = 146, y = 22, colour = COL.ink } end
  if offset + RecordPlayer.ROWS < #rows then
    out[#out + 1] = { glyph = ExtrasBar.DOWN, x = 146, y = 115, colour = COL.ink }
  end
  ExtrasBar.footer(out, { RecordPlayer.NOW:format(view.playing or ""), RecordPlayer.KEYS })
  ExtrasBar.title(out, "X_MUSIC", RecordPlayer.TITLE, ("%d/%d"):format(view.index or 1, #rows))
  return out
end

-- opts: rows, chosen (label or nil), play(label), onChoose(label),
-- onCancel(), sfx(name).
function RecordPlayer.new(game, opts)
  opts = opts or {}
  local self = setmetatable({}, RecordPlayer)
  self.game = game
  self.opts = opts
  self.rows = opts.rows or {}
  self.chosen = opts.chosen
  self.index = 1
  for i, r in ipairs(self.rows) do
    if r.label == self.chosen then self.index = i end
  end
  self.offset = RecordPlayer.scrollFor(self.index, 0, #self.rows)
  self.playingIndex = self.index
  self.wait = nil
  self.delay = 10
  self.screenId = "GleamingRecordPlayer"
  return self
end

function RecordPlayer:sfx(name) if self.opts.sfx then self.opts.sfx(name) end end

function RecordPlayer:row() return self.rows[self.index] end

-- One key: "up", "down", "left", "right", "a", "b".
function RecordPlayer:press(key)
  if self.done then return end
  if key == "a" then
    local r = self:row()
    self.done = "chose"
    self:sfx("Sfx_ReadText2")
    if self.opts.onChoose then self.opts.onChoose(r and r.label) end
    return
  end
  if key == "b" then
    self.done = "cancel"
    if self.opts.onCancel then self.opts.onCancel() end
    return
  end
  local before = self.index
  self.index = RecordPlayer.step(self.index, #self.rows, key)
  self.offset = RecordPlayer.scrollFor(self.index, self.offset, #self.rows)
  if self.index ~= before then self.wait = RecordPlayer.PREVIEW end
end

-- One frame: the preview's pause counts down, then the row's song plays.
function RecordPlayer:tick()
  if self.done or not self.wait then return end
  self.wait = self.wait - 1
  if self.wait > 0 then return end
  self.wait = nil
  local r = self:row()
  if r and self.index ~= self.playingIndex then
    self.playingIndex = self.index
    if self.opts.play then self.opts.play(r.label) end
  end
end

function RecordPlayer:playingTitle()
  local r = self.rows[self.playingIndex]
  return r and r.title or ""
end

RecordPlayer.INPUT = { "up", "down", "left", "right", "a", "b" }

function RecordPlayer:update(_dt)
  if self.done then return end
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game and self.game.input
  if input then
    for _, k in ipairs(RecordPlayer.INPUT) do
      if input:wasPressed(k) then
        self:press(k)
        break
      end
    end
  end
  self:tick()
  if self.done then
    local stack = self.game and self.game.stack
    if stack and stack:top() == self then stack:pop() end
    if self.opts.onClose then self.opts.onClose(self.done) end
  end
end

function RecordPlayer.wantsFillScale() return true end
function RecordPlayer.drawsWidescreen() return true end

function RecordPlayer:drawPanel()
  ExtrasBar.draw(RecordPlayer.layout({ rows = self.rows, index = self.index, offset = self.offset,
    chosen = self.chosen, playing = self:playingTitle() }), {})
end

function RecordPlayer:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function RecordPlayer:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

return RecordPlayer
