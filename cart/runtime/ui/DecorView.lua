-- The bedroom PC's decorations, drawn in the options' rows (docs/dev/
-- services-plan.md, PR 2).
--
-- The engine's DecorationMenu keeps the model: the kinds you own, one
-- kind's rows, the side question for ornaments, the lines, and the room.
-- This module draws a full screen with two levels:
--
--   the kinds   a coloured tile per kind (grey when none of it is set up),
--               its name, how many you own; the footer names what is in the
--               room for the picked kind, or "Nothing"
--   a list      the kind's decorations, "In room" on the one set up, and
--               "Put it away" last; the footer says what picking the row
--               does
--
-- No Exit and no Cancel row (decision 10): B goes back, as in the bag.  The
-- side question and Mom's lines are the engine's boxes, over the list.
--
-- The pure parts (the kinds, the rows, the footer) work without LOVE, for
-- the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.DecorView"):gsub("ui%.DecorView$", "")
local BagView = require(ROOT .. "ui.BagView")
local SmallFont = require(ROOT .. "ui.SmallFont")

local DecorView = {}

DecorView.TITLE = "Decoration"
DecorView.IN_ROOM = "In the room"
DecorView.TAG = "In room"
DecorView.NOTHING = "Nothing"
DecorView.TOP, DecorView.ROW_H, DecorView.FOOT_Y = 22, 15, 128
DecorView.ROWS = 7
-- The kinds' colours, in the cart's category order (Decorations.lua).
DecorView.KIND_COLOURS = {
  { 232, 104, 152 }, { 48, 112, 208 }, { 72, 160, 72 }, { 240, 128, 32 },
  { 136, 88, 200 }, { 40, 160, 168 }, { 216, 56, 48 },
}
DecorView.COLOURS = { off = { 176, 184, 200 }, green = { 40, 168, 72 }, well = { 236, 240, 246 } }

-- The engine's model, with the names it needs: `K` = { Decorations (the
-- engine's src.core.gen2.Decorations), label(category) }.

-- The slots a category fills, from its PUT IT AWAY row's action.
function DecorView.slots(K, category)
  local attr = K.Decorations.attributes(category.id)
  local action = attr and attr.action and K.Decorations.ACTIONS[attr.action]
  if not action then return {} end
  if action.ornament then return { "leftOrnament", "rightOrnament" } end
  return { action.slot }
end

-- What is set up from a category: the decorations' ids, in slot order.
function DecorView.placed(K, state, category)
  local members = {}
  for _, id in ipairs(category.members or {}) do members[id] = true end
  local out = {}
  for _, slot in ipairs(DecorView.slots(K, category)) do
    local id = state and state[slot]
    if id and id ~= 0 and members[id] then out[#out + 1] = id end
  end
  return out
end

-- The names of what is set up, "A and B", or nil.
function DecorView.placedText(K, state, category)
  local names = {}
  for _, id in ipairs(DecorView.placed(K, state, category)) do names[#names + 1] = K.Decorations.name(id) end
  if #names == 0 then return nil end
  return table.concat(names, " and ")
end

-- The kinds: { label, owned, placed (text or nil), picked, colour (index) }.
function DecorView.kinds(menu, K)
  local out = {}
  for i, category in ipairs(menu.categories or {}) do
    local rows = K.Decorations.rows(menu.events, category)
    local order = 1
    for j, c in ipairs(K.Decorations.CATEGORIES) do if c == category or c.id == category.id then order = j end end
    out[i] = { label = K.label(category), owned = math.max(0, #rows - 2),
      placed = DecorView.placedText(K, menu.state, category), picked = i == menu.index, colour = order }
  end
  return out
end

-- One kind's rows: { id, label, inRoom, putAway, picked }.  The engine's
-- Cancel row (0) is gone (DecorView.patchModel).
function DecorView.items(menu, K)
  local out = {}
  local placed = {}
  for _, id in ipairs(DecorView.placed(K, menu.state, menu.category or {})) do placed[id] = true end
  for i, id in ipairs(menu.rows or {}) do
    if id ~= 0 then
      local putAway = menu.category and id == menu.category.id
      out[#out + 1] = { id = id, label = K.Decorations.name(id), inRoom = placed[id] or false,
        putAway = putAway or false, picked = i == menu.index }
    end
  end
  return out
end

DecorView.SETS_UP = "Sets it up in the room."
DecorView.REPLACES = "Replaces the %s."
DecorView.PUTS_AWAY = "Puts away the %s."
DecorView.NOTHING_OUT = "Nothing to put away."
DecorView.ALREADY = "It's in the room already."
DecorView.SIDE = "Asks which side it goes on."

-- The footer of a list: what picking the row does.
function DecorView.footer(menu, K, row)
  if not row then return "" end
  local current = DecorView.placedText(K, menu.state, menu.category or {})
  if row.putAway then
    return current and DecorView.PUTS_AWAY:format(current) or DecorView.NOTHING_OUT
  end
  local slots = DecorView.slots(K, menu.category or {})
  if #slots > 1 then return DecorView.SIDE end
  if row.inRoom then return DecorView.ALREADY end
  if current then return DecorView.REPLACES:format(current) end
  return DecorView.SETS_UP
end

-- The model's changes, on the engine's class: no Cancel row in a list; the
-- kinds' Exit row is never landed on (the cursor wraps past it); back from
-- a list, the cursor is on the kind it came from.
function DecorView.patchModel(Menu, Patch)
  local openCategory = Patch.original(Menu, "openCategory")
  Patch.wrap(Menu, "openCategory", function(self, category)
    local from = self.index
    local r = openCategory(self, category)
    if self.mode == "items" and self.rows then
      if self.rows[#self.rows] == 0 then self.rows[#self.rows] = nil end
      self.cartKindIndex = from
    end
    return r
  end)
  local update = Patch.original(Menu, "update")
  Patch.wrap(Menu, "update", function(self, ...)
    local mode, index = self.mode, self.index
    local r = update(self, ...)
    if self.done then return r end
    if self.mode == "category" and mode == "items" and self.cartKindIndex then
      self.index = math.min(self.cartKindIndex, #self.categories)
    elseif self.mode == "category" and mode == "category" and self.index == #self.categories + 1 then
      -- The Exit row: up from the first wraps to the last kind, down from
      -- the last to the first.
      self.index = index == 1 and #self.categories or 1
    end
    if self.mode == "category" and #self.categories > 0 then
      self.index = math.max(1, math.min(self.index, #self.categories))
    end
    return r
  end)
end

-- The window of rows in view: the first row's index.
function DecorView.scroll(index, count, prev)
  local s = prev or 0
  if index - 1 < s then s = index - 1 end
  if index > s + DecorView.ROWS then s = index - DecorView.ROWS end
  return math.max(0, math.min(s, math.max(0, count - DecorView.ROWS)))
end

-- ------------------------------------------------------------ drawing

local COL = BagView.COLOURS
local DC = DecorView.COLOURS
local function P() return BagView.paint end

local function bar(label, colour, right)
  local p = P()
  p.fill(COL.bar, 0, 0, BagView.W, BagView.BAR_H)
  p.fill(COL.barRule, 0, BagView.BAR_H - 1, BagView.W, 1)
  local w = BagView.NAME_DX + SmallFont.width(label) + 5
  BagView.drawTile("LAMP", BagView.BAR_X, BagView.TILE_Y, w, true, colour, label)
  if right then SmallFont.print(right, BagView.RIGHT - SmallFont.width(right), 6, COL.dimGlyph) end
end

local function footer(left, text)
  local p = P()
  local y = DecorView.FOOT_Y
  p.fill(DC.well, 0, y, BagView.W, BagView.H - y)
  p.fill(COL.grey, 0, y, BagView.W, 1)
  local x = 6
  if left then
    SmallFont.print(left, x, y + 5, COL.grey)
    x = x + SmallFont.width(left) + 5
  end
  SmallFont.print(SmallFont.fit(text, BagView.W - x - 4), x, y + 5, left and COL.ink or COL.grey)
end

local function rowBack(i, y, picked)
  local p = P()
  if picked then p.fill(COL.picked, 0, y, BagView.W, DecorView.ROW_H)
  elseif i > 1 then p.fill(COL.rule, 8, y, BagView.W - 16, 1) end
end

function DecorView.drawKinds(menu, K)
  local p = P()
  local kinds = DecorView.kinds(menu, K)
  bar(DecorView.TITLE, nil, #kinds > 0 and ("%d/%d"):format(menu.index or 1, #kinds) or nil)
  menu.cartScroll = DecorView.scroll(menu.index or 1, #kinds, menu.cartScroll)
  local picked
  for k = 1, DecorView.ROWS do
    local i = menu.cartScroll + k
    local kind = kinds[i]
    if not kind then break end
    local y = DecorView.TOP + (k - 1) * DecorView.ROW_H
    rowBack(k, y, kind.picked)
    local colour = kind.placed and DecorView.KIND_COLOURS[kind.colour] or DC.off
    p.fill(colour, 8, y + 2, 12, 11, 3)
    local img = require(ROOT .. "ui.BagIcons").image("LAMP")
    if img then
      p.colour(COL.white)
      love.graphics.draw(img, 9, y + 2)
    end
    p.text(kind.label, 26, y + 4, kind.picked and COL.picked or COL.paper, COL.ink)
    local n = tostring(kind.owned)
    SmallFont.print(n, 148 - SmallFont.width(n), y + 4, kind.picked and COL.pickedGrey or COL.grey)
    SmallFont.print("\xe2\x80\xba", 152, y + 4, COL.grey)
    if kind.picked then picked = kind end
  end
  footer(DecorView.IN_ROOM, picked and picked.placed or DecorView.NOTHING)
end

function DecorView.drawItems(menu, K)
  local p = P()
  local rows = DecorView.items(menu, K)
  local order = 1
  for j, c in ipairs(K.Decorations.CATEGORIES) do if c == menu.category or c.id == menu.category.id then order = j end end
  bar(K.label(menu.category), DecorView.KIND_COLOURS[order], ("%d/%d"):format(menu.index or 1, #rows))
  menu.cartScroll = DecorView.scroll(menu.index or 1, #rows, menu.cartScroll)
  local picked
  for k = 1, DecorView.ROWS do
    local row = rows[menu.cartScroll + k]
    if not row then break end
    local y = DecorView.TOP + (k - 1) * DecorView.ROW_H
    rowBack(k, y, row.picked)
    local paper = row.picked and COL.picked or COL.paper
    p.text(row.label, 10, y + 4, paper, row.putAway and COL.grey or COL.ink)
    if row.inRoom then
      local w = SmallFont.width(DecorView.TAG) + 6
      p.fill(DC.green, 155 - w, y + 3, w, 9, 2)
      SmallFont.print(DecorView.TAG, 158 - w, y + 4, COL.white)
    end
    if row.picked then
      p.cursor(0, y + 4, menu.mode ~= "items" or menu.pages ~= nil)
      picked = row
    end
  end
  footer(nil, DecorView.footer(menu, K, picked))
end

function DecorView.draw(menu, K)
  P().fill(COL.paper, 0, 0, BagView.W, BagView.H)
  if menu.mode == "category" then DecorView.drawKinds(menu, K) else DecorView.drawItems(menu, K) end
  love.graphics.setColor(1, 1, 1, 1)
end

-- ------------------------------------------------------------ the patch

function DecorView.apply(Patch, Log)
  local ok, Menu = Patch.require("src.ui.gen2.DecorationMenu")
  if not (ok and type(Menu) == "table" and Menu.drawPanel) then
    if Log then Log.say("decorations: no DecorationMenu in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local RomText = require("src.core.RomText")
  local Engine = require("src.core.gen2.Decorations")
  DecorView.patchModel(Menu, Patch)
  local function K(menu)
    local data = menu.game and menu.game.data
    return { Decorations = Engine, label = function(category)
      local key = Menu.CATEGORY_LABELS[category.id]
      return key and RomText(data, key) or "?"
    end }
  end
  local new = Patch.original(Menu, "new")
  Patch.wrap(Menu, "new", function(...)
    local self = new(...)
    self.isOpaque = true
    return self
  end)
  -- The engine's drawPanel draws only the side box and the lines when it
  -- is told the mode is none of its lists.
  local drawPanel = Patch.original(Menu, "drawPanel")
  local function draw(self)
    DecorView.draw(self, K(self))
    if self.mode == "side" or self.pages then
      local mode = self.mode
      if mode ~= "side" then self.mode = "cart" end
      drawPanel(self)
      self.mode = mode
    end
  end
  Patch.replace(Menu, "drawPanel", draw)
  Patch.add(Menu, "drawWidescreen", function(self, winW, winH)
    Chrome.withPanel(winW, winH, COL.paper[1] / 255, COL.paper[2] / 255, COL.paper[3] / 255,
      function() draw(self) end)
  end)
  if Log then Log.say("decorations: the kinds and their lists in the options' rows") end
  return true
end

return DecorView
