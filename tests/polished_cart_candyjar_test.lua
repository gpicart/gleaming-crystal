-- Polished's Candy Jar (cart/runtime/CandyJar.lua and ui/CandyJar.lua),
-- without the ROM: the jar's cap, the candy man's writemem, CalcCandies for
-- the five sizes, the use and its levels, the moves of each level passed and
-- the lines.  The real run is cart/tests/drivers/candyjar.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local CandyJar = require("cart.runtime.CandyJar")
local UI = require("cart.runtime.ui.CandyJar")
local Mon = require("src.battle.gen2.Mon")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function check(ok, label) eq(ok and true or false, true, label) end

-- The jar in the save.
local save = {}
local candies = CandyJar.amounts(save)
eq(#candies, 5, "five counts")
eq(candies[2], 0, "empty at first")
eq(CandyJar.receive(save, 2, 1), true, "one S candy")
eq(CandyJar.receive(save, 2, 98), true, "up to 99")
eq(save.polishedCandies[2], 99, "99 S candies")
eq(CandyJar.receive(save, 2, 1), false, "the 100th is no room")
eq(save.polishedCandies[2], 99, "and the count stays")
eq(CandyJar.receive(save, 6, 1), false, "no sixth size")
eq(CandyJar.offer(150), 99, "at most 99 at once")
eq(CandyJar.offer(7), 7, "else the count")

-- CalcCandies.  Medium Fast (n^3): L100 is 1,000,000 exp.
local max = Mon.experienceForLevel(nil, 100)
eq(max, 1000000, "the max level's exp")
eq(CandyJar.calc(999950, max, 1, 5), 1, "50 short: one XS (the remainder rounds up)")
eq(CandyJar.calc(999900, max, 1, 5), 1, "100 short: one XS")
eq(CandyJar.calc(999800, max, 1, 5), 2, "200 short: two XS")
eq(CandyJar.calc(990000, max, 2, 99), 13, "10,000 short: 13 S (12.5 rounds up)")
eq(CandyJar.calc(990000, max, 3, 99), 4, "10,000 short: 4 M (3.33 rounds up)")
eq(CandyJar.calc(990000, max, 4, 99), 1, "10,000 short: 1 L")
eq(CandyJar.calc(990000, max, 5, 99), 1, "10,000 short: 1 XL")
eq(CandyJar.calc(900000, max, 5, 99), 4, "100,000 short: 4 XL (3.33 rounds up)")
eq(CandyJar.calc(0, max, 5, 99), 34, "from nothing: 34 XL")
eq(CandyJar.calc(0, max, 1, 99), 99, "past a byte: all of them")
eq(CandyJar.calc(0, max, 4, 3), 3, "fewer than needed: all of them")
-- The S arm divides by 8 first and keeps only the /100's remainder:
-- 1,601 short is 200 (/8), 2 (/100) and no remainder, so two, not three.
eq(CandyJar.calc(max - 1601, max, 2, 9), 2, "S: the /8 remainder is dropped")
-- 25,500 + 1 short of XS: 255 and a remainder, which wraps to 0.
eq(CandyJar.calc(max - 25501, max, 1, 99), 0, "255 rounded up wraps to 0")

-- Read on the ROM (PyBoy, the jar's question with 99 of each): a Pidgey
-- (Medium Slow, 1,059,860 at L100) at L99 with 1,032,103 exp and at L5.
local slow = 1059860
for kind, want in ipairs({ 99, 35, 10, 3, 1 }) do
  eq(CandyJar.calc(1032103, slow, kind, 99), want, "the ROM's L99 Pidgey, size " .. kind)
end
for kind, want in ipairs({ 99, 99, 99, 99, 36 }) do
  eq(CandyJar.calc(135, slow, kind, 99), want, "the ROM's L5 Pidgey, size " .. kind)
end

-- The use.
save = { polishedCandies = { 0, 3, 0, 0, 0 } }
local mon = { level = 10, experience = 1000 }
local before, after = CandyJar.use(save, mon, 2, 3, Mon, nil)
eq(before, 10, "from level 10")
eq(mon.experience, 3400, "3 S is 2,400 exp")
eq(after, 15, "to level 15 (3,375)")
eq(save.polishedCandies[2], 0, "the candies out")
eq(CandyJar.use(save, mon, 2, 1, Mon, nil), nil, "none left")
save = { polishedCandies = { 0, 0, 0, 0, 99 } }
mon = { level = 99, experience = 990000 }
before, after = CandyJar.use(save, mon, 5, 2, Mon, nil)
eq(mon.experience, 1000000, "capped at the max level's exp")
eq(after, 100, "to level 100")

-- The moves of every level passed.
local def = { levelMoves = { { level = 11, move = "BITE" }, { level = 15, move = "CRUNCH" },
  { level = 16, move = "HYPER_FANG" }, { level = 11, move = "LEER" } } }
local learned = CandyJar.learned(def, 10, 15)
eq(#learned, 3, "three moves from 11 to 15")
eq(learned[1], "BITE", "level 11 first")
eq(learned[2], "LEER", "both of level 11, in order")
eq(learned[3], "CRUNCH", "then level 15")

-- The shop's rows.
local byEngineId = { [300] = 1, [301] = 2 }
eq(CandyJar.isShop({ { id = 300 }, { id = 301 } }, byEngineId), true, "every row a candy: the candy shop")
eq(CandyJar.isShop({ { id = 300 }, { id = 5 } }, byEngineId), false, "a herb is not")
eq(CandyJar.isShop({}, byEngineId), false, "an empty mart is not")

-- The screen's rows and lines.
save = { polishedCandies = { 4, 0, 0, 0, 12 } }
local state = { ui = { texts = { givesExp = "Gives {NUM} Exp.{DONE}", cancel = "Don't use.         " } },
  applyTexts = { only = "Only {NUM} will be\napplied. Proceed?{DONE}", will = "{NUM} will be\napplied. Proceed?{DONE}" },
  romText = { _GrewToLevelText = "{STRBUF} grew to\nlevel {NUM}!" } }
local rows = UI.rows(CandyJar, save)
eq(rows[1].name, "XS", "XS first")
eq(rows[5].name, "XL", "XL fifth")
eq(rows[5].count, 12, "with its count")
eq(#rows, 5, "no Cancel row (extras plan, decision 7)")
eq(UI.description(state, CandyJar, rows[3]), "Gives 3000 Exp.", "M gives 3000")
eq(UI.applyText(state, 4, true), "Only 4 will be\napplied. Proceed?", "the clamped question")
eq(UI.applyText(state, 3, false), "3 will be\napplied. Proceed?", "the plain one")
eq(UI.grewText(state, "Pikachu", 42), "Pikachu grew to\nlevel 42!", "the level line")

-- The level preview (extras plan, decision 6), on a curve of 100 a level.
local FakeMon = {
  experienceForLevel = function(_, level) return (level - 1) * 100 end,
  levelForExperience = function(_, exp) return math.floor(exp / 100) + 1 end,
}
local m = { level = 12, experience = 1150 }
eq((UI.reach(FakeMon, nil, m, 100, 100)), 13, "100 more reaches Lv13")
eq((UI.reach(FakeMon, nil, m, 20, 100)), 12, "20 more stays at Lv12")
eq((UI.reach(FakeMon, nil, m, 1000000, 100)), 100, "capped at the max level")
local e = UI.expLine(FakeMon, nil, m, 100)
eq(e.text, "50 to Lv13", "the footer's experience line")
eq(e.frac, 0.5, "half the bar")
eq(UI.expLine(FakeMon, nil, { level = 100, experience = 9900 }, 100).text, nil, "nothing to go at Lv100")
eq(UI.preview("Exp.Candy S", 1, 12, 14), "One Exp.Candy S: reaches Lv14", "the preview for one")
eq(UI.preview("Exp.Candy S", 5, 12, 20), "\xc3\x975 Exp.Candy S: reaches Lv20", "for five")
eq(UI.preview("Exp.Candy XS", 1, 12, 12), "One Exp.Candy XS: no new level", "no level")

-- The draw list.
local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local COL = require("cart.runtime.ui.MonCard").COL
local view = { name = "Cyndaquil", level = 12, rows = rows, index = 5, phase = "menu", quantity = 1,
  names = { "Exp.Candy XS", "Exp.Candy S", "Exp.Candy M", "Exp.Candy L", "Exp.Candy XL" },
  exp = { level = 12, frac = 0.5, text = "50 to Lv13" }, preview = "One Exp.Candy XL: reaches Lv30" }
local list = UI.layout(state, CandyJar, view)
eq(#(function() local n = {} for _, d in ipairs(list) do if d.call == "icon" then n[#n + 1] = d end end return n end)(),
  5,
  "five cards with an icon")
check(find(list, function(d) return d.tile == "X_CANDY" end) ~= nil, "the Candy Jar's tile")
check(find(list, function(d) return d.text == "Exp.Candy S" and d.ink == COL.grey end) ~= nil,
  "a candy at zero in grey")
check(find(list, function(d) return d.text == "Exp.Candy XL" and d.ink == COL.ink end) ~= nil,
  "one the jar holds in ink")
check(find(list, function(d) return d.small == "\xc3\x9712" end) ~= nil, "XL's count")
check(find(list, function(d) return d.small == "One Exp.Candy XL: reaches Lv30" end) ~= nil,
  "the preview in the footer")
check(find(list, function(d) return d.small == "50 to Lv13" end) ~= nil, "the experience to go")
view.phase, view.quantity = "qty", 7
list = UI.layout(state, CandyJar, view)
check(find(list, function(d) return d.small == "\xc3\x977" and d.colour == COL.white end) ~= nil,
  "the quantity on the card")

-- PrintStatDifferences: the box's rows and the widest "+N".
local srows, width = UI.statDifferences({ hp = 33, attack = 19, defense = 17, specialAttack = 21, specialDefense = 19, speed = 22 },
  { hp = 37, attack = 21, defense = 19, specialAttack = 24, specialDefense = 21, speed = 25 })
eq(srows[1].name, "Health", "Health first")
eq(srows[1].gain, 4, "+4 HP")
eq(srows[4].name, "Sp.Atk", "Sp.Atk fourth")
eq(srows[6].name, "Speed", "Speed last")
eq(srows[6].stat, 25, "Speed 25")
eq(width, 2, "one digit: +N is two wide")
srows, width = UI.statDifferences({ hp = 10 }, { hp = 25 })
eq(width, 3, "two digits: three wide")

-- The candy man's writemem and a readmem of the jar.
local wrapped
local mod = { hooks = { wrap = function(_, name, fn) if name == "script.command" then wrapped = fn end end } }
eq(CandyJar.ADDRESS + 1, 0xdbc9, "wExpCandySAmount")
-- A cut-down apply: only the script hook (the rest needs the cache).
do
  local function jarCmd(addr) return { args = { addr % 256, math.floor(addr / 256) } } end
  local game = { save = {} }
  mod.game = game
  CandyJar.hookScript(mod)
  local vm = { scriptVar = 1 }
  local fell = false
  wrapped(function() fell = true end, { vm = vm }, "writemem", nil, jarCmd(0xdbc9))
  eq(game.save.polishedCandies[2], 1, "writemem wExpCandySAmount: one S candy")
  eq(fell, false, "and the VM's own store is not used")
  vm.scriptVar = 0
  wrapped(function() fell = true end, { vm = vm }, "readmem", nil, jarCmd(0xdbc9))
  eq(vm.scriptVar, 1, "readmem reads it back")
  wrapped(function() fell = true end, { vm = vm }, "readmem", nil, jarCmd(0xd6a8))
  eq(fell, true, "another address goes on to the VM")
end

print(("polished_cart_candyjar_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
