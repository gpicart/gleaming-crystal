-- Drafts who learns the ROM's 31 tutor moves (docs/dev/tm-tutor-egg-plan.md,
-- PR 4) from the newer games' data, as the differences against the ROM.
--
--   curl -o /tmp/learnsets.ts \
--     https://raw.githubusercontent.com/smogon/pokemon-showdown/master/data/learnsets.ts
--   curl -o /tmp/gen2.ts \
--     https://raw.githubusercontent.com/smogon/pokemon-showdown/master/data/mods/gen2/learnsets.ts
--   luajit tools/teach_tutors.lua /tmp/learnsets.ts /tmp/gen2.ts CACHE
--
-- Neither file is committed.  CACHE is the cart's Polished cache.  Prints
-- the TUTOR rows for cart/runtime/teachables/Tutors.lua (add and drop per
-- move) and, to stderr, a count per move.
--
-- Many of Polished's tutor moves are not taught in the newest games
-- (Counter, Zap Cannon, Headbutt, Seismic Toss), so "the newest game the
-- species is in" (tools/teach_draft.lua) would take them from almost
-- everyone.  The rule here, per move M and species S:
--   * M's teaching generations are those where at least 20 species learn
--     it as a TM or a tutor move (fewer is a stray event or Let's Go row);
--   * S's generation for M is the newest teaching generation in which S
--     has a learnset of its own (codes other than V, a transfer, and S, an
--     event);
--   * S learns M when it is a TM or tutor move for S in that generation;
--     a species in none of M's teaching generations keeps the ROM's answer.
-- A regional form counts for its species, as in tools/teach_draft.lua.
package.path = "./?.lua;./?/init.lua;" .. package.path

local tsPath, gen2Path, root = arg[1], arg[2], arg[3]
if not (tsPath and gen2Path and root) then
  io.stderr:write("usage: luajit tools/teach_tutors.lua LEARNSETS_TS GEN2_LEARNSETS_TS CACHE\n")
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
local pokemon, moves = load("pokemon"), load("moves")
local TutorMaster = require("cart.runtime.TutorMaster")

-- learnsets.ts: "\tname: {", "\t\tlearnset: {", "\t\t\tmove: [\"9M\", ...],".
-- From the gen 2 file only the generation 1 and 2 codes are read.
local learnsets = {}
local function read(path, oldOnly)
  local cur, inside
  for line in io.lines(path) do
    local name = line:match("^\t(%w+): {")
    if name then
      cur, inside = learnsets[name] or {}, false
      learnsets[name] = cur
    elseif line:match("^\t\tlearnset: {") then
      inside = true
    elseif line:match("^\t\t}") then
      inside = false
    elseif inside and cur then
      local move, codes = line:match("^\t\t\t(%w+): %[(.*)%],?$")
      if move then
        cur[move] = cur[move] or {}
        for code in codes:gmatch('"([^"]+)"') do
          if not oldOnly or code:match("^[12]") then table.insert(cur[move], code) end
        end
      end
    end
  end
end
read(tsPath)
read(gen2Path, true)

local function sid(id) return (id:lower():gsub("[^a-z0-9]", "")) end
local FORM_SUFFIX = {
  ALOLAN_FORM = { "alola" }, GALARIAN_FORM = { "galar" }, HISUIAN_FORM = { "hisui" },
  PALDEAN_FORM = { "paldea", "paldeacombat" }, TAUROS_PALDEAN_FIRE_FORM = { "paldeablaze" },
  TAUROS_PALDEAN_WATER_FORM = { "paldeaaqua" }, URSALUNA_BLOODMOON_FORM = { "bloodmoon" },
}
local MIN_TEACHERS = 20

local function present(set)
  local g = {}
  for _, codes in pairs(set) do
    for _, c in ipairs(codes) do
      if not c:sub(2, 2):match("[VS]") then g[tonumber(c:sub(1, 1)) or 0] = true end
    end
  end
  return g
end

-- true, false, or nil (no answer: S is in none of the teaching generations).
local function learns(set, move, teaching)
  local best = 0
  for g in pairs(present(set)) do
    if teaching[g] and g > best then best = g end
  end
  if best == 0 then return nil end
  for _, c in ipairs(set[move] or {}) do
    if tonumber(c:sub(1, 1)) == best and c:sub(2, 2):match("[MT]") then return true end
  end
  return false
end

local species = {}
for id, def in pairs(pokemon) do
  if type(def) == "table" and def.tmhm and id ~= "EGG" then species[#species + 1] = id end
end
table.sort(species)

-- The teaching generations of `move` (a Showdown id) and the last one.
local function teachingOf(move)
  local count = {}
  for _, set in pairs(learnsets) do
    local seen = {}
    for _, c in ipairs(set[move] or {}) do
      local g = c:sub(2, 2):match("[MT]") and tonumber(c:sub(1, 1))
      if g and not seen[g] then seen[g] = true; count[g] = (count[g] or 0) + 1 end
    end
  end
  local teaching, last = {}, 0
  for g, n in pairs(count) do
    if n >= MIN_TEACHERS then teaching[g] = true; last = math.max(last, g) end
  end
  return teaching, last
end

-- Whether species `id` learns `move` for tutor move `M`, by the rule above.
local function answer(id, M, move, teaching)
  local rom = false
  for _, m in ipairs(pokemon[id].tutorMoves or {}) do if m == M then rom = true end end
  local set = learnsets[sid(id)]
  local yes = set and learns(set, move, teaching)
  for form in pairs(pokemon[id].forms or {}) do
    for _, suffix in ipairs(FORM_SUFFIX[form] or {}) do
      local fset = learnsets[sid(id) .. suffix]
      if fset and learns(fset, move, teaching) then yes = true end
    end
  end
  if yes == nil then yes = rom end
  return rom, yes
end

local rows = {}
for _, t in ipairs(TutorMaster.MOVES) do
  if not t.cart then
    local M = t.move
    local move = sid(moves[M] and moves[M].name or M)
    local teaching, last = teachingOf(move)
    local add, drop = {}, {}
    for _, id in ipairs(species) do
      local rom, yes = answer(id, M, move, teaching)
      if yes and not rom then add[#add + 1] = id end
      if rom and not yes then drop[#drop + 1] = id end
    end
    rows[#rows + 1] = { move = M, last = last, add = add, drop = drop }
    io.stderr:write(("%s: generation %d, +%d -%d\n"):format(M, last, #add, #drop))
  end
end
table.sort(rows, function(a, b) return a.move < b.move end)

local function list(ids)
  local out, line = {}, "        "
  for _, id in ipairs(ids) do
    local item = ('"%s", '):format(id)
    if #line + #item > 79 then out[#out + 1] = (line:gsub("%s+$", "")) line = "        " end
    line = line .. item
  end
  if line:match("%S") then out[#out + 1] = (line:gsub("%s+$", "")) end
  return table.concat(out, "\n")
end
print("  TUTOR = {")
for _, r in ipairs(rows) do
  if #r.add + #r.drop > 0 then
    print(("    %s = { -- generation %d"):format(r.move, r.last))
    if #r.add > 0 then print("      add = {\n" .. list(r.add) .. "\n      },") end
    if #r.drop > 0 then print("      drop = {\n" .. list(r.drop) .. "\n      },") end
    print("    },")
  end
end
print("  },")
