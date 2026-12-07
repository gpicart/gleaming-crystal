-- Who learns what by TM, HM, tutor and egg: the cart's own lists
-- (docs/dev/tm-tutor-egg-plan.md).
--
-- Each species record carries three lists the game reads: `tmhm` (the TMs
-- and HMs: the bag's teaching, the party's ABLE / NOT ABLE, the field-move
-- rules), `tutorMoves` (the world's tutors, the Tutor Master) and
-- `eggMoves` (breeding, the egg tutor, the DexNav).  Hard's set picker reads
-- the first two.
--
-- A regional form has lists of its own (the cache's, as the ROM's; Forms.def
-- writes them on the form's record and hands it here, Teachables.trackForm).
-- A row's species also covers its forms; a key "SPECIES/FORM"
-- ("NINETALES/ALOLAN_FORM") names one form, and what it adds or drops wins
-- over the species' row for that form.  Every reader of a mon's lists reads
-- its form's record (Teachables.defFor).
--
-- The data live in teachables/:
--   * New.lua: the TMs and tutor moves the cart adds (TM76 on, and the
--     tutor moves the Tutor Master teaches by badge);
--   * one file per PR of the plan (Teachables.SOURCES), each returning
--     { TM = {...}, TUTOR = {...}, EGG = {...} }, a kind's moves as
--     MOVE = { add = { species, ... }, drop = { species, ... },
--     ours = { species, ... } }: who gains the move, who loses it, and which
--     of the gains the newer games do not give (decision 7; each must be in
--     `add`; a ROM permission the newer games do not give and that we keep
--     is written as a gain marked ours).  A move is written once per kind over all the files.
--
-- Under MOVESETS GLEAMING every row applies.  Under POLISHED only the rows
-- of the cart's new moves apply (decision 10: the new TMs and tutors exist
-- either way, and who learns them is ours in both modes); the ROM's 75
-- TMs, 6 HMs, 31 tutor moves and egg moves keep the ROM's lists.
--
-- The lists are written onto the species records on load and when MOVESETS
-- changes, as EarlyMoves.lua writes the level-up lists.  A move another
-- module added to a list (PikachuForms' Surf and Fly) is kept.
local PREFIX = ((...) or "cart.runtime.Teachables"):match("^(.-)[^%.]+$")

local Teachables = {}

-- The data files, in order (each PR of the plan adds its own).
Teachables.SOURCES = { "Pilots", "RomMachines", "Tutors", "Eggs", "Machines" }
-- The regional forms' split of every kind's rows (read after them).
Teachables.SPLIT = "FormSplit"

-- Each kind and the species record's field it writes.
Teachables.KINDS = { "TM", "TUTOR", "EGG" }
Teachables.FIELD = { TM = "tmhm", TUTOR = "tutorMoves", EGG = "eggMoves" }

-- The separator of a form's key ("NINETALES/ALOLAN_FORM").
Teachables.FORM_SEP = "/"
function Teachables.formKey(species, form)
  return form and (species .. Teachables.FORM_SEP .. form) or species
end

-- The new TMs' numbers start after Polished's TM75; the HMs sort after
-- every TM (Items.lua gives them tmNumber HM_SORT + their number).
Teachables.FIRST_TM = 76

local function set(list)
  local out = {}
  for _, v in ipairs(list or {}) do out[v] = true end
  return out
end

-- ------------------------------------------------------------ the data

-- `sources`: { name = data }, read in `order`.  Answers { TM = { [move] =
-- { add, drop (sets and the list), ours (set), source } }, ... }.  Stops
-- on a move written twice in one kind, a species both added and dropped,
-- or an `ours` species not added.
function Teachables.build(sources, order)
  local out = { TM = {}, TUTOR = {}, EGG = {} }
  for _, name in ipairs(order) do
    local data = sources[name] or {}
    for _, kind in ipairs(Teachables.KINDS) do
      local moves = {}
      for move in pairs(data[kind] or {}) do moves[#moves + 1] = move end
      table.sort(moves)
      for _, move in ipairs(moves) do
        local row = data[kind][move]
        if out[kind][move] then
          error(("teachables: %s %s is written twice (%s, %s)"):format(kind, move, out[kind][move].source, name), 0)
        end
        local add, drop = set(row.add), set(row.drop)
        for s in pairs(drop) do
          if add[s] then error(("teachables: %s %s both adds and drops %s"):format(kind, move, s), 0) end
        end
        local ours = set(row.ours)
        for s in pairs(ours) do
          if not add[s] then error(("teachables: %s %s marks %s ours but does not add it"):format(kind, move, s), 0) end
        end
        out[kind][move] = { add = add, addList = row.add or {}, drop = drop, dropList = row.drop or {},
          ours = ours, source = name }
      end
    end
  end
  return out
end

local built, new
local function lists()
  if built then return built end
  local sources = {}
  for _, name in ipairs(Teachables.SOURCES) do sources[name] = require(PREFIX .. "teachables." .. name) end
  built = Teachables.build(sources, Teachables.SOURCES)
  return built
end
Teachables.lists = lists

local function newRows()
  if not new then new = require(PREFIX .. "teachables.New") end
  return new
end

-- The new TMs: { { number, move, ours, id, label } } in number order; `id`
-- is the item's ("TM_LIQUIDATION"), `label` its "TM76".
function Teachables.machines()
  local out = {}
  for i, m in ipairs(newRows().MACHINES or {}) do
    out[i] = { number = m.number, move = m.move, ours = m.ours and true or false,
      id = "TM_" .. m.move, label = ("TM%02d"):format(m.number) }
  end
  table.sort(out, function(a, b) return a.number < b.number end)
  return out
end

-- The new tutor moves: { { move, leader, ours } }.
function Teachables.tutors()
  local out = {}
  for i, t in ipairs(newRows().TUTORS or {}) do
    out[i] = { move = t.move, leader = t.leader, ours = t.ours and true or false }
  end
  return out
end

-- Whether `move` is one of the cart's new moves of `kind` (its rows apply
-- in both MOVESETS modes).
function Teachables.isNew(kind, move)
  if kind == "TM" then
    for _, m in ipairs(newRows().MACHINES or {}) do if m.move == move then return true end end
  elseif kind == "TUTOR" then
    for _, t in ipairs(newRows().TUTORS or {}) do if t.move == move then return true end end
  end
  return false
end

-- Every row that applies under `mode`, per kind, in move order:
-- { TM = { { move, row } }, ... } (built once per mode).
local byMode = {}
-- The regional forms' split (teachables/FormSplit.lua, made by
-- tools/teach_forms.lua): per kind and move, { add = set, drop = set } of
-- keys.  A plain species in `drop` does not get the species' row (only its
-- form learns the move: Ninetales' Triple Axel is the Alolan one's); a form
-- in `add` learns it, a form in `drop` does not take the species' row.  A
-- form's `drop` never takes a move the form's ROM list has.
local split
local EMPTY = { add = {}, drop = {}, ours = {}, addList = {}, dropList = {} }
local function splitRows()
  if split then return split end
  local ok, data = pcall(require, PREFIX .. "teachables." .. Teachables.SPLIT)
  split = {}
  for _, kind in ipairs(Teachables.KINDS) do
    split[kind] = {}
    for move, row in pairs(ok and type(data) == "table" and data[kind] or {}) do
      split[kind][move] = { add = set(row.add), drop = set(row.drop) }
    end
  end
  return split
end
Teachables.splitRows = splitRows

local function rowsFor(mode)
  mode = mode == "gleaming" and "gleaming" or "polished"
  if byMode[mode] then return byMode[mode] end
  local out = {}
  for _, kind in ipairs(Teachables.KINDS) do
    local moves, seen = {}, {}
    for _, source in ipairs({ lists()[kind], splitRows()[kind] }) do
      for move in pairs(source) do
        if not seen[move] and (mode == "gleaming" or Teachables.isNew(kind, move)) then
          seen[move] = true
          moves[#moves + 1] = move
        end
      end
    end
    table.sort(moves)
    local rows = {}
    for i, move in ipairs(moves) do
      rows[i] = { move = move, row = lists()[kind][move] or EMPTY, split = splitRows()[kind][move] }
    end
    out[kind] = rows
  end
  byMode[mode] = out
  return out
end
Teachables.rowsFor = rowsFor

-- The list `species` (or its `form`) carries for `kind` under `mode`, from
-- the ROM's `rom`: the ROM's moves less the dropped ones, then the added
-- ones.  `known(move)` (optional) leaves out a move the game lacks.  For a
-- form the species' rows count too, and the form's own row wins.
-- Whether row `r` adds the move to `species` (its form's `key`, if any),
-- and whether it drops it.
local function decide(r, species, key)
  local sp = r.split
  local add, drop = r.row.add[species], r.row.drop[species]
  if sp and sp.drop[species] then add = false end
  if key then
    if sp and sp.add[key] then add, drop = true, false end
    if sp and sp.drop[key] then add = false end
    if r.row.add[key] then add, drop = true, false end
    if r.row.drop[key] then add, drop = false, true end
  end
  return add, drop
end

function Teachables.listFor(kind, species, rom, mode, known, form)
  local out, have = {}, {}
  local rows = rowsFor(mode)[kind]
  local key = form and Teachables.formKey(species, form)
  local dropped, added = {}, {}
  for _, r in ipairs(rows) do
    local add, drop = decide(r, species, key)
    if drop then dropped[r.move] = true end
    if add then added[r.move] = true end
  end
  for _, move in ipairs(rom or {}) do
    if not dropped[move] and not have[move] then out[#out + 1] = move; have[move] = true end
  end
  for _, r in ipairs(rows) do
    if added[r.move] and not have[r.move] and (not known or known(r.move)) then
      out[#out + 1] = r.move
      have[r.move] = true
    end
  end
  return out
end

-- Whether `species` learning `move` by `kind` is ours (decision 7).
function Teachables.ours(kind, move, species)
  local row = lists()[kind] and lists()[kind][move]
  return row and row.ours[species] or false
end

-- ------------------------------------------------------------ the game

Teachables.state = {
  rom = setmetatable({}, { __mode = "k" }),   -- def -> { field -> the ROM's list }
  mine = setmetatable({}, { __mode = "k" }),  -- def -> { field -> set of moves added here }
  forms = setmetatable({}, { __mode = "k" }), -- a form's def -> { species, form }
  mode = "polished",
  known = nil,
}

-- Writes `kind`'s list of `species` on `def` for `mode`.  The ROM's list is
-- what the record carried the first time; a move another module put on the
-- list since (not the ROM's, not added here) stays at the end.
local function settle(def, species, mode, known, form)
  local st = Teachables.state
  local rom = st.rom[def]
  if not rom then
    rom = {}
    for _, kind in ipairs(Teachables.KINDS) do
      local field = Teachables.FIELD[kind]
      local list = {}
      for i, m in ipairs(rawget(def, field) or {}) do list[i] = m end
      rom[field] = list
    end
    st.rom[def] = rom
  end
  local mine = st.mine[def] or {}
  st.mine[def] = mine
  for _, kind in ipairs(Teachables.KINDS) do
    local field = Teachables.FIELD[kind]
    local romList = rom[field]
    local romSet, before = set(romList), mine[field] or {}
    local foreign = {}
    for _, m in ipairs(rawget(def, field) or {}) do
      if not romSet[m] and not before[m] then foreign[#foreign + 1] = m end
    end
    local list = Teachables.listFor(kind, species, romList, mode, known, form)
    -- A foreign move a row also adds (Pikachu's Surf, PikachuForms' and
    -- HM03's under GLEAMING) stays foreign, so a later sync to a mode
    -- without the row keeps it.
    local added, have, foreignSet = {}, set(list), set(foreign)
    for _, m in ipairs(list) do if not romSet[m] and not foreignSet[m] then added[m] = true end end
    for _, m in ipairs(foreign) do
      if not have[m] then list[#list + 1] = m; have[m] = true end
    end
    mine[field] = added
    def[field] = list
  end
end

-- Every species of `data` (the engine's game data) to `mode`.
function Teachables.sync(data, mode)
  local st = Teachables.state
  st.mode = mode == "gleaming" and "gleaming" or "polished"
  local moves = data and data.moves
  local function known(move) return not moves or moves[move] ~= nil end
  st.known = known
  local n = 0
  for species, def in pairs((data and data.pokemon) or {}) do
    if type(def) == "table" and type(rawget(def, "tmhm")) == "table" then
      settle(def, species, st.mode, known)
      n = n + 1
    end
  end
  for def, f in pairs(st.forms) do settle(def, f.species, st.mode, known, f.form) end
  return n
end

-- A form's record with lists of its own (Forms.def): written now for the
-- mode in use, and again on every sync.
function Teachables.trackForm(def, species, form)
  if type(def) ~= "table" or type(rawget(def, "tmhm")) ~= "table" then return end
  local st = Teachables.state
  st.forms[def] = { species = species, form = form }
  settle(def, species, st.mode, st.known, form)
end

-- The record whose lists `mon` learns from: its form's, when the form has
-- lists of its own, else its species' (from `pokemon`, the game's species
-- table, or the one a screen reads).
function Teachables.defFor(pokemon, mon)
  if type(mon) ~= "table" then return nil end
  local base = pokemon and pokemon[mon.species]
  local okF, Forms = pcall(require, PREFIX .. "Forms")
  local form = okF and Forms.of and Forms.of(mon)
  if form then
    local def = Forms.def(nil, mon.species, form)
    if def and type(rawget(def, "tmhm")) == "table" then return def end
  end
  return base
end

-- Whether `mon` learns `move` from `field`'s list ("tmhm", "tutorMoves").
function Teachables.learns(pokemon, mon, move, field)
  local def = Teachables.defFor(pokemon, mon)
  for _, m in ipairs((def and def[field or "tmhm"]) or {}) do
    if m == move then return true end
  end
  return false
end

-- The engine's two teaching screens read the species' list: the bag's TM
-- (PackMenu:openTeachParty's party, `game.data.pokemon[species].tmhm`) and
-- the world's tutors (MoveTutor:picked, its species view).  For a mon whose
-- form has lists of its own, each reads the form's record instead.
local function formDef(mon)
  local def = Teachables.defFor(nil, mon)
  if def and rawget(def, "form") then return def end
  return nil
end

function Teachables.patch(Patch, PackMenu, MoveTutor, Forms)
  local open = Patch.original(PackMenu, "openTeachParty")
  Patch.wrap(PackMenu, "openTeachParty", function(self, row, ...)
    local a, b = open(self, row, ...)
    local game = self.game
    local menu = game and game.stack and game.stack:top()
    local choose = menu and menu.tmhm and menu.onChoose
    if choose then
      menu.onChoose = function(slot, mon, ...)
        local def = formDef(mon)
        if not (def and game.data) then return choose(slot, mon, ...) end
        local data = game.data
        game.data = Forms.proxy(data, mon.species, def)
        local ok, r1, r2 = pcall(choose, slot, mon, ...)
        game.data = data
        if not ok then error(r1, 0) end
        return r1, r2
      end
    end
    return a, b
  end)
  local picked = Patch.original(MoveTutor, "picked")
  Patch.wrap(MoveTutor, "picked", function(self, mon, ...)
    local def = formDef(mon)
    if not def then return picked(self, mon, ...) end
    local list = {}
    for _, m in ipairs(def.tmhm or {}) do list[#list + 1] = m end
    for _, m in ipairs(def.tutorMoves or {}) do list[#list + 1] = m end
    local view = self.view
    self.view = setmetatable({ [mon.species] = { tmhm = list } }, { __index = view })
    local ok, r1, r2 = pcall(picked, self, mon, ...)
    self.view = view
    if not ok then error(r1, 0) end
    return r1, r2
  end)
end

function Teachables.apply(mod, Options, Log)
  local function sync(save)
    local data = mod.game and mod.game.data
    return Teachables.sync(data, Options.get(save, "movesets"))
  end
  mod.events:on("save.loaded", function(p) sync(p and p.save) end)
  mod.events:on("save.created", function(p) sync(p and p.save) end)
  mod.events:on("game.ready", function() sync(mod.game and mod.game.save) end)
  -- MOVESETS already has EarlyMoves' hook: both run.
  local before = Options.CHANGED.movesets
  Options.CHANGED.movesets = function(save, ...)
    if before then before(save, ...) end
    sync(save)
  end
  local n = 0
  if mod.game and mod.game.data then n = sync(mod.game.save) end
  if Log then
    Log.say("teachables: %d new TMs, %d new tutor moves, %d species synced (%s)",
      #Teachables.machines(), #Teachables.tutors(), n, Teachables.state.mode)
  end
end

return Teachables
