-- Classic pic loop plan, PR 2: battle/PicLoop.lua's state machine, on a
-- stand-in BattleState with the engine's MonAnim: the engine's pass first,
-- the pause, the extra script then the main one, an empty extra script,
-- the holds, a new mon on the side, PIC LOOP off, a pic the engine did not
-- start, the second side's offset.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
love = require("tests.love_stub")

local MonAnim = require("src.render.MonAnim")
local PicLoop = dofile("cart/runtime/battle/PicLoop.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local SHEET = { getDimensions = function() return 40, 40 * 4 end }
love.graphics.newQuad = function(_, y) return { y = y } end

-- The engine's three methods, cut down to what PicLoop reads.
local State = {}
State.__index = State
function State:startFrontAnim(mon)
  self.frontAnim = nil
  local data = mon.anim
  if not data then return end
  local runner = MonAnim.new(data, "battle")
  if runner then self.frontAnim = { mon = mon, runner = runner, sheet = SHEET, size = 40 } end
end
function State:stepFrontAnim()
  local s = self.frontAnim
  if not s then return end
  s.runner:update()
  if s.runner:finished() then self.frontAnim = nil end
end
function State:frontAnimFrame(mon)
  local s = self.frontAnim
  if not (s and s.mon == mon) then return nil end
  local f = s.runner:currentFrame()
  if f <= 0 then return nil end
  return "engine", f, 40
end
function State:finishSendOut(after)
  if after.side == "enemy" then self:startFrontAnim(after.mon) end
end
function State:activeMon(side) return self.battle[side] end
function State:picBoxCleared(side) return self.cleared == side end
function State.isUnderground() return false end

local option = true
PicLoop.state.on = function() return option end
PicLoop.state.newRunner = MonAnim.new
PicLoop.patch(State)

-- Main script: frame 1 for 3 frames; extra: frame 2 for 3 frames.
local function anim(idle)
  return { tiles = 5, play = { { 1, 3 } }, idle = idle or { { 2, 3 } },
    frames = { { bitmask = 1, tiles = {} }, { bitmask = 1, tiles = {} }, { bitmask = 1, tiles = {} } },
    bitmasks = { {} } }
end
local function newBattle(enemy)
  return setmetatable({ battle = { enemy = enemy, player = { hp = 10 } } }, State)
end
local function run(s, n) for _ = 1, n do s:stepFrontAnim() end end
local function shown(s, mon)
  local sheet, quad = s:frontAnimFrame(mon)
  if sheet == "engine" then return "engine" .. quad end
  if sheet == SHEET then return quad.y / 40 end
  return 0
end
-- Frames until `mon` shows `frame` (nil past `limit`).
local function until_(s, mon, frame, limit)
  for i = 1, limit do
    s:stepFrontAnim()
    if shown(s, mon) == frame then return i end
  end
  return nil
end

-- 1. The engine's pass, the pause, the extra script, the main one.
local foe = { hp = 20, anim = anim() }
local s = newBattle(foe)
s:startFrontAnim(foe)
eq(s.cartPicLoop and s.cartPicLoop.enemy ~= nil, true, "an entry once the engine's pass started")
s:stepFrontAnim()
s:stepFrontAnim()
eq(shown(s, foe), "engine1", "the engine's own pass first")
run(s, 10)
eq(s.frontAnim, nil, "the engine's pass is over")
eq(shown(s, foe), 0, "the base picture")
local wait = until_(s, foe, 2, 400)
eq(wait ~= nil and wait >= PicLoop.PAUSE - 5 and wait <= PicLoop.PAUSE + 5, true,
  "the extra script after the pause (" .. tostring(wait) .. " frames)")
eq(s.frontAnim, nil, "the loop never sets the engine's frontAnim")
wait = until_(s, foe, 1, 400)
eq(wait ~= nil and wait > PicLoop.PAUSE, true, "then the main script after another pause")

-- 2. No extra script: the main one again.
local plain = { hp = 20, anim = anim({}) }
s = newBattle(plain)
s:startFrontAnim(plain)
run(s, 12)
eq(until_(s, plain, 1, 400) ~= nil, true, "an empty extra script repeats the main one")

-- 3. Holds: a move animation, a cleared box, a Substitute, a fainted mon.
s = newBattle(foe)
s:startFrontAnim(foe)
run(s, 12)
eq(until_(s, foe, 2, 400) ~= nil, true, "moving")
s.anim = {}
s:stepFrontAnim()
eq(shown(s, foe), 0, "a move animation: the base picture")
run(s, 400)
eq(shown(s, foe), 0, "and it stays still while it runs")
s.anim = nil
run(s, PicLoop.PAUSE - 10)
eq(shown(s, foe), 0, "the whole pause again once it ends")
eq(until_(s, foe, 1, 400) ~= nil, true, "then it moves again")
s.cleared = "enemy"
s:stepFrontAnim()
eq(shown(s, foe), 0, "a cleared pic box holds")
s.cleared = nil
foe.volatile = { substitute = 30 }
eq(until_(s, foe, 1, 400), nil, "behind a Substitute it never moves")
foe.volatile = nil
foe.hp = 0
eq(until_(s, foe, 1, 400), nil, "nor once it faints")
foe.hp = 20

-- 4. A new mon on the side drops the entry.
local other = { hp = 20, anim = anim() }
s.battle.enemy = other
s:stepFrontAnim()
eq(s.cartPicLoop.enemy, nil, "a new mon on the side drops the old entry")
eq(until_(s, foe, 1, 400), nil, "the old mon's frames are gone")

-- 5. PIC LOOP off.
s = newBattle(foe)
s:startFrontAnim(foe)
run(s, 12)
option = false
eq(until_(s, foe, 2, 400), nil, "off: no second pass")
eq(s.cartPicLoop, nil, "off: the entries are dropped")
s:startFrontAnim(foe)
eq(s.cartPicLoop, nil, "off: no entry is made")
option = true

-- 6. A pic the engine did not start (no row, or a replaced pic).
local still = { hp = 20 }
s = newBattle(still)
s:startFrontAnim(still)
eq(s.cartPicLoop and s.cartPicLoop.enemy, nil, "no engine pass: no loop")

-- 7. The second side starts half a pause later.
s = newBattle(foe)
PicLoop.begin(s, "enemy", foe, SHEET, 40, foe.anim, false)
local entry = PicLoop.begin(s, "player", s.battle.player, SHEET, 40, foe.anim, false)
eq(entry.rest, PicLoop.PAUSE + PicLoop.OFFSET, "the second side waits half a pause more")
local sidesBefore = PicLoop.state.sides
s:stepFrontAnim()
eq(s.cartPicLoop.player, nil, "a side that shows no front pic (2D: the player's) is dropped")
PicLoop.state.sides = sidesBefore

-- 8. 3D: the player's side shows a front pic.  Its send-out builds its own
-- pass (the engine's checks, the foe's pass left running) and loops.
PicLoop.state.sides = function() return { enemy = true, player = true } end
local mine = { hp = 30, anim = anim() }
s = newBattle(foe)
s.battle.player = mine
s:startFrontAnim(foe)
local foePass = s.frontAnim
s:finishSendOut({ side = "player", mon = mine })
eq(s.frontAnim, foePass, "the player's pass leaves the foe's engine pass alone")
eq(s.cartPicLoop.player ~= nil, true, "the player's side gets an entry")
run(s, 3)
eq(shown(s, mine), 1, "and plays its pass at once")
eq(until_(s, mine, 2, 600) ~= nil, true, "then loops")
-- The two sides never pause in step: after both passes end, their rests
-- differ by at least half an offset.
local apart = true
for _ = 1, 1500 do
  s:stepFrontAnim()
  local a, b = s.cartPicLoop.player, s.cartPicLoop.enemy
  if a and b and not a.runner and not b.runner and a.rest == PicLoop.PAUSE and b.rest == PicLoop.PAUSE then
    apart = false
  end
end
eq(apart, true, "the two sides never start a pause on the same frame")
PicLoop.state.sides = sidesBefore

-- 9. Outside battles (PR 4): the summary's engine view first, then the
-- loop in the same picAnim; the Pokédex's view waits, then loops.
local function engineView(data)
  local r = MonAnim.new(data, "menu")
  return { runner = r, sheet = SHEET, size = 40, trueColor = true, quads = {},
    step = function(v) v.runner:update() return v.runner:finished() end,
    currentFrame = function(v) return v.runner:currentFrame() end,
    frame = function(v)
      local f = v.runner:currentFrame()
      if f <= 0 then return nil end
      return SHEET, { y = f * 40 }, 40
    end }
end
local Summary = {}
function Summary:startPicAnim() self.picAnim = self.mon.anim and engineView(self.mon.anim) or nil end
function Summary:stepPicAnim()
  local a = self.picAnim
  if a and a:step() then self.picAnim = nil end
end
PicLoop.patchSummary(Summary)
local menu = setmetatable({ mon = { anim = anim() } }, { __index = Summary })
menu:startPicAnim()
local view = menu.picAnim
eq(view and view.engine ~= nil, true, "summary: the engine's menu pass inside the loop's view")
eq(view.trueColor, true, "summary: the engine view's trueColor carried")
local passes, last = 0, false
for _ = 1, 1200 do
  menu:stepPicAnim()
  local moving = menu.picAnim and menu.picAnim:frame() ~= nil
  if moving and not last then passes = passes + 1 end
  last = moving
end
eq(menu.picAnim, view, "summary: the view is never dropped while PIC LOOP is on")
eq(view.engine, nil, "summary: the engine's pass ended")
eq(passes >= 4, true, "summary: the menu pass, then the loop's (" .. passes .. " runs of frames)")
option = false
for _ = 1, 400 do menu:stepPicAnim() end
eq(menu.picAnim, nil, "summary: PIC LOOP off drops the view once its pass is over")
menu:startPicAnim()
eq(menu.picAnim ~= nil and menu.picAnim.engine == nil and menu.picAnim.runner ~= nil, true,
  "summary off: the engine's own view, as in Crystal")
option = true
local noRow = setmetatable({ mon = {} }, { __index = Summary })
noRow:startPicAnim()
eq(noRow.picAnim, nil, "summary: no anim row, no view")

local dex = PicLoop.View.new(nil, anim(), SHEET, 40, 30)
local first
for i = 1, 100 do
  dex:step()
  if dex:frame() and not first then first = i end
end
eq(first ~= nil and first > 30 and first <= 33, true,
  "dex: still for its first 30 frames, then the main script (" .. tostring(first) .. ")")
eq(dex:finished(), false, "dex: a view never finishes by itself")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
