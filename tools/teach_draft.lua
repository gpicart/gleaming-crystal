-- Drafts who learns a move by TM, tutor or egg from the newer games' data
-- (docs/dev/tm-tutor-egg-plan.md, decision 6): Pokemon Showdown's
-- data/learnsets.ts, fetched by hand and never committed.
--
--   curl -o /tmp/learnsets.ts \
--     https://raw.githubusercontent.com/smogon/pokemon-showdown/master/data/learnsets.ts
--   luajit tools/teach_draft.lua /tmp/learnsets.ts CACHE --tm LIQUIDATION
--                                [--tutor SIGNAL_BEAM] [--egg MOVE] ...
--
-- CACHE is the cart's Polished cache (as tools/learnset_report.lua's); it
-- gives the game's species.  Prints, per move, the species list ready for a
-- data file under cart/runtime/teachables/ (sorted by name), and to stderr
-- the species the data does not know.
--
-- The rule, per species S and move M: take the newest generation S has a
-- learnset in, but not newer than the last generation M is taught in (by
-- TM or tutor, codes "nM", "nT", for --tm and --tutor; the last it exists
-- in for --egg; a generation that taught it to only a few species does not
-- count, see below); S learns M when, in that generation, M is a TM or a tutor
-- move for S for --tm and --tutor, an egg move ("nE") for --egg.  So a
-- move the newest games no longer teach (Toxic, Return, Signal Beam) reads
-- the last games that taught it.  A species that did not exist yet in that
-- generation (Wyrdeer for Signal Beam's generation 7) answers as the stage
-- before it.
--
-- --diff prints, instead of the lists, per move the species that gain it
-- and the ones that lose it against the ROM's list in the cache (`tmhm`,
-- `tutorMoves`, `eggMoves`).
-- A species' regional forms in this game count with it: the cart's form
-- records read the species' lists (Forms.def), so a form that learns M
-- makes the species learn it, and the line says so on stderr.
package.path = "./?.lua;./?/init.lua;" .. package.path

local tsPath, root = arg[1], arg[2]
if not (tsPath and root) then
  io.stderr:write("usage: luajit tools/teach_draft.lua LEARNSETS_TS CACHE --tm MOVE [--tutor MOVE] [--egg MOVE]\n")
  os.exit(2)
end
local asked = {}
local diff = false
local i = 3
while arg[i] do
  if arg[i] == "--diff" then diff = true; i = i + 1 end
  if not arg[i] then break end
  local kind = ({ ["--tm"] = "tm", ["--tutor"] = "tutor", ["--egg"] = "egg" })[arg[i]]
  if not (kind and arg[i + 1]) then io.stderr:write("bad argument " .. arg[i] .. "\n") os.exit(2) end
  asked[#asked + 1] = { kind = kind, move = arg[i + 1] }
  i = i + 2
end

local function load(name)
  for _, dir in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(dir .. "/" .. name .. ".lua", "r")
    if f then f:close() return dofile(dir .. "/" .. name .. ".lua") end
  end
  io.stderr:write("no " .. name .. ".lua under " .. root .. "\n")
  os.exit(2)
end
local pokemon = load("pokemon")

-- learnsets.ts: one entry per line, "\tname: {", "\t\tlearnset: {",
-- "\t\t\tmove: [\"9M\", ...],".
local learnsets = {}
do
  local cur, inside
  for line in io.lines(tsPath) do
    local name = line:match("^\t(%w+): {")
    if name then
      cur, inside = {}, false
      learnsets[name] = cur
    elseif line:match("^\t\tlearnset: {") then
      inside = true
    elseif line:match("^\t\t}") then
      inside = false
    elseif inside and cur then
      local move, codes = line:match("^\t\t\t(%w+): %[(.*)%],?$")
      if move then
        local list = {}
        for code in codes:gmatch('"([^"]+)"') do list[#list + 1] = code end
        cur[move] = list
      end
    end
  end
end

local function sid(id) return (id:lower():gsub("[^a-z0-9]", "")) end
-- The game's move ids Showdown spells otherwise.
local MOVE_ID = { PSYCHIC_M = "psychic", DAZZLINGLEAM = "dazzlinggleam" }
local function moveSid(id) return MOVE_ID[id] or sid(id) end
-- The cart's form names, as Showdown's suffixes.
local FORM_SUFFIX = {
  ALOLAN_FORM = { "alola" }, GALARIAN_FORM = { "galar" }, HISUIAN_FORM = { "hisui" },
  PALDEAN_FORM = { "paldea", "paldeacombat" }, TAUROS_PALDEAN_FIRE_FORM = { "paldeablaze" },
  TAUROS_PALDEAN_WATER_FORM = { "paldeaaqua" }, URSALUNA_BLOODMOON_FORM = { "bloodmoon" },
}

-- A code counts for a generation when it is a learnset of that
-- generation's own games: by level, TM, tutor or egg ("L", "M", "T", "E").
-- The rest are not: "V" is a move carried over from the Virtual Console or
-- Let's Go ("8V" would make Pidgey a generation 8 species with nothing to
-- learn), "S" an event, "D" the Dream World, "R" a form's.
local function real(c) return ("LMTE"):find(c:sub(2, 2), 1, true) ~= nil end

local function newest(set)
  local g = 0
  for _, codes in pairs(set) do
    for _, c in ipairs(codes) do
      if real(c) then g = math.max(g, tonumber(c:sub(1, 1)) or 0) end
    end
  end
  return g
end

-- The newest generation, not after `g`, the learnset has anything in
-- (0 when none): a species left out of a generation's games (Pidgey in
-- Sword and Shield) reads the games before it.
local function genUpTo(set, g)
  local best = 0
  for _, codes in pairs(set) do
    for _, c in ipairs(codes) do
      local n = tonumber(c:sub(1, 1))
      if n and n <= g and real(c) then best = math.max(best, n) end
    end
  end
  return best
end

-- true / false, or nil when the species did not exist yet by the
-- generation read.
local function learns(set, move, lastGen, letters)
  local g = genUpTo(set, math.min(newest(set), lastGen))
  if g == 0 then return nil end
  for _, c in ipairs(set[move] or {}) do
    if tonumber(c:sub(1, 1)) == g and letters:find(c:sub(2, 2), 1, true) then return true end
  end
  return false
end

local species = {}
for id, def in pairs(pokemon) do
  if type(def) == "table" and def.tmhm and id ~= "EGG" then species[#species + 1] = id end
end
table.sort(species)

-- The stage before each species (its evolutions' `into`).
-- The regional forms' own evolutions are not in the species' records.
local prevo = {
  CLODSIRE = "WOOPER", CURSOLA = "CORSOLA", MR__RIME = "MR__MIME", OVERQWIL = "QWILFISH",
  PERRSERKER = "MEOWTH", SIRFETCH_D = "FARFETCH_D", SNEASLER = "SNEASEL",
}
for _, id in ipairs(species) do
  for _, evo in ipairs(pokemon[id].evolutions or {}) do
    if evo.into and not prevo[evo.into] then prevo[evo.into] = id end
  end
end

local FIELD = { tm = "tmhm", tutor = "tutorMoves", egg = "eggMoves" }

for _, a in ipairs(asked) do
  local move = moveSid(a.move)
  local letters = a.kind == "egg" and "E" or "MT"
  -- How many species learn the move each generation (by TM or tutor; for
  -- --egg, by any means): the generation read is the last whose count is at
  -- least half the move's best, so that a generation where a handful of
  -- species keep it (Let's Go's Cut, Double Team in generation 9) does not
  -- stand for the move.
  local count = {}
  for _, set in pairs(learnsets) do
    local seen = {}
    for _, c in ipairs(set[move] or {}) do
      local g = tonumber(c:sub(1, 1))
      local counts = a.kind == "egg" and real(c) or a.kind ~= "egg" and letters:find(c:sub(2, 2), 1, true)
      if g and not seen[g] and counts then
        seen[g] = true
        count[g] = (count[g] or 0) + 1
      end
    end
  end
  local peak, lastGen = 0, 0
  for _, n in pairs(count) do peak = math.max(peak, n) end
  for g, n in pairs(count) do
    if a.kind == "egg" then lastGen = math.max(lastGen, g)
    elseif n * 2 >= peak then lastGen = math.max(lastGen, g) end
  end
  if lastGen == 0 then io.stderr:write(a.move .. ": not in the data\n") end
  local answer = {}
  local function speciesLearns(id, depth)
    if answer[id] ~= nil then return answer[id] end
    local set = learnsets[sid(id)]
    if not set and depth == 0 then io.stderr:write(id .. ": not in the data\n") end
    local yes = set and learns(set, move, lastGen, letters)
    if yes == nil and set then
      if prevo[id] and depth < 3 then
        yes = speciesLearns(prevo[id], depth + 1)
        if depth == 0 then
          io.stderr:write(("%s %s: not in generation %d, as %s\n"):format(a.move, id, lastGen, prevo[id]))
        end
      else
        yes = false
      end
    end
    local forms = {}
    for form in pairs(pokemon[id].forms or {}) do
      for _, suffix in ipairs(FORM_SUFFIX[form] or {}) do
        local fset = learnsets[sid(id) .. suffix]
        if fset and learns(fset, move, lastGen, letters) and not yes then forms[#forms + 1] = form end
      end
    end
    if #forms > 0 and depth == 0 then
      io.stderr:write(("%s %s: from its form %s\n"):format(a.move, id, table.concat(forms, ", ")))
    end
    answer[id] = (yes or #forms > 0) and true or false
    return answer[id]
  end
  local out = {}
  for _, id in ipairs(species) do
    if speciesLearns(id, 0) then out[#out + 1] = id end
  end
  local function block(title, list)
    print(("-- %s%s (%s, generation %d): %d species"):format(a.move, title, a.kind, lastGen, #list))
    local line = "  "
    for _, id in ipairs(list) do
      local item = ('"%s", '):format(id)
      if #line + #item > 79 then print((line:gsub("%s+$", ""))) line = "  " end
      line = line .. item
    end
    if line:match("%S") then print((line:gsub("%s+$", ""))) end
  end
  if diff then
    local gain, lose = {}, {}
    for _, id in ipairs(species) do
      local rom = false
      for _, m in ipairs(pokemon[id][FIELD[a.kind]] or {}) do if m == a.move then rom = true end end
      if answer[id] and not rom then gain[#gain + 1] = id end
      if rom and not answer[id] then lose[#lose + 1] = id end
    end
    block(" add", gain)
    block(" drop", lose)
  else
    block("", out)
  end
end
