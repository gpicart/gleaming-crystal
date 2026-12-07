-- The Bank of Mom's keypad, drawn as a panel over the room (docs/dev/
-- services-plan.md, PR 1).
--
-- The engine's BankOfMom keeps the model and the keys: up and down add or
-- take the place value under the cursor, left and right move it, A and B.
-- This module draws a card at (8,14), 144x115:
--
--   the bar      navy, Mom's sprite, "Mom's savings", the kind on a pill
--                (green Deposit, orange Withdraw)
--   the amounts  what is saved and what you hold, in the game's font
--   the keypad   the yen and six cells, the picked one between two orange
--                arrows
--   after        what both will be, in the small font
--
-- The amount stops at what can really move (decision 7): for a deposit what
-- you hold, and what the account can still take; for a withdrawal what is
-- saved, and what you can still carry.  The cart clamps it after the
-- engine's step, so Mom's refusals are no longer reached from the panel.
--
-- The pure parts (the cap, the model) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.BankView"):gsub("ui%.BankView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local BankView = {}

BankView.MAX = 999999
BankView.PANEL = { x = 8, y = 14, w = 144, h = 115 }
BankView.TITLE = "Mom's savings"
BankView.KINDS = { deposit = "Deposit", withdraw = "Withdraw" }
BankView.SAVED, BankView.HELD, BankView.AFTER = "Saved", "Held", "After"
BankView.YEN = "\xc2\xa5"
BankView.COLOURS = { green = { 40, 168, 72 }, orange = { 240, 128, 32 }, well = { 236, 240, 246 },
  selInk = { 200, 160, 64 }, shadow = { 60, 64, 80 } }

local function clamp(n, lo, hi) return math.max(lo, math.min(hi, n)) end

-- The most that can move: decision 7.
function BankView.limit(kind, saved, held)
  saved, held = saved or 0, held or 0
  if kind == "withdraw" then return clamp(math.min(saved, BankView.MAX - held), 0, BankView.MAX) end
  return clamp(math.min(held, BankView.MAX - saved), 0, BankView.MAX)
end

-- What the panel shows: { kind, label, saved, held, amount, digits (six
-- characters), position (0..5, the hundred-thousands first), afterSaved,
-- afterHeld, limit }.
function BankView.model(menu)
  local kind = menu.kind == "withdraw" and "withdraw" or "deposit"
  local saved, held = menu.saved or 0, menu.held or 0
  local amount = math.floor(menu.amount or 0)
  local sign = kind == "deposit" and 1 or -1
  return {
    kind = kind, label = BankView.KINDS[kind], saved = saved, held = held, amount = amount,
    digits = ("%06d"):format(clamp(amount, 0, BankView.MAX)), position = menu.position or 5,
    afterSaved = saved + sign * amount, afterHeld = held - sign * amount,
    limit = BankView.limit(kind, saved, held),
  }
end

-- The engine's step, then the cap.
function BankView.clamp(menu)
  local limit = BankView.limit(menu.kind, menu.saved, menu.held)
  if (menu.amount or 0) > limit then menu.amount = limit end
end

function BankView.money(n) return BankView.YEN .. tostring(math.floor(n or 0)) end

-- ------------------------------------------------------------ drawing

local COL = BagView.COLOURS
local BC = BankView.COLOURS
local function P() return BagView.paint end

function BankView.drawDigits(m, x, y)
  local p = P()
  local G = love.graphics
  p.text(BankView.YEN, x - 1, y + 3, COL.paper, COL.ink)
  for i = 1, 6 do
    local cx = x + 10 + (i - 1) * 12
    local hot = i - 1 == m.position
    p.fill(hot and BC.selInk or COL.rule, cx, y, 11, 14, 2)
    p.fill(hot and COL.picked or BC.well, cx + 1, y + 1, 9, 12, 2)
    p.text(m.digits:sub(i, i), cx + 2, y + 3, hot and COL.picked or BC.well, COL.ink)
    if hot then
      p.colour(BC.orange)
      G.polygon("fill", cx + 2, y - 2, cx + 9, y - 2, cx + 5.5, y - 5.5)
      G.polygon("fill", cx + 2, y + 16, cx + 9, y + 16, cx + 5.5, y + 19.5)
    end
  end
end

-- ctx.mom(x, y) draws Mom's sprite (16x16).
function BankView.draw(menu, ctx)
  local p = P()
  local G = love.graphics
  local m = BankView.model(menu)
  G.setColor(40 / 255, 40 / 255, 48 / 255, 0.45)
  G.rectangle("fill", 0, 0, BagView.W, BagView.H)
  local b = BankView.PANEL
  local x0, y0, x1 = b.x, b.y, b.x + b.w - 1
  p.fill(BC.shadow, x0 + 1, y0 + 2, b.w, b.h, 4)
  p.fill(COL.bar, x0, y0, b.w, b.h, 4)
  p.fill(COL.paper, x0 + 1, y0 + 18, b.w - 2, b.h - 19, 3)
  p.fill(COL.paper, x0 + 1, y0 + 18, b.w - 2, 4)
  if ctx and ctx.mom then ctx.mom(x0 + 4, y0 + 1) end
  SmallFont.print(BankView.TITLE, x0 + 24, y0 + 6, COL.white)
  local w = SmallFont.width(m.label) + 8
  p.fill(m.kind == "deposit" and BC.green or BC.orange, x1 - w - 3, y0 + 4, w, 11, 4)
  SmallFont.print(m.label, x1 - w + 1, y0 + 6, COL.white)

  local right = x1 - 8
  SmallFont.print(BankView.SAVED, x0 + 8, y0 + 26, COL.grey)
  local saved = BankView.money(m.saved)
  p.text(saved, right - p.textWidth(saved), y0 + 24, COL.paper, COL.ink)
  SmallFont.print(BankView.HELD, x0 + 8, y0 + 40, COL.grey)
  local held = BankView.money(m.held)
  p.text(held, right - p.textWidth(held), y0 + 38, COL.paper, COL.ink)
  p.fill(COL.rule, x0 + 6, y0 + 51, b.w - 12, 1)

  SmallFont.print(m.label, x0 + 8, y0 + 64, COL.grey)
  BankView.drawDigits(m, right - 82, y0 + 60)
  p.fill(COL.rule, x0 + 6, y0 + 85, b.w - 12, 1)

  SmallFont.print(BankView.AFTER, x0 + 8, y0 + 93, COL.grey)
  local a1 = BankView.SAVED .. " " .. BankView.money(m.afterSaved)
  local a2 = BankView.HELD .. " " .. BankView.money(m.afterHeld)
  SmallFont.print(a1, right - SmallFont.width(a1), y0 + 93, COL.ink)
  SmallFont.print(a2, right - SmallFont.width(a2), y0 + 103, COL.ink)
  G.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patch

function BankView.apply(Patch, Log, mod, cache)
  local ok, BankOfMom = Patch.require("src.ui.gen2.BankOfMom")
  if not (ok and type(BankOfMom) == "table" and BankOfMom.drawPanel) then
    if Log then Log.say("bank: no BankOfMom in the engine") end
    return false
  end
  local Naming = require(ROOT .. "ui.Naming")
  local momImage, momColours, momQuad
  local function mom(x, y)
    if momImage == nil then
      momImage = false
      local game = mod and mod.game
      local def = game and game.data and game.data.gen2Sprites and game.data.gen2Sprites.SPRITE_MOM
      if def and def.image then
        local okImg, img = pcall(require("src.render.Assets").image, def.image)
        if okImg and img then momImage = img end
      end
      local okTitle, title = pcall(cache.data, cache, "title")
      momColours = Naming.palettes(okTitle and title and title.naming).object(1)
    end
    if not momImage then return end
    local G = love.graphics
    local w, h = momImage:getDimensions()
    momQuad = momQuad or G.newQuad(0, 0, math.min(16, w), math.min(16, h), w, h)
    G.setColor(1, 1, 1, 1)
    local GbcPalette = require("src.render.GbcPalette")
    if momColours and GbcPalette.available() then
      GbcPalette.with(momColours, function() G.draw(momImage, momQuad, x, y) end)
    else
      G.draw(momImage, momQuad, x, y)
    end
  end
  local ctx = { mom = mom }
  local update = Patch.original(BankOfMom, "update")
  Patch.wrap(BankOfMom, "update", function(self, ...)
    local r = update(self, ...)
    if not self.done then BankView.clamp(self) end
    return r
  end)
  Patch.replace(BankOfMom, "drawPanel", function(self) BankView.draw(self, ctx) end)
  if Log then Log.say("bank: Mom's savings on a panel, the amount capped") end
  return true
end

return BankView
