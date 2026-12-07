-- Polished's Wing Case (cart/runtime/WingCase.lua and ui/WingCase.lua),
-- without the ROM: the tree's roll, the cap, CheckEVCap, the quantity steps
-- and the lines.  The real run is cart/tests/drivers/wings.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local WingCase = require("cart.runtime.WingCase")
local UI = require("cart.runtime.ui.WingCase")
local Stats = require("cart.runtime.battle.Stats")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function check(ok, label) eq(ok and true or false, true, label) end
local function seq(list) return function() return table.remove(list, 1) end end

-- The tree: 6 in 60, then 1 to 10.
local save = {}
local wing, q = WingCase.treeDrop(save, seq({ 3, 9 }))
eq(wing, 4, "roll 3 is the fourth wing (Swift)")
eq(q, 10, "a 9 gives ten")
eq(save.polishedWings[4], 10, "into the case")
eq(WingCase.treeDrop(save, seq({ 6, 0 })), nil, "6 and up is no wing")
save.polishedWings[1] = 995
wing, q = WingCase.treeDrop(save, seq({ 0, 9 }))
eq(save.polishedWings[1], 999, "the count stops at 999")
eq(WingCase.treeDrop(save, seq({ 0, 0 })), nil, "none past 999")
eq(WingCase.foundName("Health Wing", 1), "Health Wing", "one wing")
eq(WingCase.foundName("Health Wing", 2), "Health Wings", "an s past one")

-- The headbutt's conditions.
local shown
local io = { hasCase = function() return true end, hasSet = function() return false end,
  random = seq({ 0, 0 }), show = function(w, n) shown = { w, n } end }
eq(WingCase.headbutt({}, io), nil, "no tree set, no wing")
io.hasSet = function() return true end
io.hasCase = function() return false end
eq(WingCase.headbutt({}, io), nil, "no case, no wing")
io.hasCase = function() return true end
eq(WingCase.headbutt({}, io), 1, "a set and the case: a wing")
eq(shown and shown[2], 1, "and its line")

-- The offer and CheckEVCap.
eq(WingCase.offer(999), 252, "at most 252 at once")
eq(WingCase.offer(12), 12, "else the count")
local evs = { hp = 250, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
local n, clamped = WingCase.evCap(evs, "hp", 3, Stats)
eq(n, 2, "252 per stat")
eq(clamped, true, "clamped")
evs = { hp = 252, attack = 252, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
n, clamped = WingCase.evCap(evs, "defense", 10, Stats)
eq(n, 6, "510 in all")
n, clamped = WingCase.evCap(evs, "hp", 1, Stats)
eq(n, 0, "nothing fits")
n, clamped = WingCase.evCap(evs, "defense", 4, Stats)
eq(clamped, false, "under the room is not clamped")

-- The use.
local mon = { statExp = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
save = { polishedWings = { 0, 0, 0, 0, 0, 5 } }
eq(WingCase.use(save, mon, 6, 3), true, "a Clever Wing use")
eq(mon.statExp.specialDefense, 3, "Special Defense EVs")
eq(save.polishedWings[6], 2, "the wings taken")
eq(WingCase.use(save, mon, 6, 3), false, "not more than the case holds")

-- The menu, the steps and the lines.
local state = { names = { "Health Wing", "Muscle Wing", "Resist Wing", "Swift Wing", "Genius Wing", "Clever Wing" },
  ui = { texts = { raises = "Raises {STRBUF}.{DONE}", cancel = "Don't use.         ",
    only = "Only {NUM} will be\napplied. Proceed?{DONE}", will = "{NUM} will be\napplied. Proceed?{DONE}" },
    stats = { "Health", "Attack", "Defense", "Speed", "Sp.Atk", "Sp.Def" } } }
local rows = UI.rows(state, WingCase, { polishedWings = { 3, 300, 0, 5, 1, 0 } })
-- The panel's order (extras plan, decision 3): the stats, Speed last, no Cancel.
eq(rows[4].name, "Genius Wing", "Genius fourth (Sp.Atk)")
eq(rows[4].stat, "specialAttack", "on the Sp.Atk row")
eq(rows[6].name, "Swift Wing", "Swift last")
eq(rows[6].count, 5, "with the case's count")
eq(#rows, 6, "no Cancel row")
eq(UI.description(state, rows[6]), "Raises Speed.", "Swift raises Speed")
eq(UI.each(state, rows[6]), "Swift Wing: Speed +1 EV each.", "the footer's line")

-- The screen's draw list.
local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local view = { name = "Quilava", level = 30, rows = rows, index = 6, phase = "menu", quantity = 1, limit = 510,
  evs = { hp = 40, attack = 252, defense = 0, specialAttack = 6, specialDefense = 0, speed = 200 } }
local list = UI.layout(state, view)
check(find(list, function(d) return d.tile == "X_WING" end) ~= nil, "the Wing Case's tile in the bar")
check(find(list, function(d) return d.small == "Quilava" end) ~= nil, "the mon in the bar")
check(find(list, function(d) return d.small == "Swift Wing: Speed +1 EV each." end) ~= nil,
  "the picked wing in the footer")
check(find(list, function(d) return d.small == "\xc3\x975" end) ~= nil, "Swift's count in the last column")
check(find(list, function(d) return d.small == "\xc3\x970" and d.colour == require("cart.runtime.ui.MonCard").COL.grey end) ~= nil,
  "a stat with no wings in grey")
check(find(list, function(d) return d.small == "498/510" end) ~= nil, "the total of the limit")
check(find(list, function(d) return d.rect and d.rect == require("cart.runtime.ui.MonCard").COL.gold end) ~= nil,
  "a gold bar at 252")
view.phase, view.quantity = "qty", 12
list = UI.layout(state, view)
check(find(list, function(d) return d.small == "\xc3\x9712" and d.colour == require("cart.runtime.ui.MonCard").COL.white end) ~= nil,
  "the quantity on the picked row")
check(find(list, function(d) return d.small == "Up/Down: 1   Left/Right: 10" end) ~= nil, "the quantity's help")
eq(UI.applyText(state, 2, true), "Only 2 will be\napplied. Proceed?", "the clamped question")
eq(UI.applyText(state, 3, false), "3 will be\napplied. Proceed?", "the plain one")
eq(UI.step(3, 3, "up"), 1, "up wraps to 1")
eq(UI.step(1, 3, "down"), 3, "down wraps to the offer")
eq(UI.step(5, 252, "left"), 1, "left stops at 1")
eq(UI.step(245, 252, "right"), 252, "right stops at the offer")
eq(UI.step(20, 252, "left"), 10, "left takes 10")

print(("polished_cart_wingcase_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
