-- Phase 29, PR 5: the house's own Day Care (cart/runtime/HouseDayCare.lua).
--   luajit tests/polished_cart_housedaycare_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house day care")
local check, eq = S.check, S.eq

local HDC = require("cart.runtime.HouseDayCare")
local Services = require("cart.runtime.HouseServices")
local Lot = require("cart.runtime.HouseLot")
local Breeding = require("src.core.gen2.Breeding")

-- The upgrade.
local u = Services.UPGRADES.daycare
check(u and u.badges == 3 and u.price == 7500 and u.label == "DAY CARE", "DAY CARE: three badges, 7,500")
check(not Services.qualifies("daycare", { badges = 2 }), "not at two badges")
check(Services.qualifies("daycare", { badges = 3 }), "at three")
local inOrder = false
for _, k in ipairs(Services.ORDER) do if k == "daycare" then inOrder = true end end
check(inOrder, "the agent offers it")
check(Services.PEOPLE.daycare == nil, "nobody in the basement for it (the person is in the lot)")

-- A save with the house and the upgrade.
local function mon(species, level)
  return { species = species, level = level or 20, experience = 8000, hp = 30, maxHp = 30, moves = {}, dvs = {} }
end
local function newSave()
  return {
    player = { name = "GOLD", id = 1234, money = 50000, badges = {} },
    party = { mon("PIKACHU"), mon("DITTO"), mon("RATTATA"), mon("PIDGEY") },
    gleamingOptions = { extras = true },
    gleamingHouse = { owned = true, upgrades = { daycare = true } },
  }
end
local save = newSave()
local House = require("cart.runtime.House")
local owned = House.owned
House.owned = function(s) return type(s) == "table" and s.gleamingHouse and s.gleamingHouse.owned or false end
check(HDC.bought(save), "bought")
check(not HDC.bought({ gleamingHouse = { owned = true } }), "not without the upgrade")

-- The stand-in: the house's table under dayCare, the rest the real save's.
local stand = HDC.stand(save)
eq(rawget(stand, "dayCare"), save.gleamingHouseDayCare, "the stand-in's dayCare is the house's table")
eq(stand.party, save.party, "its party is the save's")
local data = { pokemon = {
  PIKACHU = { types = { "ELECTRIC" }, growthRate = "MEDIUM_FAST", eggGroups = { "GROUND", "FAIRY" },
    genderRatio = 127 },
  DITTO = { types = { "NORMAL" }, growthRate = "MEDIUM_FAST", eggGroups = { "DITTO" }, genderRatio = 255 },
  RATTATA = { types = { "NORMAL" }, growthRate = "MEDIUM_FAST", eggGroups = { "GROUND" }, genderRatio = 127 },
  PIDGEY = { types = { "NORMAL", "FLYING" }, growthRate = "MEDIUM_SLOW", eggGroups = { "FLYING" }, genderRatio = 127 },
} }
local ok = Breeding.deposit(data, stand, "man", 1)
check(ok, "a deposit at home")
eq(#save.party, 3, "the party is one shorter")
eq(save.gleamingHouseDayCare.man.mon.species, "PIKACHU", "Pikachu at home")
check(save.dayCare == nil or not (save.dayCare.man and save.dayCare.man.mon), "nothing at Route 34")
check(rawget(save, "cartHouseDayCare") == nil, "the real save carries no stand-in mark")
-- Route 34's deposit with the real save.
ok = Breeding.deposit(data, save, "man", 2)
check(ok, "a deposit at Route 34")
eq(save.dayCare.man.mon.species, "RATTATA", "Rattata at Route 34")
eq(save.gleamingHouseDayCare.man.mon.species, "PIKACHU", "Pikachu still at home")
-- Each table under its own key, a save and reload in between.
local function copy(t, seen)
  if type(t) ~= "table" then return t end
  seen = seen or {}
  if seen[t] then return seen[t] end
  local out = {}
  seen[t] = out
  for k, v in pairs(t) do out[copy(k, seen)] = copy(v, seen) end
  return out
end
local loaded = copy(save)
eq(loaded.gleamingHouseDayCare.man.mon.species, "PIKACHU", "reloaded: Pikachu at home")
eq(loaded.dayCare.man.mon.species, "RATTATA", "reloaded: Rattata at Route 34")

-- The steps: the wrap gives the house's pair the engine's growth.
local B = setmetatable({}, { __index = Breeding })
B.step = function(d, s, rng) return Breeding.step(d, s, rng) end
HDC.wrapStep(B)
local homeExp, routeExp = save.gleamingHouseDayCare.man.mon.experience, save.dayCare.man.mon.experience
for _ = 1, 10 do B.step(data, save, function() return 0 end) end
eq(save.gleamingHouseDayCare.man.mon.experience, homeExp + 10, "the house's Pokemon grew ten steps")
eq(save.dayCare.man.mon.experience, routeExp + 10, "and Route 34's the same ten")
save.gleamingHouse.upgrades.daycare = nil
for _ = 1, 5 do B.step(data, save, function() return 0 end) end
eq(save.gleamingHouseDayCare.man.mon.experience, homeExp + 10, "without the upgrade it does not grow")
save.gleamingHouse.upgrades.daycare = true

-- The egg: a pair at home rolls its own.
local dc = HDC.table(save)
dc.lady = { mon = mon("DITTO") }
dc.compatible, dc.stepsToEgg = true, 1
check(HDC.step(Breeding, data, save, function() return 0 end) == true and HDC.hasEgg(save), "the house's egg")
check(not (save.dayCare.hasEgg), "Route 34 has none")

-- The lot is the boxes' alone (2026-11-18: the two left at home stand in
-- the second basement, with her).
save.boxes = { { mon("ODDISH"), mon("BELLSPROUT"), mon("ZUBAT") } }
local picks = Lot.pick(save, 3, 1)
eq(#picks, 3, "the lot: the three boxed, none of the house's pair")
for _, p in ipairs(picks) do check(p.mon.species ~= "PIKACHU" and p.mon.species ~= "DITTO",
  "no Day Care Pokemon on the lot") end
local said
local vm = { showRaw = function(_, t) said = t end }
eq(HDC.monScene(vm, { save = save, name = function(m) return m.species end }, 1), "staying", "the man's place: staying")
check(said:find("PIKACHU", 1, true) and said:find("Day Care", 1, true), "it says so: " .. tostring(said))
eq(HDC.monScene(vm, { save = save, name = function(m) return m.species end }, 2), "staying", "the lady's place")
check(said:find("DITTO", 1, true), "the Ditto")
-- With both in, the yard's line on how the two get along (2026-12-03).
local lines = {}
local vm2 = { showRaw = function(_, t) lines[#lines + 1] = t end }
local asked
HDC.monScene(vm2, { save = save, name = function(m) return m.species end,
  bond = function(m, other) asked = { m.species, other.species } return "It's friendly with DITTO." end }, 1)
eq(#lines, 2, "staying, then the bond line")
check(asked and asked[1] == "PIKACHU" and asked[2] == "DITTO", "asked about the two")
eq(lines[2], "It's friendly with DITTO.", "the bond line said")
for level = 0, 3 do check(type(HDC.BOND[level]) == "string", "a line for answer " .. level) end
check(HDC.BOND[0]:find("Egg", 1, true), "no egg: it says so")
local DayCare = require("cart.runtime.DayCare")
local compat = Breeding.compatibility
for level, value in pairs(DayCare.ENGINE_VALUE) do
  Breeding.compatibility = function() return value end
  eq(HDC.bondLine(data, save[HDC.KEY].man.mon, save[HDC.KEY].lady.mon), HDC.BOND[level], "the line for " .. level)
end
Breeding.compatibility = function() return 77 end
eq(HDC.bondLine(data, save[HDC.KEY].man.mon, save[HDC.KEY].lady.mon), nil, "an unknown answer: no line")
Breeding.compatibility = compat
local stash = save[HDC.KEY].lady
save[HDC.KEY].lady = { }
lines = {}
HDC.monScene(vm2, { save = save, name = function(m) return m.species end,
  bond = function() error("asked with one alone") end }, 1)
eq(#lines, 1, "alone: no bond line")
save[HDC.KEY].lady = stash
check(HDC.WANDER[1] >= 1 and HDC.WANDER[2] >= 1, "the two walk round their places")

-- The talk: the egg first; else the greeting, then which place.
local opened, shown
local function talk(choice)
  opened, shown = nil, {}
  return HDC.scene({ showRaw = function(_, t) shown[#shown + 1] = t end }, {
    save = save, name = function(m) return m.species end,
    menu = function(_, labels) said = labels return choice end,
    open = function(side) opened = side end,
  })
end
eq(talk(1), "egg", "an egg waiting: the egg")
eq(opened, "outside", "the engine's egg talk")
eq(#shown, 0, "the egg: no greeting before the engine's talk")
dc.hasEgg = false
eq(talk(2), "lady", "the second place")
eq(shown[1], HDC.TEXT.hello, "a Day-Care greeting before the places")
eq(opened, "lady", "its talk")
eq(table.concat(said, ","), "PIKACHU,DITTO,CANCEL", "the menu names who is there")
eq(talk(3), "cancel", "CANCEL")
check(opened == nil, "nothing opened")
dc.lady = {}
eq(HDC.labels(save, function(m) return m.species end)[2], HDC.TEXT.empty, "an empty place says so")

-- Her own intro in the engine's screen, in place of the ROM's man/lady.
local CommonText = require("src.core.gen2.CommonText")
local base = { labels = { _DayCareManIntroText = "1:1", _ComeAgainText = "1:2" }, ["1:1"] = "I'm the DAY-CARE MAN.",
  ["1:2"] = "Come again." }
local ht = HDC.text(base)
eq(CommonText.get(ht, "_DayCareManIntroText"), HDC.TEXT.intro, "the man's intro is hers")
eq(CommonText.get(ht, "_DayCareLadyIntroEggText"), HDC.TEXT.intro, "the lady's first intro too")
eq(CommonText.get(ht, "_ComeAgainText"), "Come again.", "the rest is the ROM's")
eq(CommonText.get(base, "_DayCareManIntroText"), "I'm the DAY-CARE MAN.", "Route 34's untouched")

-- The AGENDA.
local rows = HDC.agendaRows(save, data)
local AgendaUI = require("cart.runtime.ui.Agenda")
check(rows[1] and AgendaUI.text(rows[1]):find("^Home: PIKACHU") ~= nil, "the AGENDA: " .. AgendaUI.text(rows[1]))
dc.hasEgg = true
rows = HDC.agendaRows(save, data)
eq(rows[#rows].detail, HDC.TEXT.agendaEgg, "and the egg")
eq(rows[#rows].icon, "egg", "with its icon")
eq(#HDC.agendaRows(newSave(), data), 0, "nothing left at home: no row")
eq(#HDC.agendaRows({}, data), 0, "no upgrade: no row")

-- The person's cell, and the lines.
local Rivals = require("cart.runtime.Rivals")
local SmallFont = require("cart.runtime.ui.SmallFont")
for k, text in pairs(HDC.TEXT) do
  local full = text:gsub("%%s", "WWWWWWWWWW"):gsub("%%d", "99")
  if k:find("^agenda") then
    -- The AGENDA's detail, in the small font (ui/AgendaList.lua's room).
    check(SmallFont.width(full) <= 120, "the AGENDA line " .. k .. " fits its row")
  else
    eq(#Rivals.lineErrors(full), 0, "the line " .. k .. " fits")
  end
end
-- The second basement: her cell and the two places' are floor cells of
-- the 8 by 6 room, off row 1 (the way from the stairs) and apart.
local cells = { HDC.CELL, HDC.MON_CELLS[1], HDC.MON_CELLS[2] }
local seen = {}
for _, c in ipairs(cells) do
  check(c[1] >= 0 and c[1] < House.BASEMENT_W * 2 and c[2] >= 2 and c[2] < House.BASEMENT_H * 2,
    ("(%d,%d) on the floor, off the stairs' row"):format(c[1], c[2]))
  check(not seen[c[2] * 100 + c[1]], "each on a cell of its own")
  seen[c[2] * 100 + c[1]] = true
end
House.owned = owned

S.finish()
