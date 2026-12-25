-- The save guard (cart/runtime/SaveGuard.lua, phase 38, PR 6): which saves
-- are the cart's, the stamp it leaves, and the line a player gets for a
-- save plain Crystal wrote.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SaveGuard = require("cart.runtime.SaveGuard")
local Ask = require("cart.runtime.ui.Ask")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function eachMon(save, fn)
  for _, mon in ipairs(save.party or {}) do fn(mon) end
  for _, box in pairs(save.boxes or {}) do for _, mon in ipairs(box) do fn(mon) end end
end
local crystalMon = function()
  return { species = "SENTRET", dvs = { attack = 10, defense = 10, speed = 10, special = 10 } }
end
local polishedMon = function() return { species = "SENTRET", dvs = { hp = 1, attack = 2, nature = "ADAMANT" } } end

-- judge
eq(SaveGuard.judge({ gleamingCart = { v = 1 }, party = { crystalMon() } }, eachMon), "carts", "a stamped save")
eq(SaveGuard.judge({ gleamingCart = { foreign = true }, party = { polishedMon() } }, eachMon), "foreign",
  "a save refused before stays refused")
eq(SaveGuard.judge({ gleamingOptions = {}, party = { crystalMon() } }, eachMon), "carts", "the cart's options")
eq(SaveGuard.judge({ polishedLuckyDay = 3, party = { crystalMon() } }, eachMon), "carts", "the lucky number's day")
eq(SaveGuard.judge({ party = {}, boxes = { { polishedMon() } } }, eachMon), "carts", "a boxed mon with six DVs")
eq(SaveGuard.judge({ party = {} }, eachMon), "empty", "no Pokemon and no mark")
eq(SaveGuard.judge({ party = { crystalMon() } }, eachMon), "foreign", "plain Crystal's save")
eq(SaveGuard.judge(nil, eachMon), "empty", "no save")

-- check: stamps
local old = { polishedLuckyDay = 1, party = { crystalMon() } }
local may = SaveGuard.check(old, eachMon)
check(may and old.gleamingCart and old.gleamingCart.v == 1, "an older cart save is stamped and converted")
local plain = { party = { crystalMon() }, player = { name = "GOLD", id = 123 } }
may = SaveGuard.check(plain, eachMon)
check(not may and plain.gleamingCart.foreign, "plain Crystal's save is stamped foreign, not converted")
plain.gleamingOptions = {}  -- the cart wrote its options while playing it
check(not SaveGuard.check(plain, eachMon), "and stays foreign on the next load")
local empty = { party = {} }
check(SaveGuard.check(empty, eachMon) and empty.gleamingCart.v == SaveGuard.LINE, "an empty save is taken")

-- oldLine: a save of Gleaming 1.x, which 2.0 does not continue
eq(SaveGuard.oldLine({ gleamingCart = { v = 1 }, party = { polishedMon() } }, eachMon), true, "stamped by 1.x")
eq(SaveGuard.oldLine({ gleamingOptions = {}, party = { polishedMon() } }, eachMon), true, "older than the stamp")
eq(SaveGuard.oldLine(old, eachMon), true, "and still old once check has stamped it")
eq(SaveGuard.oldLine({ gleamingCart = { v = 2 }, party = { polishedMon() } }, eachMon), false, "2.0's own")
eq(SaveGuard.oldLine({ party = { crystalMon() } }, eachMon), false, "plain Crystal's has its own line")
eq(SaveGuard.oldLine({ party = {} }, eachMon), false, "an empty save")
eq(SaveGuard.oldLine(nil, eachMon), false, "no save")
eq(#Ask.lines(SaveGuard.OLD_LINE_TEXT), 4, "the notice is four lines")
for _, line in ipairs(Ask.lines(SaveGuard.OLD_LINE_TEXT)) do
  check(#line <= 18, "a line of the notice fits: " .. line)
end

-- foreign: told once per game, on a settled world
local shown = {}
local world = { showText = function(_, text, done) shown[#shown + 1] = text; if done then done() end end }
local settled = true
SaveGuard.state.settled = function() return settled end
check(SaveGuard.foreign(plain), "the player is told")
check(not SaveGuard.foreign(plain), "not twice for the same game (a retry, an autosave)")
settled = false
SaveGuard.step({ world = world })
eq(#shown, 0, "not while the world is busy")
settled = true
SaveGuard.step({ world = world })
SaveGuard.step({ world = world })
eq(#shown, 1, "the line, once")
eq(shown[1], SaveGuard.FOREIGN_TEXT, "the guard's line")
for line in SaveGuard.FOREIGN_TEXT:gmatch("[^\n\f\v]+") do
  check(#line:gsub("\195\169", "e") <= 18, "a line fits the text box: " .. line)
end

-- apply: a new game's save is stamped
local handlers, listeners = {}, {}
local mod = { events = { on = function(_, name, fn) handlers[name] = fn end } }
SaveGuard.apply(mod, { settled = function() return true end, onStep = function(fn) listeners[#listeners + 1] = fn end })
local fresh = {}
handlers["save.created"]({ save = fresh })
check(fresh.gleamingCart and fresh.gleamingCart.v == SaveGuard.LINE, "save.created stamps the new game")
eq(listeners[1], SaveGuard.step, "the line hangs on the step")

-- An export to .sav that would lose boxes 15 to 20 is refused (B12).
eq(SaveGuard.lostBoxes({ boxes = { { 1 }, [14] = { 1 } } }), nil, "boxes 1 and 14: nothing lost")
eq(SaveGuard.lostBoxes({ boxes = { [15] = {}, [20] = {} } }), nil, "empty boxes past 14: nothing lost")
eq(SaveGuard.lostBoxes({ boxes = { [20] = { 1 }, [15] = { 1 }, [3] = { 1 } } }), "15, 20", "boxes 15 and 20 named")
eq(SaveGuard.lostBoxes({}), nil, "no boxes")
local exported = 0
local StandIn = { exportSav = function(_, version) exported = exported + 1; return "BYTES", version end }
SaveGuard.applyExport(StandIn)
local bytes, why = StandIn.exportSav({ boxes = { [1] = { 1 }, [17] = { 1 } } }, "crystal")
eq(bytes, nil, "box 17 full: no bytes")
eq(why, "Box 17 holds Pokémon, and a Crystal .sav has only 14 boxes. Move it to boxes 1 to 14, then export again.",
  "  and the sentence")
check(SaveGuard.exportRefused("15, 20"):find("Boxes 15, 20 hold", 1, true) ~= nil, "two boxes: plural")
eq(exported, 0, "  and the engine's export is not run")
bytes, why = StandIn.exportSav({ boxes = { [1] = { 1 } } }, "crystal")
eq(bytes, "BYTES", "boxes 1 to 14 only: the engine's export")
eq(why, "crystal", "  with its own arguments and answer")

print(("polished cart save guard: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
