-- The debug menu, PR 2: the party (docs/dev/debug-menu-plan.md, decision
-- 6; cart/debug/PartyEdit.lua) and what it adds to the frame.
--
-- 1. The frame: Debug.loadModules loads the modules that are there and
--    skips the others; the party's row is on the root.
-- 2. The number page: the keys and the wrap.
-- 3. The lists: species and forms in the Pokedex's order, a move pool
--    once each, the items, the trainer classes (bosses first).
-- 4. The moves: a slot set, a move added, a slot removed (no hole), a
--    move known twice refused.
-- The rest (every species at 1, 50 and 100, the edits through the menu,
-- the copy of a trainer's team) needs the game's data: the debugparty
-- driver.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ 1. the frame

local Debug = require("cart.debug.Debug")
local PartyEdit = require("cart.debug.PartyEdit")

do
  local modules = Debug.MODULES
  Debug.MODULES = { "PartyEdit", "NoSuchModule" }
  Debug.extraRows = {}
  local loaded = Debug.loadModules()
  eq(table.concat(loaded, ","), "PartyEdit", "the modules that are there are loaded, the others skipped")
  eq(#Debug.extraRows, 1, "the party adds one row")
  eq(Debug.extraRows[1].label, "Party", "the row is Party")
  eq(Debug.extraRows[1].order, 20, "after the warp (10), before the heal (90)")
  eq(PartyEdit.Debug, Debug, "the party module has the frame")
  local game = { save = { party = { {}, {} } }, world = {}, data = {} }
  local rows = Debug.rootRows(game)
  eq(rows[1].label, "Warp to map", "the root's first row")
  eq(rows[2].label, "Party", "the party's row second")
  eq(rows[2].value, "2 Pok\xc3\xa9mon", "with the party's size")
  Debug.MODULES = modules
  check(#Debug.MODULES == 3, "the plan's three modules are named")
end

-- ------------------------------------------------------------ 2. the number page

local DebugNumber = require("cart.debug.DebugNumber")
do
  local o = { min = 1, max = 100 }
  eq(DebugNumber.press(12, "up", o), 13, "up: one more")
  eq(DebugNumber.press(12, "down", o), 11, "down: one less")
  eq(DebugNumber.press(12, "right", o), 22, "right: ten more")
  eq(DebugNumber.press(12, "left", o), 2, "left: ten less")
  eq(DebugNumber.press(5, "left", o), 1, "left stops at min")
  eq(DebugNumber.press(95, "right", o), 100, "right stops at max")
  eq(DebugNumber.press(100, "up", o), 1, "up at max wraps to min")
  eq(DebugNumber.press(1, "down", o), 100, "down at min wraps to max")
  eq(DebugNumber.press(3, "up", { min = 0, max = 15, step = 1, big = 5 }), 4, "a DV")
  eq(DebugNumber.press(3, "right", { min = 0, max = 15, step = 1, big = 5 }), 8, "a DV's big step")
end

-- ------------------------------------------------------------ 3. the lists

eq(PartyEdit.formLabel("RAICHU", "ALOLAN_FORM"), "Alolan", "a regional form's label")
eq(PartyEdit.formLabel("GYARADOS", "GYARADOS_RED_FORM"), "Red", "a species' own form's label")
eq(PartyEdit.formLabel("ARBOK", "ARBOK_KANTO_FORM"), "Kanto", "Arbok's Kanto form")
eq(PartyEdit.formLabel("ARBOK", nil), nil, "the plain form has no label")
eq(PartyEdit.moveInfo({ type = "WATER", power = 90 }), "Water 90", "a move's type and power")
eq(PartyEdit.moveInfo({ type = "PSYCHIC_TYPE", power = 0 }), "Psychic -", "a status move, a type with _TYPE")
do
  local name, effect = PartyEdit.natureText("ADAMANT")
  eq(name, "Adamant", "a nature's name")
  eq(effect, "+Atk -SpA", "what it raises and lowers")
  local _, neutral = PartyEdit.natureText("HARDY")
  eq(neutral, nil, "a neutral nature")
end

do
  local pokemon = {
    RAICHU = { name = "Raichu", dex = 26, baseStats = {} },
    PIKACHU = { name = "Pikachu", dex = 25, baseStats = {} },
    EGG = { name = "Egg" },
    BULBASAUR = { name = "Bulbasaur", dex = 1, baseStats = {} },
  }
  local forms = { RAICHU = { ALOLAN_FORM = { kind = "variant" } } }
  local rows = PartyEdit.speciesRows(pokemon, forms)
  local names = {}
  for _, r in ipairs(rows) do names[#names + 1] = r.name end
  eq(table.concat(names, ","), "Bulbasaur,Pikachu,Raichu,Raichu Alolan",
    "species in the Pokedex's order, a form after its species, no record without stats")
  eq(rows[4].form, "ALOLAN_FORM", "the form's row carries the form")
end

do
  local moves = {
    TACKLE = { name = "Tackle" }, GROWL = { name = "Growl" }, CUT = { name = "Cut" },
    ZAP_CANNON = { name = "Zap Cannon" }, NO_MOVE = { name = "--" }, STRUGGLE = { name = "Struggle" },
  }
  local def = {
    levelMoves = { { level = 1, move = "TACKLE" }, { level = 4, move = "GROWL" }, { level = 9, move = "TACKLE" } },
    tmhm = { "CUT", "ZAP_CANNON", "NOT_IN_THE_CART" }, eggMoves = { "GROWL" }, tutorMoves = {},
  }
  eq(table.concat(PartyEdit.movePool(def, moves), ","), "CUT,GROWL,TACKLE,ZAP_CANNON",
    "the pool: each move once, by name, only the cart's moves")
  eq(table.concat(PartyEdit.allMoves(moves), ","), "CUT,GROWL,TACKLE,ZAP_CANNON", "all moves, without -- and Struggle")
end

do
  local items = {
    LEFTOVERS = { name = "Leftovers", polishedId = "LEFTOVERS", heldEffect = "HELD_LEFTOVERS" },
    POTION = { name = "Potion", polishedId = "POTION", heldEffect = "HELD_NONE" },
    ITEM_B0 = { name = "TERU-SAMA", heldEffect = "HELD_NONE" },
    AMULET_COIN = { name = "Amulet Coin", polishedId = "AMULET_COIN", heldEffect = "HELD_AMULET_COIN" },
  }
  eq(table.concat(PartyEdit.itemRows(items, true), ","), "AMULET_COIN,LEFTOVERS", "Held: the items with a held effect")
  eq(table.concat(PartyEdit.itemRows(items, false), ","), "AMULET_COIN,LEFTOVERS,POTION",
    "All: Polished's items, not the engine's leftover slots")
end

do
  local classes = {
    YOUNGSTER = { name = "Youngster", trainers = { [1] = { name = "Joey", party = { {} } },
      [2] = { name = "Mikey", party = { {} } } } },
    WHITNEY = { name = "Leader", boss = true, trainers = { [2] = { name = "Whitney", party = { {} } },
      [1] = { name = "Whitney", party = { {} } } } },
    EMPTY = { name = "Nobody", trainers = { [1] = { name = "X", party = {} } } },
  }
  local list = PartyEdit.trainerClasses(classes, function(c) return c.boss end)
  eq(#list, 2, "a class with no team is left out")
  eq(list[1].name, "Leader Whitney", "the bosses first; a class of one trainer names her")
  check(list[1].boss, "marked a boss")
  eq(list[1].members[1].member, 1, "the battles in order")
  eq(list[2].name, "Youngster", "a class of many keeps its own name")
end

-- ------------------------------------------------------------ 4. the moves

do
  local moves = { A = { pp = 10 }, B = { pp = 20 }, C = { pp = 30 }, D = { pp = 5 }, E = { pp = 15 } }
  local mon = { moves = { { id = "A", pp = 1, maxPp = 10 }, { id = "B", pp = 20, maxPp = 20 } } }
  check(PartyEdit.setMove(mon, 1, "C", moves), "a slot set")
  eq(mon.moves[1].id, "C", "slot 1 is the new move")
  eq(mon.moves[1].pp, 30, "at full PP")
  check(PartyEdit.setMove(mon, 3, "D", moves), "a move added past the last")
  local ok, why = PartyEdit.setMove(mon, 3, "C", moves)
  check(not ok and why == "already known", "a move known in another slot is refused")
  check(PartyEdit.setMove(mon, 4, "E", moves), "the fourth")
  check(not PartyEdit.setMove(mon, 5, "A", moves), "no fifth")
  check(PartyEdit.setMove(mon, 2, nil, moves), "slot 2 removed")
  local ids = {}
  for i = 1, 4 do ids[#ids + 1] = mon.moves[i] and mon.moves[i].id or "-" end
  eq(table.concat(ids, ","), "C,D,E,-", "the ones under it moved up, no hole")
  check(PartyEdit.setMove(mon, 1, nil, moves) and PartyEdit.setMove(mon, 1, nil, moves), "two more removed")
  check(not PartyEdit.setMove(mon, 1, nil, moves), "the last move stays")
  eq(#mon.moves, 1, "one move left")
end

print(("polished cart debug menu, the party: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
