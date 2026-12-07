-- MOVESETS GLEAMING (cart/runtime/EarlyMoves.lua, docs/dev/movesets-plan.md;
-- cart/runtime/InheritedMoves.lua, docs/dev/inherited-moves-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/movesets.lua
--
-- 0. A save with no MOVESETS row reads GLEAMING, the default.
-- 1. POLISHED, from the row: a Bellsprout raised from 19 to 20 is offered
--    no Razor Leaf; the species' learnset is the ROM's (Razor Leaf at 39).
-- 2. GLEAMING from the row: the same raise offers Razor Leaf; a new
--    level 20 Bellsprout (a wild or trainer mon's moves) knows it; RELEARN
--    offers it to a level 25 Bellsprout that does not know it; the
--    Pokedex's moves page reads 20; a Galarian Slowpoke (a form with its own
--    learnset, batch A's) gets Water Pulse at 15.
-- 3. The line's moves: under GLEAMING Victreebel's own list (batch A)
--    has Wrap at 11 and Knock Off at 24, RELEARN lists them at 29, the
--    Pokedex's Moves page lists Wrap, and a new level 50 Victreebel knows
--    Power Whip; under POLISHED none of it.
-- 4. A save that says GLEAMING, loaded: the learnsets follow it; back to
--    POLISHED, they are the ROM's again.
-- 5. The starter lists (learnsets/Starters.lua, docs/dev/starter-movesets-plan.md):
--    under GLEAMING a Quilava raised from 34 to 35 is offered Flamethrower,
--    a Croconaw from 29 to 30 Liquidation, and a new level 50 Typhlosion knows
--    no Dig or Rollout; under POLISHED the ROM's rows come back (Quilava's
--    Flamethrower at 46, Feraligatr's Aqua Tail at 73).
--
-- Stand-ins, all logged: the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function knows(mon, id)
  for _, m in ipairs(mon.moves or {}) do if (type(m) == "table" and m.id or m) == id then return true end end
  return false
end

local function levelOf(def, id)
  for _, row in ipairs((def and def.levelMoves) or {}) do
    if row.move == id then return row.level end
  end
  return nil
end

return function(game)
  L.open("movesets")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local Relearn = runtimeModule("runtime.Relearn")
  local Forms = runtimeModule("runtime.Forms")
  local DexMoves = runtimeModule("ui.DexMoves")
  L.check(Options and Relearn and Forms, "the cart's Options, Relearn and Forms are loaded")

  -- From 19 to 20: what the level-up offers.
  local function raise()
    local mon = Mon.new(data, "BELLSPROUT", 19)
    local growth = Mon.growthFor(data, data.pokemon.BELLSPROUT.growthRate)
    local need = Mon.experienceForLevel(growth, 20) - (mon.experience or 0)
    local out = Mon.gainExperience(mon, need, data)
    return out
  end

  -- 0. The default.
  local stored = type(save.gleamingOptions) == "table" and save.gleamingOptions.movesets or nil
  L.say("this save's MOVESETS row: %s", tostring(stored))
  if stored == nil then
    L.check(Options.get(save, "movesets") == "gleaming", "a save with no MOVESETS row reads GLEAMING")
  end
  L.check(Options.get({}, "movesets") == "gleaming", "a new game reads GLEAMING")

  -- 1. POLISHED.
  Options.set(save, "movesets", "polished")
  L.check(Options.get(save, "movesets") == "polished", "MOVESETS set to POLISHED")
  L.say("Bellsprout's Razor Leaf under POLISHED: %s", tostring(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF")))
  L.check(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF") == 39, "POLISHED: Razor Leaf at 39, the ROM's")
  local up = raise()
  L.say("stand-in: a Bellsprout from 19 to 20 under POLISHED, offered %s", table.concat(up.learned, ","))
  L.check(up.levels == 1, "one level gained")
  local offered = false
  for _, id in ipairs(up.learned) do if id == "RAZOR_LEAF" then offered = true end end
  L.check(not offered, "POLISHED: no Razor Leaf at 20")

  -- The line's moves: what a Victreebel from 28 to 29 is offered, and
  -- what RELEARN and the Pokedex list for it.
  local function has(list, id)
    for _, x in ipairs(list or {}) do if x == id then return true end end
    return false
  end
  local function raiseVictreebel()
    local mon = Mon.new(data, "VICTREEBEL", 28)
    local growth = Mon.growthFor(data, data.pokemon.VICTREEBEL.growthRate)
    local need = Mon.experienceForLevel(growth, 29) - (mon.experience or 0)
    return Mon.gainExperience(mon, need, data)
  end
  local function relearnVictreebel()
    local mon = Mon.new(data, "VICTREEBEL", 29)
    mon.moves = { { id = "VINE_WHIP", pp = 25, maxPp = 25 } }
    return Relearn.movesFor(data, mon)
  end
  local Pokedex = runtimeModule("ui.Pokedex")
  local function dexLine(species, moveId)
    if not (Pokedex and Pokedex.cache) then return nil end
    local ctx = Pokedex.context(Pokedex.cache)
    local lines = Pokedex.cartLines(ctx, { game = game, save = save }, { species = species, form = 1 }, "moves")
    for _, line in ipairs(lines) do
      if line:find(data.moves[moveId].name, 1, true) then return line end
    end
  end
  local function movesOf(mon)
    local out = {}
    for _, m in ipairs(mon.moves or {}) do out[#out + 1] = type(m) == "table" and m.id or m end
    return table.concat(out, ",")
  end
  local wildPolished = movesOf(Mon.new(data, "VICTREEBEL", 50))
  up = raiseVictreebel()
  L.say("a Victreebel from 28 to 29 under POLISHED, offered %s", table.concat(up.learned, ","))
  L.check(not has(up.learned, "KNOCK_OFF"), "POLISHED: no Knock Off for Victreebel at 29")
  L.check(not has(relearnVictreebel(), "WRAP"), "POLISHED: RELEARN has no Wrap for Victreebel")
  L.check(dexLine("VICTREEBEL", "WRAP") == nil, "POLISHED: the Pokedex lists no Wrap for Victreebel")

  -- 2. GLEAMING, as the row sets it.
  Options.step(save, "movesets", -1)
  L.check(Options.get(save, "movesets") == "gleaming", "the row steps back to GLEAMING")
  L.check(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF") == 20, "GLEAMING: Razor Leaf at 20 (%s)",
    tostring(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF")))
  up = raise()
  L.say("a Bellsprout from 19 to 20 under GLEAMING, offered %s", table.concat(up.learned, ","))
  offered = false
  for _, id in ipairs(up.learned) do if id == "RAZOR_LEAF" then offered = true end end
  L.check(offered, "GLEAMING: Razor Leaf offered at 20")
  local wild = Mon.new(data, "BELLSPROUT", 20)
  L.check(knows(wild, "RAZOR_LEAF"), "a new level 20 Bellsprout knows Razor Leaf")

  local mon = Mon.new(data, "BELLSPROUT", 25)
  mon.moves = { { id = "VINE_WHIP", pp = 25, maxPp = 25 } }
  save.party = { mon }
  L.say("stand-in: a level 25 Bellsprout knowing only Vine Whip")
  local forgotten = Relearn.movesFor(data, mon)
  L.say("RELEARN offers: %s", table.concat(forgotten, ","))
  local listed = false
  for _, id in ipairs(forgotten) do if id == "RAZOR_LEAF" then listed = true end end
  L.check(listed, "RELEARN offers Razor Leaf at 25 under GLEAMING")

  if DexMoves and DexMoves.rows then
    local at
    local name = data.moves.RAZOR_LEAF.name
    for _, row in ipairs(DexMoves.rows(data.pokemon.BELLSPROUT, data.moves)) do
      if row.name == name then at = row.level end
    end
    L.say("the Pokedex's moves page: Razor Leaf at %s", tostring(at))
    L.check(at == 20, "the Pokedex's moves page reads 20")
  else
    L.say("no DexMoves.rows: the Pokedex's page not checked")
  end
  -- The Pokedex's own Moves page (ui/Pokedex.lua) reads the list in use.
  if Pokedex and Pokedex.cache then
    local ctx = Pokedex.context(Pokedex.cache)
    local lines = Pokedex.cartLines(ctx, { game = game, save = save }, { species = "BELLSPROUT", form = 1 }, "moves")
    local row
    for _, line in ipairs(lines) do
      if line:find(data.moves.RAZOR_LEAF.name, 1, true) then row = line end
    end
    L.say("the Pokedex's Moves page: %s", tostring(row))
    L.check(row and row:match("^%s*20 "), "the Pokedex's Moves page shows Razor Leaf at 20 under GLEAMING")
  end

  local galar = Forms.def(data, "SLOWPOKE", "GALARIAN_FORM")
  L.check(galar and rawget(galar, "levelMoves"), "Galarian Slowpoke has its own learnset")
  L.check(levelOf(galar, "WATER_PULSE") == 15, "GLEAMING: Galarian Slowpoke's Water Pulse at 15, batch A's list (%s)",
    tostring(levelOf(galar, "WATER_PULSE")))

  -- 3. The line's moves under GLEAMING.
  -- Batch A writes the whole line (learnsets/BatchA.lua): Victreebel's own
  -- list has Wrap at 11, Knock Off at 24 and Poison Jab at 28.
  up = raiseVictreebel()
  L.say("a Victreebel from 28 to 29 under GLEAMING, offered %s", table.concat(up.learned, ","))
  L.check(levelOf(data.pokemon.VICTREEBEL, "WRAP") == 11, "GLEAMING: Victreebel's own list has Wrap at 11")
  L.check(levelOf(data.pokemon.VICTREEBEL, "KNOCK_OFF") == 24, "and Knock Off at 24")
  local relearn = relearnVictreebel()
  L.say("RELEARN for a level 29 Victreebel: %s", table.concat(relearn, ","))
  L.check(has(relearn, "WRAP") and has(relearn, "KNOCK_OFF") and has(relearn, "POISON_JAB"),
    "GLEAMING: RELEARN lists Wrap, Knock Off and Poison Jab")
  L.check(not has(relearn, "LEAF_BLADE"), "but not Leaf Blade (32) yet")
  local wrapLine = dexLine("VICTREEBEL", "WRAP")
  L.say("the Pokedex's Moves page for Victreebel: %s", tostring(wrapLine))
  if Pokedex and Pokedex.cache then
    L.check(wrapLine and wrapLine:match("^%s*11 "), "GLEAMING: the Pokedex lists Wrap at 11 for Victreebel")
  end
  local wildGleaming = movesOf(Mon.new(data, "VICTREEBEL", 50))
  L.say("a new level 50 Victreebel: POLISHED %s, GLEAMING %s", wildPolished, wildGleaming)
  L.check(wildGleaming:find("POWER_WHIP", 1, true) ~= nil,
    "a wild or trainer Victreebel at 50 knows Power Whip under GLEAMING")

  -- 5. The starter lists, under GLEAMING.
  local function raiseTo(species, to)
    local raised = Mon.new(data, species, to - 1)
    local growth = Mon.growthFor(data, data.pokemon[species].growthRate)
    local need = Mon.experienceForLevel(growth, to) - (raised.experience or 0)
    return Mon.gainExperience(raised, need, data)
  end
  up = raiseTo("QUILAVA", 35)
  L.say("a Quilava from 34 to 35 under GLEAMING, offered %s", table.concat(up.learned, ","))
  L.check(has(up.learned, "FLAMETHROWER"), "GLEAMING: Quilava at 35 is offered Flamethrower")
  up = raiseTo("CROCONAW", 30)
  L.say("a Croconaw from 29 to 30 under GLEAMING, offered %s", table.concat(up.learned, ","))
  L.check(has(up.learned, "LIQUIDATION"), "GLEAMING: Croconaw at 30 is offered Liquidation")
  local typh = Mon.new(data, "TYPHLOSION", 50)
  L.say("a new level 50 Typhlosion under GLEAMING: %s", movesOf(typh))
  L.check(not knows(typh, "DIG") and not knows(typh, "ROLLOUT"), "GLEAMING: no Dig or Rollout")
  local fera = data.pokemon.FERALIGATR
  L.check(levelOf(fera, "LIQUIDATION") == 32 and levelOf(fera, "DRAGON_DANCE") == 50,
    "GLEAMING: Feraligatr's Liquidation at 32 and Dragon Dance at 50")
  local top = 0
  for _, sp in ipairs({ "TYPHLOSION", "FERALIGATR", "MEGANIUM", "CHARIZARD", "BLASTOISE", "VENUSAUR" }) do
    for _, row in ipairs(data.pokemon[sp].levelMoves) do top = math.max(top, row.level) end
  end
  L.check(top <= 60, "GLEAMING: no starter row above 60 (%d)", top)
  local hisui = Forms.def(data, "TYPHLOSION", "HISUIAN_FORM")
  if hisui and rawget(hisui, "levelMoves") then
    L.check(levelOf(hisui, "HEX") == 31, "GLEAMING: Hisuian Typhlosion's Hex at 31 (%s)",
      tostring(levelOf(hisui, "HEX")))
  else
    L.say("no Hisuian Typhlosion record: its list not checked")
  end
  Options.set(save, "movesets", "polished")
  L.check(levelOf(data.pokemon.QUILAVA, "FLAMETHROWER") == 46, "POLISHED: Quilava's Flamethrower at 46 (%s)",
    tostring(levelOf(data.pokemon.QUILAVA, "FLAMETHROWER")))
  L.check(levelOf(data.pokemon.FERALIGATR, "AQUA_TAIL") == 73, "POLISHED: Feraligatr's Aqua Tail at 73")
  up = raiseTo("QUILAVA", 35)
  L.check(not has(up.learned, "FLAMETHROWER"), "POLISHED: no Flamethrower for Quilava at 35")
  Options.set(save, "movesets", "gleaming")

  -- 4. A save that says GLEAMING, loaded.
  Options.set(save, "movesets", "polished")
  L.check(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF") == 39, "back to POLISHED: 39 again")
  L.check(levelOf(galar, "WATER_PULSE") == 28, "and Galarian Slowpoke's Water Pulse at 28 (%s)",
    tostring(levelOf(galar, "WATER_PULSE")))
  save.gleamingOptions = save.gleamingOptions or {}
  save.gleamingOptions.movesets = "gleaming"
  L.saveCheckpoint(game, "movesets-gleaming")
  save.gleamingOptions.movesets = "polished"
  L.check(L.loadCheckpoint(game, "movesets-gleaming"), "the GLEAMING save loads")
  data = game.data
  L.check(Options.get(game.save, "movesets") == "gleaming", "the loaded save reads GLEAMING")
  L.check(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF") == 20, "loaded GLEAMING: Razor Leaf at 20 (%s)",
    tostring(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF")))
  Options.set(game.save, "movesets", "polished")
  L.check(levelOf(data.pokemon.BELLSPROUT, "RAZOR_LEAF") == 39, "and POLISHED again: 39")
  L.pass("MOVESETS: GLEAMING by default gives every line its own list and keeps the line's moves; "
    .. "POLISHED keeps the ROM's")
end
