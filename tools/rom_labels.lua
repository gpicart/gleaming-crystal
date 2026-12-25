-- The labels of a Polished Crystal's .sym over the keys of the cart's cache
-- ("bank:address"), for the tools that write tables of the ROM's places
-- (tools/rom_places.lua, tools/speaker_table.lua).
--
-- Polished writes many texts inside the script that shows them
-- (`writethistext`, `jumpthistext`), with no label of their own.  Those go by
-- the label before them and their order after it: "AzaleaTown_CelebiTrigger#2"
-- is the second text without a label between that label and the next one.
local RomLabels = {}
RomLabels.__index = RomLabels

-- A label the assembler named (`callthisasm` blocks and the like): its number
-- changes with every build, so it names nothing.
local function unnamed(label) return label:find("_u%d+$") ~= nil end

local function split(key)
  local bank, address = key:match("^(%x%x):(%x%x%x%x)$")
  return bank, address and tonumber(address, 16)
end

-- `text`: the cache's text table (key -> line), or nil for labels alone.
function RomLabels.parse(lines, text)
  local self = setmetatable({ keyOf = {}, labelOf = {} }, RomLabels)
  local places = {}
  local function place(bank, address, label)
    places[bank] = places[bank] or {}
    table.insert(places[bank], { address = address, label = label })
  end
  for line in lines do
    local bank, address, label = line:match("^(%x%x):(%x%x%x%x) (%S+)")
    if bank and not unnamed(label) then
      local key = (bank .. ":" .. address):lower()
      self.keyOf[label] = key
      if not self.labelOf[key] then
        self.labelOf[key] = label
        place(bank:lower(), tonumber(address, 16), label)
      end
    end
  end
  for key in pairs(text or {}) do
    local bank, address = split(tostring(key))
    if bank and not self.labelOf[key] then place(bank, address) end
  end
  for bank, list in pairs(places) do self:nameTexts(bank, list) end
  return self
end

-- Names the texts without a label in one bank: "<label before>#<order>".
function RomLabels:nameTexts(bank, list)
  table.sort(list, function(a, b) return a.address < b.address end)
  local before, order
  for _, p in ipairs(list) do
    if p.label then
      before, order = p.label, 0
    elseif before then
      order = order + 1
      local name, key = ("%s#%d"):format(before, order), ("%s:%04x"):format(bank, p.address)
      self.keyOf[name], self.labelOf[key] = key, name
    end
  end
end

function RomLabels.read(path, text)
  local file = assert(io.open(path))
  local self = RomLabels.parse(file:lines(), text)
  file:close()
  return self
end

return RomLabels
