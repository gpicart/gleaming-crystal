-- The learnset audit's report (docs/dev/learnset-audit-plan.md, PR 1):
-- every evolution line in its batch, and every fully evolved Pokemon's
-- level-up list checked against its role and the plan's rules, the ROM's
-- list next to the one MOVESETS GLEAMING gives it.
--
--   luajit tools/learnset_report.lua [CACHE] [--detail KEY,KEY|--detail all]
--                                    [--batch A..E]
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated); POKEPORT_POLISHED_CACHE when left
-- out.  Prints Markdown: the batches, the counts, one row per fully evolved
-- list, then the details (both lists, the rows that changed, the last four
-- moves at levels 10 to 65) for the lists the cart writes itself and any
-- named with --detail.  --batch keeps the lines and lists of one batch.
-- The output is committed under docs/dev/learnsets/ by each batch's PR.
package.path = "./?.lua;./?/init.lua;" .. package.path
local EarlyMoves = require("cart.runtime.EarlyMoves")
local Learnsets = require("cart.runtime.Learnsets")
local NewMoves = require("cart.runtime.NewMoves")
local Checks = require("cart.runtime.learnsets.Checks")
local Batches = require("cart.runtime.learnsets.Batches")
local Roles = require("cart.runtime.learnsets.Roles")

local root, detail, onlyBatch = nil, {}, nil
local i = 1
while arg[i] do
  local a = arg[i]
  if a == "--detail" then
    for k in (arg[i + 1] or ""):gmatch("[^,]+") do detail[k] = true end
    i = i + 2
  elseif a == "--batch" then
    onlyBatch = arg[i + 1]
    i = i + 2
  else
    root = a
    i = i + 1
  end
end
root = root or os.getenv("POKEPORT_POLISHED_CACHE")
if not root then
  io.stderr:write("usage: luajit tools/learnset_report.lua CACHE (or set POKEPORT_POLISHED_CACHE)\n")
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
local encounters, maps, landmarks = load("encounters"), load("maps"), load("landmarks")
NewMoves.extend(moves)

local function romRows(species, form)
  local mon = pokemon[species]
  local rec = form and mon and mon.forms and mon.forms[form] or mon
  local out = {}
  for _, r in ipairs(rec and rec.levelMoves or {}) do
    if moves[r.move] then out[#out + 1] = { level = math.max(1, r.level), move = r.move } end
  end
  return out, rec
end
local function gleamingRows(species, form)
  return EarlyMoves.gleamingRows((romRows(species, form)), moves, species, form)
end
local function rowsText(rows)
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = r.level .. " " .. r.move end
  return table.concat(out, ", ")
end
local function codes(problems)
  local seen, out = {}, {}
  for _, p in ipairs(problems) do
    if not seen[p.code] then seen[p.code] = true out[#out + 1] = p.code end
  end
  return #out > 0 and table.concat(out, " ") or "ok"
end

-- The batches.
local lines = Batches.assign(Batches.lines(pokemon), Batches.firstSeen(encounters, maps, landmarks))
local batchOf = {}
for _, line in ipairs(lines) do
  for _, id in ipairs(line.species) do batchOf[id] = line.batch end
end
local NAMES = {
  A = "Johto, early (0 or 1 badge)", B = "Johto, middle (2 to 4 badges)", C = "Johto, late (5 badges to the League)",
  D = "Kanto and the islands", E = "Legendaries, and lines not met in the wild",
}
local function printBatches()
  print("# Learnset audit report")
  print()
  print("Made by `tools/learnset_report.lua` from Polished 3.2.3's cache, with the cart's own moves"
    .. " (`cart/runtime/NewMoves.lua`) and lists (`cart/runtime/Learnsets.lua`).  Plan:"
    .. " `docs/dev/learnset-audit-plan.md`.")
  print()
  print("## Batches")
  print()
  print("Each line goes in the batch of the place it is first met in the wild (`cart/runtime/learnsets/Batches.lua`:"
    .. " the badges each landmark needs, read by hand, and what water, the rods, Headbutt and Rock Smash need).")
  for _, letter in ipairs({ "A", "B", "C", "D", "E" }) do
    if not onlyBatch or onlyBatch == letter then
      local n = 0
      for _, line in ipairs(lines) do if line.batch == letter then n = n + 1 end end
      print()
      print(("### %s: %s, %d lines"):format(letter, NAMES[letter], n))
      print()
      print("| Line | First met | Badges |")
      print("|---|---|---|")
      for _, line in ipairs(lines) do
        if line.batch == letter then
          print(("| %s | %s | %s |"):format(table.concat(line.species, ", "), line.map or "not in the wild",
            line.stage and (line.stage >= Batches.KANTO and (line.stage == Batches.KANTO and "Kanto" or "islands")
              or tostring(line.stage)) or ""))
        end
      end
    end
  end

end

local function checkLists()
  -- The fully evolved lists.
  local keys = {}
  for k in pairs(Roles) do keys[#keys + 1] = k end
  local function order(k)
    local species, form = k:match("^(.-)/(.+)$")
    species = species or k
    return (pokemon[species] and pokemon[species].index or 9999) * 100 + (form and 1 or 0), k
  end
  table.sort(keys, function(a, b)
    local ia, ka = order(a)
    local ib, kb = order(b)
    if ia ~= ib then return ia < ib end
    return ka < kb
  end)

  local results, totals = {}, { rom = {}, gleaming = {} }
  for _, k in ipairs(keys) do
    local species, form = k:match("^(.-)/(.+)$")
    species = species or k
    if pokemon[species] and (not onlyBatch or batchOf[species] == onlyBatch) then
      local rom, rec = romRows(species, form)
      local ours = gleamingRows(species, form)
      local types = rec and rec.types or pokemon[species].types
      local info = Roles[k]
      local pr, pg = Checks.all(rom, info, types, moves), Checks.all(ours, info, types, moves)
      local function count(t, problems)
        local seen = {}
        for _, p in ipairs(problems) do
          if not seen[p.code] then seen[p.code] = true t[p.code] = (t[p.code] or 0) + 1 end
        end
      end
      count(totals.rom, pr)
      count(totals.gleaming, pg)
      -- The rows that differ (level and move) from the ROM's.
      local romSet, ourSet, changed = {}, {}, 0
      for _, r in ipairs(rom) do romSet[r.level .. ":" .. r.move] = true end
      for _, r in ipairs(ours) do
        ourSet[r.level .. ":" .. r.move] = true
        if not romSet[r.level .. ":" .. r.move] then changed = changed + 1 end
      end
      for _, r in ipairs(rom) do if not ourSet[r.level .. ":" .. r.move] then changed = changed + 1 end end
      results[#results + 1] = { key = k, species = species, form = form, info = info, rom = rom, ours = ours,
        pr = pr, pg = pg, changed = changed, written = Learnsets.replaces(species, form), batch = batchOf[species] }
    end
  end

  return results, totals
end

local results, totals = checkLists()

local function printLists()
  print()
  print("## Fully evolved lists")
  print()
  print("The role and side are `cart/runtime/learnsets/Roles.lua`'s.  The checks"
    .. " (`cart/runtime/learnsets/Checks.lua`):")
  print()
  print("- `STAB_EARLY`, `STAB_MID`, `STAB_STRONG`: a move of its type on its side by 15, of 60+ by 32, of 90+ by 55"
    .. " (attackers and set-up).")
  print("- `COVERAGE`, `UTILITY`: a 60+ move of another type on its side; a status move after level 1.")
  print("- `SETUP`: its set-up move by 45.  `RECOVERY`, `STATUS`, `STAB_RELIABLE`: a defensive Pokemon's.  "
    .. "`SUPPORT_EARLY`, `ATTACK`: a support Pokemon's (a support move by 20, an attack of its type of 40+).")
  print("- `CURVE`: a move above 65 before 20, above 90 before 30, of 100+ before 45.  `SIZE`: 12 to 16 rows after"
    .. " level 1.  `CAP`: a row above 65.")
  print("- `SET_WEAK`, `SET_ONE_TYPE`, `SET_ROLE`: the last four moves at levels 10 to 65 (no attack of 60+ on its side"
    .. " from 30, four attacks of one type, a defensive or support Pokemon without its recovery or status at 65).")
  print()
  print("Lists with a problem, by check (ROM's list, then the one MOVESETS GLEAMING gives today):")
  print()
  print("| Check | ROM | GLEAMING |")
  print("|---|---|---|")
  local allCodes = {}
  for c in pairs(totals.rom) do allCodes[c] = true end
  for c in pairs(totals.gleaming) do allCodes[c] = true end
  local codeList = {}
  for c in pairs(allCodes) do codeList[#codeList + 1] = c end
  table.sort(codeList)
  for _, c in ipairs(codeList) do
    print(("| %s | %d | %d |"):format(c, totals.rom[c] or 0, totals.gleaming[c] or 0))
  end
  local clean = { rom = 0, gleaming = 0 }
  for _, r in ipairs(results) do
    if #r.pr == 0 then clean.rom = clean.rom + 1 end
    if #r.pg == 0 then clean.gleaming = clean.gleaming + 1 end
  end
  print(("| (no problem) | %d | %d |"):format(clean.rom, clean.gleaming))
  print()
  print(("%d lists."):format(#results))
  print()
  print("| List | Batch | Role | Side | ROM | GLEAMING | Rows changed |")
  print("|---|---|---|---|---|---|---|")
  for _, r in ipairs(results) do
    local role = r.info[1] .. (r.info[3] and (" " .. r.info[3]) or "")
    print(("| %s%s | %s | %s | %s | %s | %s | %d |"):format(r.key, r.written and " (ours)" or "", r.batch or "",
      role, r.info[2], codes(r.pr), codes(r.pg), r.changed))
  end

end

local function printDetails()
  -- The details.
  local any = false
  for _, r in ipairs(results) do
    if r.written or detail.all or detail[r.key] then
      if not any then
        print()
        print("## Details")
        any = true
      end
      print()
      print(("### %s (%s, %s)"):format(r.key, r.info[1], r.info[2]))
      print()
      print("- ROM: " .. rowsText(r.rom))
      print("- GLEAMING: " .. rowsText(r.ours))
      for _, p in ipairs(r.pg) do print(("- %s: %s"):format(p.code, p.text)) end
      print()
      print("| Level | Last four, ROM | Last four, GLEAMING |")
      print("|---|---|---|")
      for _, level in ipairs(Checks.LAST_FOUR_LEVELS) do
        print(("| %d | %s | %s |"):format(level, table.concat(Checks.lastFour(r.rom, level), " "),
          table.concat(Checks.lastFour(r.ours, level), " ")))
      end
    end
  end

end

local function label(species, form)
  return form and (species .. "/" .. form) or species
end
-- Which form of `before` evolves into which form of `after`, from the
-- evolution records: Galarian Meowth into Perrserker, Alolan Meowth into
-- Alolan Persian, plain Meowth into plain Persian.
local function stagePairs(before, after)
  local mon, out, seen = pokemon[before], {}, {}
  local function scan(evolutions, from)
    for _, evo in ipairs(evolutions or {}) do
      local k = tostring(from) .. ">" .. tostring(evo.formName)
      if evo.into == after and not seen[k] then seen[k] = true out[#out + 1] = { from, evo.formName } end
    end
  end
  scan(mon.evolutions, nil)
  for form, rec in pairs(mon.forms or {}) do scan(rec.evolutions, form) end
  table.sort(out, function(a, b) return (a[1] or "") < (b[1] or "") end)
  if #out == 0 then out[1] = { nil, nil } end
  return out
end

local function printStages()
  -- The lines' stage rule on the GLEAMING lists.
  local stageProblems = {}
  for _, line in ipairs(lines) do
    if not onlyBatch or line.batch == onlyBatch then
      for s = 2, #line.species do
        local after = line.species[s]
        local before = line.parent[after]
        for _, pair in ipairs(stagePairs(before, after)) do
          local from, into = pair[1], pair[2]
          for _, p in ipairs(Checks.stages(gleamingRows(before, from), gleamingRows(after, into))) do
            stageProblems[#stageProblems + 1] = ("%s after %s: %s"):format(label(after, into), label(before, from), p.text)
          end
        end
      end
    end
  end
  print()
  print("## A later stage learning a move earlier than the stage before it (GLEAMING)")
  print()
  if #stageProblems == 0 then print("None.") end
  for _, p in ipairs(stageProblems) do print("- " .. p) end

end

printBatches()
printLists()
printDetails()
printStages()
