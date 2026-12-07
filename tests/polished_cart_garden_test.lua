-- The garden (phase 24, PR 4; cart/runtime/Garden.lua): a plot's three
-- states across a day change, the yield and the watering, a full bag, the
-- apricorns, the AGENDA row and the plots' sheets.  The garden in the
-- running game is the garden driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Garden = require("cart.runtime.Garden")
local House = require("cart.runtime.House")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The states.
eq(Garden.status(nil, 10), "empty", "no plot: empty")
eq(Garden.status({ item = "ORAN_BERRY", day = 10 }, 10), "growing", "the day planted: growing")
eq(Garden.status({ item = "ORAN_BERRY", day = 10 }, 11), "ripe", "the next day: ripe")
eq(Garden.status({ item = "ORAN_BERRY", day = 10 }, 40), "ripe", "and stays ripe")

-- The yield.
local seen, tooFew = {}, false
for day = 0, 300 do
  for i = 1, Garden.PLOTS do
    local n = Garden.yield({ item = "X", day = day }, i, 4321)
    seen[n] = true
    if n < Garden.MIN or n > Garden.MAX then tooFew = true end
  end
end
check(not tooFew and seen[3] and seen[4] and seen[5], "3 to 5, each drawn")
local p = { item = "X", day = 7 }
eq(Garden.yield({ item = "X", day = 7, watered = true }, 2, 9), Garden.yield(p, 2, 9) + 1, "watered: one more")
eq(Garden.yield(p, 2, 9), Garden.yield(p, 2, 9), "the same plot, the same yield")
eq(Garden.yield(nil, 1, 1), 0, "nothing planted, nothing")

-- A fake VM and env.
local function fake(save, opts)
  opts = opts or {}
  local said = {}
  local vm = { showRaw = function(_, t) said[#said + 1] = t end }
  local bag = opts.bag or { ORAN_BERRY = 2 }
  local box = opts.box or { 0, 0, 1, 0, 0, 0, 0 }
  local env = {
    save = save, today = opts.today or 10, tid = 77, player = "GOLD",
    itemName = function(id) return ({ ORAN_BERRY = "Oran Berry" })[id] or id end,
    apricornName = function(n) return Garden.APRICORN_NAMES[n] end,
    plural = require("cart.runtime.ApricornBox").plural,
    yesNo = function() return opts.yes ~= false end,
    choose = function(_, labels)
      for k, l in ipairs(labels) do if l == (opts.choose or "BERRY") then return k end end
      return 1
    end,
    pickBerry = function() return opts.berry end,
    apricorns = function()
      local out = {}
      for n = 1, 7 do if box[n] > 0 then out[#out + 1] = { n = n, count = box[n] } end end
      return out
    end,
    takeBerry = function(id) bag[id] = bag[id] - 1 end,
    takeApricorn = function(n) box[n] = box[n] - 1 end,
    addBerry = function(id, qty)
      if opts.full then return false end
      bag[id] = (bag[id] or 0) + qty
      return true
    end,
    addApricorn = function(n, qty) box[n] = box[n] + qty return true end,
    hasSquirtbottle = function() return opts.squirt end,
  }
  return vm, env, said, bag, box
end

local save = { player = { badges = {} } }
local vm, env, said = fake(save, { berry = "ORAN_BERRY" })
eq(Garden.scene(vm, env, 1), "notOwned", "not owned: the soil only")
House.record(save).owned = true

local bag
vm, env, said, bag = fake(save, { berry = "ORAN_BERRY" })
eq(Garden.scene(vm, env, 1), "planted", "planted")
eq(bag.ORAN_BERRY, 1, "one taken from the bag")
eq(Garden.plot(save, 1).day, 10, "planted on the day")
check(said[#said]:find("Oran Berry", 1, true), "the planted line names it")
vm, env = fake(save, { berry = nil })
eq(Garden.scene(vm, env, 2), "no", "backing out of the bag plants nothing")
check(Garden.plot(save, 2) == nil, "plot 2 still empty")

vm, env = fake(save, { today = 10, squirt = false })
eq(Garden.scene(vm, env, 1), "growing", "the same day: growing")
vm, env = fake(save, { today = 10, squirt = true })
eq(Garden.scene(vm, env, 1), "watered", "watered with the Squirtbottle")
vm, env = fake(save, { today = 10, squirt = true })
eq(Garden.scene(vm, env, 1), "growing", "once per planting")

local AgendaText = require("cart.runtime.ui.Agenda").text
eq(AgendaText(Garden.agendaRow(save, 10)), "Garden: 1 growing", "the AGENDA: growing")
eq(AgendaText(Garden.agendaRow(save, 11)), "Garden: 1 ripe", "the AGENDA: ripe")
eq(Garden.agendaRow(save, 11).icon, "sprout", "with its icon")

local want = Garden.yield(Garden.plot(save, 1), 1, 77)
vm, env, said, bag = fake(save, { today = 11, full = true })
eq(Garden.scene(vm, env, 1), "full", "a full bag")
check(Garden.plot(save, 1) ~= nil, "the fruit stays on the tree")
vm, env, said, bag = fake(save, { today = 11 })
eq(Garden.scene(vm, env, 1), "picked", "picked the next day")
eq(bag.ORAN_BERRY, 2 + want, ("%d berries into the bag"):format(want))
check(want >= 4 and want <= 6, "watered: 4 to 6")
check(Garden.plot(save, 1) == nil, "the plot empty again")
eq(Garden.agendaRow(save, 11), nil, "every plot empty: no row")

-- An apricorn.
local box
vm, env, said, bag, box = fake(save, { choose = "YELLOW APRICORN", today = 20 })
env.choose = (function()
  local calls = 0
  return function(_, labels)
    calls = calls + 1
    if calls == 1 then for k, l in ipairs(labels) do if l == "APRICORN" then return k end end end
    return 1
  end
end)()
eq(Garden.scene(vm, env, 3), "planted", "an apricorn planted")
eq(box[3], 0, "taken from the box")
check(Garden.plot(save, 3).apricorn and Garden.plot(save, 3).item == "YLW_APRICORN", "the plot holds it")
vm, env, said, bag, box = fake(save, { today = 21, box = { 0, 0, 0, 0, 0, 0, 0 } })
eq(Garden.scene(vm, env, 3), "picked", "the apricorn picked")
eq(box[3], Garden.yield({ item = "YLW_APRICORN", day = 20 }, 3, 77), "into the box")

-- The sheets.
eq(Garden.sprite(nil, 5), "SPRITE_CART_FRUIT_SOIL", "empty: the soft soil")
eq(Garden.sprite({ item = "X", day = 5 }, 5), "SPRITE_CART_FRUIT_GROWING", "growing: the small tree")
eq(Garden.sprite({ item = "X", day = 5 }, 6), "SPRITE_CART_FRUIT_GARDEN_BERRY", "ripe berry")
eq(Garden.sprite({ item = "X", day = 5, apricorn = true }, 6), "SPRITE_CART_FRUIT_GARDEN_APRICORN", "ripe apricorn")

-- Not owned or EXTRAS Off: no row.
eq(Garden.agendaRow({}, 1), nil, "no house: no row")

-- The gardener (docs/dev/house-life-plan.md, PR 2).
do
  local function gsave(hired)
    local up = hired and { gardener = true } or {}
    return { [House.KEY] = { owned = true, plots = {}, upgrades = up }, player = { id = 77 } }
  end
  local s = gsave(false)
  eq(Garden.gardenerDay(s, 10), nil, "not hired: no rounds")
  s = gsave(true)
  eq(Garden.gardenerDay(s), nil, "hired, the yard not loaded yet: no day")
  eq(Garden.gardenerDay(s, 10), 10, "the yard loaded on day 10: his rounds from 10")
  eq(Garden.gardenerDay(s, 12), 10, "and it stays 10")
  check(not Garden.watered(s, { item = "X", day = 9 }), "planted the day before: not watered")
  check(Garden.watered(s, { item = "X", day = 10 }), "planted on a day of his: watered")
  local q = { item = "X", day = 11 }
  eq(Garden.yield(q, 2, 9, s), Garden.yield(q, 2, 9) + 1, "his watering: one more")
  eq(Garden.yield({ item = "X", day = 11, watered = true }, 2, 9, s), Garden.yield(q, 2, 9) + 1,
    "and not two with the Squirtbottle too")

  -- Pick all: four ripe plots (two Berries of one kind, an Apricorn, one
  -- that does not fit), one growing.
  Garden.plant(s, 1, "ORAN_BERRY", false, 20)
  Garden.plant(s, 2, "ORAN_BERRY", false, 20)
  Garden.plant(s, 3, "RED_APRICORN", true, 20)
  Garden.plant(s, 4, "LUM_BERRY", false, 20)
  Garden.plant(s, 5, "ORAN_BERRY", false, 21)
  local bag2, box2 = { ORAN_BERRY = 0 }, { 0, 0, 0, 0, 0, 0, 0 }
  local said2 = {}
  local vm2 = { showRaw = function(_, t) said2[#said2 + 1] = t end }
  local env2 = {
    save = s, today = 21, tid = 77,
    addBerry = function(id, n)
      if id == "LUM_BERRY" then return false end
      bag2[id] = (bag2[id] or 0) + n
      return true
    end,
    addApricorn = function(k, n) box2[k] = box2[k] + n return true end,
    count = function(item, apricorn)
      if apricorn then return box2[1] end
      return bag2[item] or 0
    end,
    take = function(item, apricorn)
      if apricorn then box2[1] = box2[1] - 1 else bag2[item] = bag2[item] - 1 end
    end,
    itemName = function(id) return ({ ORAN_BERRY = "Oran Berry", LUM_BERRY = "Lum Berry" })[id] or id end,
    apricornName = function() return "Red Apricorn" end,
    plural = require("cart.runtime.ApricornBox").plural,
    yesNo = function() return true end,
  }
  local y1 = Garden.yield(Garden.plot(s, 1), 1, 77, s)
  local y2 = Garden.yield(Garden.plot(s, 2), 2, 77, s)
  local y3 = Garden.yield(Garden.plot(s, 3), 3, 77, s)
  eq(Garden.talkGardener(vm2, env2), "replanted", "picked and planted again")
  local text = table.concat(said2, "|")
  eq(bag2.ORAN_BERRY, y1 + y2 - 2, "the Oran Berries in the bag, two planted again")
  eq(box2[1], y3 - 1, "the Apricorns in the box, one planted again")
  check(text:find(("%d Oran Berries\n%d Red Apricorns"):format(y1 + y2, y3), 1, true) ~= nil,
    "his line names them once each: " .. text)
  check(text:find("full", 1, true) ~= nil, "the Lum Berry stayed: said so")
  eq(Garden.plot(s, 4).item, "LUM_BERRY", "the Lum Berry still on its tree")
  eq(Garden.plot(s, 1).day, 21, "plot 1 planted again today")
  eq(Garden.status(Garden.plot(s, 3), 21), "growing", "plot 3 growing again")
  check(Garden.watered(s, Garden.plot(s, 1)), "and watered by his round")
  eq(Garden.plot(s, 5).day, 21, "the growing plot untouched")
  -- The same day again: nothing new is ripe (one harvest a planting).
  said2 = {}
  eq(Garden.talkGardener(vm2, env2), "full", "no second harvest: only the Lum Berry, which still does not fit")
  local bag0 = bag2.ORAN_BERRY
  env2.addBerry = function(id, n) bag2[id] = (bag2[id] or 0) + n return true end
  env2.today = 22
  said2 = {}
  env2.yesNo = function() return false end
  eq(Garden.talkGardener(vm2, env2), "picked", "the next day: picked, not planted")
  check(bag2.ORAN_BERRY > bag0 and Garden.plot(s, 1) == nil, "plot 1 left empty")
  -- The harvest's window (ui/HarvestList.lua): a row a kind, its icon's
  -- item, the line over it.
  Garden.plant(s, 7, "ORAN_BERRY", false, 22)
  Garden.plant(s, 8, "RED_APRICORN", true, 22)
  env2.today = 23
  local shown
  env2.showPicked = function(text2, rows) shown = { text = text2, rows = rows } end
  said2 = {}
  Garden.talkGardener(vm2, env2)
  check(shown ~= nil and shown.text == Garden.GARDENER_TEXT.pickedList, "the window, his line over it")
  eq(#shown.rows, 2, "a row a kind")
  eq(shown.rows[1].item .. "," .. tostring(shown.rows[1].apricorn), "ORAN_BERRY,false", "the Berry first")
  eq(shown.rows[2].n, 1, "the Apricorn's number, for its icon")
  eq(shown.rows[2].name, "Red Apricorn", "named")
  check(not table.concat(said2, "|"):find("Oran", 1, true), "no words for them besides")
  env2.showPicked = nil
  local HL = require("cart.runtime.ui.HarvestList")
  local one = HL.new(nil, { rows = { { name = "Oran Berry", count = 8 } } })
  local b = HL.box(one)
  eq(b.w .. "x" .. b.h, "16x5", "one kind: a small card")
  local many = HL.new(nil, { rows = { {}, {}, {}, {}, { name = "Yellow Apricorn", count = 3 } } })
  b = HL.box(many)
  check(b.w <= 20 and b.h == 11, "five kinds: three rows, within the screen")
  local up, down = HL.arrows(many)
  check(not up and down, "▼ while more is below")
  local function press(k) return function(x) return x == k end end
  for _ = 1, 4 do HL.step(many, press("down")) end
  eq(many.scroll, 2, "scrolled to the end, no further")
  up, down = HL.arrows(many)
  check(up and not down, "▲ once scrolled")
  check(HL.step(many, press("b")) and HL.step(many, press("a")), "A or B closes it")
  -- No fruit left to plant.
  Garden.plant(s, 6, "ORAN_BERRY", false, 22)
  env2.today = 23
  env2.yesNo = function() return true end
  env2.addBerry = function() return true end
  bag2.ORAN_BERRY = 0
  said2 = {}
  Garden.talkGardener(vm2, env2)
  check(table.concat(said2, "|"):find("no fruit", 1, true) ~= nil, "none in the bag: said so")
  eq(Garden.plot(s, 6), nil, "plot 6 left empty")
  -- Nothing ripe.
  said2 = {}
  eq(Garden.talkGardener(vm2, env2), "none", "nothing ripe")
end

local Rivals = require("cart.runtime.Rivals")
for k, line in pairs(Garden.GARDENER_TEXT) do
  local errs = Rivals.lineErrors((line:gsub("%%s", "15 Yellow Apricorn")))
  check(#errs == 0, "gardener " .. k .. ": fits (" .. table.concat(errs, " | ") .. ")")
end

print(("garden: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
