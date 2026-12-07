-- B on a Pokégear app goes back to the home (gpicart, 2026-11-27): the
-- map, the phone's list, the radio and the AGENDA switch to the clock card
-- (the home); only the home's B closes the gear.  A call, the phone's
-- Call/Delete menu and its SELECT page keep their own B.  PG.applyClose
-- over a stand-in Pokegear; the real run is cart/tests/drivers/pokegear.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PG = require("cart.runtime.ui.Pokegear")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local engineUpdates, phoneUpdates = 0, 0
local Fake = {}
function Fake.update() engineUpdates = engineUpdates + 1 end
function Fake:card() return self.cards[self.cardIndex] end
function Fake:switchCard(...)
  for _, id in ipairs({ ... }) do
    for i, c in ipairs(self.cards) do
      if c.id == id then self.cardIndex = i return true end
    end
  end
  return false
end
function Fake:stopRadio() self.radioStopped = true end
function Fake.updatePhone() phoneUpdates = phoneUpdates + 1 end
function Fake.stations() return {} end

local state = { dockCursor = function(gear) return gear.polishedDock, { map = true, phone = true } end }
local GearHome = { dockMove = function(_, c) return c end }
PG.applyClose({ Pokegear = Fake, state = state, canFly = function() return false end,
  Agenda = { PAGES = { "today" } }, GearHome = GearHome })

local pressed
local function gearOn(id, cards)
  local closed = false
  local list = {}
  for _, c in ipairs(cards or { "clock", "map", "phone", "radio", "agenda" }) do list[#list + 1] = { id = c } end
  local gear = setmetatable({ cards = list, cardIndex = 1, polishedCanFly = false,
    game = { input = { wasPressed = function(_, b) return b == pressed end, isDown = function() return false end } } },
    { __index = Fake })
  gear.onClose = function() closed = true end
  gear:switchCard(id)
  return gear, function() return closed end
end
local function press(gear, b)
  pressed = b
  gear:update(1 / 60)
  pressed = nil
end

for _, id in ipairs({ "map", "phone", "radio", "agenda" }) do
  local gear, closed = gearOn(id)
  press(gear, "b")
  eq(gear:card().id, "clock", id .. ": B goes back to the home")
  check(not closed(), id .. ": and the gear stays open")
  check(gear.radioStopped, id .. ": the radio stops")
  press(gear, "b")
  eq(gear.polishedDock, id, id .. ": the dock's cursor on the app left")
  check(closed(), id .. ": B on the home closes the gear")
end

-- The phone's own B: a call, the Call/Delete menu, the SELECT page.
for _, field in ipairs({ "call", "phoneSubmenu" }) do
  local gear, closed = gearOn("phone")
  gear[field] = {}
  local before = engineUpdates
  press(gear, "b")
  eq(gear:card().id, "phone", field .. ": B stays on the phone")
  check(engineUpdates == before + 1 and not closed(), field .. ": the engine's update owns B")
end
do
  local gear, closed = gearOn("phone")
  gear.phoneInfo = 3
  local before = phoneUpdates
  press(gear, "b")
  check(gear:card().id == "phone" and phoneUpdates == before + 1 and not closed(),
    "the SELECT page: B back to the list, still on the phone")
end

-- The "Today" panel on the map: B closes the panel, not the card.
do
  local gear, closed = gearOn("map")
  gear.mapToday = { backCell = { x = 1, y = 2, pick = 1 } }
  press(gear, "b")
  check(gear:card().id == "map" and gear.mapToday == nil and not closed(), "Today panel: B closes the panel")
end

-- No clock card: B closes the gear as before.
do
  local gear, closed = gearOn("map", { "map" })
  press(gear, "b")
  check(closed(), "no home: B closes the gear")
end

-- The Fly screen keeps the engine's B.
do
  local gear, closed = gearOn("map")
  gear.fly = { {} }
  local before = engineUpdates
  press(gear, "b")
  check(engineUpdates == before + 1 and not closed(), "the Fly screen: the engine's B")
end

print(("polished cart gearback: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
