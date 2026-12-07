-- The TM Radar: the TMs I am missing and where they are
-- (docs/dev/tm-finder-plan.md, PR 2).
--
-- Not Polished's.  With the TM Radar (Bugsy's gift, InfoUnlocks.lua) or
-- INFO All, the TM/HM pocket's START menu has a row that switches the
-- pocket between the TMs I hold and the ones I lack.  The submenu box is
-- four letters wide (ui/PackSort.lua), so the rows are Need (the missing
-- list) and Have (back to the owned one).
--
--   * A row per missing TM, in number order: the machine's number and move
--     in grey, and under it the best source (TmSources.lua) in the small
--     font, "Route 34 - Ball", then the move's description.
--   * A on a row opens a box with every source, one a line; A or B closes
--     it.  Nothing can be used or given from the list.
--   * A source in Kanto or on the islands reads "In Kanto" until the save
--     has entered a map of Kanto (Visited.lua); INFO All shows every place.
--   * HMs are left out (decision 9).
--
-- Mechanism (patches, docs/dev/cart-seams.md): PackMenu.rebuild (the
-- missing rows in place of the owned ones), PackMenu.update (A's box) and
-- PackMenu.switchPocket (leaving the pocket goes back to the owned list).
-- Using the TM Radar from the Key Items pocket (`item.use`) turns to the
-- TM/HM pocket with the missing list already open.
-- The START rows are ui/PackSort.lua's, the drawing ui/BagView.lua's.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TmRadar"):gsub("TmRadar$", "")

local TmRadar = {}

TmRadar.ITEM = "TM_RADAR"
TmRadar.NEED, TmRadar.HAVE = "Need", "Have"
TmRadar.TITLE = "Missing"
TmRadar.HIDDEN = "In Kanto"
TmRadar.ALL_FOUND = "Every TM is yours"
TmRadar.NOWHERE = "?"

local function InfoUnlocks() return require(ROOT .. "InfoUnlocks") end
local function TmSources() return require(ROOT .. "TmSources") end

-- Whether the list is offered: the TM Radar, or INFO All.
function TmRadar.on(save)
  return InfoUnlocks().has(save, TmRadar.ITEM)
end

-- Whether Kanto's and the islands' places are told: INFO All, or a map of
-- Kanto entered (save.gleamingVisited, by the maps' landmarks).
function TmRadar.kantoOpen(save, maps)
  if InfoUnlocks().all(save) then return true end
  local visited = type(save) == "table" and save.gleamingVisited
  if type(visited) ~= "table" then return false end
  local region = TmSources().region
  for id in pairs(visited) do
    local map = type(maps) == "table" and maps[id]
    if type(map) == "table" and region(map.landmark) == "kanto" then return true end
  end
  return false
end

-- A source's place and kind, Kanto's place hidden while `kanto` is false.
function TmRadar.parts(source, kanto)
  local tail = TmSources().tail(source)
  if not kanto and (source.region == "kanto" or source.region == "islands") then return TmRadar.HIDDEN, tail end
  return source.place or TmRadar.NOWHERE, tail
end

function TmRadar.line(source, kanto)
  if type(source) ~= "table" then return TmRadar.NOWHERE end
  local place, tail = TmRadar.parts(source, kanto)
  return place .. " - " .. tail
end

local function owned(save, id)
  local inv = type(save) == "table" and save.inventory
  return type(inv) == "table" and (tonumber(inv[id]) or 0) > 0
end

-- The missing TMs as the pocket's rows, in number order.  items: the
-- item records (PackMenu.items); sources: TmSources.build's table;
-- moveLabel(moveId) the move's name.
function TmRadar.rows(save, items, sources, kanto, moveLabel)
  local ids = {}
  for id, def in pairs(items or {}) do
    if type(def) == "table" and def.pocket == "TM_HM" and tostring(id):find("^TM_") and tonumber(def.tmNumber)
        and not owned(save, id) then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids, function(a, b) return tonumber(items[a].tmNumber) < tonumber(items[b].tmNumber) end)
  local rows = {}
  for i, id in ipairs(ids) do
    local def = items[id]
    local best = TmSources().best(sources, id)
    rows[i] = {
      id = id, count = 0, name = def.name,
      teaches = moveLabel and moveLabel(def.teaches) or def.teaches,
      tmNumber = def.tmNumber, tmhmLabel = ("%02d"):format(tonumber(def.tmNumber)),
      showCount = false, cartMissing = true,
      source = best and TmRadar.line(best, kanto) or TmRadar.NOWHERE,
    }
  end
  return rows
end

-- The box of a row: { title, number, entries = { { place, kind } } }, the
-- same place and kind told once.
function TmRadar.box(row, items, sources, kanto)
  local def = (items or {})[row.id] or {}
  local out = { title = row.teaches or row.name or row.id, number = def.tmLabel or def.name, entries = {} }
  local seen = {}
  for _, source in ipairs(TmSources().of(sources, row.id)) do
    local place, kind = TmRadar.parts(source, kanto)
    local key = place .. "\0" .. kind
    if not seen[key] then
      seen[key] = true
      out.entries[#out.entries + 1] = { place = place, kind = kind }
    end
  end
  return out
end

-- ------------------------------------------------------------ the menu

local function game(menu) return menu and menu.game end

local function maps(menu)
  local g = game(menu)
  return g and g.data and g.data.gen2Maps
end

local function sourcesOf(menu)
  return TmSources().fromGame(game(menu))
end

-- Switches `menu` (a PackMenu on the TM/HM pocket) to the missing list
-- (on) or back to the owned one.
function TmRadar.show(menu, on)
  menu.cartMissing = on and true or nil
  menu.index, menu.scroll = 1, 0
  menu:rebuild()
  if menu.storeCursor then menu:storeCursor() end
end

-- PackMenu.rebuild's rows for the missing list (nil when it is not shown).
function TmRadar.rebuilt(menu)
  if not menu.cartMissing then return nil end
  if menu:pocket().id ~= "TM_HM" or not TmRadar.on(menu.save) then
    menu.cartMissing = nil
    return nil
  end
  local kanto = TmRadar.kantoOpen(menu.save, maps(menu))
  menu.rows = TmRadar.rows(menu.save, menu.items, sourcesOf(menu), kanto, function(id) return menu:moveLabel(id) end)
  menu.index = math.max(1, math.min(menu.index or 1, #menu.rows))
  if menu.ensureVisible then menu:ensureVisible() end
  return menu.rows
end

-- A on a missing row: its box.
function TmRadar.openBox(menu)
  local row = menu.rows and menu.rows[menu.index]
  if not (row and row.cartMissing) then return false end
  local kanto = TmRadar.kantoOpen(menu.save, maps(menu))
  menu.cartSourcesBox = TmRadar.box(row, menu.items, sourcesOf(menu), kanto)
  return true
end

local function busy(menu)
  return menu.staleRows or menu.qtyState or menu.switching or menu.message or menu.confirm or menu.submenu
end

function TmRadar.patch(PackMenu)
  if PackMenu.cartTmRadarPatched then return end
  PackMenu.cartTmRadarPatched = true
  local rebuild = Patch.original(PackMenu, "rebuild")
  Patch.wrap(PackMenu, "rebuild", function(self, ...)
    local a, b = rebuild(self, ...)
    TmRadar.rebuilt(self)
    return a, b
  end)
  local switchPocket = Patch.original(PackMenu, "switchPocket")
  Patch.wrap(PackMenu, "switchPocket", function(self, ...)
    self.cartMissing, self.cartSourcesBox = nil, nil
    return switchPocket(self, ...)
  end)
  local update = Patch.original(PackMenu, "update")
  Patch.wrap(PackMenu, "update", function(self, dt)
    local input = self.game and self.game.input
    if input and self.cartSourcesBox then
      if input:wasPressed("a") or input:wasPressed("b") then
        self:playSfx("Sfx_ReadText2")
        self.cartSourcesBox = nil
      end
      return
    end
    if input and self.cartMissing and input:wasPressed("a") and not busy(self) then
      if TmRadar.openBox(self) then self:playSfx("Sfx_ReadText2") end
      return
    end
    return update(self, dt)
  end)
end

-- The TM Radar used from the bag: the TM/HM pocket, on the missing list.
-- Answers false when the pack has no TM/HM pocket.
function TmRadar.openFrom(pack)
  local start = pack.pocketIndex
  local found
  pack:storeCursor()
  for i = 1, 16 do
    pack.pocketIndex = i
    local pocket = pack:pocket()
    if not pocket then break end
    if pocket.id == "TM_HM" then found = i break end
  end
  pack.pocketIndex = found or start
  if not found then return false end
  pack:restoreCursor()
  pack.cartSourcesBox = nil
  TmRadar.show(pack, true)
  pack:playSfx("Sfx_SwitchPockets")
  return true
end

function TmRadar.hookUse(mod)
  if not (mod and mod.hooks) then return end
  local id = require(ROOT .. "Items").engineId(TmRadar.ITEM)
  local HookOrder = require(ROOT .. "HookOrder")
  mod.hooks:wrap("item.use", function(nextFn, game2, battle, itemId, target, pack)
    if id and itemId == id and not battle and pack and pack.pocket and pack.storeCursor
        and TmRadar.openFrom(pack) then
      return
    end
    return nextFn(game2, battle, itemId, target, pack)
  end, HookOrder.of("item.use", "TmRadar"))
end

function TmRadar.apply(mod, Log)
  TmRadar.patch(require("src.ui.gen2.PackMenu"))
  TmRadar.hookUse(mod)
  if Log then Log.say("TM radar: the TM/HM pocket's missing list (START > Need, or use the TM Radar), with the TM Radar") end
end

return TmRadar
