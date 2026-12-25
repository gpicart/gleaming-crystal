-- Some trainers carry a shiny Pokemon (cart/runtime/battle/Shinies.lua,
-- docs/dev/trainer-shinies-plan.md).  Without LOVE, on synthetic teams;
-- with POKEPORT_POLISHED_CACHE pointing at a cache, also on the ROM's rows:
-- the draw's count, the bosses' species, the rivals' lines.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Shinies = require("cart.runtime.battle.Shinies")
local Scaling = require("cart.runtime.battle.Scaling")
local Company = require("cart.runtime.battle.challenge.Company")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A small species table: three lines.
local pokemon = {
  CHIKORITA = { evolutions = { { into = "BAYLEEF" } } }, BAYLEEF = { evolutions = { { into = "MEGANIUM" } } },
  MEGANIUM = {},
  CYNDAQUIL = { evolutions = { { into = "QUILAVA" } } }, QUILAVA = { evolutions = { { into = "TYPHLOSION" } } },
  TYPHLOSION = {},
  TOTODILE = { evolutions = { { into = "CROCONAW" } } }, CROCONAW = { evolutions = { { into = "FERALIGATR" } } },
  FERALIGATR = {},
  GASTLY = { evolutions = { { into = "HAUNTER" } } }, HAUNTER = { evolutions = { { into = "GENGAR" } } }, GENGAR = {},
  SQUIRTLE = { evolutions = { { into = "WARTORTLE" } } }, WARTORTLE = { evolutions = { { into = "BLASTOISE" } } },
  BLASTOISE = {},
  CHARMANDER = { evolutions = { { into = "CHARMELEON" } } }, CHARMELEON = { evolutions = { { into = "CHARIZARD" } } },
  CHARIZARD = {},
  SCYTHER = { evolutions = { { into = "SCIZOR" }, { into = "KLEAVOR" } } }, SCIZOR = {}, KLEAVOR = {},
  RATTATA = {}, PIDGEY = {}, ZUBAT = {},
}
local root = Shinies.roots(pokemon)
eq(root("MEGANIUM"), "CHIKORITA", "a line's root")
eq(root("KLEAVOR"), "SCYTHER", "a branch's root")
eq(root("RATTATA"), "RATTATA", "a species with no line is its own root")

local function rows(...)
  local out = {}
  for i, s in ipairs({ ... }) do out[i] = { species = s, level = 10 + i } end
  return out
end
local function built(r)
  local out = {}
  for i, row in ipairs(r) do
    out[i] = { species = row.species, level = row.level, shiny = false, dvs = { shiny = false }, cartRow = i }
  end
  return out
end
local function shinyCount(party)
  local n = 0
  for _, mon in ipairs(party) do if mon.shiny then n = n + 1 end end
  return n
end
local function apply(class, trainer, party, extras)
  return Shinies.apply({ class = class, trainer = trainer }, party,
    { root = root, isBoss = Scaling.isBoss, extras = extras ~= false })
end

-- ------------------------------------------------------------ the hash
eq(Shinies.hash("YOUNGSTER:Joey"), Shinies.hash("YOUNGSTER:Joey"), "the hash is a function of the string")
check(Shinies.hash("YOUNGSTER:Joey") ~= Shinies.hash("YOUNGSTER:Jo3y"), "and changes with it")
do
  local hits, n = 0, 4000
  for i = 1, n do if Shinies.picked("CLASS" .. (i % 37), "Name" .. i) then hits = hits + 1 end end
  check(hits > n / Shinies.RATE * 0.6 and hits < n / Shinies.RATE * 1.4,
    ("the draw is about 1 in %d (%d of %d)"):format(Shinies.RATE, hits, n))
end

-- ------------------------------------------------------- the rivals
do
  local rival1 = { id = "RIVAL1", index = 29 }
  for _, starter in ipairs({ "BAYLEEF", "QUILAVA", "CROCONAW" }) do
    local tr = { id = "RIVAL1_X", name = "{RIVAL}", party = rows("GASTLY", "ZUBAT", starter) }
    eq(Shinies.slot(rival1, tr, root), 3, "Silver: the starter's line, " .. starter)
    local p = built(tr.party)
    local mon = apply(rival1, tr, p)
    check(mon == p[3] and mon.shiny and mon.dvs.shiny, "his " .. starter .. " is shiny, the bit in the DVs too")
    eq(shinyCount(p), 1, "and only it")
  end
  local lyra = { id = "LYRA2", index = 32 }
  local tr = { id = "LYRA22", name = "Lyra", party = rows("PIDGEY", "TYPHLOSION") }
  eq(Shinies.slot(lyra, tr, root), 2, "Lyra: her starter's line")
  local first = { id = "LYRA1_1", name = "Lyra", party = rows("CHIKORITA") }
  eq(Shinies.slot({ id = "LYRA1", index = 31 }, first, root), 1, "from her first battle")
  local zero = { id = "RIVAL01", name = "boy", party = rows("RATTATA", "TOTODILE") }
  eq(Shinies.slot({ id = "RIVAL0", index = 28 }, zero, root), 2, "Silver's Cherrygrove battle")
  local cap = { id = "CAP", index = 0xE8, boss = true }
  eq(Shinies.slot(cap, { party = rows("PIDGEY", "SQUIRTLE") }, root), 2, "Cap: the Squirtle line")
  eq(Shinies.slot(cap, { party = rows("BLASTOISE", "PIDGEY") }, root), 1, "wherever it stands")
  local laser = { id = "LASER", index = 0xE9, boss = true }
  eq(Shinies.slot(laser, { party = rows("CHARIZARD", "GENGAR") }, root), 1, "Laser: the Charmander line, not his ace")
end

-- ------------------------------------------------------- the bosses
do
  local morty = { id = "MORTY", index = 8 }
  eq(Shinies.slot(morty, { party = rows("GASTLY", "HAUNTER", "PIDGEY", "GENGAR") }, root), 4,
    "the line's last Pokemon of the team")
  eq(Shinies.slot(morty, { party = rows("HAUNTER", "PIDGEY") }, root), 1, "a battle with the line's earlier stage")
  eq(Shinies.slot(morty, { party = rows("PIDGEY") }, root), nil, "a battle without the line: none")
  local falkner = { id = "FALKNER", index = 5 }
  eq(Shinies.slot(falkner, { name = "Falkner", party = rows("PIDGEY") }, root), nil,
    "a boss not in the table: never drawn")
  local bugsy = { id = "BUGSY", index = 6 }
  local tr = { id = "BUGSY1", name = "Bugsy", party = rows("PIDGEY", "ZUBAT", "SCYTHER") }
  local p = built(tr.party)
  -- Hard: two added before the ace (Bosses.extend), one a copy of a
  -- shiny's DVs.
  table.insert(p, 3, { species = "RATTATA", cartBossExtra = true, shiny = true, dvs = { shiny = true } })
  table.insert(p, 1, { species = "ZUBAT", cartCompany = "ZUBAT", shiny = false, dvs = { shiny = false } })
  local mon = apply(bugsy, tr, p)
  eq(mon and mon.species, "SCYTHER", "the added slots are not rows: Scyther still")
  eq(shinyCount(p), 1, "the added copy is not shiny")
end

-- ------------------------------------------------------- ordinary trainers
do
  -- A picked name and one not picked.
  local class = { id = "YOUNGSTER", index = 60, trainers = {} }
  local yes, no
  for i = 1, 2000 do
    local name = "Kid" .. i
    if Shinies.picked("YOUNGSTER", name) then yes = yes or name else no = no or name end
    if yes and no then break end
  end
  local tr = { id = "KID1", name = yes, party = rows("RATTATA", "PIDGEY", "ZUBAT") }
  class.trainers = { tr, { id = "KID2", name = yes, party = rows("PIDGEY") },
    { id = "KID3", name = no, party = rows("PIDGEY") } }
  eq(Shinies.slot(class, tr, root), 3, "a picked trainer: the last Pokemon")
  eq(Shinies.slot(class, class.trainers[2], root), 1, "its rematch agrees (the name, not the member)")
  eq(Shinies.slot(class, class.trainers[3], root), nil, "a trainer not picked: none")
  -- A generic name (31 Grunts): each one by its id.
  local grunts = { id = "GRUNTM", index = 70, trainers = {} }
  for i = 1, 10 do grunts.trainers[i] = { id = "GRUNTM" .. i, name = "Grunt", party = rows("RATTATA") } end
  local picked = 0
  for i = 1, 10 do if Shinies.slot(grunts, grunts.trainers[i], root) then picked = picked + 1 end end
  eq(Shinies.key(grunts, grunts.trainers[4]), "#GRUNTM4", "a generic name is drawn by id")
  check(picked < 10, "so the Grunts are not all picked together (" .. picked .. ")")
  -- Left out.
  for id in pairs(Company.EXEMPT) do
    check(not Shinies.ordinary({ id = id, index = 50 }, Scaling.isBoss), id .. " is never drawn")
  end
  check(not Shinies.ordinary({ id = "WANDERER", index = 0xF0 }, Scaling.isBoss), "a cart class is never drawn")
  check(not Shinies.ordinary({ id = "ORANGE_RUDY", index = 0xEA, boss = true }, Scaling.isBoss),
    "an Orange Islands leader is not drawn")
  check(not Shinies.ordinary({ id = "WHITNEY", index = 7 }, Scaling.isBoss), "a boss class is not drawn")
  local tower = { id = "KID1", name = yes, party = { { species = "RATTATA", stats = {} } } }
  eq(Shinies.slot(class, tower, root), nil, "a prebuilt facility team: none")
  eq(Shinies.slot({ id = "CAP", boss = true }, { party = { { species = "SQUIRTLE", stats = {} } } }, root), nil,
    "not even a boss's")
  -- EXTRAS Off: none added.
  local p = built(tr.party)
  eq(apply(class, tr, p, false), nil, "EXTRAS Off: no shiny added")
  eq(shinyCount(p), 0, "none at all")
  -- A ROM row already shiny: the team's one, kept.
  local q = built(tr.party)
  q[1].shiny, q[1].dvs.shiny = true, true
  eq(apply(class, tr, q), q[1], "a ROM shiny is the team's one")
  eq(shinyCount(q), 1, "no second")
  local r = built(tr.party)
  r[1].shiny, r[1].dvs.shiny = true, true
  eq(apply(class, tr, r, false), r[1], "and it stays with EXTRAS Off")
  -- The slot follows the row (RANDOMIZER, LEVEL SCALING): a mapped species.
  local m = built(tr.party)
  m[3].species = "CHARIZARD"
  eq(apply(class, tr, m), m[3], "the randomized Pokemon of the slot is the shiny")
  -- A row the engine dropped: the mons keep their rows.
  local d = built(tr.party)
  table.remove(d, 2)
  eq(apply(class, tr, d), d[2], "a dropped row does not move the shiny")
  eq(d[2].species, "ZUBAT", "still the last row's")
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
  -- Every named species is in its class's rows.
  for classId, lines in pairs(Shinies.BOSSES) do
    local class = trainers.classes[classId]
    check(class ~= nil, classId .. " is a class")
    local has = {}
    for _, tr in pairs(class and class.trainers or {}) do
      for _, row in ipairs(tr.party or {}) do has[row.species] = true end
    end
    for _, s in ipairs(lines) do
      check(species[s] ~= nil, classId .. ": " .. s .. " is a species")
      if #lines == 1 then check(has[s], classId .. ": " .. s .. " is in its rows") end
    end
  end
  -- The rivals: the line is shiny in every battle that has it.
  for _, classId in ipairs({ "CAP", "LASER", "RIVAL1", "RIVAL2", "LYRA1", "LYRA2" }) do
    local class = trainers.classes[classId]
    local missing = 0
    for _, tr in pairs(class.trainers or {}) do
      if not Shinies.slot(class, tr, rootOf, { isBoss = Scaling.isBoss }) then missing = missing + 1 end
    end
    eq(missing, 0, classId .. ": every battle has its shiny")
  end
  -- The draw: ordinary trainers with a shiny (the ROM's own counted),
  -- never two in a team, never a ROM shiny plus a drawn one.
  local withOne, two = {}, 0
  for classId, class in pairs(trainers.classes) do
    if Shinies.ordinary(class, Scaling.isBoss) then
      for _, tr in pairs(class.trainers or {}) do
        local rom = 0
        for _, row in ipairs(tr.party or {}) do
          if row.personality and (row.personality.raw or 0) >= 128 then rom = rom + 1 end
        end
        if rom > 1 then two = two + 1 end
        local p = built(tr.party or {})
        for i, row in ipairs(tr.party or {}) do
          if row.personality and (row.personality.raw or 0) >= 128 then p[i].shiny = true end
        end
        Shinies.apply({ class = class, trainer = tr }, p, { root = rootOf, isBoss = Scaling.isBoss, extras = true })
        local n = shinyCount(p)
        if n > 1 then two = two + 1 end
        if n == 1 then withOne[classId .. ":" .. Shinies.key(class, tr)] = true end
      end
    end
  end
  local count = 0
  for _ in pairs(withOne) do count = count + 1 end
  check(count >= 15 and count <= 30, "ordinary trainers with a shiny: about 20 (" .. count .. ")")
  eq(two, 0, "never two in a team")
else
  print("  (no POKEPORT_POLISHED_CACHE: the ROM's rows not checked)")
end

print(("polished_cart_shinies_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
