-- DIFFICULTY, LEVEL SCALING, WILD SCALING and SCALE FROM.
--
-- None of this is Polished's: they are the cart's rows, from the
-- scaling plan and the DIFFICULTY decision of gpicart's earlier port, all
-- off by default.  Nothing is stored: every number is worked out when a
-- trainer's team is built or a wild mon is rolled, so a row switched
-- mid-game only changes the next battle.
--
-- The reference: the floor of the mean of the three highest levels in the
-- party (SCALE FROM Party+Box: the party and the boxes), eggs left out,
-- fainted mons counted; with fewer than three, the mean of those there are.
--
-- DIFFICULTY (bosses only: classes 5 to 32, RIVAL0 left out, rematches
-- included; Lyra's, Silver's and Cap's first battles keep their levels and
-- Lyra's has no EVs, Scaling.NO_RAISE and NO_TOUGHEN):
--   Normal  the ROM's rows.
--   Ultra   252 EVs in each of the six stats and every DV 15.
--   Hard    a share of Ultra by badges: a third at the first gym (no badge
--           yet), two thirds with one, all from two; never below the row.
--
-- LEVEL SCALING (after Polished's badge levels):
--   Bosses  a boss's team goes up by max(0, reference + 2 - its highest).
--   All     and a normal trainer's by max(0, reference - 5 - its highest).
--   Every mon the same amount, at most 100, never down.  A mon evolves on
--   the way: a level row when the raise crosses its level; anything else
--   (trade, stone, happiness, a place, a move...) when it crosses that
--   row's level in Scaling.otherLevel (a baby 15, a stone or happiness 30,
--   a trade 37, the rest 34, and never within ten levels of the stage
--   before) and the species has only one possible evolution (several rows
--   to the same species count as one).  Never with an Everstone, and never the
--   spiky-eared Pichu.  The Linking Cord rows are the cart's level 37 rows
--   (Evolutions.CORD_LEVEL).  A row without moves gets the new species'
--   level moves at the new level.
--
--   Trainer teams also take three rules of 2026-11-15 (gpicart's A, B and C
--   in the thread on evolutions with scaling):
--   * Catch-up: with a raise, a row evolves when the final level reaches
--     it, even if the ROM's level was already past it (Lyra's Mareep 15
--     raised to 48 is a Flaaffy-then-Ampharos chain, not a Mareep).
--   * A fixed target for a species with several (FIXED_TARGETS): Gloom
--     Vileplume, Poliwhirl Poliwrath, Scyther Scizor, Eevee one of its
--     eight chosen by a hash of the trainer (always the same for that
--     trainer); Tyrogue by its stats, as Polished's EVOLVE_STAT rows read.
--   * New moves: a row with its own moves that evolved or went up NEW_MOVES_RAISE
--     levels or more takes at most two new moves (Scaling.addMoves): on
--     Normal the final species' level moves learned on the way and the
--     evolution moves, newest first; on Hard and Ultra the picks of phase
--     18's Sets.moves.  A shorter raise that passes a level move does the
--     same (gpicart's playtest, 2026-11-16).  Two of the row's moves always stay, a status move
--     of the row is never replaced, and an attack only replaces a weaker
--     attack.  A fixed-damage attack (Seismic Toss, Night Shade) counts as
--     a status move here (Scaling.FIXED_DAMAGE).
--
-- WILD SCALING: a table (grass, cave, surf, Sweet Scent, a rod's list, a
-- Headbutt tree, a Rock Smash rock) goes up so its highest is at
-- reference - 10, every slot the same amount, at most 100, never down, no
-- evolution; a slot already above the table's highest stops at
-- reference - 10.  The Bug-Catching Contest's mons go up the same way, from
-- the top of its ranges, never evolved (gpicart's playtest, 2026-11-17).
-- Roamers and gifts are left alone.
--
-- WILD SCALING's scripted wild battles (gpicart's playtest, 2026-11-25:
-- the Rocket Hideout's traps did not scale): a script's `loadwildmon` on a
-- row of Scaling.SCRIPTED (species and the ROM's level) goes up to
-- reference - 10 the same way, never down, never evolved (the Hideout's
-- Voltorb keeps Explosion).  The legendaries are rows too (gpicart's
-- choice); Route 29's tutorial Pidgey is not one.
--
-- WILD SCALING's rare slots (ai-wild plan, PR 4): with a raise, a rare slot
-- evolves as a trainer's Pokemon does (Scaling.evolve with the catch-up
-- rule and the fixed targets; Eevee's target a hash of the map).  Rare:
-- grass and cave slots 4 to 7 (10, 5, 3 and 2 percent), the third water
-- slot (10 percent), the last entry of a rod's list, of a Headbutt tree's
-- lists, of a Rock Smash rock's list and of the honey tree's.  A slot's
-- form stays when the target has it.
--
-- WILD SCALING's common slots (gpicart's playtest, 2026-11-27: a Chinchou
-- at 57): every other slot evolves the same way, but each evolution level
-- counts Scaling.COMMON_EVOLVE_DELAY later (Chinchou, 27, from 37; a stone
-- row, 30, from 40), so the base forms still come at random in the middle
-- of the game.  The DexNav's base call gives them after that.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local MODULE_ROOT = MODULE and MODULE:match("^(.-)battle%.Scaling$") or "cart.runtime."
local Scaling = {}

Scaling.BOSS_MARGIN = 2
Scaling.TRAINER_MARGIN = -5
Scaling.WILD_MARGIN = -10
Scaling.EVOLVE_LEVEL = 34
Scaling.NEW_MOVES_RAISE = 6
Scaling.NEW_MOVES_MAX = 2
-- A species with several targets: the one a trainer's mon takes (a list:
-- the trainer's hash picks).  Slowpoke needs none: its level row (Slowbro,
-- 37) comes first.  Tyrogue goes by its stats (EVOLVE_STAT rows).
Scaling.FIXED_TARGETS = {
  GLOOM = "VILEPLUME",
  POLIWHIRL = "POLIWRATH",
  SCYTHER = "SCIZOR",
  EEVEE = { "JOLTEON", "VAPOREON", "FLAREON", "ESPEON", "UMBREON", "LEAFEON", "GLACEON", "SYLVEON" },
}
Scaling.CORD_LEVEL = 37
Scaling.MAX_LEVEL = 100
Scaling.MAX_EV = 252
Scaling.MAX_DV = 15
-- Boss classes: FALKNER (5) to LYRA2 (32); RIVAL0 (28) is not one.  A
-- class record with `boss = true` is one too (Rivals.lua), and Team
-- Rocket's executives and Giovanni and Polished's named characters
-- (Scaling.BOSS_CLASSES).
Scaling.BOSS_FIRST, Scaling.BOSS_LAST, Scaling.RIVAL0 = 5, 32, 28
-- Playtest (2026-11-16, gpicart): the two battles of the lab's day, before the
-- player can have a second Pokemon, keep their levels on every LEVEL
-- SCALING row: Lyra's first in Elm's lab (LYRA1_1 to LYRA1_3, one per
-- starter she takes; no DIFFICULTY either, Scaling.NO_TOUGHEN) and Silver's in
-- Cherrygrove (the whole RIVAL0 class, one row per starter, not a boss, so
-- LEVEL SCALING All raised it as an ordinary trainer).  gpicart's playtest
-- of 2026-12-08: only LYRA1_1 was listed, and RIVAL0 was raised on All.
-- Cap's first at Violet's gate too (gpicart's playtest, 2026-12-31): raised
-- to 10 his Mareep swapped Tackle for Swift and got Thundershock, and
-- Totodile's team lost every simulated battle.  A catch-up's raise is
-- HouseVisitors', apart from this.
Scaling.NO_RAISE = { LYRA1_1 = true, LYRA1_2 = true, LYRA1_3 = true, CAP_1 = true }
Scaling.NO_RAISE_CLASSES = { RIVAL0 = true }
-- Cap's and Laser's first battles (the can-lose ones): their EVs are what a
-- player has by then (Rivals: battle `evs`), so DIFFICULTY does not raise
-- them (gpicart's playtest, 2026-11-16).  Their DVs are the class's 15.
-- Lyra's first battle too: no EVs, as Polished's row and Silver's in
-- Cherrygrove (gpicart's playtest, 2026-12-08); her DVs are the class's.
Scaling.NO_TOUGHEN = { CAP_1 = true, LASER_1 = true, LYRA1_1 = true, LYRA1_2 = true, LYRA1_3 = true }
Scaling.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }

local floor = math.floor

function Scaling.noRaise(entry)
  if type(entry) ~= "table" then return false end
  local trainer, class = entry.trainer, entry.class
  if type(trainer) == "table" and Scaling.NO_RAISE[trainer.id] then return true end
  if type(class) == "table" then
    if Scaling.NO_RAISE_CLASSES[class.id] then return true end
    if tonumber(class.index) == Scaling.RIVAL0 then return true end
  elseif type(class) == "string" then
    return Scaling.NO_RAISE_CLASSES[class] == true
  elseif tonumber(class) == Scaling.RIVAL0 then
    return true
  end
  return false
end

function Scaling.noToughen(entry)
  local trainer = type(entry) == "table" and entry.trainer
  return type(trainer) == "table" and Scaling.NO_TOUGHEN[trainer.id] == true
end

-- Team Rocket's leaders count as bosses too (gpicart, 2026-11-25): class
-- id -> Polished's class index (checked against the cache by the tests).
Scaling.BOSS_CLASSES = { PROTON = 106, PETREL = 107, ARCHER = 108, ARIANA = 109, GIOVANNI = 110 }
-- Polished's named characters count as bosses too (gpicart's playtest,
-- 2026-11-27: Prof. Elm's battle was an ordinary trainer's): the four
-- player characters, the Kimono Girls, the professors, Eusine, Kiyo,
-- Jessie & James, Psychic Inver (gpicart's playtest, 2026-12-03: his team
-- did not scale) and the special trainers from Lorelei to Rei.  Not the
-- Tower Tycoon nor the Factory Head (their teams are prebuilt: rows with
-- stats).
-- Those that hold no item in Polished get the ordinary trainers' items on
-- Hard and Ultra when no boss table names theirs (Challenge.lua).
Scaling.SPECIAL_BOSSES = {
  CAL = 1, CARRIE = 2, JACKY = 3, EUNA = 4, KIMONO_GIRL = 63,
  PROF_OAK = 111, PROF_ELM = 112, PROF_IVY = 113, MYSTICALMAN = 114, KARATE_KING = 115, JESSIE_JAMES = 118,
  LORELEI = 119, AGATHA = 120, STEVEN = 121, CYNTHIA = 122, INVER = 123, CHERYL = 124, RILEY = 125, BUCK = 126,
  MARLEY = 127, MIRA = 128, ANABEL = 129, DARACH = 130, CAITLIN = 131, CANDELA = 132, BLANCHE = 133,
  SPARK_T = 134, FLANNERY = 135, MAYLENE = 136, MARLON = 137, VALERIE = 138, KUKUI = 139, PIERS = 140,
  LARRY = 141, VICTOR = 142, BILL_T = 143, YELLOW = 144, WALKER = 145, IMAKUNI = 146, LAWRENCE = 147, REI = 148,
}
for id, i in pairs(Scaling.SPECIAL_BOSSES) do Scaling.BOSS_CLASSES[id] = i end
local bossIndex = {}
for _, i in pairs(Scaling.BOSS_CLASSES) do bossIndex[i] = true end

function Scaling.isBoss(class)
  -- The cart's extra rivals sit past Polished's classes and say
  -- so themselves.
  if type(class) == "table" and class.boss then return true end
  if type(class) == "table" and Scaling.BOSS_CLASSES[class.id] then return true end
  if type(class) == "string" and Scaling.BOSS_CLASSES[class] then return true end
  local index = type(class) == "table" and tonumber(class.index) or tonumber(class)
  if not index then return false end
  if bossIndex[index] then return true end
  return index >= Scaling.BOSS_FIRST and index <= Scaling.BOSS_LAST and index ~= Scaling.RIVAL0
end

-- The reference from a list of mons.
function Scaling.referenceOf(mons)
  local levels = {}
  for _, mon in ipairs(mons) do
    if type(mon) == "table" and not mon.isEgg and tonumber(mon.level) then levels[#levels + 1] = mon.level end
  end
  if #levels == 0 then return 0 end
  table.sort(levels, function(a, b) return a > b end)
  local n = math.min(3, #levels)
  local sum = 0
  for i = 1, n do sum = sum + levels[i] end
  return floor(sum / n)
end

-- Every boxed mon of a save (the engine's boxes: save.boxes[i] lists, or
-- tables with `mons`).
local function boxed(save, out)
  for _, box in pairs(type(save.boxes) == "table" and save.boxes or {}) do
    local list = type(box) == "table" and (box.mons or box) or {}
    for _, mon in pairs(list) do
      if type(mon) == "table" and mon.species then out[#out + 1] = mon end
    end
  end
end

function Scaling.reference(save, scaleFrom)
  if type(save) ~= "table" then return 0 end
  local mons = {}
  for _, mon in ipairs(save.party or {}) do mons[#mons + 1] = mon end
  if scaleFrom == "boxes" then boxed(save, mons) end
  return Scaling.referenceOf(mons)
end

function Scaling.shift(reference, highest, margin)
  return math.max(0, (reference or 0) + margin - (highest or 0))
end

-- ------------------------------------------------------------ evolution

local function rowLevel(row)
  if row.item == "LINKING_CORD" then return Scaling.CORD_LEVEL end
  if row.method == "EVOLVE_LEVEL" then return tonumber(row.level) end
  return nil
end

-- Does a level reached by the raise count?  Today's rule: the raise crosses
-- it.  Catch-up (trainers): the final level reaches it.
local function reached(level, from, to, catchUp)
  return to >= level and (catchUp or from < level)
end

-- An EVOLVE_STAT row (Tyrogue) against the mon's stats: Attack below,
-- above or equal to Defense.  Without stats, the equal row.
local function statMatches(row, stats)
  local a = stats and tonumber(stats.attack)
  local d = stats and tonumber(stats.defense)
  local c = row.comparison
  if not (a and d) then return c == "ATK_EQ_DEF" end
  if c == "ATK_LT_DEF" then return a < d end
  if c == "ATK_GT_DEF" then return a > d end
  if c == "ATK_EQ_DEF" then return a == d end
  return false
end

-- Every species that evolves into `species`, with the row: built once for
-- each species table.
local fromCache = setmetatable({}, { __mode = "k" })
local function preEvolutions(pokemon, species)
  local index = fromCache[pokemon]
  if not index then
    index = {}
    for name, def in pairs(pokemon) do
      for _, row in ipairs(type(def) == "table" and def.evolutions or {}) do
        if row.into and row.into ~= name then
          local list = index[row.into] or {}
          list[#list + 1] = { species = name, row = row }
          index[row.into] = list
        end
      end
    end
    fromCache[pokemon] = index
  end
  return index[species] or {}
end

-- The level a trainer's or a rare slot's mon reaches `species` at by these
-- rules (the lowest of its pre-evolutions' rows), or nil for a first stage.
function Scaling.reachLevel(pokemon, species, depth)
  depth = depth or 0
  if not pokemon or depth > 3 then return nil end
  local best
  for _, pre in ipairs(preEvolutions(pokemon, species)) do
    local row = pre.row
    local level = rowLevel(row)
    if not level and row.method == "EVOLVE_STAT" then level = tonumber(row.level) end
    if not level then level = Scaling.otherLevel(pokemon, pre.species, row, depth + 1) end
    if level and (not best or level < best) then best = level end
  end
  return best
end

-- The level a row that is not a level row counts from (gpicart's playtest,
-- 2026-11-18: a Beauty's Sunkern raised to 33 stayed a Sunkern, under the
-- old single 34).  A baby's row from BABY_LEVEL; a stone or happiness row
-- from 30; a trade row with an item from 37, as the Linking Cord's; the rest
-- (a held item, a place, a move, the party) from 34.  Never sooner than
-- STAGE_GAP levels after the level the species itself was reached at, so a
-- chain does not jump two stages at once (Rhydon, reached at 42, is not a
-- Rhyperior before 52; Magneton, reached at 30, not a Magnezone before 40).
Scaling.OTHER_LEVELS = { EVOLVE_ITEM = 30, EVOLVE_HAPPINESS = 30, EVOLVE_TRADE = Scaling.CORD_LEVEL }
Scaling.BABY_LEVEL = 15
Scaling.BABIES = {
  PICHU = true, CLEFFA = true, IGGLYBUFF = true, TOGEPI = true, AZURILL = true,
  HAPPINY = true, MIME_JR_ = true, BONSLY = true, MANTYKE = true,
}
Scaling.STAGE_GAP = 10

function Scaling.otherLevel(pokemon, species, row, depth)
  local level = Scaling.BABIES[species] and Scaling.BABY_LEVEL
    or Scaling.OTHER_LEVELS[row and row.method] or Scaling.EVOLVE_LEVEL
  local reach = Scaling.reachLevel(pokemon, species, depth)
  if reach then level = math.max(level, reach + Scaling.STAGE_GAP) end
  return level
end

-- The fixed target of a several-target species for one trainer, or nil.
function Scaling.fixedTarget(species, seed)
  local t = Scaling.FIXED_TARGETS[species]
  if type(t) == "table" then
    if #t == 0 then return nil end
    return t[(math.abs(floor(tonumber(seed) or 0)) % #t) + 1]
  end
  return t
end

-- The species `species` turns into going from `from` to `to`, one step, or
-- nil.  `pokemon` is the engine's species table.  `opts.trainer` turns on
-- the trainer rules (catch-up, the fixed targets, EVOLVE_STAT); `opts.seed`
-- the trainer's hash, `opts.stats` the mon's stats.
-- A regional form's own evolution rows (the cache's form record: Galarian
-- Meowth's Perrserker, Hisuian Qwilfish's Overqwil, Paldean Wooper's
-- Clodsire...), or nil for the species' rows.  Tests replace it.
function Scaling.formEvolutions(species, form)
  if not form then return nil end
  local ok, Forms = pcall(require, MODULE_ROOT .. "Forms")
  local rec = ok and type(Forms) == "table" and Forms.record and Forms.record(species, form)
  return rec and type(rec.evolutions) == "table" and rec.evolutions or nil
end

function Scaling.evolveStep(pokemon, species, from, to, opts)
  opts = opts or {}
  local trainer = opts.trainer
  local def = pokemon and pokemon[species]
  local rows = Scaling.formEvolutions(species, opts.form) or (def and def.evolutions) or {}
  if #rows == 0 then return nil end
  -- A level row reached by the raise.
  for _, row in ipairs(rows) do
    local level = rowLevel(row)
    if level and reached(level, from, to, trainer) and row.into then return row.into end
  end
  -- Tyrogue's rows: a level and the stats.
  if trainer then
    for _, row in ipairs(rows) do
      if row.method == "EVOLVE_STAT" and tonumber(row.level) and row.into
        and reached(tonumber(row.level), from, to, true) and statMatches(row, opts.stats) then
        return row.into
      end
    end
  end
  -- Everything else: one possible target (or the fixed one), from its
  -- row's level (Scaling.otherLevel).
  local targets, n = {}, 0
  for _, row in ipairs(rows) do
    if row.into and not targets[row.into] then targets[row.into] = true n = n + 1 end
  end
  local only
  if n == 1 then
    only = next(targets)
  elseif trainer then
    local fixed = Scaling.fixedTarget(species, opts.seed)
    if fixed and targets[fixed] and (not pokemon or pokemon[fixed]) then only = fixed end
  end
  if not only then return nil end
  -- Several rows to the target: the lowest of their levels.
  local level
  for _, row in ipairs(rows) do
    if row.into == only and not rowLevel(row) and row.method ~= "EVOLVE_STAT" then
      local l = Scaling.otherLevel(pokemon, species, row)
      if not level or l < level then level = l end
    end
  end
  if level and reached(level, from, to, trainer) then return only end
  return nil
end

-- Signature Pokemon that never evolve, raised or not, on any difficulty
-- (gpicart's playtest, 2026-12-03: Yellow's Chuchu, raised with her team,
-- came out a Raichu):
--   * forms: Red's, Yellow's and Spark's Pikachu, the surfing and flying
--     Pikachu (Victor's Puka, Guitarist Janet's), the spiky-eared Pichu;
--   * classes: the Pokefans' Pikachu (Derek, Joshua's six, Ruth), their
--     pampered pets.
Scaling.NEVER_EVOLVE = {
  forms = {
    PIKACHU_RED_FORM = true, PIKACHU_YELLOW_FORM = true, PIKACHU_SPARK_FORM = true,
    PIKACHU_SURF_FORM = true, PIKACHU_FLY_FORM = true,
    PICHU_SPIKY_EARED_FORM = true, SPIKY_EARED = true,
  },
  classes = {
    POKEFANM = { PIKACHU = true },
    POKEFANF = { PIKACHU = true },
  },
}

-- A mon's form: its own, else its dvs' (Forms.of), else its row's.
function Scaling.formOf(mon, row)
  local form = type(mon) == "table" and (mon.form or (type(mon.dvs) == "table" and mon.dvs.form)) or nil
  return form or (type(row) == "table" and row.form) or nil
end

-- Does a trainer's mon keep its species whatever its level?
function Scaling.keepsSpecies(entry, mon, row)
  if type(mon) ~= "table" then return false end
  if Scaling.NEVER_EVOLVE.forms[Scaling.formOf(mon, row) or ""] then return true end
  local class = entry and entry.class
  local keep = type(class) == "table" and Scaling.NEVER_EVOLVE.classes[class.id]
  return keep and keep[mon.species] or false
end

-- The species after the raise, in a chain (Charmander to 40 is Charizard).
-- `opts.chain`, a list, gets each species it went through.
function Scaling.evolve(pokemon, species, from, to, opts)
  opts = opts or {}
  if opts.item == "EVERSTONE" then return species end
  if Scaling.NEVER_EVOLVE.forms[opts.form or ""] then return species end
  local current = species
  -- The form goes along while the next species has it (Alolan Meowth's
  -- Alolan Persian; Galarian Meowth's Perrserker has none), as the
  -- trainer's rebuild keeps it.
  local step = opts
  for _ = 1, 3 do
    local nextSpecies = Scaling.evolveStep(pokemon, current, from, to, step)
    if not nextSpecies or nextSpecies == current then break end
    if step.form and not Scaling.formEvolutions(nextSpecies, step.form) and not Scaling.hasForm(nextSpecies, step.form) then
      step = setmetatable({ form = false }, { __index = opts })
    end
    current = nextSpecies
    if opts.chain then opts.chain[#opts.chain + 1] = current end
  end
  return current
end

-- Does `species` have form `form` (the cache's form records)?
function Scaling.hasForm(species, form)
  if not form then return false end
  local ok, Forms = pcall(require, MODULE_ROOT .. "Forms")
  return ok and type(Forms) == "table" and Forms.record and Forms.record(species, form) ~= nil or false
end

-- ------------------------------------------------------------ new moves

local function moveId(m)
  if type(m) == "table" then return m.id end
  return m
end

-- Attacks whose damage does not come from their power: the move data
-- gives them 1 (Seismic Toss, Night Shade, Dragon Rage...), so they looked
-- like the weakest attack and went first (gpicart's playtest, 2026-11-26:
-- Cap's Blissey raised past 39 lost Seismic Toss to Dazzling Gleam).  Here
-- they count as status moves: never replaced, and only into a free slot.
Scaling.FIXED_DAMAGE = {
  EFFECT_STATIC_DAMAGE = true, EFFECT_LEVEL_DAMAGE = true, EFFECT_SUPER_FANG = true,
  EFFECT_PSYWAVE = true, EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true,
}

local function powerOf(moveDef, id)
  local m = moveDef and moveDef(id)
  if m and Scaling.FIXED_DAMAGE[m.effect] then return 0 end
  return tonumber(m and m.power) or 0
end

-- The Normal candidates: the evolution move of each species in the chain
-- (latest evolution first), then the final species' level moves learned in
-- (from, to], newest first.
function Scaling.levelCandidates(pokemon, chain, from, to)
  local out, seen = {}, {}
  local function add(id) if id and not seen[id] then seen[id] = true out[#out + 1] = id end end
  for i = #chain, 1, -1 do
    local def = pokemon and pokemon[chain[i]]
    add(def and def.evolutionMove)
  end
  local final = chain[#chain]
  local def = pokemon and pokemon[final]
  local rows = {}
  for _, row in ipairs(def and def.levelMoves or {}) do
    local l = tonumber(row.level)
    if l and l > from and l <= to and row.move then rows[#rows + 1] = row end
  end
  table.sort(rows, function(a, b) return a.level > b.level end)
  for _, row in ipairs(rows) do add(row.move) end
  return out
end

-- At most `max` candidates into `moves` (in place): a free slot first;
-- then an attack replaces the row's weakest attack if it has more power.
-- A status move of the row is never replaced, a status candidate only
-- takes a free slot, a move already known is skipped.  `makeMove(id)`
-- builds a slot ({ id, pp, maxPp }).  Returns the number added.
function Scaling.addMoves(moves, candidates, moveDef, makeMove, max)
  max = max or Scaling.NEW_MOVES_MAX
  local known = {}
  for _, m in ipairs(moves) do known[moveId(m)] = true end
  local replaced = {}
  local added = 0
  for _, id in ipairs(candidates or {}) do
    if added >= max then break end
    if id and not known[id] then
      local power = powerOf(moveDef, id)
      local slot
      if #moves < 4 then
        slot = #moves + 1
      elseif power > 0 then
        local weakest, weakestPower
        for i, m in ipairs(moves) do
          local p = powerOf(moveDef, moveId(m))
          if p > 0 and not replaced[i] and (not weakestPower or p < weakestPower) then
            weakest, weakestPower = i, p
          end
        end
        if weakest and power > weakestPower then slot = weakest end
      end
      if slot then
        known[id] = true
        if moves[slot] then known[moveId(moves[slot])] = nil end
        moves[slot] = makeMove(id)
        replaced[slot] = true
        added = added + 1
      end
    end
  end
  return added
end

-- ------------------------------------------------------------ trainers

-- DIFFICULTY on one boss mon's EVs and DVs (in place).  `badges` the
-- player's count.
function Scaling.difficultyShare(difficulty, badges)
  if difficulty == "ultra" then return 3 end
  if difficulty == "hard" then return math.min(3, (badges or 0) + 1) end
  return 0
end

function Scaling.toughen(evs, dvs, share)
  if share <= 0 then return end
  local ev = floor(Scaling.MAX_EV * share / 3)
  local dv = floor(Scaling.MAX_DV * share / 3)
  for _, key in ipairs(Scaling.STATS) do
    if type(evs) == "table" then evs[key] = math.max(evs[key] or 0, ev) end
    if type(dvs) == "table" then dvs[key] = math.max(dvs[key] or 0, dv) end
  end
end

-- The raise for a trainer's team, or 0.  On Ultra a boss is raised to
-- the reference plus two whatever LEVEL SCALING says (docs/dev/
-- ai-trainers-difficulty-plan.md, PR 5: Ultra's identity).
function Scaling.trainerShift(settings, boss, reference, party)
  local mode = settings.levelScaling
  if boss and settings.difficulty == "ultra" then mode = "bosses" end
  if mode ~= "bosses" and mode ~= "all" then return 0 end
  local margin
  if boss then margin = Scaling.BOSS_MARGIN
  elseif mode == "all" then margin = Scaling.TRAINER_MARGIN
  else return 0 end
  local highest = 0
  for _, mon in ipairs(party) do highest = math.max(highest, mon.level or 0) end
  return Scaling.shift(reference, highest, margin)
end

-- Hard and Ultra with no raise (docs/dev/ai-trainers-difficulty-plan.md,
-- PR 5): an ordinary trainer's Pokemon past its evolution level evolves, by
-- the catch-up rule and the fixed targets (a level row at its level, the
-- other methods at Scaling.otherLevel's), so a level 64 Metapod or a level
-- 50 Machoke does not reach the player on the harder settings.  Normal keeps
-- Polished's rows.  Kept as the ROM has them:
--   * the jokes: the Bug Maniacs' cocoons and caterpillars, the Fishers'
--     Magikarp, Carter's three starters (EVOLVE_KEEP);
--   * a row holding an Everstone or an Eviolite (chosen to stay);
--   * the trainers before the first badge (Challenge.kind's gate).
Scaling.EVOLVE_KEEP = {
  classes = {
    BUG_MANIAC = { CATERPIE = true, METAPOD = true, WEEDLE = true, KAKUNA = true },
    FISHER = { MAGIKARP = true },
  },
  trainers = { CARTER = true },
}

-- Does an ordinary trainer's mon evolve without a raise (Hard and Ultra)?
function Scaling.evolvesUnraised(entry, mon, settings, badges)
  local d = settings and settings.difficulty
  if d ~= "hard" and d ~= "ultra" then return false end
  if (badges or 0) < 1 or type(mon) ~= "table" or mon.isEgg then return false end
  if mon.item == "EVERSTONE" or mon.item == "EVIOLITE" then return false end
  if Scaling.keepsSpecies(entry, mon) then return false end
  local class = entry and entry.class
  if Scaling.isBoss(class) then return false end
  local trainer = entry and entry.trainer
  if type(trainer) == "table" and Scaling.EVOLVE_KEEP.trainers[trainer.id] then return false end
  local keep = type(class) == "table" and Scaling.EVOLVE_KEEP.classes[class.id]
  if keep and keep[mon.species] then return false end
  return true
end

-- One number per trainer (class and member), for the fixed targets.
function Scaling.trainerSeed(entry)
  local class = entry and entry.class
  local index = type(class) == "table" and tonumber(class.index) or tonumber(class) or 0
  return index * 131 + (tonumber(entry and entry.member) or 0)
end

-- The whole pass on a built and dressed team.  `entry` the trainer
-- ({ class, trainer }), `env`:
--   settings  { difficulty, levelScaling, scaleFrom }
--   save, badges, pokemon (the engine's species table)
--   rebuild(mon, species, level, keepMoves)  the mon's new species and level
--   restat(mon)                              stats again
--   moveDef(id), makeMove(id)                a move's data, a new slot (B)
--   pickMoves(species, level)                Hard and Ultra: Sets.moves (B)
-- Returns the raise.
function Scaling.trainerParty(entry, party, env)
  if type(party) ~= "table" or #party == 0 then return 0 end
  local settings = env.settings or {}
  local boss = Scaling.isBoss(entry and entry.class)
  local rows = entry and entry.trainer and entry.trainer.party or {}
  -- A prebuilt team (stats on the rows) is left alone.
  for _, row in ipairs(rows) do if row.stats then return 0 end end
  local share = boss and Scaling.difficultyShare(settings.difficulty, env.badges) or 0
  if Scaling.noToughen(entry) then share = 0 end
  local raise = Scaling.trainerShift(settings, boss, Scaling.reference(env.save, settings.scaleFrom), party)
  if Scaling.noRaise(entry) then raise = 0 end
  local seed = Scaling.trainerSeed(entry)
  for i, mon in ipairs(party) do
    local changed = false
    if share > 0 then
      Scaling.toughen(mon.statExp, mon.dvs, share)
      changed = true
    end
    local unraised = raise == 0 and Scaling.evolvesUnraised(entry, mon, settings, env.badges)
    if unraised then
      -- No raise: the same pass at the mon's own level, only when it evolves.
      local level = mon.level or 1
      local before = mon.species
      local chain = { before }
      local species = Scaling.evolve(env.pokemon, before, level, level, {
        item = mon.item, form = Scaling.formOf(mon, rows[i]), trainer = true, seed = seed, stats = mon.stats, chain = chain })
      if species ~= before then
        local row = rows[i]
        local keepMoves = row and type(row.moves) == "table" and #row.moves > 0
        env.rebuild(mon, species, level, keepMoves)
        mon.cartScaledEvolved = before
        if keepMoves and type(mon.moves) == "table" and env.moveDef and env.makeMove then
          local candidates = env.pickMoves and env.pickMoves(species, level)
            or Scaling.levelCandidates(env.pokemon, chain, level, level)
          Scaling.addMoves(mon.moves, candidates, env.moveDef, env.makeMove)
        end
        changed = true
      end
    end
    if raise > 0 then
      local from = mon.level or 1
      local to = math.min(Scaling.MAX_LEVEL, from + raise)
      local before = mon.species
      local chain = { before }
      local species = before
      -- An Eviolite holder was chosen to stay (Inver's Porygon2), as
      -- without a raise (Scaling.evolvesUnraised).
      if not Scaling.keepsSpecies(entry, mon, rows[i]) and mon.item ~= "EVIOLITE" then
        species = Scaling.evolve(env.pokemon, before, from, to, {
          item = mon.item, form = Scaling.formOf(mon, rows[i]), trainer = true, seed = seed, stats = mon.stats, chain = chain })
      end
      local row = rows[i]
      local keepMoves = row and type(row.moves) == "table" and #row.moves > 0
      env.rebuild(mon, species, to, keepMoves)
      -- The level it had: the trainer's items grow with it (TrainerBag.lua).
      if to > from then mon.cartRaisedFrom = from end
      if species ~= before then mon.cartScaledEvolved = before end
      -- B: the row's moves with up to two new ones.
      if keepMoves and type(mon.moves) == "table" and env.moveDef and env.makeMove then
        local learned = Scaling.levelCandidates(env.pokemon, chain, from, to)
        if species ~= before or raise >= Scaling.NEW_MOVES_RAISE then
          local candidates
          if env.pickMoves then candidates = env.pickMoves(species, to) end
          Scaling.addMoves(mon.moves, candidates or learned, env.moveDef, env.makeMove)
        elseif #learned > 0 then
          -- A short raise past a level move (Cap's Mareep raised from 7 to
          -- 10, Thundershock at 8): on Normal the moves learned on the way;
          -- on Hard and Ultra the set picker's, as for a long raise.
          local candidates
          if env.pickMoves then candidates = env.pickMoves(species, to) end
          Scaling.addMoves(mon.moves, candidates or learned, env.moveDef, env.makeMove)
        end
      end
      changed = true
    end
    if changed then env.restat(mon) end
  end
  return raise
end

-- ------------------------------------------------------------ wild

-- The highest level of a list of slots ({ level } or rows with day/nite
-- sub-slots).
function Scaling.highest(list)
  local top = 0
  for _, slot in pairs(list or {}) do
    if type(slot) == "table" then
      top = math.max(top, tonumber(slot.level) or 0)
      for _, sub in ipairs({ slot.day, slot.nite }) do
        if type(sub) == "table" then top = math.max(top, tonumber(sub.level) or 0) end
      end
    end
  end
  return top
end

-- A wild level with WILD SCALING on: the table's raise, at most
-- reference - 10 (never down) and 100.
function Scaling.wildLevel(level, tableHighest, reference)
  level = tonumber(level)
  if not level then return level end
  local raise = Scaling.shift(reference, tableHighest, Scaling.WILD_MARGIN)
  if raise <= 0 then return level end
  local top = reference + Scaling.WILD_MARGIN
  local out = math.min(level + raise, math.max(level, top))
  return math.min(Scaling.MAX_LEVEL, out)
end

-- The slots a grass or water roll read (World:rollEncounter's tables).
function Scaling.rolledSlots(tables, ctx)
  local mapId = ctx and ctx.mapId
  if not (tables and mapId) then return nil end
  if ctx.terrain == "water" then
    local entry = tables.water and tables.water[mapId]
    return entry and entry.slots
  end
  local entry = tables.grass and tables.grass[mapId]
  if not (entry and entry.slots) then return nil end
  local key = (ctx.daytime == "DARK") and "NITE" or (ctx.daytime or "DAY")
  return entry.slots[key] or entry.slots.DAY
end

-- The Bug-Catching Contest's highest level: the top of its rows' ranges
-- (BugContest.contestMons; ContestMons' `min, max`).
function Scaling.contestTop(data)
  local ok, BugContest = pcall(require, "src.core.gen2.BugContest")
  local rows = ok and BugContest.contestMons and select(2, pcall(BugContest.contestMons, data)) or nil
  local top = 0
  for _, row in ipairs(type(rows) == "table" and rows or {}) do
    top = math.max(top, tonumber(row.max) or tonumber(row.min) or 0)
  end
  return top
end

-- ------------------------------------------------------------ wild evolutions
Scaling.RARE_GRASS_FROM, Scaling.RARE_WATER_FROM = 4, 3

-- Is slot `index` (1-based) of a grass/cave or water table a rare one?
function Scaling.isRareSlot(terrain, index)
  index = tonumber(index)
  if not index then return false end
  if terrain == "water" then return index >= Scaling.RARE_WATER_FROM end
  return index >= Scaling.RARE_GRASS_FROM
end

-- A row's species, through its day/night sub-slots.
local function rowSpecies(row, night)
  if type(row) ~= "table" then return nil end
  local sub = row[night and "nite" or "day"]
  if type(sub) == "table" and sub.species then return sub.species end
  return row.species
end

-- Is `species` the last entry of `list` (and no earlier entry's)?
function Scaling.isLastEntry(list, species, night)
  if type(list) ~= "table" or #list == 0 or not species then return false end
  if rowSpecies(list[#list], night) ~= species then return false end
  for i = 1, #list - 1 do
    if rowSpecies(list[i], night) == species then return false end
  end
  return true
end

-- A map's seed for the fixed targets (Eevee): the same map, the same one.
function Scaling.mapSeed(mapId)
  local h = 0
  for c in tostring(mapId or ""):gmatch(".") do h = (h * 31 + c:byte()) % 1000003 end
  return h
end

Scaling.COMMON_EVOLVE_DELAY = 10

-- The species a slot shows at its scaled level; `common`, a common slot:
-- every evolution level Scaling.COMMON_EVOLVE_DELAY later.
function Scaling.wildEvolve(pokemon, species, from, to, mapId, form, common)
  from, to = tonumber(from), tonumber(to)
  if not (pokemon and species and from and to) or to <= from then return species end
  if common then
    from, to = from - Scaling.COMMON_EVOLVE_DELAY, to - Scaling.COMMON_EVOLVE_DELAY
  end
  return Scaling.evolve(pokemon, species, from, to, { trainer = true, seed = Scaling.mapSeed(mapId), form = form })
end

-- The scripted wild battles WILD SCALING raises: species -> the ROM's
-- levels (polishedcrystal v3.2.3 maps/*.asm `loadwildmon`).  Keyed by the
-- level as well, so the cart's own `loadwildmon` (the alpha, the honey
-- tree, the house's dummy) at another level is not caught.
Scaling.SCRIPTED = {
  VOLTORB = { [30] = true },        -- the Hideout's traps (TeamRocketBaseB1F)
  GEODUDE = { [28] = true },
  KOFFING = { [28] = true },
  ELECTRODE = { [33] = true,        -- the Hideout's generator room (B2F)
    [50] = true },                  -- Rock Tunnel 2F
  GYARADOS = { [35] = true },       -- the Lake of Rage's red one
  SUDOWOODO = { [20] = true },      -- Route 36
  LAPRAS = { [25] = true },         -- Union Cave B2F, Fridays
  SNORLAX = { [60] = true },        -- Vermilion City, Route 7
  URSALUNA = { [30] = true, [60] = true }, -- Murky Swamp's Bloodmoon
  EXEGGUTOR = { [60] = true },      -- Shamouti Island's Alolan one
  TYPHLOSION = { [60] = true },     -- Violet Outskirts' Hisuian one
  -- The legendaries.
  SUICUNE = { [40] = true },        -- Tin Tower 1F
  HO_OH = { [75] = true },          -- Tin Tower roof
  LUGIA = { [75] = true },          -- Whirl Islands
  ARTICUNO = { [65] = true },       -- Seafoam Islands; Cherrygrove Bay's Galarian
  ZAPDOS = { [65] = true },         -- Route 10; Cherrygrove Bay's Galarian
  MOLTRES = { [65] = true },        -- Cinnabar Volcano; Cherrygrove Bay's Galarian
  MEWTWO = { [80] = true },         -- Cerulean Cave
  MEW = { [30] = true },            -- Faraway Jungle
  CELEBI = { [30] = true },         -- Ilex Forest's shrine
}

-- Is a `loadwildmon` of `species` (an id) at `level` one WILD SCALING
-- raises?
function Scaling.isScripted(species, level)
  local row = species and Scaling.SCRIPTED[species]
  return row ~= nil and row[tonumber(level)] == true
end

-- REMATCH's battles are built with LEVEL SCALING All whatever the row says
-- (docs/dev/rematch-plan.md, decision 4).
function Scaling.forcedLevelScaling()
  local R = package.loaded[MODULE_ROOT .. "TrainerRematch"]
  if type(R) == "table" and R.active then return "all" end
  return nil
end

function Scaling.apply(mod, Options, Log)
  local state = Scaling.state or {}
  Scaling.state = state
  local function settings(save)
    return {
      difficulty = Options.get(save, "difficulty"),
      -- A REMATCH battle (TrainerRematch.active) is raised as on All.
      levelScaling = Scaling.forcedLevelScaling() or Options.get(save, "levelScaling"),
      wildScaling = Options.get(save, "wildScaling"),
      scaleFrom = Options.get(save, "scaleFrom"),
    }
  end
  Scaling.settings = settings
  local function game() return mod.game end
  local function wildReference()
    local g = game()
    local save = g and g.save
    local s = settings(save)
    if not s.wildScaling then return nil end
    return Scaling.reference(save, s.scaleFrom)
  end
  state.wildReference = wildReference
  local function pokemon()
    local g = game()
    return g and g.data and g.data.pokemon
  end
  state.stats = state.stats or { wildEvolved = 0 }
  -- A roll: the species at its scaled level (`enc` changed in place);
  -- `common`, a common slot (Scaling.wildEvolve).  A DexNav base call
  -- (DexNav.keepBase): the next roll stays as it is, once.
  local function evolveRoll(enc, from, mapId, form, common)
    if state.keepBase then
      state.keepBase = nil
      return false
    end
    local before = enc.species
    local after = Scaling.wildEvolve(pokemon(), before, from, enc.level, mapId, form, common)
    if after and after ~= before then
      enc.species = after
      enc.cartScaledFrom = before
      state.stats.wildEvolved = state.stats.wildEvolved + 1
    end
    return after ~= before
  end
  state.wildEvolve = evolveRoll

  -- Grass, caves, surf, Sweet Scent and the Bug-Catching Contest (not a
  -- script).
  mod.hooks:wrap("encounter.roll", function(nextFn, tables, ctx)
    local enc = nextFn(tables, ctx)
    local kind = ctx and ctx.kind
    if type(enc) == "table" and kind == "contest" then
      local ref = wildReference()
      if ref then enc.level = Scaling.wildLevel(enc.level, Scaling.contestTop(ctx.data), ref) end
      return enc
    end
    if type(enc) ~= "table" or (kind ~= "wild" and kind ~= "sweet_scent") then return enc end
    local ref = wildReference()
    if not ref then return enc end
    local slots = Scaling.rolledSlots(tables or ctx.tables, ctx)
    local top = slots and Scaling.highest(slots) or enc.level
    local from = enc.level
    enc.level = Scaling.wildLevel(enc.level, top, ref)
    do
      local okF, Forms = pcall(require, (MODULE_ROOT or "") .. "Forms")
      local form = enc.form
      if not form and okF and type(Forms) == "table" and Forms.slotForm then form = Forms.slotForm(ctx, enc.slot) end
      if evolveRoll(enc, from, ctx.mapId, form, not Scaling.isRareSlot(ctx.terrain, enc.slot)) and form and okF and type(Forms) == "table"
          and Forms.record and not Forms.record(enc.species, form) then
        -- The target has no such form: the slot's form is not pended.
        enc.cartSlot, enc.slot = enc.slot, nil
      end
    end
    return enc
  end, HookOrder.of("encounter.roll", "Scaling"))
  -- The rods: the list the bite came from.
  mod.hooks:wrap("encounter.fishing", function(nextFn, rod, mapId, candidates, ctx)
    local enc = nextFn(rod, mapId, candidates, ctx)
    if type(enc) ~= "table" then return enc end
    local ref = wildReference()
    if not ref then return enc end
    local from = enc.level
    enc.level = Scaling.wildLevel(enc.level, Scaling.highest(candidates), ref)
    local keys = { OLD_ROD = "old", GOOD_ROD = "good", SUPER_ROD = "super" }
    local list = type(candidates) == "table" and (candidates[keys[rod] or rod] or candidates) or nil
    local tod = ctx and (ctx.tod or ctx.daytime)
    -- The group's form picks the line (Hisuian Qwilfish -> Overqwil).
    local okF, Forms = pcall(require, (MODULE_ROOT or "") .. "Forms")
    local group = (ctx and ctx.fishGroup) or (type(candidates) == "table" and candidates.id) or nil
    local form = okF and type(Forms) == "table" and Forms.fishForm and Forms.fishForm(group, enc.species) or nil
    evolveRoll(enc, from, mapId, form, not Scaling.isLastEntry(list, enc.species, tod == "NITE" or tod == "DARK"))
    return enc
  end, HookOrder.of("encounter.fishing", "Scaling"))

  -- The scripted wild battles of Scaling.SCRIPTED: inside ScriptLink, so
  -- the row names the engine's index.
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    if op ~= "loadwildmon" or type(cmd) ~= "table" then return nextFn(ctx, op, args, cmd) end
    -- Polished's rows carry `species` and `level` (src/polished/Scripts.lua:
    -- the operands are the dp pair and the level byte), which the engine's
    -- VM reads before its args.
    local index = cmd.species
    local level = tonumber(cmd.level)
    local ref = level and wildReference()
    if not ref then return nextFn(ctx, op, args, cmd) end
    local id
    for key, def in pairs(pokemon() or {}) do
      if type(def) == "table" and def.index == index then id = key break end
    end
    if not Scaling.isScripted(id, level) then return nextFn(ctx, op, args, cmd) end
    local raised = Scaling.wildLevel(level, level, ref)
    if raised == level then return nextFn(ctx, op, args, cmd) end
    local row = {}
    for k, v in pairs(cmd) do row[k] = v end
    row.level = raised
    state.stats.scripted = (state.stats.scripted or 0) + 1
    return nextFn(ctx, op, args, row)
  end, HookOrder.of("script.command", "Scaling"))

  -- Headbutt: the tree's set, both lists.
  local Encounter = require("src.battle.gen2.Encounter")
  if not Encounter.cartScalingWrapped then
    Encounter.cartScalingWrapped = true
    local treeSlot = Patch.original(Encounter, "treeSlot")
    Patch.wrap(Encounter, "treeSlot", function(encounters, mapId, ...)
      local roll = treeSlot(encounters, mapId, ...)
      local ref = roll and wildReference()
      if not ref then return roll end
      local setName = Encounter.treeSet and Encounter.treeSet(encounters, mapId)
      local set = setName and encounters.treeSets and encounters.treeSets[setName]
      local top = math.max(Scaling.highest(set and set.common), Scaling.highest(set and set.rare))
      local from = roll.level
      roll.level = Scaling.wildLevel(roll.level, top, ref)
      local rare = set and (Scaling.isLastEntry(set.rare, roll.species) or Scaling.isLastEntry(set.common, roll.species))
      -- The set's form picks the line (Hisuian Voltorb -> Hisuian Electrode).
      local okF, Forms = pcall(require, (MODULE_ROOT or "") .. "Forms")
      local form = okF and type(Forms) == "table" and Forms.treeForm and Forms.treeForm(setName, roll.species) or nil
      evolveRoll(roll, from, mapId, form, not rare)
      return roll
    end)
  end
  -- Rock Smash: the rock's list.
  local World = require("src.world.gen2.World")
  if not World.cartScalingWrapped then
    World.cartScalingWrapped = true
    local rockMon = Patch.original(World, "rockMonEncounter")
    Patch.wrap(World, "rockMonEncounter", function(self, ...)
      local result = rockMon(self, ...)
      local temp = self.tempWildMon
      local ref = temp and wildReference()
      if ref then
        local enc = self.encounters
        local setName = enc and enc.rocks and self.map and enc.rocks[self.map.id]
        local set = setName and enc.treeSets and enc.treeSets[setName]
        local from = temp.level
        temp.level = Scaling.wildLevel(temp.level, Scaling.highest(set and set.common), ref)
        -- The rock's mon is held by its index.
        local mons = pokemon() or {}
        local id
        for key, def in pairs(mons) do
          if type(def) == "table" and def.index == temp.species then id = key break end
        end
        if id then
          local roll = { species = id, level = temp.level }
          local common = not (set and Scaling.isLastEntry(set.common, id))
          if evolveRoll(roll, from, self.map.id, nil, common) and mons[roll.species] and mons[roll.species].index then
            temp.species = mons[roll.species].index
          end
        end
      end
      return result
    end)
  end
  if Log then Log.say("scaling: DIFFICULTY, LEVEL SCALING, WILD SCALING, SCALE FROM") end
end

return Scaling
