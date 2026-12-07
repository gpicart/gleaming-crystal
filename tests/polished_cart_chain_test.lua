-- Phase 20, PR 2: the DexNav chain (cart/runtime/DexNavChain.lua): the
-- count, what breaks it, the bonuses on the DVs and the moves.  Without
-- LOVE, on synthetic saves and a scripted random.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Chain = require("cart.runtime.DexNavChain")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
-- A random that answers from a list, then 0.
local function scripted(list)
  local i = 0
  return function(n)
    i = i + 1
    local v = list[i] or 0
    return v % n
  end
end

-- ------------------------------------------------------------ the count
-- Without the Nav Booster (InfoUnlocks.lua) nothing counts.
local plain = { inventory = {} }
eq(Chain.onBattleEnded(plain, "PIDGEY", "win", "ROUTE_29"), nil, "no Nav Booster: a knock-out does not count")
eq(Chain.get(plain), nil, "no Nav Booster: no chain")
Chain.set(plain, { species = "PIDGEY", count = 30, map = "ROUTE_29" })
eq(Chain.forWild(plain, "PIDGEY"), nil, "no Nav Booster: no bonus")
eq(Chain.active(plain), nil, "no Nav Booster: the DexNav and the rods see no chain")

local save = { inventory = { NAV_BOOSTER = 1 } }
eq(Chain.get(save), nil, "no chain at first")
eq(Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29"), 1, "a knock-out starts a chain")
eq(Chain.onBattleEnded(save, "PIDGEY", "caught", "ROUTE_29"), 2, "a catch adds one")
for _ = 3, 10 do Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29") end
eq(Chain.get(save).count, 10, "ten Pidgey")
eq(Chain.statusText(Chain.get(save), "Pidgey"), "CHAIN Pidgey ×10", "the DexNav's status row")
check(#Chain.statusText({ species = "X", count = 999 }, "Feraligatr") <= 18, "a long name fits the row")
eq(Chain.onBattleEnded(save, "SENTRET", "win", "ROUTE_29"), 1, "another species starts its own chain")
eq(Chain.get(save).species, "SENTRET", "the chain is Sentret's now")
eq(Chain.best(save), 10, "the best chain is kept")
eq(Chain.onBattleEnded(save, "SENTRET", "run", "ROUTE_29"), nil, "running away ends it")
eq(Chain.get(save), nil, "no chain")
Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29")
eq(Chain.onBattleEnded(save, "PIDGEY", "fled", "ROUTE_29"), nil, "the wild mon fleeing ends it")
Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29")
eq(Chain.onBattleEnded(save, "PIDGEY", "lose", "ROUTE_29"), nil, "a loss ends it")
Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29")
eq(Chain.onMapEntered(save, "ROUTE_29"), false, "the same map keeps it")
eq(Chain.onMapEntered(save, "CHERRYGROVE_CITY"), true, "another map ends it")
eq(Chain.get(save), nil, "gone after the map change")
local SaveSerializer = require("src.core.SaveSerializer")
Chain.onBattleEnded(save, "PIDGEY", "win", "ROUTE_29")
local back = SaveSerializer.decode(SaveSerializer.encode(save))
eq(Chain.get(back) and Chain.get(back).count, 1, "the chain survives the serializer")

-- ------------------------------------------------------------ the bonuses
local b = Chain.bonuses(4)
eq(b.perfect, 0, "4: nothing")
eq(b.shinyTries, 1, "4: one shiny try")
eq(Chain.bonuses(5).perfect, 1, "5: one perfect DV")
eq(Chain.bonuses(10).perfect, 2, "10: two")
eq(Chain.bonuses(10).shinyTries, 2, "10: two shiny tries")
eq(Chain.bonuses(20).perfect, 3, "20: three")
check(Chain.bonuses(20).eggMove and not Chain.bonuses(19).eggMove, "the egg move from 20")
check(Chain.bonuses(30).hidden and not Chain.bonuses(29).hidden, "the hidden ability from 30")
eq(Chain.bonuses(200).shinyTries, 8, "at most eight shiny tries")
eq(Chain.forWild({ gleamingDexNav = { chain = { species = "PIDGEY", count = 10 } } }, "SENTRET"), nil,
  "another species gets nothing")

local dvs = { hp = 3, attack = 15, defense = 2, speed = 7, specialAttack = 1, specialDefense = 0, abilitySlot = 1 }
Chain.applyDVs(dvs, Chain.bonuses(10), scripted({ 0, 0 }), nil)
local perfect = 0
for _, k in ipairs(Chain.STATS) do if dvs[k] == 15 then perfect = perfect + 1 end end
eq(perfect, 3, "two more perfect DVs (Attack was 15 already)")
eq(dvs.hp, 15, "the first open stat picked")
local tries = 0
dvs = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
Chain.applyDVs(dvs, Chain.bonuses(30), scripted({ 0, 0, 0, 0 }), function() tries = tries + 1 return tries == 3 end)
eq(dvs.abilitySlot, 3, "the hidden ability (the roll of 0 in 4)")
eq(tries, 3, "the shiny tries stop at the first success")
check(dvs.shiny, "shiny on the third extra try")
dvs = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 }
tries = 0
Chain.applyDVs(dvs, Chain.bonuses(30), scripted({ 0, 0, 0, 1 }), function() tries = tries + 1 return false end)
check(dvs.abilitySlot == nil, "no hidden ability three times in four")
eq(tries, 3, "count 30: three extra shiny tries (four in all)")

local mon = { species = "PIDGEY", moves = { { id = "TACKLE" }, { id = "SAND_ATTACK" } } }
local moves = { TACKLE = { pp = 35 }, SAND_ATTACK = { pp = 15 }, STEEL_WING = { pp = 25 } }
eq(Chain.applyEggMove(mon, { "TACKLE", "STEEL_WING" }, moves, scripted({ 0 })), "STEEL_WING",
  "an egg move it does not know")
eq(mon.moves[3].id, "STEEL_WING", "after its last move when it has fewer than four")
eq(mon.moves[3].pp, 25, "with the move's PP")
mon.moves = { { id = "A" }, { id = "B" }, { id = "C" }, { id = "D" } }
Chain.applyEggMove(mon, { "STEEL_WING" }, moves, scripted({ 0 }))
eq(mon.moves[4].id, "STEEL_WING", "in place of the fourth")
eq(Chain.applyEggMove(mon, { "STEEL_WING" }, moves, scripted({ 0 })), nil, "nothing new to teach")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
