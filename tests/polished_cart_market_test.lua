-- Phase 21, PR 5: the Underground market, the daily Mystery Gift and the
-- bed (cart/runtime/UndergroundMarket.lua, MysteryGift.lua, Bed.lua),
-- without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Market = require("cart.runtime.UndergroundMarket")
local Gift = require("cart.runtime.MysteryGift")
local Bed = require("cart.runtime.Bed")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the market

local function priceOf(id) return id == "PP_UP" and 9800 or 3000 end
local rows = Market.draw(42, 12345, nil, priceOf)
eq(#rows, Market.ROWS, "five rows")
local seen = {}
for _, r in ipairs(rows) do
  check(not seen[r.item], "distinct: " .. r.item)
  seen[r.item] = true
  check(r.price > 0, "priced: " .. r.item)
end
local again = Market.draw(42, 12345, nil, priceOf)
for i, r in ipairs(rows) do eq(again[i].item, r.item, "the same day draws the same row " .. i) end
local changes = false
for day = 43, 60 do
  local other = Market.draw(day, 12345, nil, priceOf)
  for i, r in ipairs(other) do if r.item ~= rows[i].item then changes = true end end
end
check(changes, "the rows change with the day")
local caps = Market.draw(1, 1, { { "BOTTLE_CAP", 10000 }, { "PP_UP" } }, priceOf)
eq(#caps, 2, "a short pool gives what it has")
eq(caps[1].price, 10000, "the cart's price wins")
eq(caps[2].price, 9800, "else Polished's")
for _, row in ipairs(Market.POOL) do check(type(row[1]) == "string", "a pool row names an item") end

local save = { player = { money = 50000, id = 1 } }
local rec = Market.record(save, 10)
rec.sold.PP_UP = true
eq(Market.record(save, 10).sold.PP_UP, true, "the sold set lasts the day")
eq(Market.record(save, 11).sold.PP_UP, nil, "and resets on the next")
local view = Market.saveView(save, { X = true })
eq(view.player.money, 50000, "the view reads the save")
view.inventory = { A = 1 }
eq(save.inventory.A, 1, "and writes to it")
eq(view.bargainShop.X, true, "but its bargain flags are the market's")
eq(save.bargainShop, nil, "and the Underground's are untouched")

-- ------------------------------------------------------------ the gift

local candies, decos, items = 0, 0, 0
local unowned = { 549, 550 }
for day = 1, 1000 do
  local g = Gift.draw(day, 777, unowned)
  if g.kind == "deco" then
    decos = decos + 1
    check(g.flag == 549 or g.flag == 550, "a decoration of the list")
  elseif g.item == "RARE_CANDY" then
    candies = candies + 1
  else
    items = items + 1
    check(g.item == "ETHER" or g.item:match("_BERRY$"), "an Ether or a Berry: " .. tostring(g.item))
  end
end
check(candies > 50 and candies < 160, "a Rare Candy about one day in ten (" .. candies .. ")")
check(decos > 250 and decos < 550, "a decoration about four days in ten (" .. decos .. ")")
check(items > 300, "items the rest (" .. items .. ")")
for day = 1, 200 do
  check(Gift.draw(day, 777, {}).kind == "item", "no decoration left: an item")
end
eq(Gift.draw(5, 6, unowned).kind, Gift.draw(5, 6, unowned).kind, "the same day draws the same")
eq(Gift.DECO_FLAGS, nil, "phase 25: no written flag list")

-- Phase 25: the repair of the flags the old list set.
local function bits(t) return { get = function(_, f) return t[f] end, set = function(_, f, v) t[f] = v or nil end } end
local flags = { [688] = true, [697] = true, [702] = true, [703] = true, [73] = true, [715] = true, [710] = true }
local ev = bits(flags)
local gave = {}
local s3 = { [Gift.KEY] = { day = 1 } }
local cleared = Gift.repair(s3, ev, function(f) gave[#gave + 1] = f end)
eq(table.concat(cleared, ","), "688,697,702,715",
  "the stones, the intro, the door and the hole; the Tower stays (Hall of Fame)")
eq(table.concat(gave, ","), "688,697,702,715", "each cleared one's decoration is given")
check(flags[703] and flags[710] and not flags[702], "703 kept, 710 left, 702 cleared")
eq(#Gift.repair(s3, ev), 0, "once per save")
local flags2 = { [702] = true }
eq(#Gift.repair({}, bits(flags2)), 0, "a save that never used the gift is not touched")
check(flags2[702], "and keeps its flag")
local flags3 = { [702] = true, [590] = true }
eq(#Gift.repair({ [Gift.KEY] = { day = 2 } }, bits(flags3)), 0, "the door stays once the Unown doll is had")

local s2 = {}
check(Gift.waiting(s2, 3), "a gift waits")
s2[Gift.KEY] = { day = 3 }
check(not Gift.waiting(s2, 3), "taken today")
check(Gift.waiting(s2, 4), "a new one tomorrow")

local list = Gift.rows({ { id = "withdraw" }, { id = "deposit" }, { id = "toss" }, { id = "mailbox" }, { id = "decoration" } })
eq(list[5].id, Gift.ENTRY.id, "MYSTERY GIFT after MAIL BOX")
eq(list[6].id, "decoration", "before DECORATION")
eq(#Gift.rows(list), 6, "added once")
local pages = Gift.pages("A gift has\narrived!\nThe bag is full,\nso ETHER\nwent to the PC.")
eq(#pages, 3, "two lines a page")
for name, text in pairs(Gift.TEXT) do
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local filled = line:gsub("%%s", "JIGGLYPUFF POSTER"):gsub("{PLAYER}", "CRYSTAL")
    check(#filled <= 18 or line:find("%%s") and #line - 2 + 0 <= 18, name .. " fits: " .. line)
  end
end

-- ------------------------------------------------------------ the bed

eq(Bed.periodOf(6), "morning", "6 is morning")
eq(Bed.periodOf(3), "night", "3 is night")
eq(Bed.periodOf(10), "day", "10 is day")
eq(Bed.periodOf(18), "evening", "18 is evening")
eq(Bed.periodOf(20), "evening", "20 is evening (the game's EVE runs to 21)")
eq(Bed.periodOf(21), "night", "21 is night")
eq(Bed.periodOf(4), "night", "4 is night")
eq(Bed.periodOf(5), "morning", "5 is morning")
eq(Bed.periodOf(9), "day", "9 is day")
eq(Bed.periodOf(17), "evening", "17 is evening")
for _, c in ipairs(Bed.CHOICES) do eq(Bed.periodOf(c.hour), c.period, c.label .. "'s hour is its period") end
eq(#Bed.menuLabels(), 5, "four periods and CANCEL")
local maps = { PLAYERS_HOUSE_2F = { bgEvents = {} } }
local scripts = {}
eq(Bed.install(maps, scripts), 2, "two bed tiles")
eq(Bed.install(maps, scripts), 0, "once")
check(scripts[Bed.SCRIPT] ~= nil, "the bed's script")

-- The talk, with a fake VM.
local function talk(choice, hour)
  local shown, ops, set = {}, {}, nil
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  package.loaded["src.script.gen2.Specials"] = { shared = { block = function(_, start)
    local out
    start(function(v) out = v end)
    return out
  end } }
  local result = Bed.talk(vm, function(op) ops[#ops + 1] = op end, {
    menu = function(_, _, done) done(choice) end,
    hour = function() return hour end,
    setHour = function(h) set = h end,
  })
  return result, set, ops, shown
end
local r, set, ops = talk(1, 22)
eq(r, "morning", "MORNING at night")
eq(set, 6, "the clock at 6")
eq(table.concat(ops, " "), "closetext special special opentext", "a fade out and in around it")
r, set = talk(2, 12)
eq(r, "already", "DAY at noon")
eq(set, nil, "the clock untouched")
r = talk(5, 12)
eq(r, "cancel", "CANCEL")
r = talk(0, 12)
eq(r, "cancel", "B")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
