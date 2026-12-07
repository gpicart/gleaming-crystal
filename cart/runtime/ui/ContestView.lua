-- The Bug-Catching Contest's comparison, drawn on two cards (docs/dev/
-- services-plan.md, PR 2).
--
-- The engine's ContestMenu keeps the model: the two Pokémon, the choice
-- (1 = the ROM's YES, which switches) and B as "keep".  This module draws:
--
--   the bar       a green tile with the net and "Bug Contest", the Park
--                 Balls left at the right
--   the cards     two of 76x91 at x 3 and x 81, y 23: a header strip (navy
--                 "In stock", orange "Just caught"), the 56x56 front
--                 picture, name and gender, the level, "Max HP".  The facts
--                 are the ROM's, nothing more (decision 8)
--   the question  the ROM's line in the game's font and two buttons, Switch
--                 and Keep (decision 9); left and right move between them
--                 as up and down do
--
-- The pure parts (the cards, the buttons) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.ContestView"):gsub("ui%.ContestView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local ContestView = {}

ContestView.TITLE = "Bug Contest"
ContestView.BALLS = "Park Balls "
ContestView.STOCK, ContestView.CAUGHT = "In stock", "Just caught"
ContestView.MAX_HP = "Max HP"
ContestView.BUTTONS = { "Switch", "Keep" }
ContestView.CARD_W, ContestView.CARD_H = 76, 91
ContestView.CARDS_X, ContestView.CARD_Y = { 3, 81 }, 23
ContestView.STRIP_Y = 117
ContestView.COLOURS = { orange = { 240, 128, 32 }, shadow = { 150, 156, 176 }, well = { 236, 240, 246 },
  selInk = { 200, 160, 64 } }

-- A Pokémon's name as the card prints it: the nickname, else the species'.
function ContestView.monName(data, mon)
  if not mon then return "?" end
  if mon.nickname and mon.nickname ~= "" then return mon.nickname end
  local def = data and data.pokemon and data.pokemon[mon.species]
  return (def and def.name) or mon.name or tostring(mon.species or "?")
end

local function maxHp(mon)
  if not mon then return 0 end
  return mon.maxHp or (mon.stats and mon.stats.hp) or 0
end

-- The two cards: { header, colour (key), mon, name, gender, level, maxHp }.
function ContestView.cards(menu, data)
  local out = {}
  for i, pair in ipairs({ { ContestView.STOCK, "bar", menu.stock }, { ContestView.CAUGHT, "orange", menu.caught } }) do
    local mon = pair[3]
    out[i] = { header = pair[1], colour = pair[2], mon = mon, name = ContestView.monName(data, mon),
      gender = mon and mon.gender, level = mon and mon.level or 1, maxHp = maxHp(mon) }
  end
  return out
end

-- The buttons: { label, picked }; the engine's choice 1 is Switch.
function ContestView.buttons(menu)
  return { { label = ContestView.BUTTONS[1], picked = menu.choice == 1 },
    { label = ContestView.BUTTONS[2], picked = menu.choice ~= 1 } }
end

-- The Park Balls left, or nil outside a contest.
function ContestView.balls(save)
  local state = type(save) == "table" and save.bugContest
  return state and state.balls or nil
end

-- ------------------------------------------------------------ drawing

local COL = BagView.COLOURS
local CC = ContestView.COLOURS
local function P() return BagView.paint end

function ContestView.drawCard(card, x, y, ctx)
  local p = P()
  local w, h = ContestView.CARD_W, ContestView.CARD_H
  local head = card.colour == "orange" and CC.orange or COL.bar
  p.fill(CC.shadow, x + 1, y + 2, w, h, 4)
  p.fill(COL.bar, x, y, w, h, 4)
  p.fill(COL.paper, x + 1, y + 1, w - 2, h - 2, 3)
  p.fill(head, x, y, w, 12, 4)
  p.fill(head, x, y + 7, w, 5)
  SmallFont.print(card.header, x + math.floor((w - SmallFont.width(card.header)) / 2), y + 3, COL.white)
  if ctx and ctx.pic and card.mon then ctx.pic(card.mon, x + 10, y + 13) end
  local name = MonCard.fit(card.name, 44)
  SmallFont.print(name, x + 5, y + 71, COL.ink)
  local mark, colour = MonCard.gender(card.gender)
  if mark then SmallFont.print(mark, x + 6 + SmallFont.width(name), y + 71, colour) end
  local lv = ("Lv%d"):format(card.level)
  SmallFont.print(lv, x + w - 5 - SmallFont.width(lv), y + 71, COL.ink)
  SmallFont.print(ContestView.MAX_HP, x + 5, y + 81, COL.grey)
  local hp = tostring(card.maxHp)
  SmallFont.print(hp, x + w - 5 - SmallFont.width(hp), y + 81, COL.ink)
end

function ContestView.draw(menu, ctx)
  local p = P()
  local data = menu.game and menu.game.data
  p.fill(COL.well, 0, 0, BagView.W, BagView.H)
  p.fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  p.fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  local tw = BagView.NAME_DX + SmallFont.width(ContestView.TITLE) + 5
  BagView.drawTile("NET", BagView.BAR_X, BagView.TILE_Y, tw, true, nil, ContestView.TITLE)
  local balls = ContestView.balls(menu.save)
  if balls then
    local s = ContestView.BALLS .. balls
    SmallFont.print(s, BagView.RIGHT - SmallFont.width(s), 6, COL.dimGlyph)
  end
  for i, card in ipairs(ContestView.cards(menu, data)) do
    ContestView.drawCard(card, ContestView.CARDS_X[i], ContestView.CARD_Y, ctx)
  end
  local y = ContestView.STRIP_Y
  p.fill(COL.paper, 0, y, BagView.W, BagView.H - y)
  p.fill(COL.grey, 0, y, BagView.W, 1)
  local question = menu.TEXT and menu.TEXT.askSwitch or ""
  question = question:gsub("\n", " ")
  p.text(question, 6, y + 4, COL.paper, COL.ink)
  for i, b in ipairs(ContestView.buttons(menu)) do
    local bx = 6 + (i - 1) * 76
    p.fill(b.picked and CC.selInk or COL.rule, bx, y + 14, 71, 11, 3)
    p.fill(b.picked and COL.picked or CC.well, bx + 1, y + 15, 69, 9, 2)
    SmallFont.print(b.label, bx + 35 - math.floor(SmallFont.width(b.label) / 2), y + 16, COL.ink)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patch

function ContestView.apply(Patch, Log, mod, cache)
  local ok, ContestMenu = Patch.require("src.ui.gen2.ContestMenu")
  if not (ok and type(ContestMenu) == "table" and ContestMenu.drawPanel) then
    if Log then Log.say("contest: no ContestMenu in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local MonPic = require(ROOT .. "ui.MonPic")
  local pics
  local ctx = { pic = function(mon, x, y)
    pics = pics or MonPic.new(mod and mod.game, cache)
    pics:pic(mon, x, y, COL.paper)
  end }
  -- Two buttons side by side: left and right move too.
  local update = Patch.original(ContestMenu, "update")
  Patch.wrap(ContestMenu, "update", function(self, dt)
    local input = self.game and self.game.input
    if input and (input:wasPressed("left") or input:wasPressed("right")) then
      self.choice = self.choice == 1 and 2 or 1
      return
    end
    return update(self, dt)
  end)
  Patch.replace(ContestMenu, "drawPanel", function(self) ContestView.draw(self, ctx) end)
  Patch.replace(ContestMenu, "drawWidescreen", function(self, winW, winH)
    Chrome.withPanel(winW, winH, COL.well[1] / 255, COL.well[2] / 255, COL.well[3] / 255,
      function() ContestView.draw(self, ctx) end)
  end)
  if Log then Log.say("contest: the comparison on two cards, Switch and Keep") end
  return true
end

return ContestView
