-- Drafts the egg lists, line by line (docs/dev/tm-tutor-egg-plan.md, PR 5,
-- decision 8: egg moves are the line's alternate kit).
--
--   curl -o /tmp/learnsets.ts \
--     https://raw.githubusercontent.com/smogon/pokemon-showdown/master/data/learnsets.ts
--   luajit tools/egg_draft.lua /tmp/learnsets.ts CACHE [--lua]
--
-- CACHE is the cart's Polished cache (as tools/teach_report.lua's).  Prints
-- a Markdown review table, or with --lua the LINES rows of
-- cart/runtime/teachables/Eggs.lua (a draft: the file is edited by hand
-- after review).  The fetched data are never committed.
--
-- Per line (the species of an evolution line share one egg list, as in the
-- ROM; a stage whose ROM list is its own, as Sirfetch'd's, is a line of its
-- own):
--   * canon: the egg moves (code "nE") of the newest generation in which
--     the species has any, over the line's stages and their regional forms
--     (a form reads its species' lists), kept to the moves the game has.
--     The newest generation WITH egg moves, not the newest generation: Let's
--     Go has none, and Scarlet and Violet turned many egg moves into TMs
--     this game does not have.
--   * ours: the moves the level-up audit took out of the line that it can
--     learn no other way (teach_report's last table, after canon), less the
--     weak ones (JUNK, or bettered by a move of the same type and side the
--     line learns).
--   JUNK holds for canon's gains too.
--   * dropped (report only): the ROM's egg moves canon lacks.  Not applied.
-- The plan's level-up-only moves (decision 3) are never egg moves.
package.path = "./?.lua;./?/init.lua;" .. package.path
local EarlyMoves = require("cart.runtime.EarlyMoves")
local NewMoves = require("cart.runtime.NewMoves")
local Teachables = require("cart.runtime.Teachables")
local Batches = require("cart.runtime.learnsets.Batches")

local tsPath, root, asLua = arg[1], arg[2], arg[3] == "--lua"
if not (tsPath and root) then
  io.stderr:write("usage: luajit tools/egg_draft.lua LEARNSETS_TS CACHE [--lua]\n")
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

-- Decision 3: the mark of who learns them is the level-up list.
local LEVEL_ONLY = {
  WAVE_CRASH = true, LEAF_BLADE = true, POISON_FANG = true, SHADOW_SNEAK = true,
  MIRROR_SHOT = true, SPIRIT_BREAK = true, STRUGGLE_BUG = true, PIXIE_SLAP = true,
}
-- Too weak, or no use to a built Pokemon, to be worth an egg slot.
local JUNK = {}
for id in ([[RAGE FURY_STRIKES LEER TACKLE WRAP DOUBLESLAP SONICBOOM DRAGON_RAGE TELEPORT SPLASH
  DEFENSE_CURL PAY_DAY POISON_STING WATER_GUN SCRATCH PECK GUST ROCK_THROW MEGA_DRAIN STRING_SHOT
  SUPERSONIC FORESIGHT SWEET_KISS MINIMIZE SCARY_FACE FOCUS_ENERGY MEAN_LOOK GROWL TAIL_WHIP
  SAND_ATTACK SMOKESCREEN POUND EMBER THUNDERSHOCK CONFUSION ABSORB LICK ASTONISH VINE_WHIP
  POWDER_SNOW METAL_CLAW BUBBLE ACID LEECH_LIFE FURY_SWIPES FURY_ATTACK COMET_PUNCH BARRAGE
  SPIKE_CANNON TWINEEDLE DOUBLE_KICK BONEMERANG HARDEN WITHDRAW SHARPEN CONVERSION CONVERSION2
  LOCK_ON MIND_READER SKETCH METRONOME MIMIC DISABLE KINESIS FLASH SPITE SWEET_SCENT CHARM
  PURSUIT SCREECH STOMP BIND CLAMP CONSTRICT WING_ATTACK]]):gmatch("%S+") do JUNK[id] = true end

local function sid(id) return (id:lower():gsub("[^a-z0-9]", "")) end
local bySid = {}
for id in pairs(moves) do bySid[sid(id)] = id end
local ALIAS = { feintattack = "FAINT_ATTACK", psychic = "PSYCHIC_M", highjumpkick = "HI_JUMP_KICK",
  vicegrip = "VICE_GRIP", solarbeam = "SOLAR_BEAM", bubblebeam = "BUBBLE_BEAM", sandattack = "SAND_ATTACK",
  mudslap = "MUD_SLAP", lockon = "LOCK_ON", doubleslap = "DOUBLESLAP", furyswipes = "FURY_SWIPES" }
local function gameMove(s)
  local id = bySid[s]
  if not id and ALIAS[s] and moves[ALIAS[s]] then id = ALIAS[s] end
  return id
end

-- learnsets.ts: "\tname: {", "\t\tlearnset: {", "\t\t\tmove: [\"9E\", ...],".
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
local FORM_SUFFIX = {
  ALOLAN_FORM = { "alola" }, GALARIAN_FORM = { "galar" }, HISUIAN_FORM = { "hisui" },
  PALDEAN_FORM = { "paldea", "paldeacombat" }, TAUROS_PALDEAN_FIRE_FORM = { "paldeablaze" },
  TAUROS_PALDEAN_WATER_FORM = { "paldeaaqua" }, URSALUNA_BLOODMOON_FORM = { "bloodmoon" },
}
-- A species that is a regional form's own evolution takes that form's
-- egg moves (Showdown keeps them on the form).
local FROM_FORM = { SIRFETCH_D = "farfetchdgalar", OVERQWIL = "qwilfishhisui", SNEASLER = "sneaselhisui",
  PERRSERKER = "meowthgalar", OBSTAGOON = "zigzagoongalar", CURSOLA = "corsolagalar",
  MR__RIME = "mrmimegalar", RUNERIGUS = "yamaskgalar", CLODSIRE = "wooperpaldea" }

local function eggsOf(set, into)
  if not set then return end
  local g = 0
  for _, codes in pairs(set) do
    for _, c in ipairs(codes) do
      if c:sub(2, 2) == "E" then g = math.max(g, tonumber(c:sub(1, 1)) or 0) end
    end
  end
  for move, codes in pairs(set) do
    for _, c in ipairs(codes) do
      if tonumber(c:sub(1, 1)) == g and c:sub(2, 2) == "E" then
        local id = gameMove(move)
        if id and not LEVEL_ONLY[id] then into[id] = true end
      end
    end
  end
end
local function canonOf(id)
  local out = {}
  eggsOf(learnsets[sid(id)], out)
  for form in pairs(pokemon[id].forms or {}) do
    for _, suffix in ipairs(FORM_SUFFIX[form] or {}) do eggsOf(learnsets[sid(id) .. suffix], out) end
  end
  if FROM_FORM[id] then eggsOf(learnsets[FROM_FORM[id]], out) end
  return out
end

local function name(m) return moves[m] and moves[m].name or m end
local function known(m) return moves[m] ~= nil end
local function sortByName(list) table.sort(list, function(a, b) return name(a) < name(b) end) return list end
local function same(a, b) return table.concat(a or {}, ",") == table.concat(b or {}, ",") end

-- The groups: lines, a stage with its own ROM list split off.
local groups = {}
local function group(line)
  local main = { root = line.root, species = {} }
  groups[#groups + 1] = main
  local base = pokemon[line.root].eggMoves
  for _, id in ipairs(line.species) do
    if id ~= line.root and not same(pokemon[id].eggMoves, base) and #(pokemon[id].eggMoves or {}) > 0 then
      groups[#groups + 1] = { root = id, species = { id } }
    else
      table.insert(main.species, id)
    end
  end
end
for _, line in ipairs(Batches.lines(pokemon)) do group(line) end

local function levelSet(id, gleaming)
  local rows = {}
  for _, r in ipairs(pokemon[id].levelMoves or {}) do
    if known(r.move) then rows[#rows + 1] = { level = math.max(1, r.level), move = r.move } end
  end
  if gleaming then rows = EarlyMoves.gleamingRows(rows, moves, id, nil) end
  local s = {}
  for _, r in ipairs(rows) do s[r.move] = true end
  return s
end

local function draft(g)
  local rom = {}
  for _, m in ipairs(pokemon[g.root].eggMoves or {}) do if known(m) then rom[m] = true end end
  local canon = {}
  for _, id in ipairs(g.species) do for m in pairs(canonOf(id)) do canon[m] = true end end
  -- Everything the line learns under GLEAMING, egg canon included.
  local romLevel, has = {}, {}
  for _, id in ipairs(g.species) do
    for m in pairs(levelSet(id, false)) do romLevel[m] = true end
    for m in pairs(levelSet(id, true)) do has[m] = true end
    for _, kind in ipairs({ "TM", "TUTOR" }) do
      local field = Teachables.FIELD[kind]
      for _, m in ipairs(Teachables.listFor(kind, id, pokemon[id][field], "gleaming", known)) do has[m] = true end
    end
  end
  for m in pairs(rom) do has[m] = true end
  for m in pairs(canon) do has[m] = true end
  local function bettered(m)
    local mv = moves[m]
    if not mv or mv.category == "STATUS" or (tonumber(mv.priority) or 0) > 0 then return false end
    local p = tonumber(mv.power) or 0
    if p <= 1 then return false end
    for o in pairs(has) do
      local ov = moves[o]
      if o ~= m and ov and ov.type == mv.type and ov.category == mv.category and (tonumber(ov.power) or 0) >= p
        and (tonumber(ov.priority) or 0) == 0 then return o end
    end
    return false
  end
  local adds, ours, dropped, skipped = {}, {}, {}, {}
  for m in pairs(canon) do
    if not rom[m] then
      if JUNK[m] then skipped[#skipped + 1] = m else adds[#adds + 1] = m end
    end
  end
  for m in pairs(rom) do if not canon[m] then dropped[#dropped + 1] = m end end
  for m in pairs(romLevel) do
    if not has[m] and not LEVEL_ONLY[m] then
      local b = bettered(m)
      if JUNK[m] then skipped[#skipped + 1] = m
      elseif b then skipped[#skipped + 1] = m
      else ours[#ours + 1] = m end
    end
  end
  local romN = 0
  for _ in pairs(rom) do romN = romN + 1 end
  return { group = g, romN = romN, adds = sortByName(adds), ours = sortByName(ours),
    dropped = sortByName(dropped), skipped = sortByName(skipped) }
end
local out = {}
for i, g in ipairs(groups) do out[i] = draft(g) end

local function names(list)
  local t = {}
  for i, m in ipairs(list) do t[i] = name(m) end
  return table.concat(t, ", ")
end
local function speciesNames(g)
  local t = {}
  for i, id in ipairs(g.species) do t[i] = pokemon[id].name or id end
  return table.concat(t, ", ")
end

if asLua then
  for _, r in ipairs(out) do
    if #r.adds + #r.ours > 0 then
      local parts = { ("%q"):format(table.concat(r.group.species, " ")) }
      if #r.adds > 0 then parts[#parts + 1] = ("add = %q"):format(table.concat(r.adds, " ")) end
      if #r.ours > 0 then parts[#parts + 1] = ("ours = %q"):format(table.concat(r.ours, " ")) end
      local line = "  { " .. table.concat(parts, ", ") .. " },"
      if #line > 120 then line = "  { " .. table.concat(parts, ",\n    ") .. " }," end
      print(line)
    end
  end
  return
end

print("| Line | ROM | Gains (newer games) | Gains (ours) | Left out (weak) | ROM moves newer games lack (kept) |")
print("|---|---|---|---|---|---|")
local ta, to, td = 0, 0, 0
for _, r in ipairs(out) do
  ta, to, td = ta + #r.adds, to + #r.ours, td + #r.dropped
  if #r.adds + #r.ours + #r.dropped + #r.skipped > 0 then
    print(("| %s | %d | %s | %s | %s | %s |"):format(speciesNames(r.group), r.romN, names(r.adds), names(r.ours),
      names(r.skipped), names(r.dropped)))
  end
end
print()
print(("Gains: %d from the newer games, %d ours.  ROM moves the newer games lack: %d (kept)."):format(ta, to, td))
