-- The rivals' Pokemon have nicknames (cart/runtime/battle/Nicknames.lua,
-- docs/dev/rival-nicknames-plan.md).  Without LOVE, on synthetic teams and
-- Cap's and Laser's own records; with POKEPORT_POLISHED_CACHE pointing at a
-- cache, also on Silver's and Lyra's ROM rows.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Nicknames = require("cart.runtime.battle.Nicknames")
local Shinies = require("cart.runtime.battle.Shinies")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The lines the table names, by their members.
local LINES = {
  { "CHIKORITA", "BAYLEEF", "MEGANIUM" }, { "CYNDAQUIL", "QUILAVA", "TYPHLOSION" },
  { "TOTODILE", "CROCONAW", "FERALIGATR" }, { "ZUBAT", "GOLBAT", "CROBAT" },
  { "GASTLY", "HAUNTER", "GENGAR" }, { "SNEASEL", "WEAVILE" }, { "MAGNEMITE", "MAGNETON", "MAGNEZONE" },
  { "ABRA", "KADABRA", "ALAKAZAM" }, { "PIDGEY", "PIDGEOTTO", "PIDGEOT" }, { "MARILL", "AZUMARILL" },
  { "MAREEP", "FLAAFFY", "AMPHAROS" }, { "SUNKERN", "SUNFLORA" }, { "GROWLITHE", "ARCANINE" },
  { "GIRAFARIG", "FARIGIRAF" }, { "SQUIRTLE", "WARTORTLE", "BLASTOISE" }, { "SCYTHER", "SCIZOR" },
  { "EEVEE", "VAPOREON" }, { "DRATINI", "DRAGONAIR", "DRAGONITE" },
  { "CHARMANDER", "CHARMELEON", "CHARIZARD" }, { "LARVITAR", "PUPITAR", "TYRANITAR" },
}
local pokemon = { GEODUDE = {}, DROWZEE = {}, RATTATA = {} }
for _, line in ipairs(LINES) do
  for i, s in ipairs(line) do
    pokemon[s] = { evolutions = line[i + 1] and { { into = line[i + 1] } } or {} }
  end
end
-- Eevee's other branch.
table.insert(pokemon.EEVEE.evolutions, { into = "UMBREON" })
pokemon.UMBREON = {}
local root = Shinies.roots(pokemon)

local function rows(...)
  local out = {}
  for i, s in ipairs({ ... }) do out[i] = { species = s, level = 10 + i } end
  return out
end
local function built(r)
  local out = {}
  for i, row in ipairs(r) do out[i] = { species = row.species, level = row.level, cartRow = i } end
  return out
end
local function apply(classId, trainer, party, extras)
  return Nicknames.apply({ class = { id = classId }, trainer = trainer }, party,
    { root = root, extras = extras ~= false })
end
local function names(party)
  local out = {}
  for i, mon in ipairs(party) do out[i] = mon.nickname or "-" end
  return table.concat(out, " ")
end

-- ------------------------------------------------------------ the table
for classId, list in pairs(Nicknames.RIVALS) do
  local seen = {}
  for _, p in ipairs(list) do
    check(pokemon[p[1]] ~= nil, classId .. ": " .. p[1] .. " is one of the test's species")
    check(#p[2] >= 1 and #p[2] <= Nicknames.MAX, classId .. ": " .. p[2] .. " is ten letters or fewer")
    check(p[2]:match("^%u%l+$") ~= nil, classId .. ": " .. p[2] .. " is a capital and lower case letters")
    check(not seen[root(p[1])], classId .. ": " .. p[1] .. "'s line is named once")
    seen[root(p[1])] = true
  end
end
eq(Nicknames.count(), 5, "five classes: CAP, LASER, LYRA1, LYRA2, RIVAL2")

-- ------------------------------------------------------------ Cap and Laser
do
  local cap = { id = "CAP1", party = rows("MAREEP", "SQUIRTLE") }
  local p = built(cap.party)
  eq(apply("CAP", cap, p), 2, "Cap's Route 31 team: both named")
  eq(names(p), "Beacon Cannon", "Beacon and Cannon")
  local late = { id = "CAP6", party = rows("AMPHAROS", "VAPOREON", "SCIZOR", "ALAKAZAM", "DRAGONITE", "BLASTOISE") }
  p = built(late.party)
  apply("CAP", late, p)
  eq(names(p), "Beacon Monsoon Cutlass Sage Mistral Cannon", "the line names the evolved ones")
  local laser = { id = "LASER6",
    party = rows("GENGAR", "UMBREON", "TYRANITAR", "DRAGONITE", "FERALIGATR", "CHARIZARD") }
  p = built(laser.party)
  apply("LASER", laser, p)
  eq(names(p), "Neon Vice Hurricane Sunset Riptide Heat", "Laser's Miami names")
end

-- Every named line is in its class's records (Cap.lua, Laser.lua).
for _, which in ipairs({ { "CAP", "cart.runtime.rivals.Cap" }, { "LASER", "cart.runtime.rivals.Laser" } }) do
  local rec = require(which[2])
  local has = {}
  for _, b in ipairs(rec.battles or {}) do
    for _, row in ipairs(b.party or {}) do
      check(pokemon[row.species] ~= nil, which[1] .. ": " .. row.species .. " is one of the test's species")
      has[root(row.species)] = true
    end
  end
  for _, p in ipairs(Nicknames.RIVALS[which[1]]) do
    check(has[root(p[1])], which[1] .. ": " .. p[2] .. "'s line is in a battle")
  end
  for r in pairs(has) do
    local named = Nicknames.names(which[1], {}, root)[r]
    check(named ~= nil, which[1] .. ": every Pokemon of the record has a name (" .. r .. ")")
  end
end

-- ------------------------------------------------------------ Silver
do
  local function silver(classId, id, ...)
    local tr = { id = id, party = rows(...) }
    local p = built(tr.party)
    apply(classId, tr, p)
    return names(p)
  end
  eq(silver("RIVAL0", "RIVAL0", "TOTODILE"), "-", "Cherrygrove: no name")
  eq(silver("RIVAL1", "RIVAL1_4", "GASTLY", "ZUBAT", "GEODUDE", "BAYLEEF"), "- - - -", "Azalea: none")
  eq(silver("RIVAL1", "RIVAL1_8", "HAUNTER", "MAGNEMITE", "DROWZEE", "ZUBAT", "QUILAVA"), "- - - - -",
    "the Burned Tower: none")
  eq(silver("RIVAL1", "RIVAL1_12", "GOLBAT", "MAGNETON", "HAUNTER", "SNEASEL", "FERALIGATR"), "- - - - -",
    "the Underground: none")
  for id, starter in pairs({ RIVAL1_13 = "MEGANIUM", RIVAL1_14 = "TYPHLOSION", RIVAL1_15 = "FERALIGATR" }) do
    eq(silver("RIVAL1", id, "WEAVILE", "GOLBAT", "MAGNETON", "GENGAR", "ALAKAZAM", starter),
      "- - - - - -", id .. ": Victory Road, none (his change of heart comes after it)")
  end
  eq(silver("RIVAL2", "RIVAL24", "WEAVILE", "CROBAT", "MAGNEZONE", "GENGAR", "ALAKAZAM", "TYPHLOSION"),
    "Shiv Vesper Static Wraith Cipher Scorch", "RIVAL2: all named")
  eq(silver("RIVAL2", "RIVAL21", "WEAVILE", "GEODUDE"), "Shiv -", "a species with no name stays as it is")
end

-- ------------------------------------------------------------ Lyra
do
  local tr = { id = "LYRA1_1", party = rows("CHIKORITA") }
  local p = built(tr.party)
  p[1].nickname = "Chicory"
  apply("LYRA1", tr, p)
  eq(names(p), "Chicory", "Lyra's starter keeps Polished's Chicory")
  tr = { id = "LYRA23",
    party = rows("PIDGEOT", "SUNFLORA", "ARCANINE", "AZUMARILL", "FARIGIRAF", "AMPHAROS", "FERALIGATR") }
  p = built(tr.party)
  apply("LYRA2", tr, p)
  eq(names(p), "Skye Sunny Biscuit Bubbles Domino Fluffy -", "Lyra's lines; her starter is not in the table")
end

-- ------------------------------------------------------------ the rules
do
  local tr = { id = "CAP1", party = rows("MAREEP", "SQUIRTLE") }
  local p = built(tr.party)
  eq(apply("CAP", tr, p, false), 0, "EXTRAS Off: none")
  eq(names(p), "- -", "both keep the species name")

  p = built(tr.party)
  p[1].nickname = "Sparky"
  apply("CAP", tr, p)
  eq(names(p), "Sparky Cannon", "a row's own nickname is kept")

  -- LEVEL SCALING evolved the row's Mareep: the line's name stays.
  p = built(tr.party)
  p[1].species, p[1].cartScaledEvolved = "AMPHAROS", true
  apply("CAP", tr, p)
  eq(names(p), "Beacon Cannon", "a scaled-up evolution keeps the line's name")

  -- RANDOMIZER: a mapped Pokemon gets none, even from a named row.
  p = built(tr.party)
  p[2].species, p[2].cartRandomized = "CHARIZARD", true
  apply("CAP", tr, p)
  eq(names(p), "Beacon -", "a randomized Pokemon is not named")

  -- A dropped row: the mons keep their rows.
  p = built(tr.party)
  table.remove(p, 1)
  apply("CAP", tr, p)
  eq(names(p), "Cannon", "a dropped row does not move the names")

  -- An added Pokemon (Hard's extra slot) by its own species.
  local lyra = { id = "LYRA1_7", party = rows("PIDGEOTTO", "GROWLITHE", "AZUMARILL", "MAREEP", "BAYLEEF") }
  p = built(lyra.party)
  table.insert(p, #p, { species = "GIRAFARIG", level = 30, cartBossExtra = true })
  apply("LYRA1", lyra, p)
  eq(names(p), "Skye Biscuit Bubbles Fluffy Domino -", "Lyra's added Girafarig is Domino")

  -- An egg, a prebuilt facility row, an ordinary class: untouched.
  p = built(tr.party)
  p[1].isEgg = true
  apply("CAP", tr, p)
  eq(names(p), "- Cannon", "an egg is not named")
  local pre = { id = "CAP1", party = { { species = "MAREEP", stats = {} } } }
  p = built(pre.party)
  eq(apply("CAP", pre, p), 0, "a prebuilt row is not named")
  local joey = { id = "JOEY1", party = rows("RATTATA") }
  eq(apply("YOUNGSTER", joey, built(joey.party)), 0, "an ordinary trainer names none")
end

-- ------------------------------------------- with a cache: the ROM's rows
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local function load(name)
    local f = assert(io.open(cacheDir .. "/data/generated/" .. name .. ".lua", "rb"))
    local t = assert(loadstring(f:read("*a")))()
    f:close()
    return t
  end
  local trainers, species = load("trainers"), load("pokemon")
  require("cart.runtime.Rivals").prepare(trainers)
  local rootOf = Shinies.roots(species)
  for classId, list in pairs(Nicknames.RIVALS) do
    local class = trainers.classes[classId]
    check(class ~= nil, classId .. " is a class")
    local has = {}
    for _, tr in pairs(class and class.trainers or {}) do
      for _, row in ipairs(tr.party or {}) do
        has[rootOf(row.species)] = true
        -- Polished names Lyra's starter (Chicory, Cinder, Toto): kept.
        local starter = ({ CHIKORITA = true, CYNDAQUIL = true, TOTODILE = true })[rootOf(row.species)]
        if classId:match("^LYRA") and starter then
          check(row.nickname ~= nil, classId .. ": " .. tostring(tr.id) .. "'s starter has Polished's nickname")
        else
          check(not row.nickname, classId .. ": " .. tostring(tr.id) .. " has no nickname of its own")
        end
      end
    end
    for _, p in ipairs(list) do
      check(species[p[1]] ~= nil, classId .. ": " .. p[1] .. " is a species")
      if classId ~= "RIVAL1" then
        -- Lyra's starter lines and Silver's are each in some rows only.
        check(has[rootOf(p[1])] or classId:match("^LYRA") or classId == "RIVAL2",
          classId .. ": " .. p[2] .. "'s line is in its rows")
      end
    end
  end
  -- Silver: no RIVAL1 row names any (the Victory Road's included), every
  -- RIVAL2 row names them all.
  local named = {}
  for _, tr in pairs(trainers.classes.RIVAL1.trainers) do
    local p = {}
    for i, row in ipairs(tr.party) do p[i] = { species = row.species, cartRow = i } end
    local n = Nicknames.apply({ class = trainers.classes.RIVAL1, trainer = tr }, p,
      { root = rootOf, extras = true })
    if n > 0 then
      named[#named + 1] = tr.id
      eq(n, #tr.party, tostring(tr.id) .. ": every Pokemon named")
    end
  end
  table.sort(named)
  eq(table.concat(named, " "), "", "no RIVAL1 row is named")
  for _, tr in pairs(trainers.classes.RIVAL2.trainers) do
    local p = {}
    for i, row in ipairs(tr.party) do p[i] = { species = row.species, cartRow = i } end
    eq(Nicknames.apply({ class = trainers.classes.RIVAL2, trainer = tr }, p, { root = rootOf, extras = true }),
      #tr.party, tostring(tr.id) .. ": every Pokemon named")
  end
else
  print("  (no POKEPORT_POLISHED_CACHE: the ROM's rows not checked)")
end

print(("polished_cart_nicknames_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
