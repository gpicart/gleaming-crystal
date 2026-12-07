-- The Battle Point marts: MARTTYPE_BP, BTMart in
-- engine/items/mart.asm.
--
-- The Battle Tower's and the Battle Factory's clerks: the intro ("Welcome to
-- the Exchange Service Corner!"), the buy list, the come-again; no SELL.
-- The prices are the list's own points (`db item, points` in
-- data/items/marts.asm, read by the cache as `points`), paid from
-- wBattlePoints (save.cartBattlePoints, phase 13's `givebp`):
--
--   PlaceBattlePointsTopRight   the box at (10,0), the points in five
--                               digits at (11,1), then " BP"
--   .PrintPointCosts            three digits a row under the name, " BP"
--   CalculateMaximumBTQuantity  at most what the points pay for, 1 to 99
--                               (every mart's rule now, ui/MartView.lua)
--   BTDisplayPurchaseCost       the cart's quantity panel prints the
--                               points through cartPriceText
--   BTMartCompareBP             the points compared before the bag
--
-- The dialog is the clerks' flow (Items.CLERK_MARTS[11], the lines by
-- label from the ROM's text); this module gives it the points.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local BPMart = {}

BPMart.TYPE = "BP"
BPMart.MAX = 65535

function BPMart.points(save) return (save and save.cartBattlePoints) or 0 end

-- PrintNum without leading zeros, right-aligned in `width`, then " BP".
function BPMart.text(amount, width)
  return ("%" .. width .. "d BP"):format(math.max(0, math.floor(amount or 0)))
end

-- CalculateMaximumBTQuantity: the largest n with n * price <= points, kept
-- within 1 and 99.  Every mart's ceiling now (ui/MartView.lua).
function BPMart.maxQuantity(points, price)
  return require((MODULE or "cart.runtime.BPMart"):gsub("BPMart$", "") .. "ui.MartView").maxQuantity(points, price)
end

function BPMart.apply(_mod, cache, Items, Log)
  local okMenu, MartMenu = Patch.require("src.ui.gen2.MartMenu")
  if not (okMenu and type(MartMenu) == "table") then return false end
  local CommonText = require("src.core.gen2.CommonText")
  local plural = require((MODULE or ""):gsub("BPMart$", "") .. "ApricornBox").plural
  local romText = cache and cache:data("rom_text") or {}
  local function isBP(self) return self.martType == BPMart.TYPE end

  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(game, opts, ...)
    local self = new(game, opts, ...)
    if not isBP(self) then return self end
    self.cartMoneyText = function(n) return BPMart.text(n, 5) end
    self.cartPriceText = function(n) return " " .. BPMart.text(n, 3) end
    self.cartMoneyX = 11
    local prices = Items.stagedPoints or {}
    for _, entry in ipairs(self.entries or {}) do entry.price = prices[entry.id] or 0 end
    -- BTMartCostsThisMuchText: "{NUM} {STRBUF}{PLURAL} will cost {NUM} BP."
    local pages = CommonText.pages(romText.BTMartCostsThisMuchText)
    if pages then
      self.text.finalPrice = function(qty, name, total)
        local filled = CommonText.fill(pages, { qty, plural(name, qty), total })
        for _, page in ipairs(filled or {}) do
          for i, line in ipairs(page) do page[i] = line:gsub("{PLURAL}", "") end
        end
        return filled
      end
    end
    return self
  end)
  local money = Patch.original(MartMenu, "money")
  Patch.wrap(MartMenu, "money", function(self, ...)
    if isBP(self) then return BPMart.points(self.save) end
    return money(self, ...)
  end)
  local setMoney = Patch.original(MartMenu, "setMoney")
  Patch.wrap(MartMenu, "setMoney", function(self, amount, ...)
    if isBP(self) then
      if self.save then self.save.cartBattlePoints = math.max(0, math.min(math.floor(amount or 0), BPMart.MAX)) end
      return
    end
    return setMoney(self, amount, ...)
  end)
  if Log then Log.say("bp mart: MARTTYPE_BP, the clerks' flow paid in Battle Points") end
  return true
end

return BPMart
