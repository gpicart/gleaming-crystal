-- The classic battle pics, animated in a loop (docs/dev/classic-pic-loop-plan.md,
-- PR 2).
--
-- Crystal plays a front pic's animation once, when the foe cries or is
-- sent out (BattleState:startFrontAnim, one pass of MonAnim's "battle"
-- scene).  With PIC LOOP on, the cart keeps one entry per side and plays it
-- again for the whole battle:
--
--   * the engine's own pass first, untouched;
--   * then a still pause (PAUSE frames on the base picture);
--   * then the pic's other script (Polished's AnimationExtra, Crystal's
--     "idle"), a pause, the main script again, and so on.  A pic whose
--     extra script is empty repeats the main one;
--   * in 3D without 3D BACK PIC the player's mon shows a front pic, and it
--     loops too (PicLoop.state.sides, set by compat/VoxelBattle.lua; PR 3):
--     its pass when it is sent out, then the same loop.  The engine never
--     animates that side, so the cart builds its pass (PicLoop.beginOwn);
--   * the two sides do not move together: a pause that would end close to
--     the other side's waits half a pause more.
--
-- Outside battles (PR 4): the summary loops after its own "menu" pass
-- (PicLoop.patchSummary), the cart's Pokédex loops the pic it shows
-- (PicLoop.View, ui/Pokedex.lua).
--
-- The loop is drawn state only.  It never sets `self.frontAnim`, which the
-- engine's menu checks wait on (BattleState.menuAuxiliarySafe), so no text,
-- turn or sound waits for it, and it plays no cry.
--
-- It holds still on the base picture, counter stopped, while a move
-- animation runs (`self.anim`), while the side's pic box is cleared or its
-- mon faints, is behind a Substitute or is away (Fly, Dig), while the
-- foe's trainer is still on show, and while the side's mon is not the one
-- the entry was made for.  A held pass is dropped, and the pause starts
-- again once the hold ends.
--
-- The sheet is the engine's: an entry is made only when the engine's own
-- pass started (so a pic the asset packs or the Black/White sprites
-- replaced, whose sheet was not replaced with it, never loops).
--
-- Mechanisms: BattleState.startFrontAnim, finishSendOut, stepFrontAnim and
-- frontAnimFrame wrapped.  PIC LOOP off: the entries are dropped and the wraps pass
-- straight through.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PicLoop = {}

-- About 3.5 seconds at 60 frames a second, tuned by eye on gpicart's PC.
PicLoop.PAUSE = 210
PicLoop.OFFSET = math.floor(PicLoop.PAUSE / 2)

PicLoop.state = {
  on = function() return true end,      -- PIC LOOP (Options.current)
  -- The sides that show a front pic.  The 2D battle: only the foe.  PR 3
  -- adds the player's side in 3D without 3D BACK PIC.
  sides = function() return { enemy = true } end,
  newRunner = nil,                      -- MonAnim.new, set by apply
}

local function entries(self)
  local list = rawget(self, "cartPicLoop")
  if not list then
    list = {}
    self.cartPicLoop = list
  end
  return list
end

-- Whether `side`'s pic must stay still this frame.
function PicLoop.held(self, side, mon)
  if self.anim then return true end
  if self.picBoxCleared and self:picBoxCleared(side) then return true end
  if self.faintSlide and self.faintSlide.side == side then return true end
  if side == "enemy" and self.showEnemyTrainer then return true end
  if not mon or (mon.hp or 0) <= 0 then return true end
  local volatile = mon.volatile
  if volatile and (volatile.substitute or 0) > 0 then return true end
  if self.isUnderground and self:isUnderground(side, mon) then return true end
  local after = self.afterSendOut or self.pendingSendOut
  if type(after) == "table" and after.side == side then return true end
  return false
end

-- The side `mon` stands on, or nil.
local function sideOf(self, mon)
  if not mon then return nil end
  for _, side in ipairs({ "enemy", "player" }) do
    local shown = self.activeMon and self:activeMon(side)
    if shown == mon then return side end
    if self.battle and self.battle[side] == mon then return side end
  end
  return nil
end

-- A new entry for `mon` on `side`, on the engine's sheet.  `engineRuns`:
-- the engine's own pass is running and comes first.
function PicLoop.begin(self, side, mon, sheet, size, data, engineRuns)
  local list = entries(self)
  local offset = 0
  for other, entry in pairs(list) do
    if other ~= side and entry then offset = PicLoop.OFFSET end
  end
  list[side] = {
    mon = mon, sheet = sheet, size = size, data = data, quads = {},
    engine = engineRuns and true or false,
    rest = PicLoop.PAUSE + (engineRuns and 0 or offset),
    nextScript = "idle",
    runner = nil,
  }
  return list[side]
end

-- An entry for a side the engine never animates (the player's, in 3D):
-- the engine's own checks build the pass (startFrontAnim, its foe's pass
-- put back afterwards), and the cart plays it at once, as the engine plays
-- the foe's on its send-out.
function PicLoop.beginOwn(self, side, mon)
  local start = PicLoop.state.engineStart
  if not start then return nil end
  local saved = self.frontAnim
  local ok = pcall(start, self, mon)
  local built = self.frontAnim
  self.frontAnim = saved
  if not (ok and built and built.mon == mon and built.runner) then return nil end
  local entry = PicLoop.begin(self, side, mon, built.sheet, built.size, built.runner.data, false)
  entry.rest, entry.nextScript = 1, "play"
  return entry
end

-- The script after `script`: main and extra in turn; the main one again
-- when the pic has no extra script.
local function scriptAfter(data, script)
  if script == "play" and data.idle and #data.idle > 0 then return "idle" end
  return "play"
end

-- One runner for one script: MonAnim's own stepping and timing, with its
-- scene cut to that script (setup or idle, then play).
local function runner(data, script)
  local make = PicLoop.state.newRunner
  local r = make and make(data, "battle")
  if not r then return nil end
  r.steps = { script == "idle" and "idle" or "setup", "play" }
  return r
end

-- One frame of a side's entry.
function PicLoop.stepEntry(self, side, entry)
  if entry.engine then
    local engine = self.frontAnim
    if engine and engine.mon == entry.mon then return end
    entry.engine = false
  end
  if PicLoop.held(self, side, entry.mon) then
    entry.runner = nil
    entry.rest = PicLoop.PAUSE
    return
  end
  if entry.runner then
    entry.runner:update()
    if entry.runner:finished() then
      entry.runner = nil
      entry.rest = PicLoop.PAUSE
      -- The two sides do not move together: a pause that would end within
      -- half an offset of the other side's waits half a pause more.
      for other, them in pairs(rawget(self, "cartPicLoop") or {}) do
        if other ~= side and not them.runner and math.abs(them.rest - entry.rest) < PicLoop.OFFSET / 2 then
          entry.rest = entry.rest + PicLoop.OFFSET
        end
      end
    end
    return
  end
  entry.rest = entry.rest - 1
  if entry.rest > 0 then return end
  local script = entry.nextScript
  if script == "idle" and not (entry.data.idle and #entry.data.idle > 0) then script = "play" end
  entry.runner = runner(entry.data, script)
  entry.nextScript = scriptAfter(entry.data, script)
  if not entry.runner then entry.rest = PicLoop.PAUSE end
end

function PicLoop.step(self)
  local list = rawget(self, "cartPicLoop")
  if not list then return end
  if not PicLoop.state.on() then
    self.cartPicLoop = nil
    return
  end
  for side, entry in pairs(list) do
    if sideOf(self, entry.mon) ~= side or not PicLoop.state.sides(self)[side] then
      list[side] = nil
    else
      PicLoop.stepEntry(self, side, entry)
    end
  end
end

-- The sheet, quad and size of the frame `entry`'s runner shows, or nil
-- (the base picture).
local function frameOf(entry)
  if not entry.runner then return nil end
  local frame = entry.runner:currentFrame()
  if frame <= 0 then return nil end
  local quad = entry.quads[frame]
  if not quad then
    local w, h = entry.sheet:getDimensions()
    if (frame + 1) * entry.size > h then return nil end
    quad = love.graphics.newQuad(0, frame * entry.size, entry.size, entry.size, w, h)
    entry.quads[frame] = quad
  end
  return entry.sheet, quad, entry.size
end

-- The quad of the frame `mon`'s entry shows, or nil (the base picture).
function PicLoop.frame(self, mon)
  local list = rawget(self, "cartPicLoop")
  if not (list and mon) then return nil end
  for _, entry in pairs(list) do
    if entry.mon == mon and entry.runner then return frameOf(entry) end
  end
  return nil
end

-- The loop outside battles (PR 4): the summary and the Pokédex.  One
-- object in the shape of the engine's MonAnimView (step, finished, frame,
-- trueColor), so the summary keeps it in its own `picAnim`: the engine's
-- view first when there is one (the summary's "menu" pass, untouched),
-- then the pause and the two scripts in turn, as in battle.  `step` says
-- finished only once PIC LOOP is off and no pass is running, so the
-- engine drops it then.
local View = {}
View.__index = View
PicLoop.View = View

-- `engine`: the engine's MonAnimView, played first, or nil.  `data`,
-- `sheet`, `size`: the pic's anim row and sheet.  `first`: still frames
-- before the first pass when there is no engine view.
function View.new(engine, data, sheet, size, first)
  return setmetatable({
    engine = engine, data = data, sheet = sheet, size = size, quads = {},
    trueColor = engine and engine.trueColor or false,
    rest = engine and PicLoop.PAUSE or (first or PicLoop.PAUSE),
    nextScript = engine and "idle" or "play",
    runner = nil,
  }, View)
end

function View:step()
  if self.engine then
    if not self.engine:step() then return false end
    self.engine = nil
  end
  if self.runner then
    self.runner:update()
    if self.runner:finished() then
      self.runner = nil
      self.rest = PicLoop.PAUSE
    end
    return false
  end
  if not PicLoop.state.on() then return true end
  self.rest = self.rest - 1
  if self.rest > 0 then return false end
  local script = self.nextScript
  if script == "idle" and not (self.data.idle and #self.data.idle > 0) then script = "play" end
  self.runner = runner(self.data, script)
  self.nextScript = scriptAfter(self.data, script)
  if not self.runner then self.rest = PicLoop.PAUSE end
  return false
end

function View.finished() return false end

function View:currentFrame()
  if self.engine then return self.engine:currentFrame() end
  return self.runner and self.runner:currentFrame() or 0
end

function View:frame()
  if self.engine then return self.engine:frame() end
  return frameOf(self)
end

-- The summary (the engine's SummaryMenu, the cart's ui/Summary.lua on
-- top): its one "menu" pass on opening, then the loop.  A mon the summary
-- does not animate (fainted, frozen, asleep: ui/Summary.lua's playCry)
-- never gets a view, so it stays still as in Crystal.
function PicLoop.patchSummary(SummaryMenu)
  if SummaryMenu.cartPicLoopWrapped then return end
  SummaryMenu.cartPicLoopWrapped = true
  local start = Patch.original(SummaryMenu, "startPicAnim")
  Patch.wrap(SummaryMenu, "startPicAnim", function(self, ...)
    local result = start(self, ...)
    local engine = rawget(self, "picAnim")
    if engine and PicLoop.state.on() and engine.runner and engine.runner.data then
      self.picAnim = View.new(engine, engine.runner.data, engine.sheet, engine.size)
    end
    return result
  end)
end

function PicLoop.patch(BattleState)
  if BattleState.cartPicLoopWrapped then return end
  BattleState.cartPicLoopWrapped = true
  local start = Patch.original(BattleState, "startFrontAnim")
  Patch.wrap(BattleState, "startFrontAnim", function(self, mon, ...)
    local result = start(self, mon, ...)
    if PicLoop.state.on() then
      local side = sideOf(self, mon)
      local engine = self.frontAnim
      if side and engine and engine.mon == mon and engine.runner then
        PicLoop.begin(self, side, mon, engine.sheet, engine.size, engine.runner.data, true)
      elseif side then
        local list = rawget(self, "cartPicLoop")
        if list then list[side] = nil end
      end
    end
    return result
  end)
  PicLoop.state.engineStart = start
  -- The player's send-out: its own entry where its side shows a front pic.
  local finish = Patch.original(BattleState, "finishSendOut")
  Patch.wrap(BattleState, "finishSendOut", function(self, after, ...)
    local result = finish(self, after, ...)
    if type(after) == "table" and after.side == "player" and after.mon and PicLoop.state.on()
        and PicLoop.state.sides(self).player then
      PicLoop.beginOwn(self, "player", after.mon)
    end
    return result
  end)
  local stepFront = Patch.original(BattleState, "stepFrontAnim")
  Patch.wrap(BattleState, "stepFrontAnim", function(self, ...)
    local result = stepFront(self, ...)
    PicLoop.step(self)
    return result
  end)
  local engineFrame = Patch.original(BattleState, "frontAnimFrame")
  Patch.wrap(BattleState, "frontAnimFrame", function(self, mon, ...)
    local sheet, quad, size = engineFrame(self, mon, ...)
    if sheet then return sheet, quad, size end
    if not PicLoop.state.on() then return sheet, quad, size end
    return PicLoop.frame(self, mon)
  end)
end

function PicLoop.apply(Options, Log)
  local ok, BattleState = Patch.require("src.ui.gen2.BattleState")
  if not ok then return false end
  local okM, MonAnim = Patch.require("src.render.MonAnim")
  if not okM then return false end
  PicLoop.state.newRunner = MonAnim.new
  if Options and Options.current then
    PicLoop.state.on = function() return Options.current("picLoop") ~= false end
  end
  PicLoop.patch(BattleState)
  local okS, SummaryMenu = Patch.require("src.ui.gen2.SummaryMenu")
  if okS then PicLoop.patchSummary(SummaryMenu) end
  if Log then
    Log.say("pic loop: the classic front pics animate for the whole battle, the summary and the Pokédex (PIC LOOP)")
  end
  return true
end

return PicLoop
