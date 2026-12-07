-- The bag's screen (docs/dev/bag-plan.md, PR 2).
--
-- The engine's PackMenu keeps the model (the rows, the cursor, the scroll,
-- the pockets, the submenus and every action); its panel, Crystal's pack
-- with Polished's art painted over it until this plan, is drawn by
-- ui/BagView.lua instead: the bar of pocket tiles and the cards.
--
--   PackMenu.drawPanel  replaced by BagView.draw, then the engine's text
--                       box at (0,12) only while a message or a question is
--                       up (the engine prints them in its description box,
--                       which the cards do not have; not SELECT's "Where
--                       should this be moved to?"), then the engine's own
--                       submenu, quantity and yes/no boxes
--   PackMenu.total      the rows alone, at least 1: no Cancel row (bag plan,
--   PackMenu.isCancel   decision 5; B closes the bag), and an empty pocket
--                       still has a cursor
--   PackMenu.rebuild    keeps the cursor on a row now that the row after the
--                       last is not Cancel
--   PackMenu.ensureVisible, PackMenu.stepCursor, PackMenu.update
--                       in the grid (PR 3): the scroll by rows of six, up
--                       and down a row, left and right a cell and the pocket
--                       at a row's end (not while SELECT moves an item)
--
-- The item icons are Polished's (ui/ItemIcon.lua), from the cache's
-- menu_gfx and summary_ui.  In a wild battle the Balls pocket shows CATCH
-- RATE's tags (ui/CatchRate.lua, BagView's ctx.rate); in a mart's SELL, the
-- price the clerk pays for one (pack.cartSellPrice, mart-plan.md PR 2).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.Pack"):gsub("ui%.Pack$", "")
local Pack = {}

-- The engine's text box for messages: TEXTBOX at (0,12), 20x6, its first
-- line at row 14 (PackGfx.DESCRIPTION_Y + 2).
Pack.MESSAGE_Y, Pack.MESSAGE_H = 12, 6

-- No Cancel row: the rows alone, at least one place for the cursor.
function Pack.total(menu)
  return math.max(1, #(menu.rows or {}))
end

-- The patches on PackMenu's model (no LOVE needed).
function Pack.patchModel(PackMenu)
  if PackMenu.cartBagModel then return end
  PackMenu.cartBagModel = true
  local BagView = require(ROOT .. "ui.BagView")
  local ensure = Patch.original(PackMenu, "ensureVisible")
  Patch.wrap(PackMenu, "ensureVisible", function(self, ...)
    if not BagView.isGrid(self) then return ensure(self, ...) end
    self.scroll = BagView.gridScroll(self.index or 1, self:total(), self.scroll)
  end)
  local step = Patch.original(PackMenu, "stepCursor")
  Patch.wrap(PackMenu, "stepCursor", function(self, delta, edge, ...)
    if not BagView.isGrid(self) then return step(self, delta, edge, ...) end
    self.index = BagView.gridStep(self.index or 1, #(self.rows or {}), delta)
    self:ensureVisible()
  end)
  local update = Patch.original(PackMenu, "update")
  Patch.wrap(PackMenu, "update", function(self, dt, ...)
    local input = self.game and self.game.input
    local free = self.switching or not (self.qtyState or self.message or self.confirm or self.submenu)
    if input and free and BagView.isGrid(self) then
      for _, side in ipairs({ { "left", -1 }, { "right", 1 } }) do
        if input:wasPressed(side[1]) then
          local next = BagView.gridSide(self.index or 1, #(self.rows or {}), side[2])
          if next then
            self.index = next
            self:ensureVisible()
            return
          end
          -- At a row's end: the engine's pocket change, but not mid-move.
          if self.switching then return end
        end
      end
    end
    return update(self, dt, ...)
  end)
  Patch.replace(PackMenu, "total", function(self) return Pack.total(self) end)
  Patch.replace(PackMenu, "isCancel", function() return false end)
  local rebuild = Patch.original(PackMenu, "rebuild")
  Patch.wrap(PackMenu, "rebuild", function(self, ...)
    local a, b = rebuild(self, ...)
    local total = Pack.total(self)
    if (self.index or 1) > total then self.index = total end
    if (self.index or 1) < 1 then self.index = 1 end
    if self.ensureVisible then self:ensureVisible() end
    return a, b
  end)
end

function Pack.apply(_mod, cache, Log)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local graphics = (load("menu_gfx") or {}).graphics or {}
  local summaryUi = load("summary_ui")
  local moves = load("moves") or {}
  local ItemIcon = require(ROOT .. "ui.ItemIcon")
  local BagView = require(ROOT .. "ui.BagView")
  local iconCtx = { cache = cache, graphics = graphics }
  local PackMenu = require("src.ui.gen2.PackMenu")
  local GbcPalette = require("src.render.GbcPalette")
  local Chrome = require("src.ui.gen2.Chrome")

  Pack.patchModel(PackMenu)

  -- An item's 24x24 icon at (x, y), its clear pixels in the row's paper.
  -- A menu_gfx icon by label in two colours ({ r, g, b } each), the same way.
  local function iconLabel(label, pair, x, y, paper)
    local img = label and pair and ItemIcon.image(iconCtx, label)
    if not img then return end
    local colors = { paper, pair[1], pair[2], ItemIcon.BLACK }
    local G = love.graphics
    G.setColor(1, 1, 1, 1)
    local function body() G.draw(img, x, y) end
    if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
  end
  local function icon(def, x, y, paper)
    local found = def and ItemIcon.lookup(summaryUi, moves, def)
    local img = found and ItemIcon.image(iconCtx, found.label)
    if not img then return end
    local colors = { paper, found.colors[2], found.colors[3], found.colors[4] }
    local G = love.graphics
    G.setColor(1, 1, 1, 1)
    local function body() G.draw(img, x, y) end
    if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
  end
  -- CATCH RATE (ui/CatchRate.lua): a ball's chance on its card and cell.
  local Options = require(ROOT .. "Options")
  local CatchRate = require(ROOT .. "ui.CatchRate")
  -- In a mart, the sell price for one (ui/MartView.lua, MartView.sellTag).
  local function rate(menu)
    local mode = Options.current("catchRate")
    local open = mode ~= "off" and CatchRate.openNow() or nil
    return CatchRate.forMenu(menu, mode, open) or menu.cartSellPrice
  end
  local ctx = { icon = icon, log = Log and Log.say, rate = rate }
  -- For the screens that show an item's icon outside the bag (the Candy
  -- Jar's cards, ui/CandyJar.lua).
  Pack.icon, Pack.iconLabel = icon, iconLabel

  Patch.replace(PackMenu, "drawPanel", function(self)
    BagView.draw(self, ctx)
    -- Not while SELECT moves an item: its question would hide the rows the
    -- cursor walks over, and the hollow cursor says it.
    if not self.switching and (self.message or (self.confirm and self.confirm.prompt)) then
      Chrome.box(0, Pack.MESSAGE_Y, 20, Pack.MESSAGE_H)
      self:drawDescription(Pack.MESSAGE_Y + 2)
    end
    self:drawOverlays()
    love.graphics.setColor(1, 1, 1, 1)
  end)
  if Log then Log.say("pack: the cart's bag (the pocket bar, the cards)") end
  return true
end

return Pack
