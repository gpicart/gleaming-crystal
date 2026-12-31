-- The main menu (docs/dev/moment-screens-plan.md, PR 1).
--
-- The engine's MainMenu keeps its list (Continue, New Game, Options, Exit,
-- and any row another mod adds through ui.title_menu.items), its order and
-- its cursor.  The cart:
--
--   * draws it: the "Gleaming Crystal" bar with the game's weekday and time
--     (the engine's clock box), the file card (ui/FileCard.lua) as the
--     Continue row, lit with "A Play" when picked, the other rows as buttons
--     in rows of three; a grey line under them when a newer autosave exists;
--   * continues on one press (decision 5): Continue loads the game, without
--     the engine's second panel, and asks about a newer autosave on that same
--     press (Autosave.continueOffer).  A save from Gleaming 1.x is not
--     loaded: the question of how to bring it opens (ui/OldSavesView.lua),
--     as from the "1.x save" row (OldSaves.lua);
--   * moves the cursor with left and right too, on a row of buttons (the
--     same steps as up and down: the engine's list is not changed).
--
-- With no save the card is not drawn and New Game is the lit button.  The
-- cart's version ("v2.0.0", the manifest's) sits small and grey in the
-- bottom right corner, as Polished prints its own on its title screen
-- (gpicart: on screen once the game is public).
--
-- A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.TitleView"):gsub("ui%.TitleView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MomentView = require(ROOT .. "ui.MomentView")
local FileCard = require(ROOT .. "ui.FileCard")
local SmallFont = require(ROOT .. "ui.SmallFont")

local TitleView = {}

TitleView.LABELS = { autosave = "A newer autosave is available" }
TitleView.DAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
TitleView.COLS = 3
TitleView.BUTTON_X, TitleView.BUTTON_W, TitleView.BUTTON_STEP, TitleView.BUTTON_H = 4, 50, 51, 17
-- The first row of buttons: under the card, or at the top without one.
TitleView.BUTTON_Y, TitleView.BUTTON_Y_ALONE, TitleView.ROW_STEP = 100, 28, 20
TitleView.NOTE_Y = 127
TitleView.VERSION_Y = MomentView.H - SmallFont.HEIGHT - 2

-- "v1.0.0", or nil without a version.
function TitleView.versionText(version)
  if type(version) ~= "string" or version == "" then return nil end
  return "v" .. version
end

-- "Tue 16:07": the game's clock is 24-hour.
function TitleView.clockText(weekday, hour, minute)
  local day = TitleView.DAYS[((weekday or 1) - 1) % 7 + 1]
  hour, minute = math.floor(hour or 0) % 24, math.floor(minute or 0) % 60
  return ("%s %d:%02d"):format(day, hour, minute)
end

-- Where each row sits: the Continue row is the card (`card = true`), the
-- others are buttons in rows of three in the list's order.  Returns a list
-- by item index: { card } or { x, y, w, h, row, col }.
function TitleView.places(items, hasCard)
  local out, n = {}, 0
  local top = hasCard and TitleView.BUTTON_Y or TitleView.BUTTON_Y_ALONE
  for i, item in ipairs(items or {}) do
    if hasCard and item.value == "continue" then
      out[i] = { card = true }
    else
      local row, col = math.floor(n / TitleView.COLS), n % TitleView.COLS
      out[i] = { x = TitleView.BUTTON_X + col * TitleView.BUTTON_STEP, y = top + row * TitleView.ROW_STEP,
        w = TitleView.BUTTON_W, h = TitleView.BUTTON_H, row = row, col = col }
      n = n + 1
    end
  end
  return out
end

-- The autosave's line: 10 px under the last row of buttons, or nil when
-- it would not fit (a mod's rows on a second row).
function TitleView.noteY(places)
  local bottom = 0
  for _, p in pairs(places) do
    if not p.card then bottom = math.max(bottom, p.y + p.h) end
  end
  local y = math.max(bottom + 10, TitleView.NOTE_Y)
  if y + 8 > MomentView.H then return nil end
  return y
end

-- The screen's draw list.  view: { items, index, file (FileCard's view or
-- nil), clock (text or nil), newer (a newer autosave), version (the
-- manifest's, or nil) }.
function TitleView.layout(view)
  local out = {}
  local C = MomentView.COL
  out[#out + 1] = { rect = C.panel, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  MomentView.bar(out, "title", nil, view.clock)
  local hasCard = view.file ~= nil
  local places = TitleView.places(view.items, hasCard)
  for i, item in ipairs(view.items or {}) do
    local p = places[i]
    if p.card then
      FileCard.layout(view.file, { lit = i == view.index }, out)
    else
      MomentView.button(out, p.x, p.y, p.w, p.h, item.label or "", i == view.index)
    end
  end
  local y = TitleView.noteY(places)
  if hasCard and view.newer and y then
    out[#out + 1] = { small = TitleView.LABELS.autosave, x = 6, y = y, colour = C.grey }
  end
  local version = TitleView.versionText(view.version)
  local bottom = 0
  for _, p in pairs(places) do
    if not p.card then bottom = math.max(bottom, p.y + p.h) end
  end
  -- Not over a second row of buttons (a mod's rows under the card).
  if version and bottom < TitleView.VERSION_Y then
    out[#out + 1] = { small = version, x = MomentView.NOTE_RIGHT - SmallFont.width(version),
      y = TitleView.VERSION_Y, colour = C.grey }
  end
  return out
end

-- Left and right on a button: the step up or down would take (no move on
-- the card, which is a row of its own).
function TitleView.sideStep(items, index, hasCard, dir)
  local item = items and items[index]
  if not item or (hasCard and item.value == "continue") then return nil end
  return dir == "left" and -1 or 1
end

-- Whether the menu shows the card: a save and a Continue row.
function TitleView.hasCard(menu)
  if not menu.hasSave then return false end
  for _, item in ipairs(menu.list and menu.list.items or {}) do
    if item.value == "continue" then return true end
  end
  return false
end

-- The file card's view, read once from the save the menu loaded.
function TitleView.fileView(menu, Save)
  if menu.cartFileView == nil then
    local data = menu.game and menu.game.data or {}
    local save = menu.save
    local map = type(save) == "table" and type(save.position) == "table" and save.position.map
    local place = FileCard.place(map, data.gen2Maps, data.gen2Landmarks)
    menu.cartFileView = FileCard.view(save, Save.summary(save), place) or false
  end
  return menu.cartFileView or nil
end

-- The "1.x save" row, and CONTINUE on a 1.x save: `open(menu, entry)` shows
-- the screens that bring one over, and true (nothing is loaded).
function TitleView.openOld(menu, value, deps, open, eachMon)
  local OldSaves = deps.OldSaves
  if not OldSaves then return false end
  if value == OldSaves.ROW.value then
    open(menu, nil)
    return true
  end
  if value ~= "continue" or not deps.SaveGuard.oldLine(menu.save, eachMon) then return false end
  open(menu, OldSaves.active(OldSaves.find()) or { slot = "", save = menu.save })
  return true
end

-- deps: Autosave (its continueOffer and newerFor), Ask, SaveGuard, OldSaves,
-- OldSavesView.
function TitleView.apply(mod, cache, Log, deps)
  deps = deps or {}
  local okM, MainMenu = Patch.require("src.ui.gen2.MainMenu")
  if not (okM and type(MainMenu) == "table") then
    if Log then Log.say("main menu: no MainMenu in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local Save = require("src.core.gen2.Save")
  local Party = require(ROOT .. "ui.Party")
  local Mon = require("src.battle.gen2.Mon")
  local Autosave = deps.Autosave
  local party

  local function openOld(menu, entry)
    party = party or Party.context(cache)
    deps.OldSavesView.open(menu, entry, { OldSaves = deps.OldSaves, cache = cache, party = party })
  end

  local choose = Patch.original(MainMenu, "choose")
  Patch.wrap(MainMenu, "choose", function(self, value, ...)
    if TitleView.openOld(self, value, deps, openOld, Mon.eachSaveMon) then return end
    if value ~= "continue" then return choose(self, value, ...) end
    if Autosave and Autosave.continueOffer(self, deps.Ask) then return end
    if self.onContinue then self.onContinue(self.save) end
  end)

  local update = Patch.original(MainMenu, "update")
  Patch.wrap(MainMenu, "update", function(self, dt, ...)
    local input = self.game and self.game.input
    if input and self.phase == "menu" and self.list then
      for _, dir in ipairs({ "left", "right" }) do
        if input:wasPressed(dir) then
          local step = TitleView.sideStep(self.list.items, self.list.index, TitleView.hasCard(self), dir)
          if step then self.list:move(step) end
          return
        end
      end
    end
    return update(self, dt, ...)
  end)

  Patch.replace(MainMenu, "drawPanel", function(self)
    local data = self.game and self.game.data or {}
    party = party or Party.context(cache)
    Chrome.clear()
    local hasCard = TitleView.hasCard(self)
    local file = hasCard and TitleView.fileView(self, Save) or nil
    local clock
    if self.hasSave then
      local hour, minute, weekday = self:clockParts()
      clock = TitleView.clockText(weekday, hour, minute)
    end
    if self.cartNewer == nil then
      self.cartNewer = (file and Autosave and Autosave.newerFor(self.save)) and true or false
    end
    local list = TitleView.layout({
      items = self.list and self.list.items or {}, index = self.list and self.list.index or 1,
      file = file, clock = clock, newer = self.cartNewer, version = mod and mod.version,
    })
    FileCard.draw(list, { cache = cache, palettes = data.gen2Palettes, data = data, party = party, save = self.save })
    love.graphics.setColor(1, 1, 1, 1)
  end)

  -- Outside the 160 px, the panel's colour continues (decision 17).
  Patch.replace(MainMenu, "drawWidescreen", function(self, winW, winH)
    local c = MomentView.COL.panel
    Chrome.withPanel(winW, winH, c[1] / 255, c[2] / 255, c[3] / 255, function() self:drawPanel() end)
  end)

  if Log then Log.say("main menu: the file card, one press to continue, the buttons") end
  return true
end

return TitleView
