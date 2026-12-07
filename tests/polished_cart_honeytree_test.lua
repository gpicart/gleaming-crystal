-- Phase 27, PR 3: the honey tree (cart/runtime/HoneyTree.lua) and the
-- garden's twelve plots (Garden.count).  Since the garden pen plan the
-- honey waits for the pen's next arrival (GardenPen.lua): its state and the
-- scene.  The tree in the running game is the garden driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Honey = require("cart.runtime.HoneyTree")
local Garden = require("cart.runtime.Garden")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function owned(up) return { gleamingHouse = { owned = true, plots = {}, upgrades = up } } end

-- ------------------------------------------------------------ the plots
eq(Garden.count(owned()), 8, "eight plots")
eq(Garden.count(owned({ garden = true })), 12, "twelve with the upgrade")
local x4, y4 = Garden.cell(4)
local x9, y9 = Garden.cell(9)
check(x9 == x4 + 2 and y9 == y4, "plot 9 two cells east of plot 4, same row")
local s12 = owned({ garden = true })
s12.gleamingHouse.plots[10] = { item = "ORAN_BERRY", day = 5 }
s12.gleamingHouse.plots[2] = { item = "ORAN_BERRY", day = 6 }
local ripe, growing = Garden.counts(s12, 6)
eq(ripe * 10 + growing, 11, "the AGENDA counts plot 10 too")
local s8 = owned()
s8.gleamingHouse.plots[10] = { item = "ORAN_BERRY", day = 5 }
ripe = Garden.counts(s8, 6)
eq(ripe, 0, "without the upgrade a ninth plot does not count")

-- ------------------------------------------------------------ the honey
-- garden-honey-plan.md: honey lasts the pen's next three arrivals.
local Pen = require("cart.runtime.GardenPen")
local s = owned()
eq(Honey.status(s), "plain", "plain")
Honey.spread(s)
eq(Honey.status(s), "honey", "spread")
eq(s.gleamingHouse.pen.honey.kind, "sweet", "Sweet Honey by default")
eq(s.gleamingHouse.pen.honey.left, 3, "for three arrivals")
Honey.clear(s)
eq(Honey.status(s), "plain", "cleared")

-- ------------------------------------------------------------ the menu's rows
local function keys(rows, pick)
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = pick(r) end
  return table.concat(out, ",")
end
local early = Honey.menuRows(owned(), { reached = Pen.reached({}), bag = 0 })
eq(#early, 8, "eight rows")
eq(keys(early, function(r) return r.locked and "x" or r.key end), "sweet,baby,x,x,x,x,x,x",
  "at the start: Sweet and Baby Honey")
eq(early[1].bag, 0, "Sweet Honey's count")
eq(early[2].price, 500, "Baby Honey ¥500")
check(early[2].draws:find("???", 1, true), "unseen ones are ???: " .. early[2].draws)
local mid = Honey.menuRows(owned(), { reached = Pen.reached({ johto = 8, league = true }), bag = 2, chosen = "TOTODILE",
  name = function(e) return e.species == "CHIKORITA" and "Chikorita" or nil end })
eq(keys(mid, function(r) return r.locked and "x" or r.key end), "sweet,baby,meadow,wild,starter,x,x,x",
  "after the league: the Starter Honey")
eq(mid[5].draws, "Chikorita, ???", "who the Starter Honey draws")
eq(keys(mid, function(r) return tostring(r.price) end), "nil,500,1000,1500,2500,2000,3000,3000", "the prices")
local on = owned()
Honey.spread(on, "baby")
Pen.record(on).honey.left = 2
local onRows = Honey.menuRows(on, { reached = Pen.reached({}), bag = 1 })
eq(onRows[2].left, 2, "the honey on the tree says what is left")
eq(onRows[1].left, nil, "only that one")

-- The screen: the cursor, A on what cannot be spread, the money.
local HoneyMenu = require("cart.runtime.ui.HoneyMenu")
local money = 700
local function menu(rows)
  return HoneyMenu.new(nil, { rows = function() return rows end, money = function() return money end, rare = 20 })
end
local m = menu(early)
m:press("a")
check(not m.done and m.last == HoneyMenu.FOOTER.noHoney, "no Sweet Honey: it stays")
m:press("down") m:press("down")
m:press("a")
check(not m.done and m.last == HoneyMenu.FOOTER.locked, "a locked row: it stays")
m:press("up") m:press("a")
check(m.done and m.picked == "baby", "Baby Honey picked")
m = menu(mid)
for _ = 1, 3 do m:press("down") end
m:press("a")
check(not m.done and m.last == HoneyMenu.FOOTER.poor, "short of money")
m:press("b")
check(m.done and m.picked == nil, "B leaves")
eq(menu(onRows).index, 2, "the cursor starts on the honey on the tree")
local lay = HoneyMenu.layout({ rows = mid, index = 5, money = 4800, rare = 40 })
local texts = {}
for _, d in ipairs(lay) do if d.small then texts[#texts + 1] = d.small end end
local all = table.concat(texts, "|")
check(all:find("Rare 40%", 1, true), "the footer's rare chance")
check(all:find("Chikorita, ???", 1, true), "the footer's names")
check(all:find("In bag: 2", 1, true), "the bag's count")
check(all:find("\xc2\xa52,500", 1, true), "a price")

-- ------------------------------------------------------------ the scene
local function scene(save, opts)
  opts = opts or {}
  local shown, asked, took, paid = {}, {}, 0, 0
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  local out = Honey.scene(vm, function() end, {
    save = save, player = "KRIS",
    menu = function() return opts.pick end,
    count = function() return opts.bag or 1 end,
    takeHoney = function() took = took + 1 end,
    money = function() return opts.money or 10000 end,
    pay = function(n) paid = paid + n end,
    yesNo = function(q) asked[#asked + 1] = q return opts.yes ~= false end,
  })
  return out, table.concat(shown, "|"), took, paid, table.concat(asked, "|")
end
local t = owned()
local out = scene(t, {})
eq(out, "no", "B in the menu")
local took, _
out, _, took = scene(t, { pick = "sweet", yes = false })
eq(out, "no", "NO")
eq(took, 0, "nothing taken")
local text, paid, q
out, text, took, paid = scene(t, { pick = "sweet" })
eq(out, "spread", "spread")
eq(took * 10 + paid, 10, "one Sweet Honey taken, no money")
check(text:find("KRIS spread", 1, true), "the line: " .. text)
check(text:find("next three", 1, true), "it says what it does: " .. text)
eq(Pen.honey(t).kind, "sweet", "Sweet Honey on")
out, _, took, paid, q = scene(t, { pick = "baby" })
eq(out, "spread", "the Baby Honey in its place")
eq(took * 10000 + paid, 500, "¥500, no Sweet Honey")
check(q:find("The Sweet Honey", 1, true) and q:find("takes", 1, true), "asks first: " .. q)
eq(Pen.honey(t).kind .. Pen.honey(t).left, "baby3", "Baby Honey, three")
out = scene(t, { pick = "meadow", money = 10 })
eq(out, "poor", "short of money at the end")
eq(Pen.honey(t).kind, "baby", "the old one stays")

for key, line in pairs(Honey.TEXT) do
  local filled = line:gsub("%%d", "3"):gsub("%%s", "Starter Honey")
  if key == "spread" or key == "group" then filled = line:gsub("%%s", "ABCDEFG", 1):gsub("%%s", "Starter Honey") end
  if key == "still" then filled = line:gsub("%%s", "Starter Honey", 1):gsub("%%d", "3"):gsub("%%s", "visits") end
  if key == "buy" then filled = line:gsub("%%s", "Starter Honey", 1):gsub("%%s", "2,500") end
  for part in (filled .. "\n"):gmatch("([^\n\v\f]*)[\n\v\f]") do
    check(#part:gsub("\xc2\xa5", "Y") <= 18, ("%s: %q fits"):format(key, part))
  end
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
