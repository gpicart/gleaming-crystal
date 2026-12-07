-- The marts (docs/dev/mart-plan.md).
--
-- The engine's MartMenu keeps the model and the flow.  The cart:
--
--   the buy screen   drawn by ui/MartView.lua in the bag's look: the dark
--                    bar with the mart's pill and the money, five cards, no
--                    Cancel row (MartView.patchModel)
--   how many         MartView's panel for buying and selling, the ceiling
--                    what the money pays for; the sell price on the bag's
--                    cards
--   the top menu     Polished's Buy / Sell / Quit box (MenuDataHeader_BuySell,
--                    menu_coords 0,0,7,8: eight tiles wide, not twelve)
--   the clerks       Polished's lines (applyText), the TM counters' flow
--                    (applyTm), the Premier Ball bonus (applyPremier)
--
-- The candy shop (CandyJar.lua) and the Battle Point counters (BPMart.lua)
-- are drawn on the same cards.

local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("ui%.Mart$", "")
local Mart = {}

Mart.TOP_BOX = { x = 0, y = 0, w = 8, h = 9 }

-- A TM counter's list: every row a TM or HM.
function Mart.isTmMart(entries, items)
  if not (entries and #entries > 0 and items) then return false end
  for _, e in ipairs(entries) do
    local def = items[e.id]
    if not (def and def.pocket == "TM_HM") then return false end
  end
  return true
end

-- The clerks' lines in Polished's words, and a label Polished's rom_text
-- does not have (the Herbal Lady's "how many", v0.4.7 reads every label of
-- the mart type) from the world's text, as the engine would.
function Mart.withWorld(lines, world)
  local text = world and world.text
  if type(text) ~= "table" or type(text.labels) ~= "table" then return lines end
  local labels = setmetatable({}, { __index = function(_, k) return lines.labels[k] or text.labels[k] end })
  return setmetatable({ labels = labels }, { __index = function(_, k)
    if lines[k] ~= nil then return lines[k] end
    return text[k]
  end })
end

-- The buy screen (ui/MartView.lua) and the top menu.
function Mart.applyDraw(K)
  local MartMenu, Chrome, Strings = K.MartMenu, K.Chrome, K.Strings
  local ItemIcon, GbcPalette, summaryUi, candyUi, moves, iconCtx =
    K.ItemIcon, K.GbcPalette, K.summaryUi, K.candyUi, K.moves, K.iconCtx
  local MartView = require(ROOT .. "ui.MartView")
  MartView.patchModel(MartMenu, Patch)

  -- A row's icon: the candy's for a candy (candy_ui), the item's otherwise.
  local function found(def, entry)
    local CandyJar = package.loaded[ROOT .. "CandyJar"]
    local kind = entry and CandyJar and CandyJar.state and CandyJar.state.byEngineId
      and CandyJar.state.byEngineId[entry.id]
    if kind then
      local label, pair = (candyUi.icons or {})[kind], candyUi.colors
      if label and pair and pair[1] then
        return { label = label, colors = { ItemIcon.WHITE, pair[1], pair[2], ItemIcon.BLACK } }
      end
      return nil
    end
    return def and ItemIcon.lookup(summaryUi, moves, def)
  end
  -- The icon at 24x24 on the card, its clear pixels in the row's paper.
  local function icon(def, x, y, paper, entry)
    local f = found(def, entry)
    local img = f and ItemIcon.image(iconCtx, f.label)
    if not img then return end
    local colors = { paper, f.colors[2], f.colors[3], f.colors[4] }
    local G = love.graphics
    G.setColor(1, 1, 1, 1)
    local function body() G.draw(img, x, y) end
    if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
  end
  local ctx = { icon = icon, log = K.Log and K.Log.say, premierCount = function(...) return Mart.premierCount(...) end }
  -- The cards' icon, for the screens drawn on the mart's cards (the Game
  -- Corners' prizes, PrizeCorner.lua).
  Mart.icon = icon

  local function drawTop(menu)
    Chrome.box(Mart.TOP_BOX.x, Mart.TOP_BOX.y, Mart.TOP_BOX.w, Mart.TOP_BOX.h)
    local labels = { "BUY", "SELL", "QUIT" }
    for i, label in ipairs(labels) do
      local ty = 2 + (i - 1) * 2
      if i == menu.topIndex then Chrome.cursor(1, ty) end
      Chrome.print(Strings(label), 2, ty)
    end
    menu:drawTextBox(menu.topLines)
  end

  local drawUnder = Patch.original(MartMenu, "drawUnder")
  Patch.wrap(MartMenu, "drawUnder", function(self, ...)
    if self.phase == "buy" or self.phase == "buyQuantity" then
      Chrome.clear()
      return MartView.draw(self, ctx)
    end
    if self.phase == "top" then return drawTop(self) end
    -- Selling: the bag's cursor is hollow while the panel, a question or a
    -- line is up (BagView.hollow).
    if self.pack then
      self.pack.cartHollow = self.phase ~= "sell" or self.message ~= nil or self.confirm ~= nil
    end
    return drawUnder(self, ...)
  end)

  -- The quantity panel (PR 2) replaces the "How many?" line, its box and
  -- the low money box while the count is picked.
  local function picking(self)
    return (self.phase == "buyQuantity" or self.phase == "sellQuantity") and not (self.message or self.confirm)
  end
  local drawTextBox = Patch.original(MartMenu, "drawTextBox")
  Patch.wrap(MartMenu, "drawTextBox", function(self, ...)
    if picking(self) then return end
    return drawTextBox(self, ...)
  end)
  Patch.replace(MartMenu, "drawMoneyBoxLow", function() end)
  Patch.replace(MartMenu, "drawQuantityBox", function(self)
    MartView.drawQuantity(self, ctx)
  end)

  -- While selling, what the clerk pays for one on each card of the bag
  -- (ui/Pack.lua passes it as the cards' tag).
  local enterSell = Patch.original(MartMenu, "enterSell")
  Patch.wrap(MartMenu, "enterSell", function(self, ...)
    local r = enterSell(self, ...)
    if self.pack then
      self.pack.cartSellPrice = function(id) return MartView.sellTag(self, id) end
    end
    return r
  end)

  -- The quantity's ceiling: what the money pays for, in every mart.
  local offerToBuy = Patch.original(MartMenu, "offerToBuy")
  Patch.wrap(MartMenu, "offerToBuy", function(self, ...)
    local r = offerToBuy(self, ...)
    if self.phase == "buyQuantity" and self.qtyItem then
      self.qtyMax = MartView.maxQuantity(self:money(), self.qtyItem.price)
    end
    return r
  end)
end

-- The clerks' lines in Polished's words.
function Mart.applyText(K)
  local load, MartMenu = K.load, K.MartMenu
  -- The clerks' lines: the engine reads them from the world's text, which
  -- has Crystal's, and falls back to Crystal's transcriptions ("Oh? Your
  -- PACK is full", "3 Potion(S)").  Polished's are in rom_text by the same
  -- labels; its <PLURAL> is TextCommand_PLURAL on the item's name
  -- (ApricornBox.plural, data/text/plural_table.asm), with the quantity.
  local romText = load("rom_text") or {}
  local labels, lines = {}, {}
  for _, group in pairs(MartMenu.LABELS or {}) do
    for _, label in pairs(group) do
      if type(romText[label]) == "string" then labels[label] = label; lines[label] = romText[label] end
    end
  end
  lines.labels = labels
  Mart.lines = lines
  local plural = require(ROOT .. "ApricornBox").plural
  local function unplural(pages)
    for _, page in ipairs(pages or {}) do
      for i, line in ipairs(page) do page[i] = line:gsub("{PLURAL}", "") end
    end
    return pages
  end
  Mart.unplural = unplural
  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(game, opts, ...)
    opts = opts or {}
    if next(labels) and not opts.cartLines then
      local copy = {}
      for k, v in pairs(opts) do copy[k] = v end
      copy.text, copy.cartLines = Mart.withWorld(lines, game and game.world), true
      opts = copy
    end
    local self = new(game, opts, ...)
    local finalPrice = self.text and rawget(self.text, "finalPrice")
    if type(finalPrice) == "function" then
      self.text.finalPrice = function(qty, name, total)
        return unplural(finalPrice(qty, plural(name, qty), total))
      end
    end
    if Mart.isTmMart(self.entries, self.items) and self.martType == "STANDARD" then Mart.tmMart(self) end
    local bought = self.sellText and rawget(self.sellText, "bought")
    if type(bought) == "function" then
      self.sellText.bought = function(name, total)
        return unplural(bought(plural(name, self.qty or 1), total))
      end
    end
    return self
  end)
  K.romText = romText
end

-- The TM marts.
function Mart.applyTm(K)
  local MartMenu, romText = K.MartMenu, K.romText
  -- TMMart (MARTTYPE_TM): "How may I help you?" and A, then the TM list
  -- straight away (no Buy / Sell / Quit); a TM already in the bag is "You
  -- already have that TM."; one at a time, no quantity box, "TM17 Protect
  -- will be ¥10000." (TMMartCostsThisMuchText); out of the list, "Please come
  -- again!".
  local CommonText = require("src.core.gen2.CommonText")
  function Mart.tmMart(menu)
    menu.cartTmMart = true
    menu.phase = "intro"
    menu:say({ menu.text.welcome }, function() menu:enterBuy() end)
  end
  local leaveBuy = Patch.original(MartMenu, "leaveBuy")
  Patch.wrap(MartMenu, "leaveBuy", function(self, ...)
    if self.cartTmMart then
      self.isOpaque = nil
      return self:quit()
    end
    return leaveBuy(self, ...)
  end)
  local offerToBuy = Patch.original(MartMenu, "offerToBuy")
  Patch.wrap(MartMenu, "offerToBuy", function(self, ...)
    if not self.cartTmMart then return offerToBuy(self, ...) end
    local entry = self:selected()
    if not entry then return end
    if ((self.save and self.save.inventory or {})[entry.id] or 0) > 0 then
      self:say(CommonText.pages(romText.AlreadyHaveTMText) or { { "You already have", "that TM." } })
      return
    end
    self.qtyItem, self.qty, self.qtyMax = entry, 1, 1
    local def = self.items and self.items[entry.id]
    local moves = self.game and self.game.data and self.game.data.moves or {}
    local move = def and def.teaches and moves[def.teaches]
    local total = MartMenu.buyPrice(entry.price, 1)
    local pages = CommonText.fill(CommonText.pages(romText.TMMartCostsThisMuchText),
      { entry.name, move and move.name or "", total })
    self:ask(pages or self.text.finalPrice(1, entry.name, total),
      function() self:completePurchase(total) end,
      function() self:cancelPurchase() end)
  end)
end

-- BuyMenuLoop's bonus (engine/items/mart.asm): ten or more of a Ball-pocket
-- item bought at once give one Premier Ball for every ten
-- (SimpleDivide by 10), with MartPremierBallText after "Here you go" and
-- the till's sound.  No bonus when the bag has no room for it.
Mart.PREMIER = "PREMIER_BALL"
function Mart.premierCount(def, qty)
  if not (type(def) == "table" and def.pocket == "BALL") then return 0 end
  return math.floor((tonumber(qty) or 0) / 10)
end

function Mart.applyPremier(K)
  local MartMenu, romText = K.MartMenu, K.romText or {}
  local CommonText = require("src.core.gen2.CommonText")
  local Bag = require("src.inventory.Bag")
  local pages = CommonText.pages(romText.MartPremierBallText)
    or { { "You also get a", "Premier Ball as" }, { "an added bonus." } }
  Mart.premierPages = pages
  local complete = Patch.original(MartMenu, "completePurchase")
  Patch.wrap(MartMenu, "completePurchase", function(self, total, ...)
    local before = self:money()
    local entry, qty = self.qtyItem, self.qty
    local result = complete(self, total, ...)
    if not entry or self:money() >= before then return result end
    local data = self.game and self.game.data
    local def = (self.items and self.items[entry.id]) or (data and data.items and data.items[entry.id])
    local n = Mart.premierCount(def, qty)
    if n < 1 then return result end
    if not Bag.add(self.save, Mart.PREMIER, n, data) then return result end
    local message = self.message
    local function bonus(after)
      self:playTransaction()
      self:say(pages, after)
    end
    if message then
      local prev = message.onDone
      message.onDone = function() bonus(prev) end
    else
      bonus(nil)
    end
    return result
  end)
end

function Mart.apply(_mod, cache, Log)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local graphics = (load("menu_gfx") or {}).graphics or {}
  local ok, MartMenu = Patch.require("src.ui.gen2.MartMenu")
  if not (ok and type(MartMenu) == "table" and MartMenu.drawUnder) then
    if Log then Log.say("mart: no MartMenu in the engine") end
    return false
  end
  local ItemIcon = require(ROOT .. "ui.ItemIcon")
  local Chrome = require("src.ui.gen2.Chrome")
  local GbcPalette = require("src.render.GbcPalette")
  local Strings = require("src.core.Strings")
  local summaryUi = load("summary_ui") or {}
  local candyUi = load("candy_ui") or {}
  local moves = load("moves") or {}
  local iconCtx = { cache = cache, graphics = graphics }
  local K = { cache = cache, load = load, MartMenu = MartMenu, summaryUi = summaryUi, candyUi = candyUi,
    moves = moves, iconCtx = iconCtx, ItemIcon = ItemIcon, Chrome = Chrome, GbcPalette = GbcPalette,
    Strings = Strings, Log = Log }
  Mart.applyDraw(K)
  Mart.applyText(K)
  Mart.applyTm(K)
  Mart.applyPremier(K)
  Mart.state = { on = true }
  if Log then Log.say("mart: the cart's buy screen (the bar, the cards)") end
  return true
end

return Mart
