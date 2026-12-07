-- The item PC's Withdraw and Toss lists, as the bag's cards
-- (docs/dev/last-screens-plan.md, "The item PC").
--
-- The engine's ItemPcMenu keeps the model: the rows (one per stack), the
-- cursor, its four-row window and scroll, the Cancel row, SELECT's move,
-- the quantity box, the yes/no and the messages.  This module replaces only
-- ItemPcMenu.drawList, the list it draws in those two phases:
--
--   the bar    the bag's dark bar: an "Item PC" tile, a green "Withdraw" or
--              red "Toss" tag, and the stacks in use ("5/50") at the right
--   the cards  the engine's four rows as ui/BagView.lua's cards from y 21:
--              the icon, the name, the count, the description; the Cancel
--              row a card with its name alone
--
-- The engine's drawPanel still draws its quantity box, its yes/no and its
-- text box over the bottom after the list, only while one is up, the way
-- the bag does.  The menus (the rows, Deposit through the bag, the Mystery
-- Gift and Guide rows) are not touched.  Pure but for the drawing.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PcItemsView"):gsub("ui%.PcItemsView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local PcItemsView = {}

PcItemsView.VISIBLE = 4
PcItemsView.CAPACITY = 50
PcItemsView.TAGS = { withdraw = { label = "Withdraw", colour = { 48, 168, 72 } },
  toss = { label = "Toss", colour = { 216, 72, 56 } } }
PcItemsView.CANCEL = "Cancel"

-- The cards in view: { index, row, y, picked, cancel } for the engine's
-- four places (its scroll as it is), the Cancel row after the last stack.
function PcItemsView.cards(menu)
  local out = {}
  local rows = menu.rows or {}
  local total = #rows + 1
  for k = 1, PcItemsView.VISIBLE do
    local i = (menu.scroll or 0) + k
    if i > total then break end
    local row = rows[i]
    local cancel = row == nil
    if cancel then row = { id = "CANCEL", name = menu.cancelLabel or PcItemsView.CANCEL, showCount = false } end
    out[#out + 1] = { index = i, row = row, cancel = cancel, y = BagView.CARD_Y + (k - 1) * BagView.CARD_H,
      picked = i == menu.listIndex }
  end
  return out
end

-- The bar: { tile, tag = { label, colour }, count }.
function PcItemsView.bar(menu)
  local cap = menu.capacity or PcItemsView.CAPACITY
  return { tile = "ITEM_PC", tag = PcItemsView.TAGS[menu.phase] or PcItemsView.TAGS.withdraw,
    count = ("%d/%d"):format(#(menu.rows or {}), cap) }
end

-- ------------------------------------------------------------ drawing

function PcItemsView.draw(menu, ctx)
  local P = BagView.paint
  local C = BagView.COLOURS
  local bar = PcItemsView.bar(menu)
  P.fill(C.bar, 0, 0, BagView.W, BagView.BAR_H)
  P.fill(C.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  local name = "Item PC"
  local tw = BagView.NAME_DX + SmallFont.width(name) + 4
  BagView.drawTile(bar.tile, BagView.BAR_X, BagView.TILE_Y, tw, true)
  local tagW = SmallFont.width(bar.tag.label) + 8
  local tx = BagView.BAR_X + tw + 4
  P.fill(bar.tag.colour, tx, BagView.TILE_Y + 1, tagW, BagView.TILE_H - 2, 4)
  SmallFont.print(bar.tag.label, tx + 4, BagView.TILE_Y + 3, C.white)
  SmallFont.print(bar.count, BagView.RIGHT - SmallFont.width(bar.count), BagView.TILE_Y + 3, C.dimGlyph)
  P.fill(C.paper, 0, BagView.BAR_H, BagView.W, BagView.H - BagView.BAR_H)
  -- BagView's cards read the bag's fields; the PC's names differ.
  local view = { items = menu.items, game = menu.game, switching = menu.switching, qtyState = menu.qtyState,
    confirm = menu.confirm, message = menu.message, rows = menu.rows }
  for k, entry in ipairs(PcItemsView.cards(menu)) do
    BagView.drawCard(view, entry, entry.cancel and {} or ctx, k == 1, "ITEM")
  end
  if (menu.scroll or 0) > 0 then P.arrow(0, BagView.CARD_Y + 1, true) end
  if (menu.scroll or 0) + PcItemsView.VISIBLE < #(menu.rows or {}) + 1 then
    P.arrow(0, BagView.CARD_Y + PcItemsView.VISIBLE * BagView.CARD_H + 2, false)
  end
  love.graphics.setColor(1, 1, 1, 1)
end

function PcItemsView.apply(Patch, Log)
  local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
  local Pack = require(ROOT .. "ui.Pack")
  local ctx = { log = Log and Log.say }
  ctx.icon = function(...) if Pack.icon then return Pack.icon(...) end end
  Patch.replace(ItemPcMenu, "drawList", function(self)
    self.capacity = ItemPcMenu.PC_ITEM_CAPACITY
    PcItemsView.draw(self, ctx)
  end)
  -- Left and right turn a page of Withdraw and Toss (ui/PageJump.lua),
  -- also while SELECT moves a stack; the quantity box keeps them.
  local PageJump = require(ROOT .. "ui.PageJump")
  local update = Patch.original(ItemPcMenu, "update")
  Patch.wrap(ItemPcMenu, "update", function(self, ...)
    local input = self.game and self.game.input
    local listing = (self.phase == "withdraw" or self.phase == "toss")
      and not (self.message or self.qtyState or self.confirm or self.repeatSfx)
    if input and listing then
      local dir = PageJump.dir(function(k) return input:wasPressed(k) end)
      if dir then
        local to, scroll = PageJump.step(self.listIndex, self.scroll, self:listTotal(), PcItemsView.VISIBLE, dir)
        if to then self.listIndex, self.scroll = to, scroll end
        return
      end
    end
    return update(self, ...)
  end)
  if Log then Log.say("item PC: Withdraw and Toss as the bag's cards") end
  return true
end

return PcItemsView
