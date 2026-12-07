-- The mart's buy screen, drawn in the bag's look (docs/dev/mart-plan.md,
-- PR 1).
--
-- The engine's MartMenu keeps the model: the phases, the cursor, the scroll,
-- the quantity and the clerks' lines.  This module draws the buy list:
--
--   the bar    20 px, the bag's dark bar: the mart on a pill at the left (a
--              basket and the mart's kind in the small font, blue, purple at
--              the Battle Point counters), the money in gold at the right
--   the cards  five rows of 24 px from y 21, the bag's: the item's icon, its
--              name, how many you hold at the top right (a small bag and the
--              count in blue, nothing at zero), the description in two
--              lines of the small font (the second stops before the price),
--              the price at the bottom right; red when you cannot pay it.  A
--              TM is named after its move, "TM17" at the top right; "Owned"
--              and "Sold out" are tags in the price's place
--
--   the panel  "how many", for buying and for selling (PR 2): a card over
--              the dimmed list (or the bag): the item, its unit price, the
--              count on a pill between two arrows, the total, the money
--              after; ten or more Balls say "+1 Premier Ball"
--
-- The model's changes (MartView.patchModel): five rows in view in place of
-- the engine's four, no Cancel row (B leaves the list, as in the bag).
-- The quantity's ceiling is what you can pay for (MartView.maxQuantity).
--
-- The pure parts (the pill, a card, the cards in view, the scroll) work
-- without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MartView"):gsub("ui%.MartView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local MartView = {}

MartView.ROWS = BagView.ROWS
MartView.CARD_Y, MartView.CARD_H = BagView.CARD_Y, BagView.CARD_H
MartView.ICON_X, MartView.TEXT_X, MartView.RIGHT = BagView.ICON_X, BagView.TEXT_X, BagView.RIGHT
MartView.DESC_W = BagView.DESC_W
-- The description's lines, one pixel higher than the bag's so the price
-- clears them (plan, decision 6).
MartView.LINE1_DY, MartView.LINE2_DY, MartView.PRICE_DY = 9, 16, 16
MartView.PRICE_GAP = 3
MartView.TAG_DY, MartView.TAG_H = 14, 9
-- The top right corner (the held bag and count, "TM17"): one pixel under
-- the rule between cards, one pixel clear of the description's first line.
MartView.CORNER_DY = 1

MartView.COLOURS = {
  red = { 208, 56, 48 }, green = { 40, 152, 96 }, gold = { 248, 208, 88 },
  blue = { 48, 112, 208 }, purple = { 136, 88, 200 }, soldOut = { 120, 128, 144 },
}
local COL = BagView.COLOURS
local MC = MartView.COLOURS
-- The small bag and the count of what you hold, in the mart's blue so it
-- stands out from the grey description.
MartView.HELD_COLOUR = MC.blue

MartView.OWNED = "Owned"
MartView.SOLD_OUT = "Sold out"

-- The pill's name by the mart's kind (plan, decision 12).
MartView.NAMES = {
  STANDARD = "Pok\xc3\xa9 Mart", TM = "TM Corner", CANDY = "Candy Shop", BITTER = "Herb Shop",
  BARGAIN = "Bargains", PHARMACY = "Pharmacy", SILPH = "Silph Mart", ADVENTURER = "Adventurer",
  INFORMAL = "Stall", BAZAAR = "Bazaar", BP = "Exchange", BLUECARD = "Prizes",
}

-- The mart's kind: the TM counters and the candy shop are flags on the
-- menu (ui/Mart.lua, CandyJar.lua), the rest its dialog.
function MartView.kind(menu)
  if menu.cartTmMart then return "TM" end
  if menu.candyShop then return "CANDY" end
  local t = menu.martType or "STANDARD"
  return MartView.NAMES[t] and t or "STANDARD"
end

-- The pill: { name, colour }.
function MartView.pill(menu)
  local kind = MartView.kind(menu)
  return { name = MartView.NAMES[kind], colour = kind == "BP" and MC.purple or MC.blue }
end

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end
MartView.trim = trim

local function moneyFn(menu, field)
  if menu[field] then return menu[field] end
  local ok, MartMenu = pcall(require, "src.ui.gen2.MartMenu")
  return ok and MartMenu.moneyText or function(n) return "\xc2\xa5" .. tostring(n) end
end

-- A price as the mart prints it (the yen, or the Battle Points), trimmed.
function MartView.priceText(menu, amount)
  return trim(moneyFn(menu, "cartPriceText")(amount))
end
function MartView.moneyText(menu, amount)
  return trim(moneyFn(menu, "cartMoneyText")(amount))
end

local function money(menu)
  if menu.money then return menu:money() end
  return 0
end

-- How many of a row the player holds: the jar's count for a candy, the
-- bag's otherwise.
function MartView.count(menu, entry)
  if not entry then return 0 end
  local CandyJar = package.loaded[ROOT .. "CandyJar"]
  local kind = CandyJar and CandyJar.state and CandyJar.state.byEngineId
    and CandyJar.state.byEngineId[entry.id]
  if kind then return (CandyJar.amounts(menu.save) or {})[kind] or 0 end
  local inventory = menu.save and menu.save.inventory
  return inventory and inventory[entry.id] or 0
end

-- Logged once each: a description longer than its two lines.
MartView.cut = {}

-- A description in the card's two lines: the first the text's full width,
-- the second `secondW` wide (it stops before the price).
function MartView.lines(text, pocket, secondW, log)
  local plain = BagView.plain(text, pocket)
  if plain == "" then return {} end
  local first = BagView.wrap(plain, MartView.DESC_W)[1]
  local rest = plain:sub(#first + 1):gsub("^%s+", "")
  if first ~= plain:sub(1, #first) then rest = "" end
  if rest == "" then return { first } end
  local second = BagView.wrap(rest, secondW)
  if #second > 1 then
    if not MartView.cut[plain] then
      MartView.cut[plain] = true
      if log then log("mart: a description longer than its card, cut: %q", plain) end
    end
    return { first, SmallFont.fit(table.concat(second, " ") .. " ...", secondW) }
  end
  return { first, second[1] }
end

-- What a card shows: { name, corner (the TM's number, small font), held
-- (the count, or nil), lines, price, tag ({ label, colour } or nil), poor
-- (the price in red), dim (the name grey) }.
function MartView.card(menu, entry, opts)
  opts = opts or {}
  local items = menu.items or {}
  local def = items[entry.id]
  local card = { name = entry.name or tostring(entry.id) }
  local tm = def and def.pocket == "TM_HM" and def.teaches
  local count = MartView.count(menu, entry)
  if tm then
    local moves = menu.game and menu.game.data and menu.game.data.moves
    local move = moves and moves[def.teaches]
    if move and move.name then card.name = move.name end
    card.corner = def.tmLabel or def.name
    if count > 0 then card.tag = { label = MartView.OWNED, colour = MC.green } end
  elseif count > 0 then
    card.held = count
  end
  if entry.soldOut then card.tag = { label = MartView.SOLD_OUT, colour = MC.soldOut } end
  card.price = MartView.priceText(menu, entry.price or 0)
  card.poor = not card.tag and (entry.price or 0) > money(menu)
  card.dim = card.poor or card.tag ~= nil
  local width = opts.priceWidth and opts.priceWidth(card) or (#card.price * 8)
  local secondW = MartView.RIGHT - MartView.PRICE_GAP - width - MartView.TEXT_X
  card.lines = MartView.lines(BagView.rowText(menu, entry), def and def.pocket, secondW, opts.log)
  return card
end

-- A tag's width: the label and three pixels each side.
function MartView.tagWidth(label)
  return SmallFont.width(label) + 6
end

-- The cards in view: { index, entry, y, picked }.
function MartView.cards(menu)
  local out = {}
  local entries = menu.entries or {}
  for k = 1, MartView.ROWS do
    local i = (menu.scroll or 0) + k
    local entry = entries[i]
    if not entry then break end
    out[#out + 1] = { index = i, entry = entry, y = MartView.CARD_Y + (k - 1) * MartView.CARD_H,
      picked = i == menu.index }
  end
  return out
end

-- No Cancel row: the rows alone, at least one place for the cursor.
function MartView.total(menu)
  return math.max(1, #(menu.entries or {}))
end

-- The engine's ensureVisible on five rows.
function MartView.ensureVisible(menu)
  local rows = MartView.ROWS
  if menu.index <= menu.scroll then
    menu.scroll = menu.index - 1
  elseif menu.index > menu.scroll + rows then
    menu.scroll = menu.index - rows
  end
  menu.scroll = math.max(0, math.min(menu.scroll, math.max(0, MartView.total(menu) - rows)))
end

-- The cursor is hollow while the quantity, a question or a line is up.
function MartView.hollow(menu)
  return menu.phase ~= "buy" or menu.message ~= nil or menu.confirm ~= nil
end

-- The quantity's ceiling when buying: as many as the money pays for, 1 at
-- least and 99 at most (Polished's CalculateMaximumBTQuantity, for every
-- mart: plan, decision 8).
function MartView.maxQuantity(money2, price)
  if not price or price <= 0 then return 99 end
  local n = math.floor((money2 or 0) / price)
  if n > 99 then n = 99 end
  if n < 1 then n = 1 end
  return n
end

local function engine()
  local ok, MartMenu = pcall(require, "src.ui.gen2.MartMenu")
  return ok and MartMenu or nil
end

MartView.EACH = " each"
MartView.TOTAL = "Total"
MartView.AFTER = "After "
MartView.SHORT = "Short "
MartView.PREMIER = "+%d Premier Ball"

-- What the quantity panel shows: { name, unit (text), qty, total, totalText,
-- after, afterText, short, bonus (text or nil), selling }.  `premierCount`
-- is Mart.premierCount (the bonus a purchase gives).
function MartView.quantity(menu, premierCount)
  local item = menu.qtyItem or {}
  local MartMenu = engine()
  local selling = menu.phase == "sellQuantity"
  local qty = menu.qty or 1
  local price = item.price or 0
  local unit, total
  if selling then
    unit = MartMenu and MartMenu.sellPrice(price, 1) or math.floor(price / 2)
    total = MartMenu and MartMenu.sellPrice(price, qty) or math.floor(price * qty / 2)
  else
    unit = price
    total = MartMenu and MartMenu.buyPrice(price, qty) or price * qty
  end
  local have = money(menu)
  local after = selling and have + total or have - total
  local out = { name = item.name or tostring(item.id), qty = qty, total = total, after = after,
    selling = selling, unit = MartView.priceText(menu, unit) .. MartView.EACH,
    totalText = MartView.priceText(menu, total) }
  if after < 0 then
    out.short = true
    out.afterText = MartView.SHORT .. MartView.priceText(menu, -after)
  else
    out.afterText = MartView.AFTER .. MartView.priceText(menu, after)
  end
  if not selling and premierCount then
    local def = menu.items and menu.items[item.id]
    local n = premierCount(def, qty)
    if n > 0 then out.bonus = MartView.PREMIER:format(n) end
  end
  return out
end

-- While selling, the price the clerk pays for one, as a tag on each card of
-- the bag (plan, decision 11): nil for what cannot be sold.
function MartView.sellTag(menu, itemId)
  local def = menu.items and menu.items[itemId]
  if not def or def.canToss == false then return nil end
  local MartMenu = engine()
  local one = MartMenu and MartMenu.sellPrice(def.price or 0, 1) or math.floor((def.price or 0) / 2)
  return MartView.priceText(menu, one)
end

-- The patches on MartMenu's model (no LOVE needed).
function MartView.patchModel(MartMenu, Patch)
  if MartMenu.cartMartModel then return end
  MartMenu.cartMartModel = true
  Patch.replace(MartMenu, "total", function(self) return MartView.total(self) end)
  Patch.replace(MartMenu, "isCancel", function() return false end)
  Patch.replace(MartMenu, "ensureVisible", function(self) return MartView.ensureVisible(self) end)
  -- Left and right turn a page of the buy list (ui/PageJump.lua); the
  -- prize counters keep them for their shelves (PrizeCorner.lua).
  local PageJump = require(ROOT .. "ui.PageJump")
  local updateBuy = Patch.original(MartMenu, "updateBuy")
  Patch.wrap(MartMenu, "updateBuy", function(self, input, ...)
    if not self.cartPrize and input then
      local dir = PageJump.dir(function(k) return input:wasPressed(k) end)
      if dir then
        local to, scroll = PageJump.step(self.index, self.scroll, MartView.total(self), MartView.ROWS, dir)
        if to then self.index, self.scroll = to, scroll end
        return
      end
    end
    return updateBuy(self, input, ...)
  end)
end

-- ------------------------------------------------------------ drawing

local function P() return BagView.paint end

function MartView.drawBar(menu)
  local p = P()
  p.fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  p.fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  local pill = MartView.pill(menu)
  local c = pill.colour
  local w = 15 + SmallFont.width(pill.name) + 5
  local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
  p.fill(dark, 3, 3, w, 14, 3)
  p.fill(c, 3, 3, w, 13, 3)
  local img = require(ROOT .. "ui.BagIcons").image("MART")
  if img then
    p.colour(COL.white)
    love.graphics.draw(img, 5, 4)
  end
  SmallFont.print(pill.name, 3 + 15, 6, COL.white)
  local m = MartView.moneyText(menu, money(menu))
  p.text(m, MartView.RIGHT - p.textWidth(m), 6, COL.bar, MC.gold)
end

-- The small bag in front of a count (7x7).
local BAG = { "..###..", ".#...#.", "#######", "#.....#", "#.###.#", "#.....#", "#######" }
local function held(n, right, y, colour)
  local s = tostring(n)
  local x = right - SmallFont.width(s) - 9
  P().colour(colour)
  for r, row in ipairs(BAG) do
    for q = 1, #row do
      if row:sub(q, q) == "#" then love.graphics.rectangle("fill", x + q - 1, y + r - 1, 1, 1) end
    end
  end
  SmallFont.print(s, x + 9, y, colour)
end

function MartView.drawCard(menu, entry, ctx, first)
  local p = P()
  local y = entry.y
  local picked = entry.picked
  local paper = picked and COL.picked or COL.paper
  if picked then p.fill(COL.picked, 0, y, BagView.W, MartView.CARD_H)
  elseif not first then p.fill(COL.rule, 8, y, BagView.W - 16, 1) end
  local def = menu.items and menu.items[entry.entry.id]
  if ctx.icon then ctx.icon(def, MartView.ICON_X, y, paper, entry.entry) end
  local card = MartView.card(menu, entry.entry, { log = ctx.log,
    priceWidth = function(c) return c.tag and MartView.tagWidth(c.tag.label) or p.textWidth(c.price) end })
  local soft = picked and COL.pickedGrey or COL.grey
  p.text(card.name, MartView.TEXT_X, y + 1, paper, card.dim and COL.grey or COL.ink)
  if card.corner then
    SmallFont.print(card.corner, MartView.RIGHT - SmallFont.width(card.corner), y + MartView.CORNER_DY, soft)
  elseif card.held then
    held(card.held, MartView.RIGHT, y + MartView.CORNER_DY, MartView.HELD_COLOUR)
  end
  for j, line in ipairs(card.lines) do
    local dy = j == 1 and MartView.LINE1_DY or MartView.LINE2_DY
    SmallFont.print(line, MartView.TEXT_X, y + dy, soft)
  end
  if card.tag then
    local w = MartView.tagWidth(card.tag.label)
    p.fill(card.tag.colour, MartView.RIGHT - w, y + MartView.TAG_DY, w, MartView.TAG_H, 2)
    SmallFont.print(card.tag.label, MartView.RIGHT - w + 3, y + MartView.TAG_DY + 1, COL.white)
  else
    p.text(card.price, MartView.RIGHT - p.textWidth(card.price), y + MartView.PRICE_DY, paper,
      card.poor and MC.red or COL.ink)
  end
  if picked then p.cursor(0, y + 8, MartView.hollow(menu)) end
end

-- The quantity panel.
MartView.PANEL = { x = 8, y = 78, w = 144, h = 61 }
function MartView.drawQuantity(menu, ctx)
  local p = P()
  local q = MartView.quantity(menu, ctx.premierCount)
  local G = love.graphics
  G.setColor(50 / 255, 50 / 255, 50 / 255, 0.5)
  G.rectangle("fill", 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  local b = MartView.PANEL
  local x0, y0, x1 = b.x, b.y, b.x + b.w - 1
  p.fill({ 60, 64, 80 }, x0 + 1, y0 + 2, b.w, b.h, 4)
  p.fill(COL.ink, x0, y0, b.w, b.h, 4)
  p.fill(COL.paper, x0 + 1, y0 + 1, b.w - 2, b.h - 2, 3)
  local item = menu.qtyItem or {}
  local def = menu.items and menu.items[item.id]
  if ctx.icon then ctx.icon(def, x0 + 4, y0 + 3, COL.paper, item) end
  p.text(q.name, x0 + 32, y0 + 6, COL.paper, COL.ink)
  SmallFont.print(q.unit, x0 + 32, y0 + 17, COL.grey)
  -- The count on its pill, between the arrows.
  local cx = x0 + 22
  p.colour(COL.ink)
  G.polygon("fill", cx - 4, y0 + 34, cx + 4, y0 + 34, cx, y0 + 30)
  G.polygon("fill", cx - 4, y0 + 49, cx + 4, y0 + 49, cx, y0 + 53)
  p.fill(COL.pickedGrey, x0 + 6, y0 + 36, 33, 12, 2)
  p.fill(COL.picked, x0 + 7, y0 + 37, 31, 10, 2)
  p.text("\xc3\x97" .. ("%02d"):format(q.qty), x0 + 10, y0 + 38, COL.picked, COL.ink)
  local right = x1 - 5
  SmallFont.print(MartView.TOTAL, right - SmallFont.width(MartView.TOTAL), y0 + 30, COL.grey)
  p.text(q.totalText, right - p.textWidth(q.totalText), y0 + 38, COL.paper, COL.ink)
  SmallFont.print(q.afterText, right - SmallFont.width(q.afterText), y0 + 50, q.short and MC.red or COL.grey)
  if q.bonus then SmallFont.print(q.bonus, x0 + 46, y0 + 30, MC.red) end
  G.setColor(1, 1, 1, 1)
end

-- The buy screen, in place of the engine's.
function MartView.draw(menu, ctx)
  local p = P()
  MartView.drawBar(menu)
  p.fill(COL.paper, 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  for k, entry in ipairs(MartView.cards(menu)) do MartView.drawCard(menu, entry, ctx, k == 1) end
  if (menu.scroll or 0) > 0 then p.arrow(0, MartView.CARD_Y + 1, true) end
  if (menu.scroll or 0) + MartView.ROWS < #(menu.entries or {}) then p.arrow(0, 140, false) end
  love.graphics.setColor(1, 1, 1, 1)
end

return MartView
