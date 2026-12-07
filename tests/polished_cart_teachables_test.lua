-- Who learns what by TM, tutor and egg (docs/dev/tm-tutor-egg-plan.md,
-- PR 1; cart/runtime/Teachables.lua): the table's build and its stops,
-- the lists under each MOVESETS mode, the sync onto species records (a
-- move another module added is kept), the new TMs and tutor moves, and
-- with a Polished cache the real data: every move and species exists, no
-- species is listed twice, and the `ours` rows are listed.
--   luajit tests/polished_cart_teachables_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local T = require("cart.runtime.Teachables")
local NewMoves = require("cart.runtime.NewMoves")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function text(list) return table.concat(list or {}, " ") end

-- 1. The build and its stops.
local built = T.build({
  A = { TM = { SURF = { add = { "X" }, drop = { "Y" } } }, EGG = { CURSE = { add = { "X", "Z" }, ours = { "Z" } } } },
  B = { TUTOR = { SURF = { add = { "Y" } } } },
}, { "A", "B" })
check(built.TM.SURF.add.X and built.TM.SURF.drop.Y, "a row's adds and drops")
check(built.TUTOR.SURF.add.Y, "a move may be in two kinds")
check(built.EGG.CURSE.ours.Z and not built.EGG.CURSE.ours.X, "ours marks one species")
eq(built.EGG.CURSE.source, "A", "the row's source")
local ok, err = pcall(T.build,
  { A = { TM = { SURF = { add = { "X" } } } }, B = { TM = { SURF = { add = { "Y" } } } } }, { "A", "B" })
check(not ok and tostring(err):find("TM SURF is written twice"), "a move written twice in one kind stops the build")
ok, err = pcall(T.build, { A = { TM = { SURF = { add = { "X" }, drop = { "X" } } } } }, { "A" })
check(not ok and tostring(err):find("both adds and drops X"), "added and dropped stops the build")
ok, err = pcall(T.build, { A = { TM = { SURF = { add = { "X" }, ours = { "Y" } } } } }, { "A" })
check(not ok and tostring(err):find("marks Y ours but does not add it"), "ours not added stops the build")

-- 2. The new TMs and tutor moves.
local machines = T.machines()
check(#machines >= 1, "at least one new TM")
eq(machines[1].number .. " " .. machines[1].move .. " " .. machines[1].id .. " " .. machines[1].label,
  "76 LIQUIDATION TM_LIQUIDATION TM76", "TM76 Liquidation first")
local numbers = {}
for i, m in ipairs(machines) do
  check(m.number == T.FIRST_TM + i - 1, m.label .. ": numbered on from TM76, no gap")
  check(not numbers[m.number], m.label .. ": one TM per number")
  numbers[m.number] = true
end
local tutors = T.tutors()
eq(tutors[1] and tutors[1].move, "SIGNAL_BEAM", "Signal Beam is a new tutor move")
eq(tutors[1] and tutors[1].leader, "BUGSY", "by Bugsy's badge")
check(T.isNew("TM", "LIQUIDATION") and T.isNew("TUTOR", "SIGNAL_BEAM"), "both are new")
check(not T.isNew("TM", "SURF") and not T.isNew("TUTOR", "LIQUIDATION"),
  "a ROM move is not, nor a move of the other kind")
local moves = { TM = {}, TUTOR = {} }
for _, m in ipairs(machines) do moves.TM[m.move] = true end
for _, t in ipairs(tutors) do moves.TUTOR[t.move] = true end
for kind, set in pairs(moves) do
  for move in pairs(set) do
    check(T.lists()[kind][move] ~= nil, kind .. " " .. move .. ": someone learns the new move")
  end
end

-- 3. The lists: the new moves under both modes, the others under GLEAMING.
local rom = { "TOXIC", "SURF" }
eq(text(T.listFor("TM", "AZUMARILL", rom, "polished")), "TOXIC SURF LIQUIDATION MUD_SHOT PLAY_ROUGH",
  "POLISHED: the ROM's list and the new TMs")
eq(text(T.listFor("TM", "AZUMARILL", rom, "gleaming")), "TOXIC SURF LIQUIDATION MUD_SHOT PLAY_ROUGH",
  "GLEAMING: the same today")
eq(text(T.listFor("TM", "PIDGEY", rom, "gleaming")), "TOXIC SURF", "a species the data does not name: the ROM's")
eq(text(T.listFor("TM", "AZUMARILL", { "LIQUIDATION", "SURF" }, "gleaming")), "LIQUIDATION SURF MUD_SHOT PLAY_ROUGH",
  "a move already on the list is not listed twice")
eq(text(T.listFor("TM", "AZUMARILL", rom, "gleaming", function(m) return m ~= "LIQUIDATION" end)),
  "TOXIC SURF MUD_SHOT PLAY_ROUGH", "a move the game lacks is left out")
eq(text(T.listFor("TUTOR", "PIKACHU", { "HEADBUTT" }, "polished")), "HEADBUTT SIGNAL_BEAM", "the tutor's new move")

-- 4. The sync onto species records.
local data = {
  moves = { TOXIC = {}, SURF = {}, FLY = {}, LIQUIDATION = {}, SIGNAL_BEAM = {}, HEADBUTT = {} },
  pokemon = {
    AZUMARILL = { tmhm = { "TOXIC", "SURF" }, tutorMoves = {}, eggMoves = { "BELLY_DRUM" } },
    PIKACHU = { tmhm = { "TOXIC" }, tutorMoves = { "HEADBUTT" }, eggMoves = {} },
  },
}
local azu, pika = data.pokemon.AZUMARILL, data.pokemon.PIKACHU
T.sync(data, "polished")
eq(text(azu.tmhm), "TOXIC SURF LIQUIDATION", "synced: Azumarill's TM76")
eq(text(pika.tutorMoves), "HEADBUTT SIGNAL_BEAM", "synced: Pikachu's Signal Beam")
eq(text(azu.eggMoves), "BELLY_DRUM", "egg moves untouched")
-- PikachuForms adds Surf and Fly to Pikachu's machines after the first sync.
pika.tmhm[#pika.tmhm + 1] = "SURF"
pika.tmhm[#pika.tmhm + 1] = "FLY"
T.sync(data, "gleaming")
eq(text(pika.tmhm), "TOXIC SURF FLY", "another module's moves are kept on a later sync")
T.sync(data, "polished")
eq(text(azu.tmhm), "TOXIC SURF LIQUIDATION", "a second sync adds nothing twice")
eq(text(pika.tmhm), "TOXIC SURF FLY", "and keeps them again")
eq(T.state.mode, "polished", "the mode synced")

-- 5. The egg lists (PR 5): one row per line, every stage named, under
-- GLEAMING only; the plan's level-up-only moves are never egg moves.
local Eggs = require("cart.runtime.teachables.Eggs")
local inRow = {}
for i, row in ipairs(Eggs.LINES) do
  for s in row[1]:gmatch("%S+") do
    check(not inRow[s], "egg rows: " .. s .. " is in one row only")
    inRow[s] = i
  end
  check((row.add or "") ~= "" or (row.ours or "") ~= "" or (row.drop or "") ~= "",
    "egg rows: row " .. i .. " changes something")
end
for _, move in ipairs({ "WAVE_CRASH", "LEAF_BLADE", "POISON_FANG", "SHADOW_SNEAK", "MIRROR_SHOT", "SPIRIT_BREAK",
  "STRUGGLE_BUG", "PIXIE_SLAP" }) do
  check(T.lists().EGG[move] == nil, move .. " stays level-up only")
end
eq(text(T.listFor("EGG", "AZUMARILL", { "BELLY_DRUM" }, "polished")), "BELLY_DRUM",
  "POLISHED: the ROM's egg list")
local azuEggs = text(T.listFor("EGG", "AZUMARILL", { "BELLY_DRUM" }, "gleaming"))
check(azuEggs:find("PLAY_ROUGH") and azuEggs:find("^BELLY_DRUM"),
  "GLEAMING: Azumarill keeps Belly Drum, gains Play Rough")
eq(azuEggs, text(T.listFor("EGG", "AZURILL", { "BELLY_DRUM" }, "gleaming")), "every stage of the line alike")
check(T.ours("EGG", "PLAY_ROUGH", "MARILL") and not T.ours("EGG", "AQUA_JET", "MARILL"),
  "Play Rough ours, Aqua Jet not")
-- The special attackers' lists drop the ROM's weak physical moves.
local cyndaquilRom = { "DOUBLE_KICK", "EXTRASENSORY", "FLARE_BLITZ", "FORESIGHT", "FURY_STRIKES", "REVERSAL",
  "CLOSE_COMBAT", "THRASH", "QUICK_ATTACK" }
eq(text(T.listFor("EGG", "TYPHLOSION", cyndaquilRom, "gleaming")), "EXTRASENSORY FLARE_BLITZ CALM_MIND",
  "GLEAMING: Typhlosion's egg list follows its special role")
eq(text(T.listFor("EGG", "TYPHLOSION", cyndaquilRom, "gleaming", nil, "HISUIAN_FORM")),
  "EXTRASENSORY FLARE_BLITZ CALM_MIND", "and Hisuian Typhlosion's")
eq(text(T.listFor("EGG", "CYNDAQUIL", cyndaquilRom, "polished")), text(cyndaquilRom), "POLISHED: the ROM's list")
eq(text(T.listFor("EGG", "MAGMORTAR", { "BARRIER", "BELLY_DRUM", "CROSS_CHOP", "FLARE_BLITZ", "FOCUS_ENERGY",
  "KARATE_CHOP", "MACH_PUNCH", "SCREECH" }, "gleaming")), "BARRIER FLARE_BLITZ SCREECH HAZE",
  "Magmortar keeps one strong physical move")
eq(text(T.listFor("EGG", "YANMEGA", { "FEINT_ATTACK", "LEECH_LIFE", "REVERSAL" }, "gleaming")), "BATON_PASS",
  "Yanmega's weak physical ROM list becomes Baton Pass, for its Speed Boost")

-- 5b. Regional forms: their own lists, split from the species' rows.
eq(T.formKey("NINETALES", "ALOLAN_FORM"), "NINETALES/ALOLAN_FORM", "a form's key")
local function hasMove(list, m) for _, x in ipairs(list) do if x == m then return true end end return false end
check(not hasMove(T.listFor("TM", "NINETALES", {}, "gleaming"), "TRIPLE_AXEL"), "plain Ninetales: no Triple Axel")
check(hasMove(T.listFor("TM", "NINETALES", {}, "gleaming", nil, "ALOLAN_FORM"), "TRIPLE_AXEL"),
  "Alolan Ninetales: Triple Axel")
check(hasMove(T.listFor("TM", "NINETALES", {}, "polished", nil, "ALOLAN_FORM"), "TRIPLE_AXEL"),
  "a new TM's split holds under POLISHED too")
check(not hasMove(T.listFor("TM", "TAUROS", {}, "polished"), "LIQUIDATION"), "plain Tauros: no Liquidation")
check(hasMove(T.listFor("TM", "TAUROS", {}, "polished", nil, "TAUROS_PALDEAN_WATER_FORM"), "LIQUIDATION"),
  "the Paldean water Tauros: Liquidation")
check(not hasMove(T.listFor("TM", "TAUROS", {}, "polished", nil, "TAUROS_PALDEAN_FIRE_FORM"), "LIQUIDATION"),
  "the fire one: none")
check(hasMove(T.listFor("TM", "AZUMARILL", {}, "gleaming", nil, "NO_SUCH_FORM"), "LIQUIDATION"),
  "a form with no row of its own takes its species'")
check(hasMove(T.listFor("TM", "ARTICUNO", { "TRIPLE_AXEL" }, "gleaming", nil, "GALARIAN_FORM"), "TRIPLE_AXEL"),
  "a form's drop never cuts its ROM list")
check(not hasMove(T.listFor("TM", "ARTICUNO", {}, "gleaming", nil, "GALARIAN_FORM"), "TRIPLE_AXEL"),
  "but keeps the species' row from it")
do
  local alola = { form = "ALOLAN_FORM", tmhm = { "BLIZZARD" }, tutorMoves = {}, eggMoves = {} }
  T.state.mode, T.state.known = "gleaming", nil
  T.trackForm(alola, "NINETALES", "ALOLAN_FORM")
  check(hasMove(alola.tmhm, "TRIPLE_AXEL") and hasMove(alola.tmhm, "BLIZZARD"), "a tracked form's record: written")
  T.sync({ pokemon = {} }, "polished")
  check(hasMove(alola.tmhm, "TRIPLE_AXEL"), "and again on a sync")
  check(T.state.forms[alola] ~= nil, "tracked")
end

-- 5c. The engine's teaching screens read a form's own lists (stubs).
do
  local alola = { form = "ALOLAN_FORM", tmhm = { "TRIPLE_AXEL" }, tutorMoves = { "ICY_WIND" } }
  local plain = { tmhm = { "FLAMETHROWER" }, tutorMoves = {} }
  local savedForms = package.loaded["cart.runtime.Forms"]
  package.loaded["cart.runtime.Forms"] = {
    of = function(mon) return mon.form end,
    def = function(_, _, form) return form == "ALOLAN_FORM" and alola or nil end,
    proxy = function(d, species, def)
      return setmetatable({ pokemon = setmetatable({ [species] = def }, { __index = d.pokemon }) },
        { __index = d })
    end,
  }
  local Patch = { original = function(owner, name) return owner[name] end,
    wrap = function(owner, name, fn) owner[name] = fn end }
  local game = { data = { pokemon = { NINETALES = plain } }, stack = {} }
  local seenTm, seenTutor
  local menu = { tmhm = { move = "TRIPLE_AXEL" } }
  menu.onChoose = function(_, mon)
    local list = game.data.pokemon[mon.species].tmhm
    seenTm = table.concat(list, " ")
  end
  game.stack.top = function() return menu end
  local PackMenu = { openTeachParty = function() end }
  local MoveTutor = { picked = function(self, mon) seenTutor = table.concat(self.view[mon.species].tmhm, " ") end }
  T.patch(Patch, PackMenu, MoveTutor, package.loaded["cart.runtime.Forms"])
  PackMenu.openTeachParty({ game = game }, {})
  menu.onChoose(1, { species = "NINETALES", form = "ALOLAN_FORM" })
  eq(seenTm, "TRIPLE_AXEL", "the bag's TM reads the form's list")
  check(game.data.pokemon.NINETALES == plain, "and the game's data is put back")
  menu.onChoose(1, { species = "NINETALES" })
  eq(seenTm, "FLAMETHROWER", "a plain mon reads its species'")
  local tutor = { view = { NINETALES = { tmhm = { "FLAMETHROWER" } } } }
  MoveTutor.picked(tutor, { species = "NINETALES", form = "ALOLAN_FORM" })
  eq(seenTutor, "TRIPLE_AXEL ICY_WIND", "a world tutor reads the form's TMs and tutor moves")
  eq(tutor.view.NINETALES.tmhm[1], "FLAMETHROWER", "and its view is put back")
  local ninetalesDef = T.defFor({ NINETALES = plain }, { species = "NINETALES", form = "ALOLAN_FORM" })
  check(ninetalesDef == alola, "defFor: the form's record")
  check(T.learns({ NINETALES = plain }, { species = "NINETALES", form = "ALOLAN_FORM" }, "ICY_WIND", "tutorMoves"),
    "learns: from the form's tutor list")
  check(T.defFor({ NINETALES = plain }, { species = "NINETALES" }) == plain, "defFor: a plain mon's species")
  package.loaded["cart.runtime.Forms"] = savedForms
end

-- 6. The real data, with a cache.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local function load(name)
  for _, dir in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(dir .. "/" .. name .. ".lua", "r")
    if f then f:close() return dofile(dir .. "/" .. name .. ".lua") end
  end
end
if root and load("pokemon") then
  local pokemon, cmoves = load("pokemon"), load("moves")
  NewMoves.extend(cmoves)
  local ours = 0
  for _, kind in ipairs(T.KINDS) do
    for move, row in pairs(T.lists()[kind]) do
      check(cmoves[move] ~= nil, kind .. " " .. move .. " is in the game")
      local seen = {}
      for _, list in ipairs({ row.addList, row.dropList }) do
        for _, s in ipairs(list) do
          check(type(pokemon[s]) == "table" and pokemon[s].tmhm ~= nil,
            kind .. " " .. move .. ": " .. s .. " is a species")
          check(not seen[s], kind .. " " .. move .. ": " .. s .. " listed once")
          seen[s] = true
        end
      end
      for s in pairs(row.ours) do ours = ours + 1 print(("  ours: %s %s %s"):format(kind, move, s)) end
      for _, s in ipairs(row.addList) do
        local rec = pokemon[s]
        local field = rec and rec[T.FIELD[kind]] or {}
        local already = false
        for _, m in ipairs(field) do if m == move then already = true end end
        check(not already or row.ours[s],
          kind .. " " .. move .. ": " .. s .. " is not already the ROM's (or kept, ours)")
      end
    end
  end
  print(("  %d ours rows"):format(ours))
  -- The forms' split names real species and forms with lists of their own.
  for _, kind in ipairs(T.KINDS) do
    for move, row in pairs(T.splitRows()[kind]) do
      for _, keys in ipairs({ row.add, row.drop }) do
        for key in pairs(keys) do
          local sp, form = key:match("^([^/]+)/?(.*)$")
          local rec = pokemon[sp]
          check(type(rec) == "table" and rec.tmhm ~= nil, kind .. " " .. move .. ": " .. key .. " is a species")
          if form ~= "" then
            local f = rec and rec.forms and rec.forms[form]
            check(type(f) == "table" and type(f.tmhm) == "table", kind .. " " .. move .. ": " .. key
              .. " is a form with lists")
          end
        end
      end
    end
  end
  for _, m in ipairs(T.machines()) do
    for _, def in ipairs((load("items") or {}).machines or {}) do
      check(def.move ~= m.move or not def.id:find("^TM_"), m.label .. ": not one of Polished's TMs already")
    end
  end
else
  print("No POKEPORT_POLISHED_CACHE: the real data was not checked")
end

print(("teachables: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
