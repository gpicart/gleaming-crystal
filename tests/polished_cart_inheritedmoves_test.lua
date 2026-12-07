-- MOVESETS GLEAMING, the line's moves (cart/runtime/InheritedMoves.lua,
-- docs/dev/inherited-moves-plan.md): the rule on synthetic lines, the
-- walk up the evolution rows (forms, branches, babies, a loop), the
-- runtime's readers under both modes, and with a Polished cache the
-- totals on 3.2.3.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local EarlyMoves = require("cart.runtime.EarlyMoves")
local InheritedMoves = require("cart.runtime.InheritedMoves")
local Forms = require("cart.runtime.Forms")
local Relearn = require("cart.runtime.Relearn")
local CandyJar = require("cart.runtime.CandyJar")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function rows(list)
  local out = {}
  for i = 1, #list, 2 do out[#out + 1] = { level = list[i], move = list[i + 1] } end
  return out
end
local function text(list)
  local out = {}
  for _, r in ipairs(list or {}) do out[#out + 1] = r.level .. ":" .. r.move end
  return table.concat(out, " ")
end
local function list(t) return table.concat(t or {}, ",") end

-- ------------------------------------------------------------ the rule

-- 1. A stone evolution takes its pre-evolution's missing rows at their
-- levels; its own rows win, at any level.
local weepinbell = rows({ 1, "VINE_WHIP", 7, "GROWTH", 11, "WRAP", 24, "ACID", 29, "KNOCK_OFF", 32, "SWEET_KISS" })
local victreebel = rows({ 1, "VINE_WHIP", 1, "RAZOR_LEAF", 32, "SUCKER_PUNCH", 44, "SWORDS_DANCE" })
eq(text(InheritedMoves.rule(victreebel, { weepinbell })),
  "1:VINE_WHIP 1:RAZOR_LEAF 7:GROWTH 11:WRAP 24:ACID 29:KNOCK_OFF 32:SUCKER_PUNCH 32:SWEET_KISS 44:SWORDS_DANCE",
  "Victreebel: Weepinbell's missing rows at their levels, own rows first on a tie")
eq(text(victreebel), "1:VINE_WHIP 1:RAZOR_LEAF 32:SUCKER_PUNCH 44:SWORDS_DANCE", "its own list is not changed")
eq(text(InheritedMoves.rule(rows({ 40, "ACID" }), { rows({ 5, "ACID" }) })), "40:ACID",
  "a move it has a row for is not inherited, not even earlier")

-- 2. Three stages: the nearer level wins.
local oddish = rows({ 1, "ABSORB", 14, "MEGA_DRAIN", 20, "ACID" })
local gloom = rows({ 1, "ABSORB", 15, "MEGA_DRAIN", 26, "MOONBLAST" })
local vileplume = rows({ 1, "PETAL_DANCE" })
eq(text(InheritedMoves.rule(vileplume, { gloom, oddish })),
  "1:PETAL_DANCE 1:ABSORB 15:MEGA_DRAIN 20:ACID 26:MOONBLAST",
  "Mega Drain at Gloom's 15, not Oddish's 14; Acid from Oddish")
local taken = InheritedMoves.taken(vileplume, { gloom, oddish })
eq(#taken, 4, "four rows taken")
eq(taken[4].move .. "@" .. taken[4].depth, "ACID@2", "Acid from the second ancestor")
eq(text(InheritedMoves.rule(rows({ 1, "X" }), { rows({ 5, "Y", 9, "Y" }) })), "1:X 5:Y", "a repeat in one list: once")
eq(text(InheritedMoves.rule(rows({ 1, "X" }), {})), "1:X", "no ancestors: the own rows")

-- ------------------------------------------------------------ the line

local function variant(levelMoves, evolutions)
  return { kind = "variant", levelMoves = levelMoves, evolutions = evolutions }
end
local POKEMON = {
  ODDISH = { index = 1, levelMoves = oddish, evolutions = { { into = "GLOOM" } } },
  GLOOM = { index = 2, levelMoves = gloom, evolutions = { { into = "VILEPLUME" }, { into = "BELLOSSOM" } } },
  VILEPLUME = { index = 3, levelMoves = vileplume },
  BELLOSSOM = { index = 4, levelMoves = rows({ 1, "LEAF_BLADE", 30, "QUIVER_DANCE" }) },
  PICHU = { index = 5, levelMoves = rows({ 1, "THUNDERSHOCK", 5, "CHARM" }), evolutions = { { into = "PIKACHU" } } },
  PIKACHU = { index = 6, levelMoves = rows({ 1, "THUNDERSHOCK", 10, "SPARK" }),
    evolutions = { { into = "RAICHU" }, { into = "RAICHU", formName = "ALOLAN_FORM" } } },
  RAICHU = { index = 7, levelMoves = rows({ 1, "THUNDERBOLT" }),
    forms = { ALOLAN_FORM = variant(rows({ 1, "PSYCHIC_M" })) } },
  SANDSHREW = { index = 8, levelMoves = rows({ 1, "SCRATCH", 9, "SAND_ATTACK" }),
    evolutions = { { into = "SANDSLASH" } },
    forms = { ALOLAN_FORM = variant(rows({ 1, "POWDER_SNOW", 9, "ICE_BALL" }),
      { { into = "SANDSLASH", formName = "ALOLAN_FORM" } }) } },
  SANDSLASH = { index = 9, levelMoves = rows({ 1, "SLASH" }),
    forms = { ALOLAN_FORM = variant(rows({ 1, "ICICLE_CRASH" })) } },
  ARBOK = { index = 10, levelMoves = rows({ 1, "WRAP" }), forms = { ARBOK_JOHTO_FORM = { kind = "cosmetic" } } },
  LOOPA = { index = 11, levelMoves = rows({ 1, "A" }), evolutions = { { into = "LOOPB" } } },
  LOOPB = { index = 12, levelMoves = rows({ 1, "B" }), evolutions = { { into = "LOOPA" } } },
}
local parents = InheritedMoves.index(POKEMON)
local function keys(anc)
  local out = {}
  for _, a in ipairs(anc) do out[#out + 1] = a.key .. "@" .. a.depth end
  return table.concat(out, ",")
end
eq(keys(InheritedMoves.ancestors(parents, "VILEPLUME")), "GLOOM@1,ODDISH@2", "Vileplume: Gloom, then Oddish")
eq(keys(InheritedMoves.ancestors(parents, "BELLOSSOM")), "GLOOM@1,ODDISH@2", "Bellossom: the same ancestors")
eq(keys(InheritedMoves.ancestors(parents, "ODDISH")), "", "a base: none")
eq(keys(InheritedMoves.ancestors(parents, "RAICHU")), "PIKACHU@1,PICHU@2", "Raichu: Pikachu and the baby Pichu")
eq(keys(InheritedMoves.ancestors(parents, "RAICHU/ALOLAN_FORM")), "PIKACHU@1,PICHU@2",
  "Alolan Raichu: Pikachu, as its row says")
eq(keys(InheritedMoves.ancestors(parents, "SANDSLASH")), "SANDSHREW@1", "Sandslash: plain Sandshrew")
eq(keys(InheritedMoves.ancestors(parents, "SANDSLASH/ALOLAN_FORM")), "SANDSHREW/ALOLAN_FORM@1",
  "Alolan Sandslash: Alolan Sandshrew, not the plain one")
eq(InheritedMoves.keyOf(POKEMON, "ARBOK", "ARBOK_JOHTO_FORM"), "ARBOK", "a cosmetic form reads its species' list")
eq(keys(InheritedMoves.ancestors(parents, "LOOPA")), "LOOPB@1", "a loop in the rows ends")

-- ------------------------------------------------------------ the runtime

-- The game's data: the engine's species records (no forms on their rows)
-- and Forms' records from the cache's table.
local data = { moves = {}, pokemon = {} }
for id, mon in pairs(POKEMON) do
  data.pokemon[id] = { levelMoves = mon.levelMoves, growthRate = "MEDIUM_FAST" }
  for _, r in ipairs(mon.levelMoves) do data.moves[r.move] = { pp = 10 } end
  for _, f in pairs(mon.forms or {}) do
    for _, r in ipairs(f.levelMoves or {}) do data.moves[r.move] = { pp = 10 } end
  end
end
Forms.index(POKEMON, nil)
Forms.state.gameData = function() return data end
InheritedMoves.setIndex(POKEMON)
EarlyMoves.state.moves = nil -- no written lists here: only the line's rows

local vile = { species = "VILEPLUME", level = 20, moves = { { id = "PETAL_DANCE" } } }
local alolan = { species = "SANDSLASH", form = "ALOLAN_FORM", level = 30, moves = {} }

-- 3. POLISHED: every reader reads `levelMoves` itself.
EarlyMoves.sync(data, "polished")
check(InheritedMoves.rowsFor(data, vile) == data.pokemon.VILEPLUME.levelMoves, "POLISHED: levelMoves, the same table")
check(InheritedMoves.defFor(data, vile) == data.pokemon.VILEPLUME, "POLISHED: the species' record")
eq(InheritedMoves.dataFor(data, vile), nil, "POLISHED: no proxy for the engine")
eq(list(Relearn.movesFor(data, vile)), "", "POLISHED: RELEARN has nothing for Vileplume")

-- 4. GLEAMING: the line's rows for the player's readers.
EarlyMoves.sync(data, "gleaming")
eq(text(InheritedMoves.rowsFor(data, vile)), "1:PETAL_DANCE 1:ABSORB 15:MEGA_DRAIN 20:ACID 26:MOONBLAST",
  "GLEAMING: Vileplume's full list")
check(data.pokemon.VILEPLUME.levelMoves == vileplume, "levelMoves (wild, trainers) stays its own list")
check(InheritedMoves.rowsFor(data, vile) == InheritedMoves.rowsFor(data, vile), "the full list is built once")
eq(list(Relearn.movesFor(data, vile)), "ABSORB,MEGA_DRAIN,ACID", "RELEARN at 20: Absorb, Mega Drain, Acid")
eq(list(CandyJar.learned(InheritedMoves.defFor(data, vile), 14, 26)), "MEGA_DRAIN,ACID,MOONBLAST",
  "the Candy Jar from 14 to 26: Mega Drain, Acid, Moonblast")
eq(text(InheritedMoves.rowsFor(data, alolan)), "1:ICICLE_CRASH 1:POWDER_SNOW 9:ICE_BALL",
  "Alolan Sandslash: Alolan Sandshrew's rows, none of the plain one's")
eq(text(InheritedMoves.rowsForSpecies(data, "BELLOSSOM")),
  "1:LEAF_BLADE 1:ABSORB 15:MEGA_DRAIN 20:ACID 26:MOONBLAST 30:QUIVER_DANCE", "Bellossom: Gloom's and Oddish's")
eq(text(InheritedMoves.rowsForSpecies(data, "ODDISH")), text(oddish), "a base species: its own list")
local proxied = InheritedMoves.dataFor(data, vile)
check(proxied and proxied.pokemon.VILEPLUME ~= data.pokemon.VILEPLUME, "GLEAMING: a proxy for the engine")
eq(text(proxied.pokemon.VILEPLUME.levelMoves), text(InheritedMoves.rowsFor(data, vile)), "with the full list")
check(proxied.pokemon.ODDISH == data.pokemon.ODDISH, "other species read through")
check(proxied.pokemon.VILEPLUME.growthRate == "MEDIUM_FAST", "and the record's other fields read through")

-- 5. The engine's level-up offer, Rare Candy and Day Care, through the wraps.
do
  local Mon = {}
  function Mon.new() return {} end
  function Mon.stats() return {} end
  local seenGain
  function Mon.gainExperience(mon, _, d)
    seenGain = d.pokemon[mon.species].levelMoves
    return { learned = {} }
  end
  Forms.patch(Mon, nil, nil, function() return data end)
  Mon.gainExperience(vile, 10, data)
  eq(text(seenGain), text(InheritedMoves.rowsFor(data, vile)), "Mon.gainExperience sees the full list")
  Mon.gainExperience(alolan, 10, data)
  eq(text(seenGain), "1:ICICLE_CRASH 1:POWDER_SNOW 9:ICE_BALL", "and a form's full list")

  local ItemEffects, Breeding, seenCandy, seenCare = {}, {}, nil, nil
  function ItemEffects.useOnMon(itemId, mon, d) seenCandy = d.pokemon[mon.species].levelMoves return itemId end
  function Breeding.learnMovesFromDayCare(d, mon) seenCare = d.pokemon[mon.species].levelMoves end
  InheritedMoves.patch(ItemEffects, Breeding)
  ItemEffects.useOnMon("RARE_CANDY", vile, data)
  eq(text(seenCandy), text(InheritedMoves.rowsFor(data, vile)), "the Rare Candy sees the full list")
  ItemEffects.useOnMon("POTION", vile, data)
  check(seenCandy == vileplume, "another item reads the game's data as it is")
  Breeding.learnMovesFromDayCare(data, vile, 10, 20)
  eq(text(seenCare), text(InheritedMoves.rowsFor(data, vile)), "the Day Care's levels see the full list")

  EarlyMoves.sync(data, "polished")
  Mon.gainExperience(vile, 10, data)
  check(seenGain == vileplume, "POLISHED: Mon.gainExperience sees levelMoves")
  ItemEffects.useOnMon("RARE_CANDY", vile, data)
  check(seenCandy == vileplume, "POLISHED: the Rare Candy too")
end

-- 6. The ancestor's list in use under GLEAMING is the one inherited (here
-- the ROM's: these synthetic species have no written list).
do
  local MOVES = {
    VINE_WHIP = { type = "GRASS", power = 45, effect = "EFFECT_NORMAL_HIT" },
    RAZOR_LEAF = { type = "GRASS", power = 55, effect = "EFFECT_NORMAL_HIT" },
    SLAM = { type = "NORMAL", power = 80, effect = "EFFECT_NORMAL_HIT" },
  }
  local P = {
    BELL = { index = 1, levelMoves = rows({ 1, "VINE_WHIP", 39, "RAZOR_LEAF" }), evolutions = { { into = "WEEP" } } },
    WEEP = { index = 2, levelMoves = rows({ 1, "VINE_WHIP", 39, "RAZOR_LEAF" }), evolutions = { { into = "VICT" } } },
    VICT = { index = 3, levelMoves = rows({ 1, "SLAM" }) },
  }
  local d = { moves = MOVES, pokemon = {} }
  for id, mon in pairs(P) do d.pokemon[id] = { levelMoves = mon.levelMoves } end
  Forms.index(P, nil)
  InheritedMoves.setIndex(P)
  EarlyMoves.state.moves = MOVES
  EarlyMoves.sync(d, "gleaming")
  eq(text(InheritedMoves.rowsForSpecies(d, "VICT")), "1:SLAM 1:VINE_WHIP 39:RAZOR_LEAF",
    "Razor Leaf inherited at Weepinbell's level")
  EarlyMoves.sync(d, "polished")
  eq(text(InheritedMoves.rowsForSpecies(d, "VICT")), "1:SLAM", "back to POLISHED: its own list")
  EarlyMoves.sync(d, "gleaming")
  eq(text(InheritedMoves.rowsForSpecies(d, "VICT")), "1:SLAM 1:VINE_WHIP 39:RAZOR_LEAF", "and GLEAMING again")
  EarlyMoves.state.moves = nil
end

-- ------------------------------------------------------------ 3.2.3

local function onTheRom()
  local root = os.getenv("POKEPORT_POLISHED_CACHE")
  if not root then
    local home = os.getenv("HOME") or ""
    for _, v in ipairs({ "polished-v33", "polished-v32" }) do
      local guess = home .. "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/" .. v
      local f = io.open(guess .. "/data/generated/pokemon.lua", "r")
      if f then f:close() root = guess break end
    end
  end
  local dir
  if root then
    for _, d in ipairs({ root .. "/data/generated", root }) do
      local f = io.open(d .. "/pokemon.lua", "r")
      if f then f:close() dir = d break end
    end
  end
  if dir then
    local pokemon = dofile(dir .. "/pokemon.lua")
    local report = InheritedMoves.report(pokemon)
    local sets = {}
    for _, r in ipairs(report) do sets[r.species .. "/" .. (r.form or "")] = true end
    local n = 0
    for _ in pairs(sets) do n = n + 1 end
    eq(#report .. " in " .. n, "471 in 75",
      "the line's rows on 3.2.3 (POLISHED lists): rows in learnsets (the plan read 464 in 74 from the source)")
    local vict = {}
    for _, r in ipairs(report) do
      if r.species == "VICTREEBEL" then vict[#vict + 1] = r.level .. ":" .. r.move .. "<" .. r.from end
    end
    eq(table.concat(vict, " "),
      "7:GROWTH<WEEPINBELL 11:WRAP<WEEPINBELL 15:POISONPOWDER<WEEPINBELL 17:STUN_SPORE<WEEPINBELL "
      .. "24:ACID<WEEPINBELL 29:KNOCK_OFF<WEEPINBELL 32:SWEET_KISS<WEEPINBELL 47:POISON_JAB<WEEPINBELL",
      "Victreebel: the plan's example")
    local before = {}
    for id, mon in pairs(pokemon) do if type(mon) == "table" then before[id] = mon.levelMoves end end
    InheritedMoves.index(pokemon)
    local same = true
    for id, mon in pairs(pokemon) do if type(mon) == "table" and before[id] ~= mon.levelMoves then same = false end end
    check(same, "the cache's learnsets are untouched")
  else
    print("No POKEPORT_POLISHED_CACHE: the 3.2.3 totals skipped")
  end
end
onTheRom()

print(("inheritedmoves: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
