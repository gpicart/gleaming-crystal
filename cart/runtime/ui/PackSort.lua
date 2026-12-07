-- Sorting a pocket of the bag.
--
-- Not Polished's.  START in the bag (the pack's joypad does nothing with it:
-- SELECT is Polished's item shuffle, engine/items/pack.asm .select, which
-- the engine has as PackMenu.armSwitch) opens a small menu in the place
-- and the shape of the item submenu:
--
--   Name   the pocket by name
--   Qty    by quantity, most first, then by name
--   Type   the ITEM pocket: the evolution items first (the stones and the
--          trade items, every item a species row evolves with), then the
--          rest, each group by name; in the other pockets Type is Name.
--          The held items, its first group before, have their own pocket
--          (Items.isHeld, docs/dev/bag-plan.md)
--   View   the bag's other view, cards or grid (docs/dev/bag-plan.md,
--          PR 3), kept in the save (save.gleamingBagView), the same for
--          every pocket
--   Quit
--
-- The submenu box is four letters wide, so the plan's AMOUNT is Qty and its
-- CANCEL is Quit (the item submenu's own word).  The KEY ITEMS pocket
-- offers Name, View and Quit, HELD ITEMS Name, Qty, View and Quit;
-- the TM/HM pocket is in number order already and offers View and Quit,
-- with Need (or Have) first when the TM Radar is in the bag (TmRadar.lua).  The sort
-- rewrites the pocket's rows in wBagItems' order (save.bagOrder), the same
-- list SELECT's shuffle rewrites, at the positions the pocket's rows had, so
-- the other pockets do not move.  The cursor goes back to the first row.  In
-- battle the pack is the same screen (PackMenu with `battle`), so START
-- sorts there too.
--
-- Mechanism (patches, docs/dev/cart-seams.md): PackMenu.update (START
-- opens the menu) and PackMenu.chooseSubmenu (the menu's rows); the menu is
-- the engine's own submenu (its box, cursor and keys).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.PackSort"):gsub("ui%.PackSort$", "")

local PackSort = {}

-- In Polished's mixed case, as the item submenu's Use, Give, Toss, Quit.
PackSort.ROWS = { "Name", "Qty", "Type", "View", "quit" }
PackSort.KEY_ROWS = { "Name", "View", "quit" }
PackSort.HELD_ROWS = { "Name", "Qty", "View", "quit" }
PackSort.TM_ROWS = { "View", "quit" }
PackSort.MODE = { Name = "name", Qty = "amount", Type = "type" }

-- The order of `ids` for `mode`.  info: { name(id), count(id), group(id) }.
function PackSort.sorted(ids, mode, info)
  local out = {}
  for i, id in ipairs(ids) do out[i] = id end
  local function name(id) return tostring(info.name(id) or id):upper() end
  local function byName(a, b)
    local na, nb = name(a), name(b)
    if na ~= nb then return na < nb end
    return tostring(a) < tostring(b)
  end
  local cmp = byName
  if mode == "amount" then
    cmp = function(a, b)
      local ca, cb = info.count(a) or 0, info.count(b) or 0
      if ca ~= cb then return ca > cb end
      return byName(a, b)
    end
  elseif mode == "type" and info.group then
    cmp = function(a, b)
      local ga, gb = info.group(a) or math.huge, info.group(b) or math.huge
      if ga ~= gb then return ga < gb end
      return byName(a, b)
    end
  end
  table.sort(out, cmp)
  return out
end

-- Sorts the rows of `order` whose id `inPocket(id)` says, in place, keeping
-- the positions the pocket's rows had.  Returns how many rows moved.
function PackSort.sortOrder(order, inPocket, mode, info)
  local at, ids = {}, {}
  for i, id in ipairs(order) do
    if inPocket(id) then
      at[#at + 1] = i
      ids[#ids + 1] = id
    end
  end
  local sorted = PackSort.sorted(ids, mode, info)
  local moved = 0
  for k, i in ipairs(at) do
    if order[i] ~= sorted[k] then moved = moved + 1 end
    order[i] = sorted[k]
  end
  return moved
end

-- The evolution items: every item a species row evolves with (a stone, a
-- trade item used like one), the Linking Cord's rows aside.
function PackSort.evolutionItems(pokemon)
  local Evolutions = require(ROOT .. "Evolutions")
  local out = {}
  for _, def in pairs(pokemon or {}) do
    for _, row in ipairs(type(def) == "table" and def.evolutions or {}) do
      if row.item and (row.method == "EVOLVE_ITEM" or row.method == "EVOLVE_TRADE")
          and row.item ~= Evolutions.LINKING_CORD then
        out[row.item] = true
      end
    end
  end
  return out
end

PackSort.state = { evolution = nil }

-- The menu's rows for a pocket.  menu: the PackMenu, for the TM Radar's
-- row (Need on the owned list, Have on the missing one).
function PackSort.rowsFor(pocketId, menu)
  if pocketId == "TM_HM" then
    local Radar = require(ROOT .. "TmRadar")
    if menu and Radar.on(menu.save) then
      return { menu.cartMissing and Radar.HAVE or Radar.NEED, "View", "quit" }
    end
    return PackSort.TM_ROWS
  end
  if pocketId == "KEY_ITEM" then return PackSort.KEY_ROWS end
  if pocketId == "HELD" then return PackSort.HELD_ROWS end
  return PackSort.ROWS
end

function PackSort.sortPack(menu, label)
  local mode = PackSort.MODE[label]
  if not mode then return 0 end
  local pocket = menu:pocket().id
  if mode == "type" and pocket ~= "ITEM" then mode = "name" end
  local Bag = require("src.inventory.Bag")
  local save = menu.save
  if not save then return 0 end
  -- Cap's bag tip is found (Tips.lua).
  pcall(function() require(ROOT .. "Tips").use(save, "sort") end)
  local order = Bag.order(save, menu.bagData)
  local items = menu.items or {}
  local game = menu.game
  if not PackSort.state.evolution then
    PackSort.state.evolution = PackSort.evolutionItems(game and game.data and game.data.pokemon)
  end
  local evolution = PackSort.state.evolution
  local moved = PackSort.sortOrder(order, function(id)
    local n = tonumber(save.inventory and save.inventory[id]) or 0
    return n > 0 and menu:pocketOf(id) == pocket
  end, mode, {
    name = function(id) local def = items[id] return def and def.name or id end,
    count = function(id) return tonumber(save.inventory[id]) or 0 end,
    group = function(id)
      if evolution[id] then return 1 end
      return 2
    end,
  })
  menu:rebuild()
  menu.index, menu.scroll = 1, 0
  if menu.ensureVisible then menu:ensureVisible() end
  menu:storeCursor()
  return moved
end

-- START > View: the other view, the cursor kept on its item.
function PackSort.switchView(menu)
  require(ROOT .. "ui.BagView").toggle(menu.save)
  if menu.ensureVisible then menu:ensureVisible() end
  menu:storeCursor()
end

function PackSort.patch(PackMenu)
  if PackMenu.cartPackSortPatched then return end
  PackMenu.cartPackSortPatched = true
  -- v0.4.7 reads a submenu row's word from events.lua's packSubmenu and
  -- stops on any other id: the sort's rows are their own words.
  local submenuLabel = PackMenu.submenuLabel
  if submenuLabel then
    Patch.replace(PackMenu, "submenuLabel", function(self, id)
      if self.submenu and self.submenu.cartSort and id ~= "quit" then return id end
      return submenuLabel(self, id)
    end)
  end
  local update = Patch.original(PackMenu, "update")
  Patch.wrap(PackMenu, "update", function(self, dt)
    local input = self.game and self.game.input
    if input and input:wasPressed("start") and not (self.staleRows or self.qtyState or self.switching
        or self.message or self.confirm or self.submenu or self.tutorial) then
      local rows = PackSort.rowsFor(self:pocket().id, self)
      if rows then
        self:playSfx("Sfx_ReadText2")
        self:storeCursor()
        self.submenu = { rows = rows, index = 1, cartSort = true }
        return
      end
    end
    return update(self, dt)
  end)
  local choose = Patch.original(PackMenu, "chooseSubmenu")
  Patch.wrap(PackMenu, "chooseSubmenu", function(self)
    local menu = self.submenu
    if menu and menu.cartSort then
      local label = menu.rows[menu.index]
      self:closeSubmenu()
      local Radar = require(ROOT .. "TmRadar")
      if label == "View" then
        PackSort.switchView(self)
      elseif label == Radar.NEED or label == Radar.HAVE then
        Radar.show(self, label == Radar.NEED)
      elseif label ~= "quit" then
        PackSort.sortPack(self, label)
      end
      return
    end
    return choose(self)
  end)
end

function PackSort.apply(_mod, Log)
  PackSort.patch(require("src.ui.gen2.PackMenu"))
  if Log then Log.say("pack: START sorts a pocket (Name, Qty, Type)") end
end

return PackSort
