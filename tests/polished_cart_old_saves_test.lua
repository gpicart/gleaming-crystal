-- Bringing a 1.0 save from the main menu (cart/runtime/OldSaves.lua and
-- ui/OldSavesView.lua, docs/dev/old-saves-plan.md, PR 2), with the engine's
-- slots over the stub's files.  No LOVE, no ROM: the real run is
-- cart/tests/drivers/bringsave.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
love = require("tests.love_stub")
local SaveData = require("src.core.SaveData")
local GameVersion = require("src.core.GameVersion")
local Save = require("src.core.gen2.Save")
dofile("cart/runtime/Boot.lua").apply({ game = {}, hooks = { wrap = function() end } })
GameVersion.set("crystal")
local OldSaves = require("cart.runtime.OldSaves")
local OldSavesView = require("cart.runtime.ui.OldSavesView")
local SmallFont = require("cart.runtime.ui.SmallFont")
local TitleView = require("cart.runtime.ui.TitleView")
local SaveGuard = require("cart.runtime.SaveGuard")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local fs = love.filesystem

local function fixture(name)
  local f = assert(io.open("tests/fixtures/old_saves/" .. name .. ".save"))
  local bytes = f:read("*a")
  f:close()
  return bytes
end

-- A fixture in a new slot of the mod alone, or of the 1.0 cartridge.
local function plant(name, cart)
  local slot = cart and SaveData.createCartSlot(OldSaves.CART) or not cart and SaveData.createSlot("crystal")
  local path = ("saves/%s/%s.lua"):format(cart and "cart_" .. OldSaves.CART or "crystal", slot)
  local bytes = fixture(name)
  fs.write(path, bytes)
  return { slot = slot, path = path, bytes = bytes }
end

local function monCount(save)
  local n = #(save.party or {})
  for _, box in pairs(save.boxes or {}) do n = n + #box end
  return n
end

local events, hooks = {}, {}
local mod = { game = { data = {} }, events = { on = function(_, name, fn) events[name] = fn end },
  hooks = { wrap = function(_, name, fn) hooks[name] = fn end } }
OldSaves.apply(mod)
local function rows()
  return hooks["ui.title_menu.items"](function(_, items) return items end, {}, { { value = "new" } })
end

-- Nothing to bring: no row, and looking for it writes nothing.
eq(#OldSaves.find(), 0, "no 1.0 save")
eq(#rows(), 1, "no row")

local alone, cart = plant("phase32-house", false), plant("phase32-red", true)
local used = SaveData.createSlot("crystal")
SaveData.setActiveSlot("crystal", used)
local entries = OldSaves.find()
eq(#entries, 2, "the mod alone's and the cartridge's")
check(entries[1].cart == nil and entries[1].slot == alone.slot, "the mod alone's first")
check(entries[2].cart == OldSaves.CART and entries[2].slot == cart.slot, "then the 1.0 cartridge's")
eq(rows()[2].value, OldSaves.ROW.value, "the row, after the engine's")
eq(OldSaves.active(entries), nil, "CONTINUE would not open one")

-- The whole save, into the slot in use, which was empty.
local game = { data = {}, modStatus = { loaded = {} } }
local slot = OldSaves.whole(game, entries[1])
eq(slot, used, "the empty slot in use is taken")
local brought = Save.load("crystal")
check(brought and brought.gleamingCart.v == SaveGuard.LINE, "it is the one CONTINUE opens, stamped as 1.2's")
eq(monCount(brought), monCount(entries[1].save), "with its Pokemon")
check(brought.meta.playthroughId ~= (entries[1].save.meta or {}).playthroughId, "a game of its own")
eq(#OldSaves.find(), 2, "and not a 1.0 save")

-- Again: the slot in use has a save now, so another one is made.
local second = OldSaves.whole(game, entries[2])
check(second ~= used and second ~= alone.slot, "a new slot")
eq(SaveData.activeSlot("crystal"), second, "in use")
check(Save.load("crystal").meta.playthroughId ~= brought.meta.playthroughId, "another game")

-- A write that fails changes nothing.
local real, before = fs.write, #SaveData.listSlots("crystal")
fs.write = function(name, ...)
  if name:find("^saves/") then return false, "disk full" end
  return real(name, ...)
end
local failed, why = OldSaves.whole(game, entries[1])
fs.write = real
check(failed == nil and why == "disk full", "a full disk is told")
eq(SaveData.activeSlot("crystal"), second, "the slot in use is the same")
eq(#SaveData.listSlots("crystal"), before, "and no empty slot is left")

-- Only the Pokemon: a new game, which moves to its own slot on SAVE.
local fresh
local function start()
  fresh = Save.newGame({})
  fresh.gleamingCart = { v = SaveGuard.LINE }  -- SaveGuard.apply's, on the same event
  events["save.created"]({ save = fresh })
end
local kept = SaveData.readSlotSource("crystal", second)
check(OldSaves.newGame(entries[1], start), "the new game starts")
check(#fresh.party == 0 and monCount(fresh) == 12, "its team, boxes and Day Cares wait in the PC")
local first = fresh.boxes[1][1].species
check(fresh.pokedex.caught[first] and fresh.pokedex.seen[first], "and are in the Pokedex, as after a trade")
eq(SaveData.activeSlot("crystal"), second, "no slot is taken before SAVE")
Save.save(fresh)
local own = SaveData.activeSlot("crystal")
check(own ~= second and fresh[OldSaves.MARK] == nil, "SAVE takes one")
Save.save(fresh)
eq(SaveData.activeSlot("crystal"), own, "once")
eq(SaveData.readSlotSource("crystal", second), kept, "the 1.2 save that was in use is as it was")
start()
check(monCount(fresh) == 0 and fresh[OldSaves.MARK] == nil, "a plain NEW GAME brings nothing")
local started, none = OldSaves.newGame({ save = { party = {}, boxes = {} } }, function() error("started") end)
check(started == false and none == "none", "a save with no Pokemon starts nothing")

-- In the 1.2 cartridge: its own slots, the same 1.0 saves.
SaveData.setCart("gleaming_crystal_2", "abc")
eq(#OldSaves.find(), 2, "the cartridge finds both")
local inCart = OldSaves.whole(game, entries[1])
eq(SaveData.activeCartSlot("gleaming_crystal_2"), inCart, "into the cartridge's slots")
eq(Save.load("crystal").meta.cartHash, "abc", "sealed by this cartridge")
SaveData.setCart(nil)

for _, planted in ipairs({ alone, cart }) do
  eq(fs.read(planted.path), planted.bytes, planted.path .. " is byte for byte the same")
end

-- ------------------------------------------------------------ the screens

local input = { pressed = {} }
function input:wasPressed(k) return self.pressed[k] == true end
local stack = { list = {} }
function stack:push(s) self.list[#self.list + 1] = s end
function stack:pop() self.list[#self.list] = nil end
function stack:top() return self.list[#self.list] end
local shown = 0
local screen = { data = {}, input = input, stack = stack }
function screen.showMainMenu() stack.list = {} shown = shown + 1 end
local calls = {}
local fake = { find = function() return entries end, result = "slot7",
  whole = function(self) calls[#calls + 1] = "whole" return self and "slot7" end,
  newGame = function() calls[#calls + 1] = "pokemon" return false, "full" end }
local function open(entry)
  stack.list = {}
  local view = OldSavesView.open({ game = screen }, entry, { OldSaves = fake })
  view.delay = 0
  return view
end
local function press(view, ...)
  for _, k in ipairs({ ... }) do
    input.pressed = { [k] = true }
    view:update()
  end
  input.pressed = {}
end

local view = open()
check(not view.picking, "two saves: the list")
press(view, "down", "a")
check(view.picking and view.index == 2, "A on the second: its question")
press(view, "b")
check(not view.picking, "B: the list again")
press(view, "a", "a")
eq(calls[1], "whole", "Whole save is the first row")
eq(view.answer.title, "Your save is in slot 7", "told where it is")
press(view, "a")
eq(shown, 1, "then the main menu")
view = open(entries[1])
check(view.picking, "CONTINUE's save goes straight to the question")
press(view, "down", "a")
eq(calls[2], "pokemon", "Only Pokemon")
eq(view.answer.title, OldSavesView.TOLD.full[1], "a refusal is told")
press(view, "b")
check(view.answer == nil and view.picking and stack:top() == view, "and leaves the question up")
press(view, "b")
eq(#stack.list, 0, "B closes it")

-- Every line fits, and every row is on the screen.
local function inside(list, what)
  for _, d in ipairs(list) do
    local w = d.small and SmallFont.width(d.small) or d.w or 0
    check(d.x >= 0 and d.x + w <= 160 and d.y >= 0 and d.y + (d.h or 7) <= 144, what .. ": inside the screen")
  end
end
local item = view.items[1]
for index = 1, 6 do
  inside(OldSavesView.list({ items = { item, item, item, item, item, item }, index = index }), "the list")
end
for option = 1, 2 do
  inside(OldSavesView.list({ items = { item }, index = 1, picking = true, option = option }), "the question")
end
local width = OldSavesView.OPTION.w - 12
check(SmallFont.width(OldSavesView.LABELS.wholeDetail) <= width, "Whole save's line fits")
check(SmallFont.width(OldSavesView.LABELS.pokemonDetail:format(400)) <= width, "and Only Pokemon's, with 400")
for key, lines in pairs(OldSavesView.TOLD) do
  for _, line in ipairs(lines) do check(SmallFont.width(line) <= width, key .. " fits: " .. line) end
end
eq(OldSavesView.first(5, 6), 2, "the list scrolls to the fifth")
eq(OldSavesView.first(6, 6), 3, "and to the last")
eq(OldSavesView.first(1, 2), 1, "a short one stays")

-- The main menu's side: what opens the screens.
local deps, opened = { OldSaves = OldSaves, SaveGuard = SaveGuard }, {}
local function record(_, entry) opened[#opened + 1] = entry or "all" end
local function noMon() end
check(TitleView.openOld({}, OldSaves.ROW.value, deps, record, noMon) and opened[1] == "all", "the row opens the list")
SaveData.setActiveSlot("crystal", alone.slot)
check(TitleView.openOld({ save = { gleamingCart = { v = 1 } } }, "continue", deps, record, noMon)
  and opened[2].slot == alone.slot, "CONTINUE on a 1.0 save opens its question")
check(not TitleView.openOld({ save = { gleamingCart = { v = 2 } } }, "continue", deps, record, noMon),
  "1.2's own save goes on")
check(not TitleView.openOld({}, "new", deps, record, noMon), "and so does New Game")

print(("old saves: %d/%d"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
