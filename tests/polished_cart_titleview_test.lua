-- The main menu (docs/dev/moment-screens-plan.md, PR 1), without LOVE:
-- the engine's MainMenu with the cart's patches, a stub input, a stub
-- autosave.  The real run is cart/tests/drivers/save.lua (and autosave.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MainMenu = require("src.ui.gen2.MainMenu")
local TitleView = require("cart.runtime.ui.TitleView")
local MomentView = require("cart.runtime.ui.MomentView")
local FileCard = require("cart.runtime.ui.FileCard")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A stub autosave: offers when `newer` is set.
local asked = {}
local Autosave = { newer = nil }
function Autosave.newerFor() return Autosave.newer end
function Autosave.continueOffer(menu)
  if not Autosave.newer then return false end
  asked[#asked + 1] = menu
  return true
end
check(TitleView.apply({}, { root = "" }, nil, { Autosave = Autosave }), "the patches go on")

local input = { pressed = {} }
function input:wasPressed(k) return self.pressed[k] == true end
local function step(menu, k)
  input.pressed = { [k] = true }
  menu:update(1 / 60)
  input.pressed = {}
end

local SAVE = { player = { name = "KRIS" }, playTime = { hours = 1, minutes = 2 } }
local function menu(hasSave)
  local result = {}
  local m = MainMenu.new({ input = input, data = { text = {
    ["MainMenu.Strings#1"] = "CONTINUE", ["MainMenu.Strings#2"] = "NEW GAME", ["MainMenu.Strings#3"] = "OPTION",
  } } }, {
    hasSave = hasSave, save = hasSave and SAVE or nil,
    onContinue = function(save) result.continued = save end,
    onNewGame = function() result.new = true end,
    onOption = function() result.option = true end,
    onExit = function() result.exit = true end,
  })
  return m, result
end

-- One press continues.
do
  local m, result = menu(true)
  eq(m.list.index, 1, "Continue first")
  check(TitleView.hasCard(m), "the card with a save")
  step(m, "a")
  eq(result.continued, SAVE, "A on Continue loads the game")
  eq(m.phase, "menu", "no second panel")
end

-- The autosave's question on that same press.
do
  Autosave.newer = { stamp = {} }
  local m, result = menu(true)
  step(m, "a")
  eq(#asked, 1, "the question is asked")
  eq(result.continued, nil, "the question continues the game, not the menu")
  Autosave.newer = nil
end

-- Left and right on the buttons; not on the card.
do
  local m = menu(true)
  step(m, "right")
  eq(m.list.index, 1, "right on the card does nothing")
  step(m, "down")
  eq(m.list.index, 2, "down to New Game")
  step(m, "right")
  eq(m.list.index, 3, "right to Options")
  step(m, "right")
  eq(m.list.index, 4, "right to Exit")
  step(m, "left")
  eq(m.list.index, 3, "left back to Options")
  step(m, "up")
  step(m, "up")
  eq(m.list.index, 1, "up walks back to the card")
end

-- No save: no card, New Game lit; left from it wraps as up does.
do
  local m, result = menu(false)
  check(not TitleView.hasCard(m), "no card without a save")
  eq(m.list.items[m.list.index].value, "new", "New Game lit")
  step(m, "a")
  check(result.new, "A starts a new game")
end

-- The layout.
local items = { { label = "Continue", value = "continue" }, { label = "New Game", value = "new" },
  { label = "Options", value = "option" }, { label = "Exit Game", value = "exit" },
  { label = "Mod row", value = "mod" } }
local places = TitleView.places(items, true)
check(places[1].card, "Continue is the card")
eq(places[2].y, TitleView.BUTTON_Y, "the buttons under the card")
eq(places[4].x, TitleView.BUTTON_X + 2 * TitleView.BUTTON_STEP, "three in a row")
eq(places[5].row, 1, "a hooked fourth button on a second row")
eq(TitleView.noteY(places), nil, "a second row: no room for the autosave's line")
eq(TitleView.noteY(TitleView.places({ items[1], items[2], items[3], items[4] }, true)), TitleView.NOTE_Y,
  "one row: the line at 127")
local alone = TitleView.places({ items[2], items[3], items[4] }, false)
eq(alone[1].y, TitleView.BUTTON_Y_ALONE, "no card: the buttons at the top")
for _, p in pairs(places) do
  if not p.card then check(p.x >= 0 and p.x + p.w <= 160, "a button inside the screen") end
end

local file = FileCard.view(SAVE, { name = "KRIS", badges = 1, caught = 2, hours = 1, minutes = 2 })
local function has(list, pred) for _, d in ipairs(list) do if pred(d) then return d end end end
local items4 = { items[1], items[2], items[3], items[4] }
local lit = TitleView.layout({ items = items4, index = 1, file = file, clock = "Tue 16:07", newer = true })
check(has(lit, function(d) return d.small == FileCard.LABELS.play end), "the card lit with A Play")
check(has(lit, function(d) return d.small == TitleView.LABELS.autosave end), "the autosave's line")
check(has(lit, function(d) return d.small == "Tue 16:07" end), "the clock on the bar")
local onNew = TitleView.layout({ items = items, index = 2, file = file })
check(not has(onNew, function(d) return d.small == FileCard.LABELS.play end), "New Game picked: the card is not lit")
check(has(onNew, function(d) return d.rect == MomentView.COL.lit end), "New Game lit")
check(not has(onNew, function(d) return d.small == TitleView.LABELS.autosave end), "no newer autosave, no line")

eq(TitleView.clockText(3, 16, 7), "Tue 16:07", "the clock, 24-hour")
eq(TitleView.clockText(1, 0, 5), "Sun 0:05", "midnight")
eq(TitleView.clockText(7, 9, 30), "Sat 9:30", "morning")

-- The version: small and grey in the bottom right corner (gpicart: on
-- screen once the game is public), as Polished prints its own.
eq(TitleView.versionText("1.0.0"), "v1.0.0", "the version's text")
eq(TitleView.versionText(nil), nil, "no version, no text")
do
  local function versionLine(list)
    for _, d in ipairs(list) do if d.small == "v1.0.0" then return d end end
  end
  local shown = versionLine(TitleView.layout({ items = items4, index = 1, file = file, version = "1.0.0",
    newer = true }))
  check(shown ~= nil, "the version on the main menu")
  check(shown and shown.y + 7 <= MomentView.H and shown.x > 80, "in the bottom right corner")
  check(shown and shown.y >= TitleView.NOTE_Y + 7, "under the autosave's line")
  check(versionLine(TitleView.layout({ items = items, index = 2, version = "1.0.0" })) ~= nil, "without a save too")
  check(versionLine(TitleView.layout({ items = items4, index = 1, file = file })) == nil,
    "no version given, none drawn")
  check(versionLine(TitleView.layout({ items = items, index = 1, file = file, version = "1.0.0" })) == nil,
    "not over a mod's second row of buttons")
  local f = assert(io.open("cart/manifest.json"))
  local manifest = f:read("*a")
  f:close()
  check(TitleView.versionText(manifest:match('"version": "([^"]+)"')) ~= nil, "the manifest has a version to show")
end

-- CONTINUE on a save of Gleaming 1.x: a notice, and nothing is loaded.
do
  local SaveGuard = require("cart.runtime.SaveGuard")
  local Ask = require("cart.runtime.ui.Ask")
  local stack = { list = {} }
  function stack:push(s) self.list[#self.list + 1] = s end
  function stack:pop() self.list[#self.list] = nil end
  function stack:top() return self.list[#self.list] end
  local onOld = { game = { stack = stack, input = input }, save = { gleamingCart = { v = 1 }, party = {} } }
  local function noMon() end
  check(TitleView.refuseOld(onOld, SaveGuard, Ask, noMon), "a 1.x save is refused")
  local notice = stack:top()
  check(notice and notice.notice and notice.text == SaveGuard.OLD_LINE_TEXT, "with the notice")
  notice.delay = 0
  input.pressed = { b = true }
  notice:update()
  input.pressed = {}
  eq(#stack.list, 0, "which A or B closes, back on the menu")
  eq(onOld.save.gleamingCart.v, 1, "the save is left as it was")
  onOld.save = { gleamingCart = { v = SaveGuard.LINE }, party = {} }
  check(not TitleView.refuseOld(onOld, SaveGuard, Ask, noMon), "2.0's own save goes on")
end

print(("polished cart title view: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
