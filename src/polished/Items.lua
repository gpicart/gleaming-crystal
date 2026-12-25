-- Polished Crystal's items and marts (docs/dev/phase1-plan.md, PR 5).
-- A mixin, like World.lua: Extractor.lua copies these methods onto itself.
-- What differs from Crystal, checked against polishedcrystal v3.3.0:
--
--   * Items, key items, machines and Exp. Candies are separate id spaces
--     with their own tables (constants/item_constants.asm).  items.lua keeps
--     regular items at the top level, keyed by id like Crystal's, and the
--     others under keyItems, machines and candies.
--   * ItemAttributes rows are 6 bytes, the first row is item 1: dw price,
--     held effect, parameter, pocket, then field|battle menu nibbles.
--     KeyItemAttributes rows are 2 bytes: the effect with
--     KEYITEM_SELECTABLE in bit 7, then the menus.
--   * Descriptions are `dw` tables in the text's bank, one per id space.
--   * Machines are not items: TMHMMoves maps a machine number to its move.
--   * A mart's shelf layout depends on the dialog that opens it, which the
--     script picks (`pokemart type, mart`; engine/items/mart.asm): plain
--     item lists for most, `dbw item, price` rows for TM shelves (the item
--     is a machine number from 0) and `db item, points` rows for Battle
--     Point shelves.  The type is read from the map scripts that open each
--     mart.  Four shops have their own tables outside Marts: the bargain
--     shop, the rooftop sale (two lists), the Blue Card prizes and the
--     Exp. Candy shop.

local Items = {}

local END = 0xff
local MAX_SHELF = 32
local KEYITEM_SELECTABLE = 0x80

local function nameAt(list, value)
  return list and list[value + 1] or nil
end

local function inWindow(bank, address)
  return bank and bank > 0 and address and address >= 0x4000 and address < 0x8000
end

function Items:descriptions(label, count)
  local at = self:symbol(label)
  local out = {}
  for id = 1, count do
    local address = self.rom:word(at.bank, at.address + (id - 1) * 2)
    out[id] = inWindow(at.bank, address) and self.text:string(at.bank, address) or nil
  end
  return out
end

local function menus(consts, byte)
  return nameAt(consts.itemMenuOrder, math.floor(byte / 16)), nameAt(consts.itemMenuOrder, byte % 16)
end

function Items:extractItems(results)
  self:beginStage("Items")
  local consts = self.manifest.constants
  local itemConsts = consts.items
  local names = results and results.text and results.text.names or {}
  local layout = consts.dataLayout

  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:ItemAttributes + KeyItemAttributes + TMHMMoves + descriptions",
    pockets = consts.pocketOrder,
    keyItems = {},
    machines = {},
    candies = {},
  }

  -- Regular items: id 1 is row 0 (NO_ITEM has no row).
  local A = layout.itemAttributes
  local attrs = self:symbol("ItemAttributes")
  local count = #itemConsts.itemOrder - 1
  local descriptions = self:descriptions("ItemDescriptions", count)
  for id = 1, count do
    local item = itemConsts.itemOrder[id + 1]
    local row = self.rom:bytes(attrs.bank, attrs.address + (id - 1) * A.size, A.size)
    local function b(offset) return row[offset + 1] end
    local field, battle = menus(consts, b(A.menus))
    out[item] = {
      id = item,
      index = id,
      name = names.items and names.items[id],
      source = ("ROM:ItemAttributes[%d]"):format(id - 1),
      price = b(A.price) + b(A.price + 1) * 256,
      heldEffect = nameAt(consts.heldEffectOrder, b(A.effect)) or b(A.effect),
      heldParameter = b(A.param),
      pocket = nameAt(consts.pocketOrder, b(A.pocket)) or b(A.pocket),
      pocketId = b(A.pocket),
      fieldMenu = field,
      battleMenu = battle,
      description = descriptions[id],
    }
  end
  self:tick("Items", 1, 4)

  -- Key items: id 1 (BICYCLE) is row 0.
  local K = layout.keyItemAttributes
  local keyAttrs = self:symbol("KeyItemAttributes")
  local keyDescriptions = self:descriptions("KeyItemDescriptions", #itemConsts.keyItemOrder)
  for id, item in ipairs(itemConsts.keyItemOrder) do
    local row = keyAttrs.address + (id - 1) * K.size
    local field, battle = menus(consts, self.rom:byte(keyAttrs.bank, row + K.menus))
    out.keyItems[item] = {
      id = item,
      index = id,
      name = names.keyItems and names.keyItems[id],
      selectable = self.rom:byte(keyAttrs.bank, row + K.permissions) >= KEYITEM_SELECTABLE,
      fieldMenu = field,
      battleMenu = battle,
      description = keyDescriptions[id],
    }
  end
  self:tick("Items", 2, 4)

  -- Machines: TMs, HMs and tutors by number; each one's label restarts.
  local counters = {}
  for _, machine in ipairs(self:readMachines()) do
    local prefix = machine.id:match("^(%u+)_")
    counters[prefix] = (counters[prefix] or 0) + 1
    machine.label = ("%s%02d"):format(prefix, counters[prefix])
    out.machines[machine.number] = machine
  end
  self:tick("Items", 3, 4)

  -- Exp. Candies: a list of names and their own descriptions.
  local candyNames = self:symbol("ExpCandyNames")
  local address = candyNames.address
  local candyDescriptions = self:descriptions("ExpCandyDescriptions", #itemConsts.candyOrder)
  for id, candy in ipairs(itemConsts.candyOrder) do
    local name
    name, address = self.text:string(candyNames.bank, address)
    out.candies[candy] = { id = candy, index = id, name = name, description = candyDescriptions[id] }
    if not address then break end
  end

  self:write("items", out)
  self:tick("Items", 4, 4)
  return out
end

-- ---------------------------------------------------------------- marts

-- Which reader each MARTTYPE_* dialog uses on its Marts shelf
-- (engine/items/mart.asm OpenMartDialog's table): `items` is FarReadMart's
-- plain list, `prices` the TM shelf's `dbw machine, price`, `points` the
-- Battle Point shelf's `db item, points`.  The four types that read a table
-- of their own ignore the Marts id.
local SHELF_KIND = {
  MARTTYPE_TM = "prices",
  MARTTYPE_BP = "points",
  MARTTYPE_BARGAIN = "own", MARTTYPE_ROOFTOP = "own",
  MARTTYPE_BLUECARD = "own", MARTTYPE_EXP_CANDY = "own",
}

-- `pokemart type, mart` in the map scripts and "command" objects.
function Items:martTypes(results)
  local types = {}
  local function note(cmd)
    if cmd and cmd.op == "pokemart" and cmd.args then
      local list = types[cmd.args[2]] or {}
      list[cmd.args[1]] = true
      types[cmd.args[2]] = list
    end
  end
  local scripts = results and results.scripts and results.scripts.scripts or {}
  for name, commands in pairs(scripts) do
    if name ~= "movements" and type(commands) == "table" then
      for _, cmd in ipairs(commands) do if type(cmd) == "table" then note(cmd) end end
    end
  end
  for _, map in pairs(results and results.maps or {}) do
    if type(map) == "table" then
      for _, object in ipairs(map.objects or {}) do note(object.command) end
    end
  end
  return types
end

-- A `db count`, rows, `db -1` shelf.  `width` is 1 (item), 2 (item,
-- points) or 3 (item, price word).
function Items:shelf(bank, address, width, nameOf)
  local rows = {}
  if not inWindow(bank, address) then return rows end
  local pc = address + 1
  for _ = 1, MAX_SHELF do
    local id = self.rom:byte(bank, pc)
    if id == END then break end
    local row = { item = nameOf(id) or id }
    if width == 2 then row.points = self.rom:byte(bank, pc + 1) end
    if width == 3 then row.price = self.rom:word(bank, pc + 1) end
    rows[#rows + 1] = row
    pc = pc + width
  end
  return rows
end

function Items:extractMarts(results)
  self:beginStage("Marts")
  local consts = self.manifest.constants
  local itemOrder = consts.items.itemOrder
  local function item(id) return itemOrder[id + 1] end
  local function machine(number) return consts.items.tmhmOrder[number + 1] end
  local function candy(id) return consts.items.candyOrder[id] end
  local prices = results and results.items or {}

  local types = self:martTypes(results)
  local marts = self:symbol("Marts")
  local lists, mixed = {}, {}
  for index, id in ipairs(consts.martOrder) do
    local address = self.rom:word(marts.bank, marts.address + (index - 1) * 2)
    local seen = {}
    for typeId in pairs(types[index - 1] or {}) do
      -- A shop with a table of its own passes 0 as the mart id.
      if SHELF_KIND[nameAt(consts.martTypeOrder, typeId) or ""] ~= "own" then
        seen[#seen + 1] = typeId
      end
    end
    table.sort(seen)
    if #seen > 1 then mixed[#mixed + 1] = id end
    local martType = seen[1] and nameAt(consts.martTypeOrder, seen[1]) or nil
    local kind = SHELF_KIND[martType or ""] or "items"
    local rows
    if kind == "prices" then
      rows = self:shelf(marts.bank, address, 3, machine)
    elseif kind == "points" then
      rows = self:shelf(marts.bank, address, 2, item)
    else
      rows = self:shelf(marts.bank, address, 1, item)
      for _, row in ipairs(rows) do
        local entry = prices[row.item]
        row.price = type(entry) == "table" and entry.price or nil
      end
    end
    lists[index] = { id = id, type = martType, items = rows }
  end

  local function own(label, width, nameOf)
    local at = self:symbol(label)
    return self:shelf(at.bank, at.address, width, nameOf)
  end
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:Marts + BargainShopData + RooftopSaleData + BlueCardMartData + ExpCandyShopData",
    lists = lists,
    bargain = own("BargainShopData", 3, item),
    rooftop = { own("RooftopSaleData1", 3, item), own("RooftopSaleData2", 3, item) },
    blueCard = own("BlueCardMartData", 2, item),
    expCandy = own("ExpCandyShopData", 3, candy),
    mixedTypes = #mixed > 0 and mixed or nil,
  }
  self:write("marts", out)
  self:tick("Marts", 1, 1)
  return out
end

return Items
