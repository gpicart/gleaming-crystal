-- The screens that bring a save of Gleaming 1.0 over (docs/dev/
-- old-saves-plan.md, PR 2), opened by the main menu's "1.0 save" row or by
-- CONTINUE on a 1.0 save.
--
--   the list      one card a save: the name, where it is, the badges and the
--                 play time; skipped with only one save
--   the question  the save's file card (ui/FileCard.lua) and two rows,
--                 "Whole save" and "Only Pokemon"
--   the answer    the two rows give way to what happened: the slot the save
--                 is in, or why nothing was done.  A or B closes it
--
-- Up and down move, A picks, B goes back.  What a pick does is
-- OldSaves.lua's; this answers with onWhole(entry) and onPokemon(entry),
-- which may return an answer ({ title, detail, onClose }).
-- OldSavesView.list is pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.OldSavesView"):gsub("ui%.OldSavesView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")
local FileCard = require(ROOT .. "ui.FileCard")
local SaveUpgrade = require(ROOT .. "SaveUpgrade")

local OldSavesView = {}
OldSavesView.__index = OldSavesView
OldSavesView.isOpaque = true

OldSavesView.LABELS = {
  list = "1.0 saves", question = "Bring what?", back = "B Back", close = "A OK", whole = "Whole save",
  wholeDetail = "Story, team, bag and house", pokemon = "Only Pok\xc3\xa9mon",
  pokemonDetail = "A new game, %d wait in the PC", mod = "Mod alone, slot %s", cart = "Cartridge, slot %s",
  badges = "%d Badges", badge = "1 Badge",
}
-- What is told after a pick: a line and its detail.
OldSavesView.TOLD = {
  done = { "Your save is in slot %s", "The 1.0 one is as it was" },
  failed = { "It could not be saved", "Nothing was changed" },
  full = { "They do not all fit", "The PC has 20 boxes of 20" },
  none = { "No Pok\xc3\xa9mon in this save", "There is nothing to bring" },
}
-- Pixels.
OldSavesView.ROW = { x = 4, y = 25, w = 152, h = 26, step = 30, shown = 4 }
OldSavesView.OPTION = { x = 4, y = 98, w = 152, h = 21, step = 23 }

local TEXT = OldSavesView.LABELS

function OldSavesView.origin(entry)
  local number = tostring(entry.slot or ""):match("%d+") or "?"
  return (entry.cart and TEXT.cart or TEXT.mod):format(number)
end

-- The first row in view, so that `index` is on screen.
function OldSavesView.first(index, count)
  local shown = OldSavesView.ROW.shown
  return math.max(1, math.min(index - shown + 1, count - shown + 1))
end

local function right(out, text, edge, y, colour)
  out[#out + 1] = { small = text, x = edge - SmallFont.width(text), y = y, colour = colour }
end

local function row(out, y, item, lit)
  local C, R = MomentView.COL, OldSavesView.ROW
  local paper, view = lit and C.lit or C.paper, item.view
  MomentView.card(out, R.x, y, R.w, R.h, paper, lit and C.outline or C.rule)
  out[#out + 1] = { text = view.name, x = R.x + 6, y = y + 4, paper = paper, ink = C.ink }
  out[#out + 1] = { small = item.origin, x = R.x + 6, y = y + 15, colour = C.grey }
  local edge = R.x + R.w - 6
  right(out, view.badges == 1 and TEXT.badge or TEXT.badges:format(view.badges), edge, y + 5, C.ink)
  right(out, FileCard.time(view.hours, view.minutes), edge, y + 15, C.grey)
end

local function option(out, index, title, detail, lit)
  local C, O = MomentView.COL, OldSavesView.OPTION
  local y = O.y + (index - 1) * O.step
  out[#out + 1] = { rect = lit and C.outline or C.rule, x = O.x, y = y, w = O.w, h = O.h, r = 3 }
  out[#out + 1] = { rect = lit and C.lit or C.paper, x = O.x + 1, y = y + 1, w = O.w - 2, h = O.h - 2, r = 2 }
  out[#out + 1] = { small = title, x = O.x + 6, y = y + 3, colour = C.ink }
  out[#out + 1] = { small = MonCard.fit(detail, O.w - 12), x = O.x + 6, y = y + 12, colour = C.grey }
end

-- What happened, where the two rows were.
local function answerCard(out, answer)
  local C, O = MomentView.COL, OldSavesView.OPTION
  MomentView.card(out, O.x, O.y, O.w, O.step + O.h - 1, C.paper, C.bar)
  local width = O.w - 12
  out[#out + 1] = { small = MonCard.fit(answer.title, width), x = O.x + 6, y = O.y + 6, colour = C.ink }
  out[#out + 1] = { small = MonCard.fit(answer.detail, width), x = O.x + 6, y = O.y + 17, colour = C.grey }
  right(out, TEXT.close, O.x + O.w - 6, O.y + 31, C.outline)
end

-- The draw list.  state: { items = { { view (FileCard's), origin, count } },
-- index (the save), picking (the question is up), option (1 or 2), answer }.
function OldSavesView.list(state)
  local C, out = MomentView.COL, {}
  out[#out + 1] = { rect = C.panel, x = 0, y = 0, w = MomentView.W, h = MomentView.H }
  local asking = state.picking and not state.answer
  MomentView.bar(out, "title", asking and TEXT.question or TEXT.list, not state.answer and TEXT.back or nil)
  if state.picking then
    local item = state.items[state.index]
    FileCard.layout(item.view, {}, out)
    if state.answer then
      answerCard(out, state.answer)
      return out
    end
    option(out, 1, TEXT.whole, TEXT.wholeDetail, state.option == 1)
    option(out, 2, TEXT.pokemon, TEXT.pokemonDetail:format(item.count), state.option == 2)
    return out
  end
  local first = OldSavesView.first(state.index, #state.items)
  for i = first, math.min(#state.items, first + OldSavesView.ROW.shown - 1) do
    row(out, OldSavesView.ROW.y + (i - first) * OldSavesView.ROW.step, state.items[i], i == state.index)
  end
  return out
end

-- ------------------------------------------------------------ the screen

function OldSavesView.wantsFillScale() return true end
function OldSavesView.drawsWidescreen() return true end

local function itemOf(entry, data)
  local Save = require("src.core.gen2.Save")
  local save = entry.save
  local map = type(save.position) == "table" and save.position.map
  local place = FileCard.place(map, data.gen2Maps, data.gen2Landmarks)
  return { entry = entry, view = FileCard.view(save, Save.summary(save), place), origin = OldSavesView.origin(entry),
    count = #SaveUpgrade.pokemon(save) }
end

-- opts: entries (OldSaves.find's), entry (go straight to its question),
-- cache, party (ui/Party.lua's context), onWhole, onPokemon, delay.
function OldSavesView.new(game, opts)
  local self = setmetatable({}, OldSavesView)
  self.game, self.cache, self.party = game, opts.cache, opts.party
  self.onWhole, self.onPokemon = opts.onWhole, opts.onPokemon
  self.items, self.index, self.option = {}, 1, 1
  for i, entry in ipairs(opts.entry and { opts.entry } or opts.entries) do
    self.items[i] = itemOf(entry, game.data or {})
  end
  self.picking = #self.items == 1
  self.delay = opts.delay or 10
  self.screenId = "GleamingOldSaves"
  return self
end

function OldSavesView:close()
  local stack = self.game.stack
  if stack:top() == self then stack:pop() end
end

function OldSavesView:back()
  if self.picking and #self.items > 1 then
    self.picking = false
  else
    self:close()
  end
end

function OldSavesView:pick()
  if not self.picking then
    self.picking, self.option = true, 1
    return
  end
  local answer = self.option == 1 and self.onWhole or self.onPokemon
  self.answer = answer(self.items[self.index].entry)
end

function OldSavesView:closeAnswer()
  local onClose = self.answer.onClose
  self.answer = nil
  if onClose then onClose() end
end

function OldSavesView:move(step)
  if self.picking then
    self.option = 3 - self.option
  else
    self.index = (self.index - 1 + step) % #self.items + 1
  end
end

function OldSavesView:update(_dt)
  if self.delay > 0 then
    self.delay = self.delay - 1
    return
  end
  local input = self.game.input
  if self.answer then
    if input:wasPressed("a") or input:wasPressed("b") then self:closeAnswer() end
  elseif input:wasPressed("up") then
    self:move(-1)
  elseif input:wasPressed("down") then
    self:move(1)
  elseif input:wasPressed("a") then
    self:pick()
  elseif input:wasPressed("b") then
    self:back()
  end
end

-- Opens the screens over the main menu: every 1.0 save, or straight to
-- `entry`'s question.  env: OldSaves, cache, party.
function OldSavesView.open(menu, entry, env)
  local game, OldSaves, TOLD = menu.game, env.OldSaves, OldSavesView.TOLD
  local function told(key, slot, onClose)
    local lines = TOLD[key] or TOLD.failed
    return { title = lines[1]:format(slot), detail = lines[2], onClose = onClose }
  end
  local view = OldSavesView.new(game, { entry = entry, entries = not entry and OldSaves.find() or nil,
    cache = env.cache, party = env.party,
    onWhole = function(picked)
      local slot = OldSaves.whole(game, picked)
      if not slot then return told("failed") end
      -- Then the main menu again: its card is the save just brought.
      return told("done", slot:match("%d+"), function() game:showMainMenu() end)
    end,
    onPokemon = function(picked)
      local started, why = OldSaves.newGame(picked, menu.onNewGame)
      return not started and told(why) or nil
    end })
  game.stack:push(view)
  return view
end

function OldSavesView:drawPanel()
  local data = self.game.data or {}
  FileCard.draw(OldSavesView.list(self), { cache = self.cache, palettes = data.gen2Palettes, data = data,
    party = self.party, save = self.items[self.index].entry.save })
  love.graphics.setColor(1, 1, 1, 1)
end

function OldSavesView:draw() self:drawPanel() end

-- Outside the 160 px, the panel's colour, as on the main menu.
function OldSavesView:drawWidescreen(winW, winH)
  local c = MomentView.COL.panel
  require("src.ui.gen2.Chrome").withPanel(winW, winH, c[1] / 255, c[2] / 255, c[3] / 255,
    function() self:drawPanel() end)
end

return OldSavesView
