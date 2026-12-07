-- Who learns what by TM, tutor and egg, against the ROM
-- (docs/dev/tm-tutor-egg-plan.md, PR 1; cart/runtime/Teachables.lua).
--
--   luajit tools/teach_report.lua [CACHE]
--
-- CACHE is the cart's Polished cache (as tools/learnset_report.lua's);
-- POKEPORT_POLISHED_CACHE when left out.  Prints Markdown:
--   * the cart's new TMs and tutor moves;
--   * per move, who gains it and who loses it under MOVESETS GLEAMING
--     against the ROM, each gain the newer games do not give marked "ours";
--   * per evolution line, the moves the level-up audit took out of its
--     lists (the ROM's level-up moves no stage learns by level any more)
--     that no stage can learn by TM, HM, tutor or egg either: the moves
--     the egg lists (the plan's PR 5) are for.
-- The output is committed as docs/dev/teachables/report.md by each PR of
-- the plan that changes the data.
package.path = "./?.lua;./?/init.lua;" .. package.path
local EarlyMoves = require("cart.runtime.EarlyMoves")
local NewMoves = require("cart.runtime.NewMoves")
local Teachables = require("cart.runtime.Teachables")
local Batches = require("cart.runtime.learnsets.Batches")

local root = arg[1] or os.getenv("POKEPORT_POLISHED_CACHE")
if not root then
  io.stderr:write("usage: luajit tools/teach_report.lua CACHE (or set POKEPORT_POLISHED_CACHE)\n")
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
local moves, pokemon = load("moves"), load("pokemon")
NewMoves.extend(moves)

local function name(move) return moves[move] and moves[move].name or move end
local function known(move) return moves[move] ~= nil end
local function speciesName(id) return pokemon[id] and pokemon[id].name or id end

local species = {}
for id, mon in pairs(pokemon) do
  if type(mon) == "table" and mon.tmhm and id ~= "EGG" then species[#species + 1] = id end
end
table.sort(species, function(a, b) return pokemon[a].index < pokemon[b].index end)

-- The ROM's and GLEAMING's list of each kind, per species.
local lists = {}
for _, id in ipairs(species) do
  local mon = pokemon[id]
  local out = {}
  for _, kind in ipairs(Teachables.KINDS) do
    local field = Teachables.FIELD[kind]
    local rom = {}
    for _, m in ipairs(mon[field] or {}) do if known(m) then rom[#rom + 1] = m end end
    out[kind] = { rom = rom, gleaming = Teachables.listFor(kind, id, rom, "gleaming", known) }
  end
  lists[id] = out
end

local function asSet(list)
  local s = {}
  for _, v in ipairs(list or {}) do s[v] = true end
  return s
end

print("# Who learns what by TM, tutor and egg")
print()
print("Made by `tools/teach_report.lua` from Polished 3.2.3's cache, with the cart's own moves"
  .. " (`cart/runtime/NewMoves.lua`) and lists (`cart/runtime/Teachables.lua`).  Plan:"
  .. " `docs/dev/tm-tutor-egg-plan.md`.  \"Ours\" marks a Pokemon the newer games do not give the move.")

-- The new TMs and tutor moves.
print()
print("## The cart's new TMs and tutor moves")
print()
print("| | Move | Type | Learners | Ours |")
print("|---|---|---|---|---|")
local function countOf(kind, move)
  local row = Teachables.lists()[kind][move]
  if not row then return 0, 0 end
  local n, o = 0, 0
  for _ in pairs(row.add) do n = n + 1 end
  for _ in pairs(row.ours) do o = o + 1 end
  return n, o
end
for _, m in ipairs(Teachables.machines()) do
  local n, o = countOf("TM", m.move)
  print(("| %s | %s%s | %s | %d | %d |"):format(m.label, name(m.move), m.ours and " (ours)" or "",
    moves[m.move] and moves[m.move].type or "?", n, o))
end
for _, t in ipairs(Teachables.tutors()) do
  local n, o = countOf("TUTOR", t.move)
  print(("| Tutor (%s's badge) | %s%s | %s | %d | %d |"):format(t.leader:sub(1, 1) .. t.leader:sub(2):lower(),
    name(t.move), t.ours and " (ours)" or "", moves[t.move] and moves[t.move].type or "?", n, o))
end

-- Per move: gains and losses.
local KIND_NAMES = { TM = "TMs and HMs", TUTOR = "Tutor moves", EGG = "Egg moves" }
local totals = {}
print()
print("## Changes against the ROM, by move")
for _, kind in ipairs(Teachables.KINDS) do
  local byMove = {}
  for _, id in ipairs(species) do
    local rom, gl = asSet(lists[id][kind].rom), asSet(lists[id][kind].gleaming)
    for m in pairs(gl) do
      if not rom[m] then
        byMove[m] = byMove[m] or { gain = {}, loss = {} }
        local label = speciesName(id) .. (Teachables.ours(kind, m, id) and " (ours)" or "")
        table.insert(byMove[m].gain, label)
      end
    end
    for m in pairs(rom) do
      if not gl[m] then
        byMove[m] = byMove[m] or { gain = {}, loss = {} }
        table.insert(byMove[m].loss, speciesName(id))
      end
    end
  end
  local ms = {}
  for m in pairs(byMove) do ms[#ms + 1] = m end
  table.sort(ms, function(a, b) return name(a) < name(b) end)
  local gains, losses = 0, 0
  print()
  print("### " .. KIND_NAMES[kind])
  print()
  if #ms == 0 then
    print("No change.")
  else
    print("| Move | Gains | Loses |")
    print("|---|---|---|")
    for _, m in ipairs(ms) do
      local row = byMove[m]
      gains, losses = gains + #row.gain, losses + #row.loss
      print(("| %s | %s | %s |"):format(name(m) .. (Teachables.isNew(kind, m) and " (new)" or ""),
        #row.gain > 0 and (#row.gain .. ": " .. table.concat(row.gain, ", ")) or "",
        #row.loss > 0 and (#row.loss .. ": " .. table.concat(row.loss, ", ")) or ""))
    end
  end
  totals[kind] = { gains = gains, losses = losses, moves = #ms }
end

-- Per line: the moves the level-up audit left nowhere.
local lines = Batches.lines(pokemon)
local function levelSet(id, gleaming)
  local mon = pokemon[id]
  local rows = {}
  for _, r in ipairs(mon.levelMoves or {}) do
    if known(r.move) then rows[#rows + 1] = { level = math.max(1, r.level), move = r.move } end
  end
  if gleaming then rows = EarlyMoves.gleamingRows(rows, moves, id, nil) end
  local s = {}
  for _, r in ipairs(rows) do s[r.move] = true end
  return s
end
print()
print("## Moves the level-up audit left with no way to be learned")
print()
print("Per evolution line: a move some stage learned by level in the ROM that no stage learns by level under"
  .. " MOVESETS GLEAMING, nor by TM, HM, tutor or egg.  Forms read their species' lists and are not"
  .. " counted apart.  Damaging moves show their power.")
print()
print("| Line | Moves |")
print("|---|---|")
local leftLines, leftMoves = 0, 0
for _, line in ipairs(lines) do
  local romLevel, glLevel, teach = {}, {}, {}
  for _, id in ipairs(line.species) do
    if lists[id] then
      for m in pairs(levelSet(id, false)) do romLevel[m] = true end
      for m in pairs(levelSet(id, true)) do glLevel[m] = true end
      for _, kind in ipairs(Teachables.KINDS) do
        for _, m in ipairs(lists[id][kind].gleaming) do teach[m] = true end
      end
    end
  end
  local left = {}
  for m in pairs(romLevel) do
    if not glLevel[m] and not teach[m] then left[#left + 1] = m end
  end
  table.sort(left, function(a, b) return name(a) < name(b) end)
  if #left > 0 then
    leftLines, leftMoves = leftLines + 1, leftMoves + #left
    local shown = {}
    for i, m in ipairs(left) do
      local p = moves[m] and tonumber(moves[m].power) or 0
      shown[i] = name(m) .. (p > 1 and (" " .. p) or "")
    end
    local names = {}
    for i, id in ipairs(line.species) do names[i] = speciesName(id) end
    print(("| %s | %s |"):format(table.concat(names, ", "), table.concat(shown, ", ")))
  end
end

print()
print("## Totals")
print()
for _, kind in ipairs(Teachables.KINDS) do
  local t = totals[kind]
  print(("- %s: %d moves changed, %d gains, %d losses."):format(KIND_NAMES[kind], t.moves, t.gains, t.losses))
end
print(("- Left with no way to be learned: %d moves over %d lines."):format(leftMoves, leftLines))
