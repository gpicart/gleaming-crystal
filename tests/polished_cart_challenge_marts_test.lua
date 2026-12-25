-- The shops of DIFFICULTY Hard and Ultra (cart/runtime/battle/challenge/
-- Marts.lua, phase 18, PR 7): the tails by badges, staged through
-- Items.martFor.  With POKEPORT_POLISHED_CACHE, every row is checked
-- against the ROM's items (it exists, a held item the cart serves, its
-- price Polished's).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Marts = require("cart.runtime.battle.challenge.Marts")
local Items = require("cart.runtime.Items")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function has(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end

-- ------------------------------------------------------------ the tails
eq(#Marts.tail("MART_VIOLET", 0, {}), 0, "no badge: nothing")
local v1 = Marts.tail("MART_VIOLET", 1, {})
eq(#v1, 22, "one badge at Violet: 18 type items and 4 berries")
check(has(v1, "CHARCOAL") and has(v1, "FAIRYFEATHER") and has(v1, "SITRUS_BERRY"), "Charcoal, Fairy Feather, Sitrus")
check(not has(v1, "LEFTOVERS"), "no Leftovers at one badge")
eq(#Marts.tail("MART_VIOLET", 8, {}), 22, "Violet never gets the 4000 rows")
local a = Marts.tail("MART_AZALEA", 2, { CHARCOAL = true })
check(not has(a, "CHARCOAL") and #a == 21, "Azalea's own Charcoal not repeated")
local g3 = Marts.tail("MART_GOLDENROD_2F_1", 3, {})
check(has(g3, "LEFTOVERS") and has(g3, "EVIOLITE") and not has(g3, "CHOICE_BAND"),
  "Goldenrod at three: Leftovers, no Choice")
eq(g3[1], "SILK_SCARF", "the type items first")
local m = Marts.tail("MART_MAHOGANY_2", 8, { QUICK_CLAW = true, KINGS_ROCK = true })
check(not has(m, "CHOICE_BAND"), "Mahogany: no Choice rows")
local h = Marts.tail("MART_GOLDENROD_HARBOR", 6, {})
eq(#h, 8, "the Harbor at six: the eight Choice-tier rows only")
eq(#Marts.tail("MART_GOLDENROD_HARBOR", 5, {}), 0, "the Harbor at five: nothing")
local ip = Marts.tail("MART_INDIGO_PLATEAU", 8, {})
check(has(ip, "CHOICE_SCARF") and has(ip, "LEFTOVERS") and has(ip, "MAGNET"), "the Plateau: every tier")
eq(#Marts.tail("MART_CHERRYGROVE", 8, {}), 0, "Cherrygrove stays the ROM's")
eq(#Marts.tail("MART_GOLDENROD_5F_TM", 8, {}), 0, "a TM mart stays the ROM's")

-- ------------------------------------------------- through Items.martFor
do
  local marts = { lists = { { id = "MART_CHERRYGROVE", items = { { item = "POTION" } } },
    { id = "MART_VIOLET", items = { { item = "POKE_BALL" }, { item = "POTION" } } } } }
  local difficulty = "hard"
  local Options = { get = function() return difficulty end }
  Marts.apply(Items, Options, marts)
  local state = { lists = { [0] = { "POTION" }, [1] = { "POKE_BALL", "POTION" } }, special = {} }
  local staged
  local function write(n, ids) staged = { n = n, ids = ids } end
  local save = { player = { badges = { ZEPHYRBADGE = true } } }
  local dialog, slot = Items.martFor(state, "MARTTYPE_STANDARD", 1, write, save)
  eq(dialog, 0, "the standard dialog")
  eq(slot, Items.STAGE_SLOT, "Hard: the list staged in the cart's slot")
  eq(staged and #staged.ids, 24, "the ROM's two rows and the tail")
  eq(staged and staged.ids[1], "POKE_BALL", "the ROM's rows first")
  check(staged and has(staged.ids, "GOLD_BERRY"), "Sitrus by the engine's id")
  staged = nil
  _, slot = Items.martFor(state, "MARTTYPE_STANDARD", 0, write, save)
  check(slot == 0 and staged == nil, "Cherrygrove: its own slot")
  difficulty = "normal"
  _, slot = Items.martFor(state, "MARTTYPE_STANDARD", 1, write, save)
  check(slot == 1 and staged == nil, "Normal: the ROM's list in its own slot")
  difficulty = "ultra"
  _, slot = Items.martFor(state, "MARTTYPE_STANDARD", 1, write, save)
  eq(slot, Items.STAGE_SLOT, "Ultra as Hard")
  staged = nil
  difficulty = "hard"
  _, slot = Items.martFor(state, "MARTTYPE_STANDARD", 1, write, { player = {} })
  check(slot == 1 and staged == nil, "Hard with no badge: the ROM's list")
  Items.martTail = nil
end

-- ----------------------------------------------------------- the cache
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local function load(name)
    local f = assert(io.open(cacheDir .. "/data/generated/" .. name .. ".lua", "rb"))
    local t = assert(loadstring(f:read("*a")))()
    f:close()
    return t
  end
  local items, marts = load("items"), load("marts")
  local names = {}
  for _, list in ipairs(marts.lists) do names[list.id] = true end
  for _, tier in ipairs(Marts.TIERS) do
    for name in pairs(tier.marts) do check(names[name], name .. " is a mart of the ROM") end
  end
  local text = ""
  for _, f in ipairs({ "HeldItems", "HeldItems2", "Berries", "Rules", "Abilities", "Damage" }) do
    local h2 = assert(io.open("cart/runtime/battle/" .. f .. ".lua", "rb"))
    text = text .. h2:read("*a")
    h2:close()
  end
  local price = { [1000] = 0, [4000] = 0 }
  for _, tier in ipairs(Marts.TIERS) do
    for _, id in ipairs(tier.items) do
      local item = items[id]
      check(item ~= nil, id .. " is the ROM's")
      local effect = item and item.heldEffect
      check(effect and effect ~= "HELD_NONE" and (text:find('"' .. effect .. '"', 1, true)
        or text:find('"' .. id .. '"', 1, true)), id .. " is served by the cart")
      check(item and (item.price or 0) > 0, id .. " has Polished's price (" .. tostring(item and item.price) .. ")")
      if item and price[item.price] then price[item.price] = price[item.price] + 1 end
    end
  end
  print(("  rows at 1000: %d, at 4000: %d"):format(price[1000], price[4000]))
else
  print("  (no POKEPORT_POLISHED_CACHE: the rows not checked against the ROM)")
end

print(("polished_cart_challenge_marts_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
