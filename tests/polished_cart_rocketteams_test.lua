-- Team Rocket's teams (docs/dev/rocket-teams-plan.md, PR 1): the table's
-- slots, the build on a ROM row (size, kept moves and items), prepare and
-- the EXTRAS switch on both tables, and LEVEL SCALING's evolutions of the
-- regional forms.  With POKEPORT_POLISHED_CACHE pointing at a cache, also
-- against the ROM's rows: every row exists with the same size, every
-- species and form exists, every move is in the species' pool at its level
-- (Sets.pool), every item exists, a row with moves gives every new slot
-- its own, the kept rows are the ROM's, and the forms evolve right.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local RocketTeams = require("cart.runtime.RocketTeams")
local Scaling = require("cart.runtime.battle.Scaling")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The slots.
local s = RocketTeams.slot("MEOWTH-G")
eq(s.species, "MEOWTH", "MEOWTH-G: the species")
eq(s.form, "GALARIAN_FORM", "MEOWTH-G: the form")
eq(s.formId, 3, "MEOWTH-G: the form's number")
s = RocketTeams.slot("PORYGON_Z")
eq(s.species, "PORYGON_Z", "an underscore is no form")
eq(s.form, nil, "PORYGON_Z: no form")
s = RocketTeams.slot({ "WEEZING-G", moves = { "HAZE" }, item = "BLACK_SLUDGE" })
eq(s.species .. "/" .. s.form .. "/" .. s.moves[1] .. "/" .. s.item, "WEEZING/GALARIAN_FORM/HAZE/BLACK_SLUDGE",
  "a table slot")

-- Every slot of the table names a known suffix.
for id, team in pairs(RocketTeams.TEAMS) do
  for i, entry in ipairs(team) do
    local name = type(entry) == "table" and entry[1] or entry
    local suffix = tostring(name):match("%-(.)$")
    check(not suffix or RocketTeams.FORMS[suffix], ("%s slot %d: suffix %s"):format(id, i, tostring(suffix)))
  end
end

-- The build on a ROM row.
local rom = {
  { level = 39, species = "GOLBAT", moves = { "AERIAL_ACE" }, item = "KINGS_ROCK", gender = "MALE",
    personality = { nature = "HARDY" } },
  { level = 40, species = "MUK", form = "ALOLAN_FORM", formId = 2, moves = { "KNOCK_OFF" }, item = "HARD_STONE" },
}
local built = RocketTeams.build(rom, { { "DITTO", moves = { "TRANSFORM" }, item = "QUICK_POWDER" }, "MUK-A" })
eq(built[1].species, "DITTO", "a new species")
eq(built[1].level, 39, "the ROM's level")
eq(built[1].gender, "MALE", "the ROM's gender")
eq(built[1].personality.nature, "HARDY", "the ROM's personality")
eq(built[1].moves[1] .. "/" .. built[1].item, "TRANSFORM/QUICK_POWDER", "the new slot's moves and item")
eq(built[1].formId, 0, "a plain new species: form 0")
eq(built[2].moves[1] .. "/" .. built[2].item, "KNOCK_OFF/HARD_STONE",
  "the same species and form: the ROM's moves and item")
check(built[1].personality ~= rom[1].personality, "the slot is a copy")
local plain = RocketTeams.build(rom, { "GOLBAT", "MUK" })
eq(plain[2].moves, nil, "another form is a new slot: no ROM moves")
eq(plain[2].form, nil, "and no form")
local none, why = RocketTeams.build(rom, { "GOLBAT" })
check(none == nil and why:find("ROM's row has 2"), "a row of another size is refused")

-- prepare and the EXTRAS switch, on a small table.
local saved = RocketTeams.TEAMS
RocketTeams.TEAMS = { GRUNTM9 = { "MACHOKE", "WEEZING" }, NOBODY = { "ZUBAT" }, GRUNTM8 = { "PUPITAR", "ZUBAT" } }
local romParty = { { level = 35, species = "RATICATE" }, { level = 36, species = "WEEZING" } }
local trainers = { classes = { GRUNTM = { trainers = {
  [9] = { id = "GRUNTM9", name = "Grunt", party = romParty },
  [8] = { id = "GRUNTM8", name = "Grunt", party = { { level = 36, species = "WEEZING" } } },
} } } }
eq(RocketTeams.prepare(trainers), 1, "one row in")
eq(#RocketTeams.state.errors, 2, "two refused")
local tr = trainers.classes.GRUNTM.trainers[9]
eq(tr.party[1].species, "MACHOKE", "the cache's row is the new one")
eq(trainers.classes.GRUNTM.trainers[8].party[1].species, "WEEZING", "a refused row stays the ROM's")
eq(RocketTeams.prepare(trainers), 1, "a second prepare")
eq(RocketTeams.state.rows[1].rom[1].species, "RATICATE", "a second prepare still knows the ROM's row")
local live = { party = { { species = "MACHOKE" } }, trainerType = "TRAINERTYPE_NORMAL" }
local data = { classes = { GRUNTM = { trainers = { [9] = live } } } }
local function engineRows(_, party)
  local out = {}
  for i, row in ipairs(party) do out[i] = { species = row.species, level = row.level } end
  return { party = out, trainerType = "TRAINERTYPE_NORMAL" }
end
check(RocketTeams.select(data, true, engineRows), "the first select writes")
eq(live.party[1].species, "MACHOKE", "EXTRAS On: the engine's row is the new one")
check(not RocketTeams.select(data, true, engineRows), "the same mode again: nothing to do")
RocketTeams.select(data, false, engineRows)
eq(live.party[1].species, "RATICATE", "EXTRAS Off: the engine's row is the ROM's")
eq(tr.party, romParty, "EXTRAS Off: the cache's row is the ROM's")
RocketTeams.select(data, true, engineRows)
eq(live.party[1].species, "MACHOKE", "EXTRAS On again: the new row")
eq(tr.party[1].species, "MACHOKE", "and in the cache")
RocketTeams.TEAMS = saved

-- LEVEL SCALING: a regional form evolves by its own rows.
do
  local pokemon = {
    MEOWTH = { evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "PERSIAN" } } },
    PERSIAN = { evolutions = {} }, PERRSERKER = { evolutions = {} },
  }
  local formRows = { MEOWTH = { GALARIAN_FORM = { { method = "EVOLVE_LEVEL", level = 28, into = "PERRSERKER" } },
    ALOLAN_FORM = { { method = "EVOLVE_LEVEL", level = 28, into = "PERSIAN" } } }, PERSIAN = { ALOLAN_FORM = {} } }
  local fe, hf = Scaling.formEvolutions, Scaling.hasForm
  Scaling.formEvolutions = function(sp, form) return form and formRows[sp] and formRows[sp][form] or nil end
  Scaling.hasForm = function(sp, form) return form and formRows[sp] and formRows[sp][form] ~= nil or false end
  eq(Scaling.evolve(pokemon, "MEOWTH", 32, 40, { trainer = true, form = "GALARIAN_FORM" }), "PERRSERKER",
    "Galarian Meowth: Perrserker")
  eq(Scaling.evolve(pokemon, "MEOWTH", 32, 40, { trainer = true, form = "ALOLAN_FORM" }), "PERSIAN",
    "Alolan Meowth: Persian")
  eq(Scaling.evolve(pokemon, "MEOWTH", 32, 40, { trainer = true }), "PERSIAN", "Meowth: Persian")
  Scaling.formEvolutions, Scaling.hasForm = fe, hf
end

-- Against the cache.
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local function load(name)
    local f = assert(io.open(cacheDir .. "/data/generated/" .. name .. ".lua", "rb"))
    local t = assert(loadstring(f:read("*a")))()
    f:close()
    return t
  end
  local cacheTrainers, pokemon, moves, items = load("trainers"), load("pokemon"), load("moves"), load("items")
  pokemon = pokemon.pokemon or pokemon
  moves = moves.moves or moves
  items = items.items or items
  local Sets = require("cart.runtime.battle.challenge.Sets")
  local Forms = require("cart.runtime.Forms")
  Forms.index(pokemon, {})

  -- The ROM's rows, kept before prepare.
  local before = {}
  for _, c in ipairs({ "GRUNTM", "GRUNTF", "ROCKET_SCIENTIST", "PROTON", "PETREL", "ARCHER", "ARIANA", "GIOVANNI" }) do
    for _, t in pairs(cacheTrainers.classes[c].trainers) do before[t.id] = RocketTeams.deepcopy(t.party) end
  end
  local n = RocketTeams.prepare(cacheTrainers)
  local count = 0
  for _ in pairs(RocketTeams.TEAMS) do count = count + 1 end
  eq(n, count, "every row of the table went in")
  eq(#RocketTeams.state.errors, 0, "no row refused: " .. table.concat(RocketTeams.state.errors, "; "))

  local function speciesDef(row)
    local def = pokemon[row.species]
    if row.form then return def and def.forms and def.forms[row.form] end
    return def
  end
  for _, r in ipairs(RocketTeams.state.rows) do
    local romRows = before[r.id]
    eq(#r.new, #romRows, r.id .. ": the ROM's size")
    local romMoves = false
    for _, row in ipairs(romRows) do if row.moves then romMoves = true end end
    for i, row in ipairs(r.new) do
      local label = ("%s slot %d (%s%s)"):format(r.id, i, row.species, row.form and ("-" .. row.form) or "")
      eq(row.level, romRows[i].level, label .. ": the ROM's level")
      local def = speciesDef(row)
      check(def ~= nil, label .. ": the species and form exist")
      if row.form and def then eq(row.formId, def.form, label .. ": the form's number") end
      if romMoves then check(type(row.moves) == "table" and #row.moves > 0, label .. ": a row with moves gives it moves") end
      if not romMoves then check(row.moves == nil and row.item == nil, label .. ": a row without moves gives none") end
      local changed = row.species ~= romRows[i].species or row.form ~= romRows[i].form
      if def and row.moves and changed then
        local pool = {}
        for _, id in ipairs(Sets.pool(def, row.level, 16, moves)) do pool[id] = true end
        for _, id in ipairs(row.moves) do check(pool[id], label .. ": " .. id .. " is in its pool") end
        eq(#row.moves, math.min(4, #Sets.pool(def, row.level, 16, moves)), label .. ": four moves (or all it has)")
      end
      if row.item then check(items[row.item] ~= nil, label .. ": item " .. row.item .. " exists") end
    end
  end
  -- The kept rows are the ROM's.
  local seen = {}
  for _, r in ipairs(RocketTeams.state.rows) do seen[r.id] = true end
  for _, id in ipairs(RocketTeams.KEPT) do
    check(not RocketTeams.TEAMS[id] and before[id] ~= nil and not seen[id], id .. ": left as it is")
  end
  -- Giovanni's Tyranitar and Archer's.
  local function rowOf(id) for _, r in ipairs(RocketTeams.state.rows) do if r.id == id then return r.new end end end
  eq(rowOf("GIOVANNI2")[2].species, "TYRANITAR", "Giovanni: Tyranitar in Dugtrio's place")
  eq(rowOf("GIOVANNI2")[2].item, "CHOICE_BAND", "with Dugtrio's Choice Band")
  eq(rowOf("ARCHER1")[5].species .. rowOf("ARCHER1")[5].level, "TYRANITAR44", "Archer: Tyranitar at 44")
  -- No grunt has a Tyranitar.
  for _, r in ipairs(RocketTeams.state.rows) do
    if r.class == "GRUNTM" or r.class == "GRUNTF" then
      for _, row in ipairs(r.new) do check(row.species ~= "TYRANITAR", r.id .. ": no Tyranitar") end
    end
  end

  -- The forms under LEVEL SCALING, on the cache's rows.
  local function ev(species, form, from, to)
    return Scaling.evolve(pokemon, species, from, to, { trainer = true, form = form })
  end
  eq(ev("MEOWTH", "GALARIAN_FORM", 32, 40), "PERRSERKER", "cache: Galarian Meowth to Perrserker")
  eq(ev("MEOWTH", "ALOLAN_FORM", 32, 40), "PERSIAN", "cache: Alolan Meowth to Persian")
  eq(ev("QWILFISH", "HISUIAN_FORM", 32, 40), "OVERQWIL", "cache: Hisuian Qwilfish to Overqwil")
  eq(ev("QWILFISH", nil, 32, 40), "QWILFISH", "cache: Qwilfish stays")
  eq(ev("SNEASEL", "HISUIAN_FORM", 33, 45), "SNEASLER", "cache: Hisuian Sneasel to Sneasler")
  eq(ev("SNEASEL", nil, 33, 45), "WEAVILE", "cache: Sneasel to Weavile")
  eq(ev("CORSOLA", "GALARIAN_FORM", 35, 45), "CURSOLA", "cache: Galarian Corsola to Cursola")
  eq(ev("WOOPER", "PALDEAN_FORM", 22, 30), "CLODSIRE", "cache: Paldean Wooper to Clodsire")
  eq(ev("WOOPER", nil, 22, 30), "QUAGSIRE", "cache: Wooper to Quagsire")
  eq(ev("PUPITAR", nil, 36, 56), "TYRANITAR", "cache: a scaled Pupitar past 55 is a Tyranitar (open point 2)")
  eq(ev("MAGIKARP", "MAGIKARP_ZEBRA_FORM", 15, 25), "GYARADOS", "cache: a cosmetic form evolves by the species' rows")
else
  print("  (no POKEPORT_POLISHED_CACHE: the ROM's rows not checked)")
end

print(("polished_cart_rocketteams_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
