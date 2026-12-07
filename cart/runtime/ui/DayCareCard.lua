-- The Day-Care's card (docs/dev/services-plan.md, PR 2, decision 11).
--
-- New information, not a new flow: while the man or the lady talks (the
-- engine's DayCareMenu, for Route 34 and the house's Day-Care alike), a card
-- at the top shows both Pokémon in their care: the mini, the name and
-- gender, the level and the levels gained, who holds it and the fee to take
-- it back, and how the two get along when there are two.  Outside, at the
-- egg handover, and with nobody in, there is no card.  The party menu
-- covers it when it is up (it is opaque).
--
-- The pure part (the model) works without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.DayCareCard"):gsub("ui%.DayCareCard$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local DayCareCard = {}

DayCareCard.TITLE = "Day-Care"
DayCareCard.WHO = { man = "Man", lady = "Lady" }
DayCareCard.EMPTY = "Empty"
-- Polished's four answers (DayCare.lua: 0 none .. 3 highly), in three words
-- at most.
DayCareCard.BONDS = { [0] = "Won't breed", "Not friendly", "They get along", "Very friendly" }
DayCareCard.BOX = { x = 3, y = 3, w = 154, h = 47 }
DayCareCard.COLOURS = { pink = { 232, 104, 152 }, green = { 40, 168, 72 }, shadow = { 60, 64, 80 } }

-- `K` = { Breeding (the engine's), name(mon), bond(man, lady) -> 0..3 or nil }.
-- Answers { man = side or nil, lady = side or nil, bond = text or nil }, a
-- side being { mon, name, gender, level, grown, fee, who }; nil with nobody in.
function DayCareCard.model(save, data, K)
  local out, any = {}, false
  for _, which in ipairs({ "man", "lady" }) do
    local slot = K.Breeding.side(save, which)
    local mon = slot and slot.mon
    if mon then
      any = true
      local stored, _, grown = K.Breeding.levelGrowth(data, slot)
      out[which] = { mon = mon, name = K.name(mon), gender = mon.gender, level = stored, grown = grown,
        fee = K.Breeding.retrievePrice(grown), who = DayCareCard.WHO[which] }
    end
  end
  if not any then return nil end
  if out.man and out.lady and K.bond then
    local b = K.bond(out.man.mon, out.lady.mon)
    out.bond = b and DayCareCard.BONDS[b] or nil
  end
  return out
end

-- Whether the card is up: inside, with somebody in.
function DayCareCard.shown(menu)
  return menu.side ~= "outside"
end

-- ------------------------------------------------------------ drawing

local COL = BagView.COLOURS
local DC = DayCareCard.COLOURS
local function P() return BagView.paint end

local EGG = require(ROOT .. "ui.BagIcons").POCKETS.EGG.rows

function DayCareCard.draw(m, ctx)
  local p = P()
  local b = DayCareCard.BOX
  local x0, y0, x1 = b.x, b.y, b.x + b.w - 1
  p.fill(DC.shadow, x0 + 1, y0 + 2, b.w, b.h, 4)
  p.fill(COL.bar, x0, y0, b.w, b.h, 4)
  p.fill(COL.paper, x0 + 1, y0 + 12, b.w - 2, b.h - 13, 3)
  p.fill(COL.paper, x0 + 1, y0 + 12, b.w - 2, 3)
  local list = {}
  MonCard.glyph(list, EGG, x0 + 4, y0 + 1, COL.white)
  MonCard.draw(list)
  SmallFont.print(DayCareCard.TITLE, x0 + 17, y0 + 3, COL.white)
  if m.bond then
    local text = "\xe2\x99\xa5 " .. m.bond
    local w = SmallFont.width(text) + 8
    p.fill(DC.pink, x1 - 3 - w, y0 + 2, w, 9, 3)
    SmallFont.print(text, x1 - 3 - w + 4, y0 + 3, COL.white)
  end
  for i, which in ipairs({ "man", "lady" }) do
    local x = x0 + 3 + (i - 1) * 76
    if i == 2 then p.fill(COL.rule, x - 3, y0 + 15, 1, 28) end
    local s = m[which]
    if s then
      if ctx and ctx.mini then ctx.mini(s.mon, x, y0 + 15) end
      local name = MonCard.fit(s.name, 48)
      SmallFont.print(name, x + 19, y0 + 15, COL.ink)
      local mark, colour = MonCard.gender(s.gender)
      if mark then SmallFont.print(mark, x + 20 + SmallFont.width(name), y0 + 15, colour) end
      local lv = ("Lv%d"):format(s.level)
      SmallFont.print(lv, x + 19, y0 + 24, COL.ink)
      if s.grown > 0 then SmallFont.print("+" .. s.grown, x + 22 + SmallFont.width(lv), y0 + 24, DC.green) end
      SmallFont.print(s.who, x, y0 + 34, COL.grey)
      local fee = "\xc2\xa5" .. s.fee
      SmallFont.print(fee, x + 70 - SmallFont.width(fee), y0 + 34, COL.ink)
    else
      SmallFont.print(DayCareCard.WHO[which], x, y0 + 34, COL.grey)
      SmallFont.print(DayCareCard.EMPTY, x + 19, y0 + 20, COL.grey)
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patch

function DayCareCard.apply(Patch, Log, mod, cache)
  local ok, Menu = Patch.require("src.ui.gen2.DayCareMenu")
  if not (ok and type(Menu) == "table" and Menu.drawPanel) then
    if Log then Log.say("day care card: no DayCareMenu in the engine") end
    return false
  end
  local Breeding = require("src.core.gen2.Breeding")
  local DayCare = require(ROOT .. "DayCare")
  local ContestView = require(ROOT .. "ui.ContestView")
  local MonPic = require(ROOT .. "ui.MonPic")
  local pics
  local ctx = { mini = function(mon, x, y)
    pics = pics or MonPic.new(mod and mod.game, cache)
    pics:mini(mon, x, y, COL.paper)
  end }
  local drawPanel = Patch.original(Menu, "drawPanel")
  Patch.wrap(Menu, "drawPanel", function(self, ...)
    local r = drawPanel(self, ...)
    if DayCareCard.shown(self) then
      local data = self.data or (self.game and self.game.data)
      local m = DayCareCard.model(self.save, data, {
        Breeding = Breeding,
        name = function(mon) return ContestView.monName(data, mon) end,
        bond = function(a, b)
          local okB, v = pcall(Breeding.compatibility, data, a, b, { dayCare = true })
          return okB and DayCare.fromEngine(v) or nil
        end,
      })
      if m then DayCareCard.draw(m, ctx) end
    end
    return r
  end)
  if Log then Log.say("day care card: who is in, the levels, the fees, the bond") end
  return true
end

return DayCareCard
