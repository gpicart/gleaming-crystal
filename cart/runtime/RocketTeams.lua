-- Team Rocket's teams, rewritten by hand (docs/dev/rocket-teams-plan.md).
--
-- gpicart asked for a re-haul of the Rockets' Pokemon: four lines (Rattata,
-- Zubat, Koffing, Grimer) were half of every Rocket team.  Each row below
-- keeps its ROM row's size and levels; only species, forms and (where the
-- row had them) moves and items change.  The squads have a theme by place
-- (the Slowpoke Well's street thugs, Route 47's poachers, the Mahogany
-- laboratory, the Radio Tower's elite, the Underground's thieves) and the
-- executives a signature (Proton's Overqwil, Petrel's Ditto, Archer's
-- Larvitar line, Giovanni's Tyranitar).
--
-- RocketTeams.prepare writes the rows into the cache's trainer table before
-- Trainers.apply reads it (as Rivals.prepare does), and keeps the ROM's
-- rows aside.  With EXTRAS Off the ROM's rows play: RocketTeams.install
-- wraps the engine's Trainers.lookup, which every trainer battle goes
-- through, and puts the matching rows in both tables (the cache's, which
-- Identity, the challenge and the shinies read, and the engine's) before
-- the lookup reads them.  The heist's pool (Heist.rocketSpecies) reads the
-- cache after prepare, so it takes the new lines.
--
-- Rows not here are the ROM's: GRUNTM3 and GRUNTM7 (unchanged by the
-- plan), Ariana, Giovanni's armored Mewtwo, the scientists Ross, Mitch and
-- Trenton, the unused GRUNTM30, Jessie & James.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.RocketTeams"):gsub("RocketTeams$", "")

local RocketTeams = {}

-- The classes whose rows can be named here.
RocketTeams.CLASSES = { "GRUNTM", "GRUNTF", "ROCKET_SCIENTIST", "PROTON", "PETREL", "ARCHER", "GIOVANNI" }

-- A slot's suffix: the regional form, and the form's number (the low bits
-- of Polished's extspecies/form byte, as the cache's rows carry it).
RocketTeams.FORMS = {
  A = { "ALOLAN_FORM", 2 }, G = { "GALARIAN_FORM", 3 }, H = { "HISUIAN_FORM", 4 }, P = { "PALDEAN_FORM", 5 },
}

-- Row id -> the party in order.  A string is a species ("MEOWTH-A" its
-- Alolan form); a table names moves and an item too.  A slot whose species
-- and form are the ROM's keeps the ROM's moves and item; a new species in a
-- row with moves needs its own (the unit test checks it).
RocketTeams.TEAMS = {
  -- Slowpoke Well: street thugs.
  GRUNTM2 = { "RATTATA", "ZUBAT", "GRIMER" },
  GRUNTM29 = { "RATTATA-A", "MEOWTH-A" },
  GRUNTF1 = { "EKANS", "MURKROW" },
  PROTON2 = { "ZUBAT", "QWILFISH-H", "KOFFING" },

  -- Route 47, the Cliff Edge Gate, Cliff Cave, Route 48: poachers.
  GRUNTM12 = { "SNEASEL", "PERSIAN-A" },
  GRUNTM22 = { "GOLBAT", "HAUNTER", "GLIGAR" },
  GRUNTM23 = { "CUBONE", "HOUNDOUR", "TENTACOOL" },
  GRUNTM26 = { "ZUBAT", "DROWZEE", "MURKROW" },
  GRUNTF6 = { "WOOPER-P", "ARBOK", "MISDREAVUS" },
  ARCHER2 = {
    "HAUNTER",
    { "SNEASEL", moves = { "FEINT_ATTACK", "ICICLE_CRASH", "QUICK_ATTACK", "AGILITY" }, item = "BLACKGLASSES" },
    { "PUPITAR", moves = { "ROCK_SLIDE", "BITE", "SCARY_FACE", "SANDSTORM" }, item = "EVIOLITE" },
    "HOUNDOOM",
  },

  -- The Rocket Hideout in Mahogany: the laboratory and its guards.
  GRUNTM16 = { "MEOWTH-A", "GASTLY", "RATICATE", "MACHOP" },
  JED = { "VOLTORB-H", "MAGNETON", "VOLTORB" },
  GRUNTM20 = { "GOLBAT", "GRIMER-A", "PERRSERKER" },
  GRUNTM21 = { "HYPNO", "KOFFING", "HAUNTER" },
  GRUNTM17 = { "HOUNDOOM" },
  GRUNTM18 = { "MURKROW", "KOFFING", "RATICATE-A" },
  GRUNTM19 = { "ARIADOS", "VENOMOTH" },
  GRUNTF5 = {
    "ARBOK",
    { "QWILFISH-H", moves = { "DEFENSE_CURL", "ROLLOUT", "MINIMIZE", "POISON_STING" } },
    { "MISDREAVUS", moves = { "CONFUSE_RAY", "MEAN_LOOK", "HEX", "PSYBEAM" } },
  },
  GRUNTM28 = { "GRANBULL" },
  PETREL2 = {
    { "DITTO", moves = { "TRANSFORM" }, item = "QUICK_POWDER" },
    "MUK-A", "RATICATE-A", "WEEZING",
  },

  -- The Radio Tower: the elite.
  GRUNTM4 = { "QWILFISH-H", "HOUNDOOM", "MUK-A" },
  GRUNTM5 = { "MEOWTH", "MEOWTH-A", "MEOWTH-G", "PERSIAN", "PERRSERKER" },
  GRUNTM6 = { "GLIGAR", "VENOMOTH" },
  GRUNTF2 = { "WEEZING-G" },
  GRUNTM8 = { "PUPITAR" },
  GRUNTM9 = { "MACHOKE", "WEEZING" },
  MARC = { "MAGNETON", "ELECTRODE-H", "PORYGON2" },
  GRUNTM10 = { "MURKROW", "GOLBAT", "MUK" },
  GRUNTF4 = { "SNEASEL-H", "GLOOM", "ARBOK", "MISMAGIUS" },
  PROTON1 = {
    { "CROBAT", moves = { "AERIAL_ACE", "CONFUSE_RAY", "SUPER_FANG", "POISON_JAB" }, item = "KINGS_ROCK" },
    { "OVERQWIL", moves = { "MINIMIZE", "CRUNCH", "POISON_JAB", "PAIN_SPLIT" }, item = "BRIGHTPOWDER" },
    "OCTILLERY", "WEEZING",
  },
  PETREL1 = {
    { "DITTO", moves = { "TRANSFORM" }, item = "QUICK_POWDER" },
    { "WEEZING-G", moves = { "WILL_O_WISP", "DAZZLINGLEAM", "SLUDGE_BOMB", "HAZE" }, item = "BLACK_SLUDGE" },
    "MUK-A", "WEEZING",
    { "PERSIAN", moves = { "SLASH", "FEINT_ATTACK", "POWER_GEM", "SCREECH" }, item = "SCOPE_LENS" },
  },
  ARCHER1 = {
    { "WEAVILE", moves = { "NIGHT_SLASH", "ICICLE_CRASH", "ICE_SHARD", "HONE_CLAWS" }, item = "NEVERMELTICE" },
    { "HONCHKROW", moves = { "SUCKER_PUNCH", "WING_ATTACK", "PURSUIT", "SWAGGER" }, item = "BLACKGLASSES" },
    "GENGAR",
    { "HOUNDOOM", moves = { "SMOKESCREEN", "SUPER_FANG", "FEINT_ATTACK", "FLAMETHROWER" }, item = "BRIGHTPOWDER" },
    { "TYRANITAR", moves = { "ROCK_SLIDE", "DARK_PULSE", "EARTHQUAKE", "SCARY_FACE" }, item = "KINGS_ROCK" },
  },

  -- The Underground and its warehouse: thieves.
  GRUNTM11 = { "MUK", "HAUNTER", "PERSIAN-A" },
  GRUNTM13 = { "SNEASLER" },
  GRUNTM25 = { "TENTACRUEL", "CLODSIRE" },
  GRUNTF3 = { "UMBREON", "CORSOLA-G" },
  GRUNTM14 = { "RATICATE-A", "MURKROW" },
  GRUNTM15 = { "MAROWAK-A", "WEEZING" },
  GRUNTM24 = { "HAUNTER", "HOUNDOOM" },

  -- Kanto.
  GRUNTM31 = { "CROBAT", "WEAVILE", "MUK-A" },
  GIOVANNI2 = {
    "NIDOKING",
    { "TYRANITAR", moves = { "STONE_EDGE", "CRUNCH", "EARTHQUAKE", "FIRE_PUNCH" }, item = "CHOICE_BAND" },
    "HONCHKROW", "KANGASKHAN", "RHYDON", "NIDOQUEEN",
  },
}

-- The rows named "unchanged" or "left as they are" by the plan (the unit
-- test checks they are the ROM's).
RocketTeams.KEPT = {
  "GRUNTM3", "GRUNTM7", "GRUNTM30", "ARIANA1", "ARIANA2", "GIOVANNI1", "ROSS", "MITCH", "RICH",
}

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end
RocketTeams.deepcopy = deepcopy

-- A slot of the table as { species, form, formId, moves, item }.
function RocketTeams.slot(entry)
  local name = type(entry) == "table" and entry[1] or entry
  local species, suffix = tostring(name):match("^(.-)%-(%u)$")
  local form = suffix and RocketTeams.FORMS[suffix]
  if not form then species = tostring(name) end
  return {
    species = species, form = form and form[1] or nil, formId = form and form[2] or nil,
    moves = type(entry) == "table" and entry.moves or nil,
    item = type(entry) == "table" and entry.item or nil,
  }
end

-- The ROM row `id` in `classes` (the cache's): class id, member, row.
function RocketTeams.find(classes, id)
  for _, c in ipairs(RocketTeams.CLASSES) do
    local class = classes and classes[c]
    for member, tr in pairs(type(class) == "table" and class.trainers or {}) do
      if type(tr) == "table" and tr.id == id then return c, member, tr end
    end
  end
end

-- The new party for ROM party `rom` (a copy of each ROM slot: its level,
-- gender, personality and anything else the ROM gave it), or nil and why.
function RocketTeams.build(rom, team)
  if #rom ~= #team then return nil, ("%d Pokemon, the ROM's row has %d"):format(#team, #rom) end
  local party = {}
  for i, entry in ipairs(team) do
    local want, row = RocketTeams.slot(entry), deepcopy(rom[i])
    local same = want.species == row.species and want.form == row.form
    if not same then
      row.species, row.form = want.species, want.form
      row.formId = want.form and want.formId or 0
      row.moves, row.item = nil, nil
    end
    if want.moves then row.moves = deepcopy(want.moves) end
    if want.item then row.item = want.item end
    party[i] = row
  end
  return party
end

RocketTeams.state = { rows = {}, mode = nil, live = {}, data = nil }

-- The ROM's party of each rewritten row (a second prepare on the same
-- table finds it here; kept outside the row so that Heist.rocketSpecies,
-- which walks the rows, sees only the new species).
local romOf = setmetatable({}, { __mode = "k" })

-- Into the cache's trainer table, before Trainers.apply reads it.  Returns
-- how many rows went in (a missing or mis-sized row is left as the ROM's
-- and reported in state.errors).
function RocketTeams.prepare(trainers)
  local state = RocketTeams.state
  state.rows, state.errors, state.mode, state.live, state.data = {}, {}, true, {}, nil
  local classes = type(trainers) == "table" and trainers.classes
  if type(classes) ~= "table" then return 0 end
  local n = 0
  local ids = {}
  for id in pairs(RocketTeams.TEAMS) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local classId, member, tr = RocketTeams.find(classes, id)
    if not tr then
      state.errors[#state.errors + 1] = id .. ": no such row"
    else
      local rom = romOf[tr] or tr.party or {}
      local party, err = RocketTeams.build(rom, RocketTeams.TEAMS[id])
      if not party then
        state.errors[#state.errors + 1] = id .. ": " .. err
      else
        state.rows[#state.rows + 1] = { id = id, class = classId, member = member, tr = tr,
          rom = rom, new = party }
        romOf[tr] = rom
        tr.party = party
        n = n + 1
      end
    end
  end
  return n
end

-- EXTRAS on: the new rows; off: the ROM's.  `trainerData` is the engine's
-- data.trainers (the registry's copy); `engineRows(row, party)` turns a
-- cache party into the engine's { party, trainerType } (Trainers.record).
function RocketTeams.select(trainerData, on, engineRows)
  local state = RocketTeams.state
  on = on and true or false
  if state.mode == on and state.data == trainerData then return false end
  local classes = type(trainerData) == "table" and trainerData.classes
  for _, r in ipairs(state.rows) do
    r.tr.party = on and r.new or r.rom
    local class = type(classes) == "table" and classes[r.class]
    local live = class and class.trainers and class.trainers[r.member]
    if live then
      local versions = state.live[r.id]
      if not versions or versions.row ~= live then
        -- The engine's row as it was built (from the new party), and the
        -- ROM party in the same shape.
        local rom = engineRows and engineRows(r, r.rom)
        versions = { row = live, new = { party = live.party, trainerType = live.trainerType },
          rom = rom or { party = live.party, trainerType = live.trainerType } }
        state.live[r.id] = versions
      end
      local v = on and versions.new or versions.rom
      live.party, live.trainerType = v.party, v.trainerType
    end
  end
  state.mode, state.data = on, trainerData
  return true
end

-- The lookup's wrapper: the rows the option asks for, before the engine
-- reads them.  `Items` gives the engine's item ids.
function RocketTeams.install(mod, Options, Items, Log)
  local Patch = require(ROOT .. "Patch")
  local Trainers = require(ROOT .. "Trainers")
  local EngineTrainers = require("src.world.gen2.Trainers")
  local function known(kind, id)
    local reg = kind == "pokemon" and mod.content.pokemon or mod.content.moves
    local ok, def = pcall(reg.get, reg, id)
    return ok and def ~= nil
  end
  local env = { known = known, baseLevels = {}, itemId = function(id) return Items.engineId(id) end,
    asset = function(path) return path end }
  local function engineRows(r, party)
    local record = Trainers.record(r.class, { trainers = { [r.member] = { id = r.id, name = r.tr.name,
      party = party } } }, env)
    local row = record.trainers[r.member]
    return row and { party = row.party, trainerType = row.trainerType } or nil
  end
  local lookup = Patch.original(EngineTrainers, "lookup")
  Patch.wrap(EngineTrainers, "lookup", function(trainerData, class, member, ...)
    local game = mod.game
    RocketTeams.select(trainerData, Options.extrasOn(game and game.save), engineRows)
    return lookup(trainerData, class, member, ...)
  end)
  if Log then
    Log.say("rocket teams: %d rows rewritten%s", #RocketTeams.state.rows,
      #(RocketTeams.state.errors or {}) > 0 and (", refused: " .. table.concat(RocketTeams.state.errors, "; ")) or "")
  end
end

return RocketTeams
