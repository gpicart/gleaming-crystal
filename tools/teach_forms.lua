-- Splits the cart's TM, tutor and egg rows between a species and its
-- regional forms (cart/runtime/teachables/FormSplit.lua; Teachables.SPLIT).
--
--   luajit tools/teach_forms.lua LEARNSETS_TS CACHE > cart/runtime/teachables/FormSplit.lua
--
-- LEARNSETS_TS is Pokemon Showdown's data/learnsets.ts (fetched by hand,
-- never committed; see tools/teach_draft.lua), CACHE the cart's Polished
-- cache.  The drafts of the data files count a species' regional forms with
-- it (a form used to read its species' lists), so a row can give a move to
-- a whole species for one form's sake.  Now that a form has lists of its
-- own (Forms.def), this splits each row, for every species with a regional
-- form the newer games know:
--
--   * the plain species does not take the row when the row is not ours and
--     the plain species never learned the move that way in any generation
--     (by TM or tutor, codes "nM", "nT", for TM and tutor rows; by egg,
--     "nE", for egg rows) while one of its forms did: `drop` the species;
--   * a form learns the move when it learned it that way in any generation
--     and does not have it already (its ROM list) nor through the species'
--     row: `add` the form;
--   * a form that never learned it does not take the species' row (when it
--     is not ours): `drop` the form.  A form's ROM list is never cut.
--
-- Forms the newer games do not have (red Gyarados, armored Mewtwo, the
-- three-segment Dudunsparce) follow their species.
package.path = "./?.lua;./?/init.lua;" .. package.path
local Teachables = require("cart.runtime.Teachables")

local tsPath, root = arg[1], arg[2]
if not (tsPath and root) then
  io.stderr:write("usage: luajit tools/teach_forms.lua LEARNSETS_TS CACHE\n")
  os.exit(2)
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

-- learnsets.ts, as tools/teach_draft.lua reads it.
local function readLearnsets(path)
  local out = {}
  local cur, inside
  for line in io.lines(path) do
    local name = line:match("^\t(%w+): {")
    if name then
      cur, inside = {}, false
      out[name] = cur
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
  return out
end
local learnsets = readLearnsets(tsPath)

local function sid(id) return (id:lower():gsub("[^a-z0-9]", "")) end
local MOVE_ID = { PSYCHIC_M = "psychic", DAZZLINGLEAM = "dazzlinggleam" }
local function moveSid(id) return MOVE_ID[id] or sid(id) end
local FORM_SUFFIX = {
  ALOLAN_FORM = { "alola" }, GALARIAN_FORM = { "galar" }, HISUIAN_FORM = { "hisui" },
  PALDEAN_FORM = { "paldea", "paldeacombat" }, TAUROS_PALDEAN_FIRE_FORM = { "paldeablaze" },
  TAUROS_PALDEAN_WATER_FORM = { "paldeaaqua" }, URSALUNA_BLOODMOON_FORM = { "bloodmoon" },
}
local LETTERS = { TM = "MT", TUTOR = "MT", EGG = "E" }

-- Whether `set` ever learned `move` by one of `letters`.
local function ever(set, move, letters)
  for _, c in ipairs((set or {})[moveSid(move)] or {}) do
    if letters:find(c:sub(2, 2), 1, true) then return true end
  end
  return false
end
local function has(list, move)
  for _, m in ipairs(list or {}) do if m == move then return true end end
  return false
end

-- The species' regional forms with lists of their own that the data know.
local function formsOf(id, def)
  local forms = {}
  for form, rec in pairs(def.forms or {}) do
    if type(rec) == "table" and type(rec.tmhm) == "table" and FORM_SUFFIX[form] then
      local sets = {}
      for _, suffix in ipairs(FORM_SUFFIX[form]) do
        if learnsets[sid(id) .. suffix] then sets[#sets + 1] = learnsets[sid(id) .. suffix] end
      end
      if #sets > 0 then forms[#forms + 1] = { name = form, rec = rec, sets = sets } end
    end
  end
  table.sort(forms, function(a, b) return a.name < b.name end)
  return forms
end
local withForms = {}
for id, def in pairs(pokemon) do
  if type(def) == "table" and def.tmhm and id ~= "EGG" then
    local forms = formsOf(id, def)
    if #forms > 0 then withForms[#withForms + 1] = { id = id, forms = forms } end
  end
end
table.sort(withForms, function(a, b) return a.id < b.id end)

local counts = { add = 0, drop = 0, plain = 0 }
-- One species' split of `move`'s `row`, into `add` and `drop`.
local function splitSpecies(sp, row, move, field, letters, add, drop)
  local spAdd, ours = row.add[sp.id], row.ours[sp.id]
  local formEver, anyForm = {}, false
  for i, f in ipairs(sp.forms) do
    for _, set in ipairs(f.sets) do formEver[i] = formEver[i] or ever(set, move, letters) end
    anyForm = anyForm or formEver[i]
  end
  local plainDrop = spAdd and not ours and anyForm and not ever(learnsets[sid(sp.id)], move, letters)
  if plainDrop then drop[#drop + 1] = sp.id; counts.plain = counts.plain + 1 end
  local inherits = spAdd and not plainDrop
  for i, f in ipairs(sp.forms) do
    local key = Teachables.formKey(sp.id, f.name)
    local rom = has(f.rec[field], move)
    if formEver[i] and not inherits and not rom then
      add[#add + 1] = key
      counts.add = counts.add + 1
    elseif not formEver[i] and inherits and not ours and not rom then
      drop[#drop + 1] = key
      counts.drop = counts.drop + 1
    end
  end
end

local out = {}
for _, kind in ipairs(Teachables.KINDS) do
  local field, letters = Teachables.FIELD[kind], LETTERS[kind]
  local rows = Teachables.lists()[kind]
  local moves = {}
  for move in pairs(rows) do moves[#moves + 1] = move end
  table.sort(moves)
  out[kind] = {}
  for _, move in ipairs(moves) do
    local row = rows[move]
    local add, drop = {}, {}
    for _, sp in ipairs(withForms) do splitSpecies(sp, row, move, field, letters, add, drop) end
    if #add > 0 or #drop > 0 then out[kind][move] = { add = add, drop = drop } end
  end
end

local function list(name, ids)
  if #ids == 0 then return end
  io.write(("      %s = {\n"):format(name))
  local line = "        "
  for _, id in ipairs(ids) do
    local item = ('"%s", '):format(id)
    if #line + #item > 80 then io.write((line:gsub("%s+$", "")) .. "\n") line = "        " end
    line = line .. item
  end
  io.write((line:gsub("%s+$", "")) .. "\n")
  io.write("      },\n")
end

io.write([[
-- Made by tools/teach_forms.lua from Pokemon Showdown's learnsets and the
-- rows of the other files here (Teachables.SPLIT): each row split between a
-- species and its regional forms.  Do not edit by hand; run the tool again
-- after a data file changes.
--   * a plain species in `drop`: only its form learns the move;
--   * a form ("SPECIES/FORM") in `add`: it learns the move;
--   * a form in `drop`: it does not take its species' row.
return {
]])
for _, kind in ipairs(Teachables.KINDS) do
  io.write(("  %s = {\n"):format(kind))
  local moves = {}
  for move in pairs(out[kind]) do moves[#moves + 1] = move end
  table.sort(moves)
  for _, move in ipairs(moves) do
    io.write(("    %s = {\n"):format(move))
    list("add", out[kind][move].add)
    list("drop", out[kind][move].drop)
    io.write("    },\n")
  end
  io.write("  },\n")
end
io.write("}\n")
io.stderr:write(("forms: %d form gains, %d form rows not taken, %d species rows left to their forms\n")
  :format(counts.add, counts.drop, counts.plain))
