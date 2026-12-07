-- The phone's non-trainer callers by Polished's names.
--
-- data/phone/non_trainer_names.asm: Polished writes them in mixed case and
-- gives Bill and Elm a second line ("Prof.Elm:" over "#mon Prof."), where
-- the engine has Crystal's "PROF.ELM" and nothing under it.  The engine's
-- Phone.contactName answers the Pokegear's rows and the ring's caller line
-- (name, then the line under it), so the cart wraps it: a non-trainer row
-- still carrying the engine's own name gets Polished's, whatever line
-- the engine put under it.  A name a mod set
-- through the phone_contacts registry is left alone.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local ROOT = (... or "cart.runtime.PhoneNames"):gsub("PhoneNames$", "")
local PhoneNames = {}

-- The engine's name -> Polished's name and second line.
PhoneNames.NAMES = {
  MOM = { "Mom" },
  ["BIKE SHOP"] = { "Miracle Cycle" },
  BILL = { "Bill", "Pokémaniac" },
  ["PROF.ELM"] = { "Prof.Elm", "Pokémon Prof." },
}

function PhoneNames.wrap(Phone)
  if Phone.gleamingNames then return false end
  local contactName = Patch.original(Phone, "contactName")
  Patch.wrap(Phone, "contactName", function(id, trainerData)
    local name, className = contactName(id, trainerData)
    local contact = Phone.CONTACTS[id or -1]
    -- Not keyed on className: the engine builds a contact's name once, from
    -- the events it read then, and the line under it on every call, from
    -- the events read last.  After a CONTINUE that reloads Polished's
    -- events the row is Crystal's "PROF.ELM" over Polished's "Pokémon
    -- Prof." (phase 36: the league driver's ring), so the engine's own
    -- name is enough to swap both.
    local polished = contact and not contact.class and PhoneNames.NAMES[name]
    if polished then return polished[1], polished[2] end
    return name, className
  end)
  Phone.gleamingNames = true
  return true
end

-- Playtest (2026-11-16): the phone book's slots.  The engine registers its
-- contacts (the `phone_contacts` registry) from Crystal's data, by Crystal's
-- slots, and folds those rows over the book of the events it reads
-- (Phone.useRegistry, Phone.useExtracted).  Polished put Lyra at slot 5
-- and Jack, Beverly and Huey one slot down, and the registry refuses to
-- move an index, so Lyra's calls rang as "Jack: Schoolboy" and the trainer
-- rows carried Crystal's script addresses.  After each fold the cart puts
-- Polished's own rows back on Polished's slots (Phone.registerInto over the
-- routed tables), leaving any slot Polished has no row for (a mod's) as
-- the registry made it.

-- Polished's phone times have four bits (MORN 1, DAY 2, EVE 4, NITE 8:
-- ANYTIME 15); the engine's three (MORN 1, DAY 2, NITE 4), and its clock
-- calls the evening NITE: EVE and NITE both answer the engine's NITE.
function PhoneNames.time(mask)
  mask = tonumber(mask) or 0
  local out = mask % 4
  if math.floor(mask / 4) % 4 > 0 then out = out + 4 end
  return out
end

-- Polished's rows by slot, from `data` (gen2EventTables, gen2Constants).
function PhoneNames.book(Phone, data)
  if type(data) ~= "table" or type(data.gen2EventTables) ~= "table" then return nil end
  local rows = {}
  local collector = { register = function(_, id, row)
    if type(id) == "string" and id:find("^PHONE_UNUSED") then return end
    if type(row) == "table" and type(row.index) == "number" then rows[row.index] = row end
  end }
  local ok = pcall(Phone.registerInto, collector, data)
  if not ok or next(rows) == nil then return nil end
  for _, row in pairs(rows) do
    row.calleeTime = PhoneNames.time(row.calleeTime)
    row.callerTime = PhoneNames.time(row.callerTime)
  end
  return rows
end

local function copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = type(v) == "table" and copy(v) or v end
  return out
end

-- The phone book with no limit (docs/dev/pokegear-phone-plan.md, "No
-- limit"): as many slots as the contact table has rows (its highest index,
-- so a mod's contact has one too), where the engine keeps Crystal's ten.
-- Phone.state pads a shorter saved list to the new size.
function PhoneNames.unlimit(Phone)
  local size = require(ROOT .. "PhoneBook").size(Phone.CONTACTS)
  if Phone.CONTACT_LIST_SIZE ~= size then Phone.CONTACT_LIST_SIZE = size end
  return size
end

-- Puts Polished's rows on their slots; returns how many.
function PhoneNames.reslot(Phone, data)
  local rows = PhoneNames.book(Phone, data)
  if not rows then
    PhoneNames.unlimit(Phone)
    return 0
  end
  local n = 0
  for index, row in pairs(rows) do
    Phone.CONTACTS[index] = copy(row)
    n = n + 1
  end
  PhoneNames.unlimit(Phone)
  return n
end

function PhoneNames.wrapSlots(Phone, getData)
  if Phone.gleamingSlots then return false end
  Phone.gleamingSlots = true
  local useRegistry, useExtracted = Patch.original(Phone, "useRegistry"), Patch.original(Phone, "useExtracted")
  local last
  Patch.wrap(Phone, "useRegistry", function(data, ...)
    local r = useRegistry(data, ...)
    if data then last = data end
    PhoneNames.reslot(Phone, last or getData())
    return r
  end)
  Patch.wrap(Phone, "useExtracted", function(...)
    local r = useExtracted(...)
    PhoneNames.reslot(Phone, last or getData())
    return r
  end)
  return true
end

function PhoneNames.apply(Log, mod)
  local ok, Phone = Patch.require("src.core.gen2.Phone")
  if not ok then
    if Log then Log.say("phone names: the engine's phone did not load (%s)", tostring(Phone)) end
    return false
  end
  PhoneNames.wrapSlots(Phone, function() return mod and mod.game and mod.game.data end)
  local n = PhoneNames.reslot(Phone, mod and mod.game and mod.game.data)
  if Log then
    Log.say("phone book: %d of Polished's contacts on Polished's slots (Lyra at 5), %d slots",
      n, Phone.CONTACT_LIST_SIZE)
  end
  return PhoneNames.wrap(Phone)
end

return PhoneNames
