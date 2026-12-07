-- The save screen (docs/dev/moment-screens-plan.md, PR 1), without
-- LOVE: the engine's SaveMenu with the cart's patches, driven by a stub
-- input.  The real run is cart/tests/drivers/save.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SaveMenu = require("src.ui.gen2.SaveMenu")
local SaveView = require("cart.runtime.ui.SaveView")
local MomentView = require("cart.runtime.ui.MomentView")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

check(SaveView.apply({}, { root = "" }, nil), "the patches go on")

local input = { pressed = {} }
function input:wasPressed(k) return self.pressed[k] == true end
local function press(k) input.pressed = { [k] = true } end

local function screen(writer)
  local game = { input = input, save = { player = { name = "KRIS" } }, data = { text = {
    _SavingDontTurnOffThePowerText = "SAVING... DON'T TURN\nOFF THE POWER.",
    _SavedTheGameText = "{PLAYER} saved\nthe game.",
    _WouldYouLikeToSaveTheGameText = "Would you like to\nsave the game?",
  } } }
  local result = {}
  local menu = SaveMenu.new(game, {
    save = game.save, existed = true,
    writer = writer or function() result.wrote = (result.wrote or 0) + 1; return true end,
    onDone = function(saved) result.done = true; result.saved = saved end,
  })
  return menu, result
end

-- Runs updates with nothing pressed until `until_` (or a limit).
local function run(menu, until_, limit)
  input.pressed = {}
  for _ = 1, limit or 600 do
    if until_ and until_() then return true end
    menu:update(1 / 60)
  end
  return until_ and until_() or false
end
local function step(menu, k)
  press(k)
  menu:update(1 / 60)
  input.pressed = {}
end

-- One question: no overwrite step with a file on disk.
do
  local menu, result = screen()
  eq(menu.existed, false, "the screen is told no file exists")
  eq(menu:promptText(), "Save the game?", "the question")
  check(run(menu, function() return menu:yesNoVisible() end), "the buttons once the question is typed")
  step(menu, "right")
  eq(menu.choice, 2, "right lights Cancel")
  step(menu, "left")
  eq(menu.choice, 1, "left lights Save")
  step(menu, "down")
  eq(menu.choice, 2, "down still moves")
  step(menu, "up")
  step(menu, "a")
  eq(menu.phase, "saving", "A saves at once (no overwrite question)")
  check(not SaveView.saved(menu), "no pill while it writes")
  check(run(menu, function() return menu.phase == "done" end), "the write ends")
  eq(result.wrote, 1, "written once")
  check(SaveView.saved(menu), "the pill once written")
  check(run(menu, function() return result.done end), "the screen closes")
  eq(result.saved, true, "saved")
end

-- Cancel, by the button and by B.
do
  local menu, result = screen()
  run(menu, function() return menu:yesNoVisible() end)
  step(menu, "right")
  step(menu, "a")
  check(result.done and result.saved == false and not result.wrote, "Cancel leaves without writing")
  menu, result = screen()
  run(menu, function() return menu:yesNoVisible() end)
  step(menu, "b")
  check(result.done and result.saved == false and not result.wrote, "B leaves without writing")
end

-- A failed write: the engine's message, no pill.
do
  local menu, result = screen(function() return false end)
  run(menu, function() return menu:yesNoVisible() end)
  step(menu, "a")
  run(menu, function() return menu.phase == "done" end)
  check(not SaveView.saved(menu), "no pill after a failed write")
  eq(menu:promptText(), "Could not save.", "the engine's message")
  run(menu, function() return result.done end)
  eq(result.saved, false, "not saved")
end

-- The question card's layout.
do
  local function has(list, pred) for _, d in ipairs(list) do if pred(d) then return d end end end
  local asking = SaveView.questionLayout({ phase = "confirm", lines = { "Save the game?" }, choice = 1,
    buttons = true })
  check(has(asking, function(d) return d.text == "Save the game?" end), "the question in the game's font")
  local lit = has(asking, function(d) return d.rect == MomentView.COL.lit end)
  check(lit and lit.x < SaveView.CANCEL_X, "Save lit")
  local cancel = SaveView.questionLayout({ phase = "confirm", lines = { "x" }, choice = 2, buttons = true })
  lit = has(cancel, function(d) return d.rect == MomentView.COL.lit end)
  check(lit and lit.x > SaveView.CANCEL_X, "Cancel lit")
  local typing = SaveView.questionLayout({ phase = "confirm", lines = { "Sa" }, choice = 1, buttons = false })
  check(not has(typing, function(d) return d.small == SaveView.LABELS.save end), "no buttons while typing")
  local saving = SaveView.questionLayout({ phase = "saving", lines = { "SAVING... DON'T", "TURN OFF" } })
  check(has(saving, function(d) return d.text == "TURN OFF" and d.y == SaveView.LINE_Y + SaveView.LINE_STEP end),
    "the engine's two lines while it writes")
end

-- The START menu it was opened from does not draw under it (playtest: the
-- phone's clock and cursor showed between the cards).
do
  local PhoneMenu = require("cart.runtime.ui.PhoneMenu")
  local StartMenu = require("src.ui.gen2.StartMenu")
  local Chrome = require("src.ui.gen2.Chrome")
  local stack = { states = {} }
  local game = { stack = stack }
  local phone = setmetatable({ game = game }, PhoneMenu)
  local list = setmetatable({ game = game }, StartMenu)
  local save = setmetatable({ game = game }, SaveMenu)
  stack.states = { phone, save }
  check(PhoneMenu.coveredBySave(phone), "the phone under the save screen is covered")
  stack.states = { phone }
  check(not PhoneMenu.coveredBySave(phone), "the phone on its own draws")
  stack.states = { list, save }
  check(PhoneMenu.coveredBySave(list), "the list under the save screen is covered")
  stack.states = { list, setmetatable({}, StartMenu), save }
  check(not PhoneMenu.coveredBySave(list), "only the screen right under it")
  check(not PhoneMenu.coveredBySave({}), "no game, no stack: drawn")
  -- Draws nothing: Chrome is never reached.
  local dockPush = Chrome.dockPush
  local touched = false
  Chrome.dockPush = function(...) touched = true; return dockPush(...) end
  stack.states = { phone, save }
  phone:draw()
  stack.states = { list, save }
  list:draw()
  Chrome.dockPush = dockPush
  check(not touched, "neither the phone nor the list draws under it")
end

print(("polished cart save view: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
