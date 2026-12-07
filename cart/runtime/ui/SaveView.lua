-- The save screen (docs/dev/moment-screens-plan.md, PR 1).
--
-- The engine's SaveMenu keeps its phases, its timings, the write and the
-- sounds.  The cart:
--
--   * tells it no file exists (decision 3), so "There is already a save
--     file. Is it OK to overwrite?" never runs: one question, not two;
--   * asks "Save the game?" in place of the ROM's two lines, with the
--     screen's own two buttons, "A Save" and "B Cancel" (decision 4): up,
--     down, left and right move between them, A takes the lit one, B is
--     Cancel, as the engine's yes/no;
--   * draws it: the "Save" bar and the file card (ui/FileCard.lua) over the
--     map, the question card under them; while it writes, the engine's two
--     lines in that card, and when it is done the card's green "Saved" pill;
--   * hides the START menu it was opened from (phone or list): no clock or
--     cursor peeks out between its cards.
--
-- A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.SaveView"):gsub("ui%.SaveView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MomentView = require(ROOT .. "ui.MomentView")
local FileCard = require(ROOT .. "ui.FileCard")

local SaveView = {}

SaveView.LABELS = { question = "Save the game?", save = "A Save", cancel = "B Cancel" }
SaveView.CARD_Y, SaveView.CARD_H = 98, 43
SaveView.QUESTION_Y = 104
SaveView.LINE_Y, SaveView.LINE_STEP = 112, 16
SaveView.BUTTON_Y, SaveView.BUTTON_H = 119, 16
SaveView.SAVE_X, SaveView.SAVE_W = 8, 71
SaveView.CANCEL_X, SaveView.CANCEL_W = 82, 69

-- The question card's draw list: `state` is { phase, lines, choice,
-- buttons (the yes/no is up) }.
function SaveView.questionLayout(state, out)
  out = out or {}
  local C = MomentView.COL
  MomentView.card(out, 2, SaveView.CARD_Y, 155, SaveView.CARD_H)
  local lines = state.lines or {}
  if state.phase == "confirm" or state.phase == "overwrite" then
    out[#out + 1] = { text = lines[1] or "", x = 8, y = SaveView.QUESTION_Y, paper = C.paper, ink = C.ink }
    if state.buttons then
      MomentView.button(out, SaveView.SAVE_X, SaveView.BUTTON_Y, SaveView.SAVE_W, SaveView.BUTTON_H,
        SaveView.LABELS.save, state.choice ~= 2)
      MomentView.button(out, SaveView.CANCEL_X, SaveView.BUTTON_Y, SaveView.CANCEL_W, SaveView.BUTTON_H,
        SaveView.LABELS.cancel, state.choice == 2)
    end
  else
    for i = 1, 2 do
      out[#out + 1] = { text = lines[i] or "", x = 8, y = SaveView.LINE_Y + (i - 1) * SaveView.LINE_STEP,
        paper = C.paper, ink = C.ink }
    end
  end
  return out
end

-- The "Saved" pill: only once the write has succeeded.
function SaveView.saved(menu)
  return menu.phase == "done" and menu.saved == true
end

-- The file card's view, read once from the save the screen writes.
function SaveView.fileView(menu, Save, data)
  if menu.cartFileView == nil then
    local save = menu.save
    local map = type(save) == "table" and type(save.position) == "table" and save.position.map
    local place = FileCard.place(map, data and data.gen2Maps, data and data.gen2Landmarks)
    menu.cartFileView = FileCard.view(save, Save.summary(save), place) or false
  end
  return menu.cartFileView or nil
end

function SaveView.apply(_mod, cache, Log)
  local okS, SaveMenu = Patch.require("src.ui.gen2.SaveMenu")
  if not (okS and type(SaveMenu) == "table") then
    if Log then Log.say("save screen: no SaveMenu in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local Typer = require("src.ui.gen2.Typer")
  local Save = require("src.core.gen2.Save")
  local Strings = require("src.core.Strings")
  local MonCard = require(ROOT .. "ui.MonCard")
  local PhoneMenu = require(ROOT .. "ui.PhoneMenu")
  local Party = require(ROOT .. "ui.Party")
  local party

  local new = Patch.original(SaveMenu, "new")
  Patch.wrap(SaveMenu, "new", function(game, opts, ...)
    local copy = {}
    for k, v in pairs(opts or {}) do copy[k] = v end
    copy.existed = false
    return new(game, copy, ...)
  end)

  -- The phone checks this in its own draw; the engine's list, here.
  local _, StartMenu = Patch.require("src.ui.gen2.StartMenu")
  local draw = Patch.original(StartMenu, "draw")
  Patch.wrap(StartMenu, "draw", function(self, ...)
    if PhoneMenu.coveredBySave(self) then return end
    return draw(self, ...)
  end)

  local promptText = Patch.original(SaveMenu, "promptText")
  Patch.wrap(SaveMenu, "promptText", function(self, ...)
    if self.phase == "confirm" then return Strings(SaveView.LABELS.question) end
    return promptText(self, ...)
  end)

  local update = Patch.original(SaveMenu, "update")
  Patch.wrap(SaveMenu, "update", function(self, dt, ...)
    local input = self.game and self.game.input
    if input and self:yesNoVisible() and (input:wasPressed("left") or input:wasPressed("right")) then
      self.choice = self.choice == 1 and 2 or 1
      return
    end
    return update(self, dt, ...)
  end)

  Patch.replace(SaveMenu, "drawPanel", function(self)
    local data = self.game and self.game.data or {}
    party = party or Party.context(cache)
    local env = { cache = cache, palettes = data.gen2Palettes, data = data, party = party, save = self.save }
    local docked = Chrome.dockPush("topright")
    local top = {}
    MomentView.bar(top, "save")
    local view = SaveView.fileView(self, Save, data)
    if view then FileCard.layout(view, { saved = SaveView.saved(self) }, top) end
    FileCard.draw(top, env)
    Chrome.dockPop(docked)

    docked = Chrome.dockPush("bottom")
    local lines = self:prompt()
    if self.typedPhase == self.phase then lines = Typer.text(self, lines) end
    MonCard.draw(SaveView.questionLayout({
      phase = self.phase, lines = lines, choice = self.choice, buttons = self:yesNoVisible(),
    }))
    Chrome.dockPop(docked)
    love.graphics.setColor(1, 1, 1, 1)
  end)

  if Log then Log.say("save screen: the file card, one question with two buttons") end
  return true
end

return SaveView
