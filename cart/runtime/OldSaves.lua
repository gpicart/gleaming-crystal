-- The saves of Gleaming 1.x found from 2.0's main menu, and bringing one
-- over (docs/dev/old-saves-plan.md, PR 2).
--
--   OldSaves.find     every 1.x save in plain Crystal's slots (the mod
--                     alone) and in the 1.x cartridge's.  Read only: it goes
--                     by the engine's list of slots and never touches one
--   OldSaves.whole    the whole save (SaveUpgrade.whole) written to a slot
--                     of its own, which becomes the one CONTINUE opens
--   OldSaves.newGame  a new game with the save's Pokemon in the PC from the
--                     start.  It moves to a slot of its own on its first
--                     SAVE, so leaving before that changes nothing and a
--                     2.0 save in the slot in use is never written over
--
-- A brought save is another game to the engine: it gets a playthrough id of
-- its own, so its autosaves do not mix with the old one's.  The rules of the
-- conversion are SaveUpgrade.lua's; the screens, ui/OldSavesView.lua's.
local ROOT = ((...) or "cart.runtime.OldSaves"):gsub("OldSaves$", "")
local HookOrder = require(ROOT .. "HookOrder")
local Patch = require(ROOT .. "Patch")
local SaveUpgrade = require(ROOT .. "SaveUpgrade")
local SaveGuard = require(ROOT .. "SaveGuard")
local DexForms = require(ROOT .. "DexForms")

local OldSaves = {}

-- The 1.x cartridge's id, as the launcher keeps its saves.
OldSaves.CART = "gleaming_crystal"
OldSaves.ROW = { value = "old_saves", label = "1.x save" }
-- On a new game's save until its first SAVE: it still needs its slot.  In
-- the save, so a retry's or an autosave's copy of it keeps it.
OldSaves.MARK = "gleamingOwnSlot"
OldSaves.state = { pending = nil }

local function SaveData() return require("src.core.SaveData") end
local function Save() return require("src.core.gen2.Save") end
local function Mon() return require("src.battle.gen2.Mon") end
local function version() return require("src.core.GameVersion").get() end

-- ------------------------------------------------------------ finding them

-- The slots the engine has on its list for a place, without asking it to
-- tidy them up (SaveData.listSlots may move or register files).
local function slotsOf(registry)
  return type(registry) == "table" and type(registry.list) == "table" and registry.list or {}
end

-- The save as the engine loads it, or nil.
local function decode(source)
  local save = source and require("src.core.SaveSerializer").decode(source)
  if type(save) ~= "table" then return nil end
  Save().migrate(save)
  Save().normalize(save)
  return save
end

local function add(out, entry, source)
  local ok, save = pcall(decode, source)
  if ok and save and SaveGuard.oldLine(save, Mon().eachSaveMon) then
    entry.save = save
    out[#out + 1] = entry
  end
end

-- { { cart (the cartridge's id, or nil with the mod alone), slot, save }... }
function OldSaves.find()
  local Data, out = SaveData(), {}
  local options = Data.loadOptions()
  local game = version()
  for _, slot in ipairs(slotsOf((options.saveSlots or {})[game])) do
    add(out, { slot = slot }, Data.readSlotSource(game, slot))
  end
  for _, slot in ipairs(slotsOf((options.cartSlots or {})[OldSaves.CART])) do
    add(out, { cart = OldSaves.CART, slot = slot }, Data.readCartSlotSource(OldSaves.CART, slot))
  end
  return out
end

-- The entry of the save CONTINUE would open, when that is a 1.x one.
function OldSaves.active(entries)
  local Data = SaveData()
  local cart = Data.getCart()
  local slot = cart and Data.activeCartSlot(cart) or not cart and Data.activeSlot(version())
  for _, entry in ipairs(entries) do
    if entry.cart == cart and entry.slot == slot then return entry end
  end
  return nil
end

-- ------------------------------------------------------------ a slot for it

-- Whether a slot has no file, readable or not.
local function empty(cart, slot)
  local fs = SaveData().persistenceFs()
  local path = ("saves/%s/%s.lua"):format(cart and "cart_" .. cart or version(), slot)
  for _, suffix in ipairs({ "", ".bak", ".tmp" }) do
    if fs.getInfo(path .. suffix) then return false end
  end
  return true
end

-- The slot a brought game goes to, in the place the game is running from:
-- the one in use when it has never been saved to, otherwise a new one.
-- Returns its id and whether it was made now.
function OldSaves.freeSlot()
  local Data = SaveData()
  local cart = Data.getCart()
  local active = cart and Data.activeCartSlot(cart) or not cart and Data.activeSlot(version())
  if active and empty(cart, active) then return active, false end
  if cart then return Data.createCartSlot(cart), true end
  return Data.createSlot(version()), true
end

local function use(slot)
  local Data = SaveData()
  local cart = Data.getCart()
  if cart then return Data.setActiveCartSlot(cart, slot) end
  return Data.setActiveSlot(version(), slot)
end

local function write(slot, save)
  local Data = SaveData()
  local cart = Data.getCart()
  if cart then
    Data.cartSlotPlaythroughId(cart, slot, save)
    return Data.writeCartSlot(cart, slot, save)
  end
  Data.slotPlaythroughId(version(), slot, save)
  return Data.writeSlot(version(), slot, save)
end

local function discard(slot)
  local Data = SaveData()
  local cart = Data.getCart()
  if cart then Data.deleteCartSlot(cart, slot) else Data.deleteSlot(version(), slot) end
end

-- ------------------------------------------------------------ the two ways

-- The save's papers: written now, by these mods, in this cartridge, and a
-- game of its own.
local function meta(game)
  local Data = SaveData()
  local mods = game.modStatus and game.modStatus.loaded
  local out = Data.buildMeta(mods, { cartId = Data.getCart(), cartHash = Data.getCartHash() })
  out.playthroughId = Data.newPlaythroughId()
  return out
end

-- Brings the whole save.  The slot it is in now, or nil and why; the slot
-- in use does not change unless it was written.
function OldSaves.whole(game, entry)
  local save, why = SaveUpgrade.whole(entry.save)
  if not save then return nil, why end
  Mon().eachSaveMon(save, function(mon) Mon().refreshStats(mon, game.data) end)
  save.meta = meta(game)
  save.savedAt = save.meta.savedAt
  local slot, made = OldSaves.freeSlot()
  if not slot then return nil, "no slot" end
  local ok, err = write(slot, save)
  if not ok then
    if made then discard(slot) end
    return nil, err or "not written"
  end
  use(slot)
  return slot
end

-- What a trade does to the Pokedex, for each of them.
local function register(save, mons)
  save.pokedex = save.pokedex or {}
  local dex = save.pokedex
  dex.seen, dex.caught = dex.seen or {}, dex.caught or {}
  for _, mon in ipairs(mons) do
    if mon.species and not mon.isEgg then
      dex.seen[mon.species], dex.caught[mon.species] = true, true
      DexForms.markMon(save, mon, "caught")
    end
  end
end

-- Puts the Pokemon of `old` in the new game's save.  How many, or nil.
function OldSaves.give(old, save, data)
  local count, why = SaveUpgrade.givePokemon(old, save)
  if not count then return nil, why end
  register(save, (SaveUpgrade.pokemon(old)))
  Mon().eachSaveMon(save, function(mon) Mon().refreshStats(mon, data) end)
  return count
end

-- Whether they all fit: nil, or "none" or "full".
function OldSaves.refusal(entry)
  local count = SaveUpgrade.givePokemon(entry.save, { boxes = {} })
  if not count then return "full" end
  return count == 0 and "none" or nil
end

-- Starts a new game that takes them (`start` is the main menu's New Game).
function OldSaves.newGame(entry, start)
  local why = OldSaves.refusal(entry)
  if why then return false, why end
  OldSaves.state.pending = entry.save
  local ok, err = pcall(start)
  OldSaves.state.pending = nil
  if not ok then error(err, 0) end
  return true
end

-- The first SAVE of such a game: its slot is the one in use from here on.
function OldSaves.settle(save)
  if type(save) ~= "table" or not save[OldSaves.MARK] then return end
  local slot = OldSaves.freeSlot()
  if not slot then return end
  use(slot)
  save[OldSaves.MARK] = nil
end

-- ------------------------------------------------------------ the wiring

function OldSaves.apply(mod, Log)
  mod.hooks:wrap("ui.title_menu.items", function(nextFn, g, items)
    items = nextFn(g, items) or items
    if #OldSaves.find() > 0 then
      items[#items + 1] = { label = OldSaves.ROW.label, value = OldSaves.ROW.value }
    end
    return items
  end, HookOrder.of("ui.title_menu.items", "OldSaves"))
  mod.events:on("save.created", function(p)
    local old = OldSaves.state.pending
    if not (old and p and p.save) then return end
    OldSaves.state.pending = nil
    local count = OldSaves.give(old, p.save, mod.game and mod.game.data)
    p.save[OldSaves.MARK] = true
    if Log then Log.say("old saves: %s Pokemon of a 1.x save in the new game's PC", tostring(count)) end
  end)
  local save = Patch.original(Save(), "save")
  Patch.wrap(Save(), "save", function(data, ...)
    OldSaves.settle(data)
    return save(data, ...)
  end)
  if Log then Log.say("old saves: the main menu's 1.x save row") end
end

return OldSaves
