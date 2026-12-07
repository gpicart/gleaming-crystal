-- Phase 20, PR 3: QUICK HEAL (cart/runtime/QuickHeal.lua) and sorting a
-- pocket (cart/runtime/ui/PackSort.lua).  Without LOVE: the nurse's lists on
-- a synthetic copy of Polished's shape and, with POKEPORT_POLISHED_CACHE
-- set, on the cache's own std script; the sort on a synthetic bag.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local QuickHeal = require("cart.runtime.QuickHeal")
local PackSort = require("cart.runtime.ui.PackSort")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function ops(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = c.special or c.op end
  return table.concat(out, " ")
end

-- ------------------------------------------------------------ the option
eq(Options.get({}, "quickHeal"), false, "QUICK HEAL off by default")
check(Options.BY_KEY.quickHeal.page and not Options.BY_KEY.quickHeal.start, "on the GLEAMING page only")

-- ------------------------------------------------------------ the lists
local function polishedShape()
  return {
    ["2f:4070"] = { { op = "opentext" }, { op = "checktime" }, { op = "iftruefwd", script = "2f:4088" },
      { op = "sjumpfwd", script = "2f:40f2" } },
    ["2f:4088"] = { { op = "farwritetext", text = "morning" }, { op = "sjumpfwd", script = "2f:4104" } },
    ["2f:40f2"] = { { op = "farwritetext", text = "hello" }, { op = "sjumpfwd", script = "2f:4104" } },
    ["2f:4104"] = { { op = "yesorno" }, { op = "iffalsefwd", script = "2f:4140" }, { op = "sjumpfwd", script = "2f:4110" } },
    ["2f:4110"] = {
      { op = "farwritetext", text = "take" }, { op = "pause", frames = 20 },
      { op = "turnobject", object = 254, facing = 2 }, { op = "pause", frames = 10 },
      { op = "special", special = "HealParty" }, { op = "special", special = "SaveMusic" },
      { op = "playmusic" }, { op = "setval" }, { op = "special", special = "HealMachineAnim" },
      { op = "pause", frames = 30 }, { op = "special", special = "RestoreMusic" },
      { op = "turnobject", object = 254, facing = 0 }, { op = "pause", frames = 10 },
      { op = "checkphonecall" }, { op = "iftruefwd", script = "2f:413a" },
      { op = "special", special = "SpecialCheckPokerus" }, { op = "iftruefwd", script = "2f:4152" },
      { op = "continue", script = "2f:413a" },
    },
    ["2f:4140"] = { { op = "farwritetext", text = "see you" }, { op = "end" } },
    ["2f:413a"] = { { op = "farwritetext", text = "we hope" }, { op = "end" } },
    ["2f:4152"] = { { op = "farwritetext", text = "pokerus" }, { op = "end" } },
  }
end
local scripts = polishedShape()
local list = QuickHeal.findHeal(scripts, "2f:4070")
check(list == scripts["2f:4110"], "the heal list found by walking from the std key")
local quick = QuickHeal.build(scripts, "2f:4070")
eq(ops(quick), "opentext turnobject pause HealParty SaveMusic playmusic setval HealMachineAnim pause RestoreMusic "
  .. "turnobject pause SpecialCheckPokerus iftruefwd rawtext waitbutton closetext end",
  "the short list: the heal and the jingle, the Pokerus check, one line")
eq(quick[14].script, "2f:4152", "the Pokerus branch kept")
check(QuickHeal.install(scripts, "2f:4070"), "installed")
eq(scripts[QuickHeal.POLISHED][1].op, "opentext", "Polished's list kept under its own key")
eq(ops(scripts["2f:4070"]), QuickHeal.OP .. " iftrue sjump", "the dispatcher under the std key")
eq(scripts["2f:4070"][2].script, QuickHeal.QUICK, "on: the short list")
eq(scripts["2f:4070"][3].script, QuickHeal.POLISHED, "off: Polished's")
check(QuickHeal.install(scripts, "2f:4070"), "installing twice is harmless")
eq(scripts["2f:4070"][3].script, QuickHeal.POLISHED, "still the dispatcher")
check(not QuickHeal.install({}, "2f:4070"), "no list, no install")

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/scripts.lua")
if f then
  f:close()
  local cache = dofile(root .. "/data/generated/scripts.lua")
  local std = dofile(root .. "/data/generated/std_scripts.lua")
  local key = std.scripts[QuickHeal.STD].key
  local real = cache.scripts or cache
  local q = QuickHeal.build(real, key)
  check(q ~= nil, "the cache's nurse has a short list")
  local seq = q and ops(q) or ""
  check(seq:find("HealParty", 1, true) and seq:find("HealMachineAnim", 1, true) and seq:find("SpecialCheckPokerus", 1, true),
    "the cache's short list heals, plays the machine and checks Pokerus (" .. seq .. ")")
  check(not seq:find("yesorno", 1, true) and not seq:find("farwritetext", 1, true), "no question and no greeting")
else
  print("no POKEPORT_POLISHED_CACHE: the cache's nurse skipped")
end

-- ------------------------------------------------------------ sorting
local names = { POTION = "Potion", ANTIDOTE = "Antidote", REPEL = "Repel", LEFTOVERS = "Leftovers",
  FIRE_STONE = "Fire Stone", ESCAPE_ROPE = "Escape Rope", METAL_COAT = "Metal Coat" }
local counts = { POTION = 3, ANTIDOTE = 9, REPEL = 3, LEFTOVERS = 1, FIRE_STONE = 2, ESCAPE_ROPE = 5, METAL_COAT = 1 }
local group = { LEFTOVERS = 1, METAL_COAT = 1, FIRE_STONE = 2 }
local info = { name = function(id) return names[id] end, count = function(id) return counts[id] end,
  group = function(id) return group[id] or 3 end }
local ids = { "POTION", "REPEL", "LEFTOVERS", "ANTIDOTE", "FIRE_STONE", "ESCAPE_ROPE", "METAL_COAT" }
eq(table.concat(PackSort.sorted(ids, "name", info), " "),
  "ANTIDOTE ESCAPE_ROPE FIRE_STONE LEFTOVERS METAL_COAT POTION REPEL", "NAME")
eq(table.concat(PackSort.sorted(ids, "amount", info), " "),
  "ANTIDOTE ESCAPE_ROPE POTION REPEL FIRE_STONE LEFTOVERS METAL_COAT", "QTY: most first, then by name")
eq(table.concat(PackSort.sorted(ids, "type", info), " "),
  "LEFTOVERS METAL_COAT FIRE_STONE ANTIDOTE ESCAPE_ROPE POTION REPEL", "TYPE: held, evolution, the rest")
-- The pocket's rows sorted where they were; the other pockets untouched.
local order = { "POTION", "POKE_BALL", "REPEL", "BICYCLE", "ANTIDOTE", "GREAT_BALL" }
local itemPocket = { POTION = true, REPEL = true, ANTIDOTE = true }
names.POKE_BALL, names.GREAT_BALL, names.BICYCLE = "Poké Ball", "Great Ball", "Bicycle"
PackSort.sortOrder(order, function(id) return itemPocket[id] end, "name", info)
eq(table.concat(order, " "), "ANTIDOTE POKE_BALL POTION BICYCLE REPEL GREAT_BALL",
  "the ITEM rows sorted at their own positions")
eq(table.concat(PackSort.rowsFor("TM_HM"), ","), "View,quit", "only VIEW and QUIT on the TM/HM pocket (bag plan)")
eq(table.concat(PackSort.rowsFor("KEY_ITEM"), ","), "Name,View,quit", "NAME, VIEW and QUIT on the key items")
eq(table.concat(PackSort.rowsFor("ITEM"), ","), "Name,Qty,Type,View,quit", "NAME, QTY, TYPE, VIEW, QUIT on the items")
eq(table.concat(PackSort.rowsFor("HELD"), ","), "Name,Qty,View,quit", "NAME, QTY, VIEW, QUIT on the held items")
for _, label in ipairs(PackSort.ROWS) do check(#label <= 4, "a row fits the submenu's box: " .. label) end
local evo = PackSort.evolutionItems({
  EEVEE = { evolutions = { { method = "EVOLVE_ITEM", item = "FIRE_STONE", into = "FLAREON" } } },
  ONIX = { evolutions = { { method = "EVOLVE_TRADE", item = "METAL_COAT", into = "STEELIX" } } },
  KADABRA = { evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "ALAKAZAM" } } },
})
check(evo.FIRE_STONE and evo.METAL_COAT and not evo.LINKING_CORD, "the evolution items (not the Linking Cord)")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
