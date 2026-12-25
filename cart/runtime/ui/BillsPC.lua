-- Bill's PC boxes (docs/dev/pc-boxes-plan.md): Polished's storage
-- system (engine/pc/bills_pc_ui.asm) with the cart's model (Storage.lua: 20
-- boxes of 20), drawn in pixels by ui/BoxView.lua.
--
-- Input, as ManageBoxes: the cursor positions are $yx (row 0 the box's name
-- and the pack's tile, rows 1-4 the 5x4 grid, row 5 the party); left and
-- right on the name change box; START goes to the name; A opens the mon's
-- menu (or places the held mon); B drops the held mon or asks "Continue Box
-- operations?"; SELECT turns the mode (menu, swap, item: the cursor's
-- colour and the pill); A on the name opens the box's menu (Change, Rename,
-- Theme).  Menus, lists and messages are the engine's boxes (cards).
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local MODULE = ...
local Party = require((MODULE:gsub("BillsPC$", "Party")))
local VaryColors = require((MODULE:gsub("BillsPC$", "VaryColors")))
local ROOT = MODULE:gsub("ui%.BillsPC$", "")
local Forms = require(ROOT .. "Forms")
local HeldMark = require((MODULE:gsub("BillsPC$", "HeldMark")))
local BoxView = require((MODULE:gsub("BillsPC$", "BoxView")))

local BillsPC = {}
BillsPC.__index = BillsPC
BillsPC.isOpaque = true

local rgb = Util.rgb
local WHITE, BLACK = rgb(31, 31, 31), rgb(0, 0, 0)

local function Storage() return require(ROOT .. "Storage") end

-- Bill's PC's lines (engine/pc/bills_pc_ui.asm, engine/items/pack.asm), from
-- the ROM (RomLines), their {STRBUF} slots as %s; the short Box and Bag
-- lines are the cart's.
local RomLines = require(ROOT .. "RomLines")
local function fmt(source) return function() return RomLines.format(RomLines.line(source)) end end
BillsPC.TEXT = RomLines.table({
  holdingMail = "BillsPC_SwapStorage.IsHoldingMail",
  lastHealthy = "BillsPC_LastPartyMon",
  egg = "BillsPC_Release.CantReleaseEgg",
  release = fmt("BillsPC_Release.ReallyReleaseMon"),
  -- One text of three lines, scrolled: two boxes.
  released = function()
    return RomLines.scrollPages(RomLines.format(RomLines.line("BillsPC_Release.WasReleasedOutside")))
  end,
  continue = "ManageBoxes.ContinueBoxUse",
  eggItem = "BillsPC_EggsCantHoldItemsText",
  canHold = fmt("BillsPC_Item.ItCanHoldAnItem"),
  selected = fmt("BillsPC_Item.ItemIsSelected"),
  toBag = fmt("BillsPC_MovedToPackText"),
  cantHold = "CantBeHeldText",
  cantStoreMail = "CantPlaceMailInStorageText",
  madeHold = fmt("MadeHoldText"),
  cantPocketMail = "BillsPC_CantPutMailIntoPackText",
  pickBox = "BillsPC_Change.PickABoxToChangeToText",
  pickTheme = "BillsPC_Theme.PickAThemeText",
}, {
  partyFull = "The party is full.",
  boxFull = "The Box is full.",
  bagFull = "The Bag is full\xe2\x80\xa6",
})
BillsPC.LABELS = {
  WITHDRAW = "Withdraw", DEPOSIT = "Deposit", SUMMARY = "Summary", SWITCH = "Switch",
  ITEM = "Item", RELEASE = "Release", CANCEL = "Cancel", GIVE = "Give", BAG = "Bag", MOVE = "Move",
  CHANGE = "Change", RENAME = "Rename", THEME = "Theme",
}
-- BillsPC's menus: the rows and menu_coords.
BillsPC.MENUS = {
  storage = { x0 = 9, y0 = 4, x1 = 19, y1 = 17,
    items = { "WITHDRAW", "SUMMARY", "SWITCH", "ITEM", "RELEASE", "CANCEL" } },
  party = { x0 = 10, y0 = 4, x1 = 19, y1 = 17,
    items = { "DEPOSIT", "SUMMARY", "SWITCH", "ITEM", "RELEASE", "CANCEL" } },
  item = { x0 = 11, y0 = 5, x1 = 19, y1 = 12, items = { "MOVE", "BAG", "CANCEL" } },
  -- The box's name (Release all left out, gpicart): the menu's bottom where
  -- the ROM's is, one row of two shorter.
  box = { x0 = 10, y0 = 8, x1 = 19, y1 = 17, items = { "CHANGE", "RENAME", "THEME", "CANCEL" } },
  noItem = { x0 = 11, y0 = 7, x1 = 19, y1 = 12, items = { "GIVE", "CANCEL" } },
}

-- The Change and Theme lists, over the card's side (pc-boxes plan, 10):
-- five rows, clear of the text box under them (rows 12-17).
BillsPC.LIST = { x0 = 9, y0 = 1, x1 = 19, y1 = 11, rows = 5 }

-- ------------------------------------------------------------ the cursor

-- The cursor's positions are $yx (docs/dev/pc-boxes-plan.md, "The
-- cursor"): row 0 the box's name (columns 0-2) and the pack's tile (columns
-- 3-4, only while it is shown; otherwise they are the name too), rows 1-4
-- columns 0-4 the box's cells (slot = (row - 1) * 5 + column + 1), row 5
-- columns 0-5 the party.  The screen opens on cell 1.
BillsPC.COLS, BillsPC.ROWS, BillsPC.PARTY_ROW = 5, 4, 5
BillsPC.FIRST, BillsPC.PACK = 0x10, 0x03
-- Between the grid's columns (19 px) and the party's (16 px): the nearest.
BillsPC.DOWN_TO_PARTY = { [0] = 0, 1, 2, 4, 5 }
BillsPC.UP_FROM_PARTY = { [0] = 0, 1, 2, 3, 4, 4 }

function BillsPC.valid(pos)
  local x, y = pos % 16, math.floor(pos / 16)
  if y == 0 then return x <= 4 end
  if y <= BillsPC.ROWS then return x < BillsPC.COLS end
  if y == BillsPC.PARTY_ROW then return x <= 5 end
  return false
end

local function isPack(pos, bagShown)
  return bagShown and pos < 0x10 and pos % 16 >= 3
end
BillsPC.isPack = isPack

-- The arrows and START.  Returns the new position, or nil with "box" and
-- +1/-1 for left/right on the name.
function BillsPC.step(pos, key, bagShown)
  local x, y = pos % 16, math.floor(pos / 16)
  local P = BillsPC.PARTY_ROW
  if key == "start" then
    if y == P then x = BillsPC.UP_FROM_PARTY[x] end
    return math.min(x, 2)
  end
  if y == 0 then
    if key == "left" or key == "right" then
      -- Left or right from the pack goes to the name.
      if isPack(pos, bagShown) then return 0x02 end
      return nil, "box", key == "right" and 1 or -1
    end
  end
  if key == "left" or key == "right" then
    local n = y == P and 6 or BillsPC.COLS
    local d = key == "right" and 1 or -1
    return y * 16 + (x + d) % n
  end
  if key == "up" then
    if y == 0 then return P * 16 + BillsPC.DOWN_TO_PARTY[math.min(x, 4)] end
    if y == P then return BillsPC.ROWS * 16 + BillsPC.UP_FROM_PARTY[x] end
    return (y - 1) * 16 + x
  end
  if key == "down" then
    if y == P then return BillsPC.UP_FROM_PARTY[x] end
    if y == BillsPC.ROWS then return P * 16 + BillsPC.DOWN_TO_PARTY[x] end
    return (y + 1) * 16 + x
  end
  return pos
end

-- { name = true }, { bag = true }, { box = 0, slot = 1-6 } or
-- { box = n, slot = 1-20 }.
function BillsPC.locate(pos, box, bagShown)
  if pos < 0x10 then
    if isPack(pos, bagShown) then return { bag = true } end
    return { name = true, box = box, slot = 0 }
  end
  local x, y = pos % 16, math.floor(pos / 16)
  if y == BillsPC.PARTY_ROW then return { box = 0, slot = x + 1 } end
  return { box = box, slot = (y - 1) * BillsPC.COLS + x + 1 }
end

-- The position of a location (for the summary's last mon).
function BillsPC.position(loc)
  if loc.bag then return BillsPC.PACK end
  if loc.name then return 0x02 end
  local i = loc.slot - 1
  if loc.box == 0 then return BillsPC.PARTY_ROW * 16 + i end
  return (1 + math.floor(i / BillsPC.COLS)) * 16 + i % BillsPC.COLS
end

-- ------------------------------------------------------------ the screen

function BillsPC.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, BillsPC)
  self.ctx = ctx
  self.game = game
  self.save = opts.save or (game and game.save) or {}
  self.data = game and game.data or {}
  self.onClose = opts.onClose
  local S = Storage()
  local current = tonumber(self.save.currentBox) or 1
  if current < 1 or current > S.NUM_BOXES then current = 1 end
  self.box = current
  self.pos = BillsPC.FIRST
  self.clock = 0
  -- The cursor's mode (PC_MENU_MODE 0, PC_SWAP_MODE 1, PC_ITEM_MODE 2) and
  -- what it holds: a mon { box, slot }, or an item { item = true, box, slot }
  -- or { item = true, bag = true, id }.
  self.mode = 0
  self.held = nil
  self.dirty = true
  -- The pick mode (`opts.pick`, the Day-Care's): A on a mon hands it to
  -- pick.onChoose(loc, mon) unless pick.check(loc, mon) answers a refusal
  -- (a string or pages, said on the PC); B is pick.onCancel(); no menus,
  -- no modes; the pill says what the pick is for.
  self.pick = opts.pick
  if self.pick then
    self.mode = BillsPC.PICK
    if self.pick.startParty then self.pos = BillsPC.PARTY_ROW * 16 end
  end
  return self
end

function BillsPC:storage() return Storage() end

BillsPC.MENU, BillsPC.SWAP, BillsPC.ITEM, BillsPC.PICK = 0, 1, 2, 3

function BillsPC:themeIndex()
  return self:storage().theme(self.save, self.box, self.ctx.pcUi or {})
end

-- The box's theme, or the one the Theme list previews.
function BillsPC:theme()
  local ui = self.ctx.pcUi or {}
  local index = self.preview or self:themeIndex()
  return (ui.themes or {})[index] or {}
end

function BillsPC:holdingMon() return self.held ~= nil and not self.held.item end
function BillsPC:holdingItem() return self.held ~= nil and self.held.item == true end

-- _BillsPC_CheckBagDisplay: the pack's cell while an item is held or in
-- the item mode.
function BillsPC:bagShown()
  return self:holdingItem() or self.mode == BillsPC.ITEM
end

-- The held item as Storage.moveItem reads it.
function BillsPC:heldItemSource()
  local h = self.held
  if not (h and h.item) then return nil end
  if h.bag then return { bag = true, item = h.id } end
  return { box = h.box, slot = h.slot }
end

function BillsPC:boxName(box)
  return require("src.core.gen2.Boxes").name(self.save, box or self.box)
end

function BillsPC:here() return BillsPC.locate(self.pos, self.box, self:bagShown()) end

function BillsPC:monAt(loc)
  if not loc or loc.name or loc.bag then return nil end
  return self:storage().get(self.save, loc)
end

local isEgg = Util.isEgg

function BillsPC:speciesName(mon)
  local def = self.data.pokemon and self.data.pokemon[mon.species]
  return (def and def.name) or mon.species or "?"
end

function BillsPC:itemName(id)
  local def = id and self.data.items and self.data.items[id]
  return (def and def.name) or id or "?"
end

function BillsPC:nickname(mon)
  if isEgg(mon) then return mon.nickname or "Egg" end
  return mon.nickname or self:speciesName(mon)
end


-- The mon shown at the top: the one under the cursor, unless a mon is held.
function BillsPC:shownMon()
  if self:holdingMon() then return self:monAt(self.held) end
  return self:monAt(self:here())
end

function BillsPC:info(mon)
  if not mon then return nil end
  local info = { nickname = self:nickname(mon), egg = isEgg(mon) }
  if info.egg then return info end
  info.species = self:speciesName(mon)
  info.level = mon.level
  info.gender = mon.gender
  info.shiny = mon.shiny and true or nil
  local Pokerus = require("src.core.gen2.Pokerus")
  if Pokerus.isInfected(mon) then
    info.pokerus = "infected"
  elseif Pokerus.isImmune(mon) then
    info.pokerus = "cured"
  end
  info.item = mon.item and self:itemName(mon.item) or nil
  -- GetMonItemUnlessCursor: the item in the cursor's hand is not shown on
  -- its mon.
  local h = self.held
  if h and h.item and not h.bag and self:monAt(h) == mon then info.item = nil end
  return info
end

function BillsPC:view()
  local view = { theme = self:theme(), name = self:boxName(), arrows = self:here().name == true,
    info = self:info(self:shownMon()) }
  local item = self:heldItemSource() and self:storage().heldItemId(self.save, self:heldItemSource())
  if item then view.heldItem = self:itemName(item) end
  self:boxView(view)
  return view
end

-- What ui/BoxView.lua draws (pc-boxes plan), added to the view.
function BillsPC:boxView(view)
  local S = self:storage()
  local heldMon = self:holdingMon() and self:monAt(self.held) or nil
  local heldItemMon = self:holdingItem() and not self.held.bag and self:monAt(self.held) or nil
  local function cell(mon)
    if not mon then return {} end
    local item = mon.item
    if mon == heldItemMon then item = nil end
    -- The item mode dims the mons with nothing to pick (decision 6);
    -- holding an item, any mon can take it.
    local dim = self.mode == BillsPC.ITEM and not self:holdingItem() and not item
    return { mon = mon, item = item, held = mon == heldMon, dim = dim or nil }
  end
  view.cells = {}
  local cells = S.grid(self.save, self.box)
  for slot = 1, S.MONS_PER_BOX do view.cells[slot] = cell(cells[slot]) end
  view.party = {}
  local party = self.save.party or {}
  for i = 1, 6 do view.party[i] = cell(party[i]) end
  view.partyCount = #party
  view.mode = self.mode
  local talking = self.text or self.yesno
  view.modeShown = not (talking or self.list)
  view.cursorShown = not (talking or self.list or (self.menu and self.menu.hidesCursor))
  view.pick = self:here()
  view.packShown = self:bagShown() and not talking
  view.heldMon = heldMon
  local item = self:holdingItem() and S.heldItemId(self.save, self:heldItemSource())
  view.heldItemId = item or nil
  view.tileColour = self:tileColour()
  view.card = self:card(self:shownMon(), view.pick)
end

-- The bar tile's colour: the theme's border (decision 8), through
-- BoxView.themeColour.
function BillsPC:tileColour()
  return BoxView.themeColour(self:theme())
end

-- The card's content for `mon` (nil: the name's card or an empty cell's).
function BillsPC:card(mon, pick)
  if not mon then
    if pick and pick.name then
      local n = 0
      local cells = self:storage().grid(self.save, self.box)
      for slot = 1, self:storage().MONS_PER_BOX do if cells[slot] then n = n + 1 end end
      return { box = self:boxName(), count = ("%d/%d"):format(n, self:storage().MONS_PER_BOX) }
    end
    if pick and pick.bag then return nil end
    return { empty = true }
  end
  local data = self.data
  local card = Party.card(self.ctx, { pokemon = data.pokemon, items = data.items, moves = data.moves }, mon) or {}
  card.mon = mon
  card.name = self:nickname(mon)
  -- GetMonItemUnlessCursor: the item in the cursor's hand is not shown on
  -- its mon.
  local info = self:info(mon)
  if not info.item then card.itemName = nil end
  card.pokerus = info.pokerus
  return card
end

-- ------------------------------------------------------------ messages

function BillsPC:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

-- A message: `text` a string or a list of pages; onDone after A or B.
function BillsPC:say(text, onDone)
  local pages = type(text) == "table" and text or { text }
  self.text = { pages = pages, page = 1, onDone = onDone }
  self.dirty = true
end

-- A question under a message; onYes / onNo.  `noFirst` is NoYesBox.
function BillsPC:ask(text, onYes, onNo, noFirst)
  self.text = { pages = { text }, page = 1, prompt = false }
  self.yesno = { choice = noFirst and 2 or 1, onYes = onYes, onNo = onNo }
  self.dirty = true
end

function BillsPC:refuse(status)
  local S = self:storage()
  local key = ({ [S.PARTY_FULL] = "partyFull", [S.BOX_FULL] = "boxFull", [S.LAST_HEALTHY] = "lastHealthy",
    [S.HOLDING_MAIL] = "holdingMail", egg = "egg", [S.EGG_ITEM] = "eggItem",
    [S.CANT_STORE_MAIL] = "cantStoreMail", [S.CANT_POCKET_MAIL] = "cantPocketMail",
    [S.BAG_FULL] = "bagFull" })[status]
  self:say(BillsPC.TEXT[key] or tostring(status))
end

-- ------------------------------------------------------------ actions

function BillsPC:openMenu(spec, onChoose)
  self.menu = { x0 = spec.x0, y0 = spec.y0, x1 = spec.x1, y1 = spec.y1, items = spec.items, index = 1,
    onChoose = onChoose }
  self.dirty = true
end

function BillsPC:closeMenu()
  self.menu = nil
  self.dirty = true
end

function BillsPC:move(to)
  local S = self:storage()
  local from = self:here()
  local status = S.swap(self.save, from, to, self.data)
  if status ~= S.OK then return self:refuse(status) end
  self.dirty = true
end

function BillsPC:withdraw() return self:move({ box = 0, slot = 0 }) end
function BillsPC:deposit() return self:move({ box = self.box, slot = 0 }) end

-- BillsPC_Switch: the mon goes into the cursor's hand.
function BillsPC:pickUp()
  local loc = self:here()
  self.held = { box = loc.box, slot = loc.slot }
  self.dirty = true
end

-- BillsPC_PlaceHeldMon: the held mon to the cursor's place, swapping with
-- what is there; on the name, to the box's first free cell.
function BillsPC:place()
  if self:holdingItem() then return self:placeItem() end
  local S = self:storage()
  local loc = self:here()
  if loc.bag then return end
  local to = loc.name and { box = self.box, slot = 0 } or loc
  local status = S.swap(self.save, self.held, to, self.data)
  if status ~= S.OK then return self:refuse(status) end
  self.held = nil
  self.dirty = true
end

-- BillsPC_MoveItem: a mon's item, or one from the pack (PCPickItem: the
-- pack as a chooser, a key item refused), into the cursor's hand.
function BillsPC:pickItem()
  local loc = self:here()
  if loc.bag then
    return self:choosePackItem(function(id)
      self.held = { item = true, bag = true, id = id }
      self.dirty = true
    end)
  end
  local mon = self:monAt(loc)
  if not (mon and mon.item) then return end
  self.held = { item = true, box = loc.box, slot = loc.slot }
  self.dirty = true
end

-- The pack as a chooser; `onItem(id)` with an item a mon can hold.
function BillsPC:choosePackItem(onItem)
  local game = self.game
  if not (game and game.stack) then return end
  require("src.ui.Screens").push(game, "Gen2PackMenu", {
    save = self.save, give = true,
    onChoose = function(id)
      game.stack:pop()
      self.dirty = true
      if not self:canHold(id) then
        return self:say(BillsPC.TEXT.cantHold, function() self:choosePackItem(onItem) end)
      end
      onItem(id)
    end,
    onClose = function() game.stack:pop() self.dirty = true end,
  })
end

-- BillsPC_SwapStorage's item arm: the held item onto a mon (swapping with
-- its own), or to the pack; on the name or an empty cell nothing happens.
function BillsPC:placeItem()
  local S = self:storage()
  local loc = self:here()
  local source = self:heldItemSource()
  local id = S.heldItemId(self.save, source)
  local status, compose = S.moveItem(self.save, source, loc, self.data)
  if status == S.ABORT then return end
  if status ~= S.OK then return self:refuse(status) end
  self.held = nil
  self:maybeMoveCursor()
  self.dirty = true
  if compose then self:compose(loc.slot, self:monAt(loc), id) end
end

-- BillsPC_MaybeMoveCursor: off the pack's cell when it goes away.
-- Here the pack's columns become the name's: the cursor stays where it is.
function BillsPC:maybeMoveCursor()
  if self.pos < 0x10 and not self:bagShown() then self.pos = 0x02 end
end

-- SELECT: the next mode; holding a mon, menu and swap only; holding an
-- item or on the pack, none.
function BillsPC:nextMode()
  if self.pick then return end
  if self:here().bag then return end
  if self:holdingItem() then return end
  -- On the name over the pack's columns: the name's own column, so the
  -- item mode does not move the cursor onto the pack.
  if self.pos < 0x10 then self.pos = math.min(self.pos, 0x02) end
  if self:holdingMon() then
    if self.mode == BillsPC.ITEM then return end
    self.mode = self.mode == BillsPC.MENU and BillsPC.SWAP or BillsPC.MENU
  else
    self.mode = (self.mode + 1) % 3
  end
  self:maybeMoveCursor()
  self.dirty = true
end

-- ------------------------------------------------------------ the box's menu

-- A scrolling list (BillsPC_Change, BillsPC_Theme): `labels` and a Cancel
-- row, opened at `first` (wMenuScrollPosition), the text under it.
function BillsPC:openList(kind, labels, first, text)
  local all = {}
  for i, label in ipairs(labels) do all[i] = label end
  all[#all + 1] = BillsPC.LABELS.CANCEL
  local offset = math.max(0, math.min(first - 1, #all - BillsPC.LIST.rows))
  self.list = { kind = kind, labels = all, index = first, offset = offset, count = #labels }
  self.text = { pages = { text }, page = 1, prompt = false }
  self:listMoved()
end

function BillsPC:listMoved()
  local list = self.list
  if list.index <= list.offset then list.offset = list.index - 1 end
  if list.index > list.offset + BillsPC.LIST.rows then list.offset = list.index - BillsPC.LIST.rows end
  -- .PreviewTheme: the colours of the theme under the cursor.
  if list.kind == "theme" then
    self.preview = list.index <= list.count and list.index or nil
  end
  self.dirty = true
end

function BillsPC:closeList()
  self.list, self.text, self.preview = nil, nil, nil
  self.dirty = true
end

function BillsPC:openChange()
  local labels = {}
  for i = 1, self:storage().NUM_BOXES do labels[i] = self:boxName(i) end
  self:openList("change", labels, self.box, BillsPC.TEXT.pickBox)
end

function BillsPC:openTheme()
  local labels = {}
  for i, theme in ipairs((self.ctx.pcUi or {}).themes or {}) do labels[i] = theme.name or tostring(i) end
  self:openList("theme", labels, self:themeIndex(), BillsPC.TEXT.pickTheme)
end

function BillsPC:chooseList()
  local list = self.list
  local index, kind = list.index, list.kind
  self:closeList()
  if index > list.count then return end
  if kind == "change" then
    self:changeBox(index - self.box)
  elseif kind == "theme" then
    self:storage().setTheme(self.save, self.box, index)
  end
end

-- BillsPC_Rename: the naming screen for a box; an empty name keeps the old.
function BillsPC:rename()
  local game = self.game
  if not (game and game.stack) then return end
  local box = self.box
  require("src.ui.Screens").push(game, "Gen2NamingScreen", {
    type = "box",
    -- The subject line and the tile's colour (docs/dev/naming-plan.md).
    boxName = self:boxName(box),
    tileColour = self:tileColour(),
    onDone = function(name)
      game.stack:pop()
      if type(name) == "string" and name ~= "" then
        require("src.core.gen2.Boxes").rename(self.save, box, name)
      end
      self.dirty = true
    end,
    onCancel = function() game.stack:pop() self.dirty = true end,
  })
end

function BillsPC:boxMenu()
  self:openMenu(BillsPC.MENUS.box, function(id)
    if id == "CHANGE" then return self:openChange()
    elseif id == "RENAME" then return self:rename()
    elseif id == "THEME" then return self:openTheme()
    end
  end)
end

-- The mons of the cursor's area in order, for the summary's up and down.
function BillsPC:areaMons(loc)
  local list, index = {}, 1
  if loc.box == 0 then
    for i, mon in ipairs(self.save.party or {}) do
      list[#list + 1] = mon
      if i == loc.slot then index = #list end
    end
  else
    local cells = self:storage().grid(self.save, loc.box)
    for slot = 1, self:storage().MONS_PER_BOX do
      if cells[slot] then
        list[#list + 1] = cells[slot]
        if slot == loc.slot then index = #list end
      end
    end
  end
  return list, index
end

-- BillsPC_Stats, then BillsPC_MoveCursorAfterStatScreen: the cursor goes to
-- the mon the summary ended on.
function BillsPC:summary()
  local game = self.game
  local loc = self:here()
  if not (game and game.stack) then return end
  local Screens = require("src.ui.Screens")
  local list, index = self:areaMons(loc)
  local screen
  screen = Screens.push(game, "Gen2SummaryMenu", {
    party = list, index = index, save = self.save,
    onClose = function()
      local last = screen and screen.mon
      game.stack:pop()
      if last then self:moveCursorTo(last, loc.box) end
      self.dirty = true
    end,
  })
end

function BillsPC:moveCursorTo(mon, box)
  if box == 0 then
    for i, m in ipairs(self.save.party or {}) do
      if m == mon then self.pos = BillsPC.position({ box = 0, slot = i }) end
    end
    return
  end
  local cells = self:storage().grid(self.save, box)
  for slot = 1, self:storage().MONS_PER_BOX do
    if cells[slot] == mon then self.pos = BillsPC.position({ box = box, slot = slot }) end
  end
end

-- BillsPC_Release.
function BillsPC:release()
  local S = self:storage()
  local loc = self:here()
  local mon = self:monAt(loc)
  local why = S.canRelease(self.save, loc)
  if why ~= "ok" then return self:refuse(why) end
  local name = self:nickname(mon)
  self:ask(BillsPC.TEXT.release:format(name), function()
    S.release(self.save, loc)
    local pages = {}
    for i, page in ipairs(BillsPC.TEXT.released) do pages[i] = page:format(name) end
    self:say(pages)
  end, nil, true)
end

-- BillsPC_Item: an egg holds nothing; a party mon with Mail gets the
-- engine's MAIL menu; otherwise Move (into the cursor's hand) or Bag, or Give.
function BillsPC:item()
  local loc = self:here()
  local mon = self:monAt(loc)
  if not mon then return end
  if isEgg(mon) then return self:say(BillsPC.TEXT.eggItem) end
  local Mail = require("src.core.gen2.Mail")
  if mon.item and Mail.isMail(mon.item) and loc.box == 0 then return self:mailMenu(loc.slot) end
  if mon.item then
    self:say(BillsPC.TEXT.selected:format(self:itemName(mon.item)))
    self.text.prompt = false
    return self:openMenu(BillsPC.MENUS.item, function(id)
      self.text = nil
      if id == "BAG" then return self:bagItem(mon) end
      if id == "MOVE" then return self:pickItem() end
    end)
  end
  self:say(BillsPC.TEXT.canHold:format(self:nickname(mon)))
  self.text.prompt = false
  self:openMenu(BillsPC.MENUS.noItem, function(id)
    self.text = nil
    if id == "GIVE" then return self:giveItem(mon, loc) end
  end)
end

function BillsPC:mailMenu(slot)
  local game = self.game
  if not (game and game.stack) then return end
  require("src.ui.Screens").push(game, "Gen2MailMenu", {
    save = self.save, slot = slot,
    onClose = function() game.stack:pop() self.dirty = true end,
  })
end

-- _BillsPC_BagItem.
function BillsPC:bagItem(mon)
  local Bag = require("src.inventory.Bag")
  local held = mon.item
  if not Bag.add(self.save, held, 1, self.data) then return self:say(BillsPC.TEXT.bagFull) end
  mon.item = nil
  self:say(BillsPC.TEXT.toBag:format(self:itemName(held)))
end

-- PCGiveItem: the pack as a chooser; a key item cannot be held, Mail not
-- by a mon in storage (the pack comes back); then MadeHoldText, and the
-- letter for Mail.
function BillsPC:canHold(id)
  local def = id and self.data.items and self.data.items[id]
  if def and def.pocket == "KEY_ITEM" then return false end
  if def and def.canToss == false then return false end
  return true
end

function BillsPC:giveItem(mon, loc)
  local game = self.game
  if not (game and game.stack) then return end
  local Screens = require("src.ui.Screens")
  local Mail = require("src.core.gen2.Mail")
  Screens.push(game, "Gen2PackMenu", {
    save = self.save, give = true,
    onChoose = function(id)
      game.stack:pop()
      self.dirty = true
      if not self:canHold(id) then
        return self:say(BillsPC.TEXT.cantHold, function() self:giveItem(mon, loc) end)
      end
      if Mail.isMail(id) and loc.box ~= 0 then
        return self:say(BillsPC.TEXT.cantStoreMail, function() self:giveItem(mon, loc) end)
      end
      local Bag = require("src.inventory.Bag")
      if not Bag.remove(self.save, id, 1, self.data) then return end
      mon.item = id
      self:say(BillsPC.TEXT.madeHold:format(self:nickname(mon), self:itemName(id)), function()
        if Mail.isMail(id) then self:compose(loc.slot, mon, id) end
      end)
    end,
    onClose = function() game.stack:pop() self.dirty = true end,
  })
end

function BillsPC:compose(slot, mon, id)
  local game = self.game
  if not (game and game.stack) then return end
  local Mail = require("src.core.gen2.Mail")
  require("src.ui.Screens").push(game, "Gen2MailCompose", {
    holder = mon, item = id, -- for ui/MailView.lua's writing screen
    onDone = function(message)
      game.stack:pop()
      Mail.compose(self.save, slot, message, mon, id)
      self.dirty = true
    end,
  })
end

-- The mon menu's rows.
function BillsPC:choose(id)
  self:closeMenu()
  if id == "WITHDRAW" then return self:withdraw()
  elseif id == "DEPOSIT" then return self:deposit()
  elseif id == "SUMMARY" then return self:summary()
  elseif id == "SWITCH" then return self:pickUp()
  elseif id == "ITEM" then return self:item()
  elseif id == "RELEASE" then return self:release()
  end
end

function BillsPC:changeBox(delta)
  local n = self:storage().NUM_BOXES
  self.box = (self.box - 1 + delta) % n + 1
  require("src.core.gen2.Boxes").setCurrent(self.save, self.box)
  self.dirty = true
end

function BillsPC:close()
  if self.closed then return end
  self.closed = true
  if self.onClose then self.onClose() end
end

-- ------------------------------------------------------------ input

function BillsPC:pressed(key)
  local input = self.game and self.game.input
  return input and input:wasPressed(key)
end

function BillsPC:updateText()
  local yesno = self.yesno
  if yesno then
    if self:pressed("up") or self:pressed("down") then
      yesno.choice = 3 - yesno.choice
      self.dirty = true
    elseif self:pressed("a") or self:pressed("b") then
      local yes = self:pressed("a") and yesno.choice == 1
      self.yesno, self.text = nil, nil
      self.dirty = true
      local after = yes and yesno.onYes or yesno.onNo
      if after then after() end
    end
    return
  end
  if self.menu then return end
  if self:pressed("a") or self:pressed("b") then
    local text = self.text
    if text.page < #text.pages then
      text.page = text.page + 1
      self.dirty = true
      return
    end
    self.text = nil
    self.dirty = true
    if text.onDone then text.onDone() end
  end
end

function BillsPC:updateMenu()
  local menu = self.menu
  local n = #menu.items
  if self:pressed("up") then
    menu.index = (menu.index - 2) % n + 1
    self.dirty = true
  elseif self:pressed("down") then
    menu.index = menu.index % n + 1
    self.dirty = true
  elseif self:pressed("b") then
    self:closeMenu()
    self.text = nil
  elseif self:pressed("a") then
    local id = menu.items[menu.index]
    local onChoose = menu.onChoose
    self:closeMenu()
    if id == "CANCEL" then
      self.text = nil
      return
    end
    if onChoose then return onChoose(id) end
    return self:choose(id)
  end
end

-- The pick mode's A: the name changes box (the Change list); a mon is
-- checked, then handed over.
function BillsPC:pickPress()
  local loc = self:here()
  if loc.name then
    self:playSfx("Sfx_ReadText2")
    return self:openChange()
  end
  local mon = self:monAt(loc)
  if not mon then return end
  self:playSfx("Sfx_ReadText2")
  local why = self.pick.check and self.pick.check(loc, mon)
  if why then return self:say(why) end
  self.closed = true
  if self.pick.onChoose then self.pick.onChoose({ box = loc.box, slot = loc.slot }, mon) end
end

function BillsPC:pressA()
  if self.pick then return self:pickPress() end
  if self.held then return self:place() end
  local loc = self:here()
  if loc.name then
    self:playSfx("Sfx_ReadText2")
    return self:boxMenu()
  end
  if loc.bag then
    if self.mode ~= BillsPC.ITEM then return end
    self:playSfx("Sfx_ReadText2")
    return self:pickItem()
  end
  local mon = self:monAt(loc)
  if not mon then return end
  -- The item mode wants a mon with an item.
  if self.mode == BillsPC.ITEM and not mon.item then return end
  self:playSfx("Sfx_ReadText2")
  if self.mode == BillsPC.SWAP then return self:pickUp() end
  if self.mode == BillsPC.ITEM then return self:pickItem() end
  self:openMenu(loc.box == 0 and BillsPC.MENUS.party or BillsPC.MENUS.storage)
  self.menu.hidesCursor = loc.box ~= 0
end

function BillsPC:updateList()
  local list = self.list
  local n = #list.labels
  if self:pressed("up") then
    if list.index > 1 then list.index = list.index - 1; self:listMoved() end
  elseif self:pressed("down") then
    if list.index < n then list.index = list.index + 1; self:listMoved() end
  elseif self:pressed("b") then
    self:closeList()
  elseif self:pressed("a") then
    self:chooseList()
  end
end

function BillsPC:pressB()
  if self.pick then
    self.closed = true
    if self.pick.onCancel then self.pick.onCancel() end
    return
  end
  if self.held then
    -- BillsPC_AbortSelection.
    self.held = nil
    self:maybeMoveCursor()
    self.dirty = true
    return
  end
  self:ask(BillsPC.TEXT.continue, nil, function() self:close() end)
end

function BillsPC:update(_dt)
  self.clock = self.clock + 1
  if self.closed then return end
  -- The cursor's bop.
  if self.list then return self:updateList() end
  if self.text or self.yesno then
    if not self.menu then return self:updateText() end
  end
  if self.menu then return self:updateMenu() end
  if self:pressed("a") then return self:pressA() end
  if self:pressed("b") then return self:pressB() end
  if self:pressed("select") then return self:nextMode() end
  for _, key in ipairs({ "start", "up", "down", "left", "right" }) do
    if self:pressed(key) then
      local pos, what, delta = BillsPC.step(self.pos, key, self:bagShown())
      if what == "box" then return self:changeBox(delta) end
      if pos ~= self.pos then
        self.pos = pos
        self.dirty = true
      end
      return
    end
  end
end

-- ------------------------------------------------------------ drawing

function BillsPC:image(path)
  self.images = self.images or {}
  local cached = self.images[path]
  if cached == nil then
    local ok, image = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    cached = ok and image or false
    if cached then cached:setFilter("nearest", "nearest") end
    self.images[path] = cached
  end
  return cached or nil
end

local function paint(colors, body)
  local GbcPalette = require("src.render.GbcPalette")
  if GbcPalette.available() then GbcPalette.with(colors, body) else body() end
end

function BillsPC:monColors(mon)
  local Palettes = require("src.world.gen2.Palettes")
  local species = isEgg(mon) and "EGG" or mon.species
  local c = Palettes.monColors(self.data.gen2Palettes, species, mon.shiny) or {}
  if not isEgg(mon) then c = Forms.colors(self.data, mon, c) or c end
  return VaryColors.vary(c, mon.dvs, species, VaryColors.paint) or c
end

-- The mon's icon: GetStorageMini, the first frame of icons.lua's `mini`
-- (white inside, which the ROM's mask keeps white).
function BillsPC:drawIcon(mon, px, py)
  local icons = self.ctx.icons or {}
  local entry
  if isEgg(mon) then
    entry = icons.species and icons.species.EGG
  else
    local forms = icons.forms and icons.forms[mon.species]
    entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  end
  local path = entry and (entry.mini or entry.icon)
  local image = path and self:image(path)
  if not image then return end
  local G = love.graphics
  local c = self:monColors(mon)
  local iw, ih = image:getDimensions()
  self.iconQuad = self.iconQuad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.iconQuad:setViewport(0, 0, 16, 16, iw, ih)
  G.setColor(1, 1, 1, 1)
  paint({ WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }, function() G.draw(image, self.iconQuad, px, py) end)
end

-- The front pic in the mon's colours (the summary's, at (0,0)).
function BillsPC:drawPic(mon)
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  self.picHost = self.picHost or { game = self.game, pokemon = self.data.pokemon, picCache = {} }
  local host = self.picHost
  local path, trueColor
  if isEgg(mon) then
    path = self.ctx.eggPic
  else
    local ok, p, t = pcall(SummaryMenu.picPath, host, mon)
    if ok then path, trueColor = p, t end
  end
  local image = path and SummaryMenu.picImage(host, path)
  if not image then return end
  local c = self:monColors(mon)
  SummaryMenu.drawPicBlock(host, image, { WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }, nil, nil, trueColor)
end

-- An item's mark (ui/HeldMark.lua) at pixel (x, y): the
-- mon's at (64,24), the cursor's at (64,16).
function BillsPC:drawItemMark(item, x, y)
  local record = self.ctx.icons and self.ctx.icons.heldItem
  local image = record and record.image and self:image(record.image)
  if not image then return end
  local data = self.game and self.game.data
  local row = HeldMark.row(item, data and data.items) or HeldMark.ROWS.item
  local G = love.graphics
  local iw, ih = image:getDimensions()
  self.markQuad = self.markQuad or G.newQuad(0, 0, 8, 8, iw, ih)
  self.markQuad:setViewport(0, row * 8, 8, 8, iw, ih)
  paint(Party.MARK_COLORS, function() G.draw(image, self.markQuad, x, y) end)
end

-- The front pic in the mon's colours, its top left at (x, y).
function BillsPC:drawPicAt(mon, x, y)
  love.graphics.push()
  love.graphics.translate(x, y)
  self:drawPic(mon)
  love.graphics.pop()
end

function BillsPC:drawPanel()
  local G = love.graphics
  local ui = self.ctx.battleUi or {}
  local ctx = {
    icon = function(mon, x, y) self:drawIcon(mon, x, y) end,
    pic = function(d)
      local mon = self:shownMon()
      if mon then self:drawPicAt(mon, d.x, d.y) end
    end,
    mark = function(item, x, y) self:drawItemMark(item, x, y) end,
    typeColours = ui.types or {},
  }
  BoxView.draw(self:view(), ctx)
  self.dirty = false
  self:drawOver()
  G.setColor(1, 1, 1, 1)
end

-- The engine's boxes over the screen (cards): a list, a menu, a text, Yes/No.
function BillsPC:drawOver()
  local Chrome = require("src.ui.gen2.Chrome")
  local list = self.list
  if list then
    local x0, y0, x1, y1 = BillsPC.LIST.x0, BillsPC.LIST.y0, BillsPC.LIST.x1, BillsPC.LIST.y1
    Chrome.box(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
    for i = 1, BillsPC.LIST.rows do
      local label = list.labels[list.offset + i]
      if label then
        local y = y0 + i * 2 - 1
        if list.offset + i == list.index then Chrome.cursor(x0 + 1, y) end
        Chrome.print(label, x0 + 2, y)
      end
    end
    if list.offset > 0 then Chrome.print("▲", x1 - 1, y0 + 1) end
    if #list.labels - list.offset > BillsPC.LIST.rows then Chrome.print("▼", x1 - 1, y1 - 1) end
  end
  local menu = self.menu
  if menu then
    Chrome.box(menu.x0, menu.y0, menu.x1 - menu.x0 + 1, menu.y1 - menu.y0 + 1)
    for i, id in ipairs(menu.items) do
      local y = menu.y0 + i * 2
      if i == menu.index then Chrome.cursor(menu.x0 + 1, y) end
      Chrome.print(BillsPC.LABELS[id] or id, menu.x0 + 2, y)
    end
  end
  if self.text then
    Chrome.box(0, 12, 20, 6)
    local page = self.text.pages[self.text.page] or ""
    local i = 0
    for line in (page .. "\n"):gmatch("([^\n]*)\n") do
      i = i + 1
      if i <= 2 then Chrome.print(line, 1, 12 + i * 2) end
    end
    if self.text.prompt ~= false then Chrome.print("▼", 18, 17) end
  end
  if self.yesno then
    Chrome.box(14, 7, 6, 5)
    Chrome.print("Yes", 16, 8)
    Chrome.print("No", 16, 10)
    Chrome.cursor(15, self.yesno.choice == 1 and 8 or 10)
  end
end

function BillsPC:wantsFillScale() return true end
function BillsPC:drawsWidescreen() return true end

function BillsPC:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function BillsPC:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

-- ------------------------------------------------------------ registration

function BillsPC.context(cache)
  local ctx = Party.context(cache)
  local ok, ui = pcall(cache.data, cache, "pc_ui")
  ctx.pcUi = ok and ui or nil
  local okSummary, summary = pcall(cache.data, cache, "summary_ui")
  ctx.eggPic = okSummary and summary and summary.eggPic or nil
  return ctx
end

-- Bill's PC opens Polished's box (CenterPcMenu pushes Gen2PcMenu with
-- `bills`); anything else keeps the engine's PcMenu.
function BillsPC.apply(mod, cache, Log)
  local ctx = BillsPC.context(cache)
  if not ctx.pcUi then
    if Log then Log.say("bill's pc stays the engine's: no pc_ui in the cache") end
    return false
  end
  local PcMenu = require("src.ui.gen2.PcMenu")
  mod.content.screens:register("Gen2PcMenu", {
    new = function(game, opts)
      if not (opts and opts.bills) then return PcMenu.new(game, opts) end
      local self = BillsPC.new(ctx, game, opts)
      return self
    end,
  })
  BillsPC.registered = true
  if Log then Log.say("bill's pc: Polished's box (%d themes)", #(ctx.pcUi.themes or {})) end
  return true
end

return BillsPC
