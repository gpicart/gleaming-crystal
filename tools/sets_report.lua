-- Every ordinary trainer's set on DIFFICULTY Hard, as the challenge step
-- gives it (cart/runtime/battle/challenge/Themes.lua, Sets.lua and
-- Items.lua: the class theme, the team tactic, the sets, the items), read
-- from a Polished cache, so a change to the picker can be reviewed before
-- it is merged (docs/dev/trainer-sets-plan.md, PR 1).
--
--   luajit tools/sets_report.lua CACHE [BADGES] [--summary]
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated).  BADGES gives every trainer that
-- badge count; left out, it is guessed from the trainer's highest level
-- (Sets.lua's caps read it), as the brainstorm's scripts did.  A trainer
-- with a row that carries no level is left out, and counted.  --summary
-- prints the counts only.
--
-- The counts judge the sets on their own rules, not the picker's:
--   * a set-up move that does not fit: fewer than two of the set's attacks
--     use what it raises (Curse also on a Ghost or a base Speed of 60 or
--     more; Agility outside base Speed 50-90);
--   * the shape: attacks + set-up / status / nothing;
--   * no STAB attack;
--   * a fast attacker whose pool has a priority attack and that carries none;
--   * a Pokemon with no attack in its pool keeps the ROM's moves (counted
--     apart, not judged).
--   * physical or special: judged sets (base Attack and Sp. Atk 20 or more
--     apart), those with an off-side attack, mostly off-side, all
--     off-side, each off-side attack's reason (priority, nothing on the
--     better side left in the pool, coverage past the share) and natures
--     against the better side; the rows with their own moves apart.
--   * variety (AI and difficulty plan, PR 2), over the chosen sets: the
--     share carrying Attract, Swagger, a two-turn attack (Dig, Fly) and an
--     attack under 85 accuracy, Pokemon on one team sharing a non-STAB
--     move with two others, and sets of fewer than four moves whose pool
--     has four, with one or two badges and with more.
-- Bosses (Scaling.isBoss) and prebuilt rows (`stats`) are not ordinary
-- trainers and are left out.  LEVEL SCALING and Company.lua are not run.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local Sets = require("cart.runtime.battle.challenge.Sets")
local Items = require("cart.runtime.battle.challenge.Items")
local Themes = require("cart.runtime.battle.challenge.Themes")
local Scaling = require("cart.runtime.battle.Scaling")

local root, fixedBadges, summaryOnly
for _, a in ipairs(arg) do
  if a == "--summary" then summaryOnly = true
  elseif not root then root = a
  else fixedBadges = tonumber(a) end
end
if not root then
  io.stderr:write("usage: luajit tools/sets_report.lua CACHE [BADGES] [--summary]\n")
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
local moves, pokemon, trainers, chart = load("moves"), load("pokemon"), load("trainers"), load("type_chart")
local data = { pokemon = pokemon, moves = moves, type_chart = chart }

-- The brainstorm's guess: badges by the trainer's highest level.
local function badgesFor(level)
  if level < 13 then return 1 elseif level < 20 then return 2 elseif level < 25 then return 3
  elseif level < 30 then return 4 elseif level < 35 then return 5 elseif level < 40 then return 6
  elseif level < 45 then return 7 elseif level < 55 then return 8 end
  return 12
end

local SIDE = {
  EFFECT_ATTACK_UP_2 = "physical", EFFECT_BULK_UP = "physical", EFFECT_HONE_CLAWS = "physical",
  EFFECT_BELLY_DRUM = "physical", EFFECT_DRAGON_DANCE = "physical", EFFECT_CURSE = "physical",
  EFFECT_SP_ATK_UP_2 = "special", EFFECT_CALM_MIND = "special", EFFECT_GROWTH = "either",
  EFFECT_SHELL_SMASH = "either", EFFECT_SPEED_UP_2 = "speed",
}
local function sameType(a, b)
  return a == b or ((a == "PSYCHIC" or a == "PSYCHIC_TYPE") and (b == "PSYCHIC" or b == "PSYCHIC_TYPE"))
end
local function stab(def, t)
  for _, x in ipairs(def.types or {}) do if sameType(x, t) then return true end end
  return false
end
-- Judges a set: { attacks, setup (effect or nil), misfit, status, stab }.
local function judge(def, ids)
  local out = { attacks = 0, status = 0, stab = false, misfit = false, setup = nil }
  local phys, spec = 0, 0
  for _, id in ipairs(ids) do
    local m = moves[id]
    if m and (m.power or 0) > 0 then
      out.attacks = out.attacks + 1
      if stab(def, m.type) then out.stab = true end
      if tostring(m.category):upper() == "PHYSICAL" then phys = phys + 1 else spec = spec + 1 end
    elseif m and SIDE[m.effect] then
      out.setup = m.effect
    elseif m then
      out.status = out.status + 1
    end
  end
  if out.setup and not (out.setup == "EFFECT_CURSE" and stab(def, "GHOST")) then
    local side, base = SIDE[out.setup], def.baseStats or {}
    if side == "physical" then out.misfit = phys < 2
    elseif side == "special" then out.misfit = spec < 2
    elseif side == "either" then out.misfit = phys + spec < 2
    else out.misfit = (base.speed or 0) < 50 or (base.speed or 0) > 90 end
    if out.setup == "EFFECT_CURSE" and (base.speed or 0) >= 60 then out.misfit = true end
  elseif out.setup then
    out.setup = nil
    out.status = out.status + 1
  end
  return out
end

local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
  return out
end

local count = { trainers = 0, mons = 0, sets = 0, own = 0, skipped = 0, setup = 0, misfit = 0, nostab = 0,
  fast = 0, fastNoPriority = 0, priorityUnused = 0, kept = 0 }

-- Physical or special (docs/dev/physical-special-plan.md, PR 2), on the
-- plan's own words: a judged Pokemon's base Attack (after Huge Power and
-- Pure Power) and Sp. Atk are 20 or more apart; an off-side attack is a
-- damaging move on its weaker side.  Moves whose damage does not come from
-- the user's attacking stat are on neither side.  `side` counts the chosen
-- sets, `ownSide` the rows with their own moves (Polished's).
local NO_SIDE = {
  EFFECT_LEVEL_DAMAGE = true, EFFECT_SUPER_FANG = true, EFFECT_STATIC_DAMAGE = true,
  EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true, EFFECT_FOUL_PLAY = true, EFFECT_BODY_PRESS = true,
}
local function newSide()
  return { judged = 0, any = 0, most = 0, all = 0, priority = 0, share = 0, pool = 0, nature = 0 }
end
local side, ownSide = newSide(), newSide()
local DOUBLE = { HUGE_POWER = true, PURE_POWER = true }
local function attackOf(base, ability) return (base.attack or 0) * (DOUBLE[ability or ""] and 2 or 1) end
local function judgedSide(base, ability)
  base = base or {}
  local atk, sat = attackOf(base, ability), base.specialAttack or 0
  if math.abs(atk - sat) < 20 then return nil end
  return atk > sat and "physical" or "special"
end
local AGAINST = { physical = { MODEST = true, TIMID = true }, special = { ADAMANT = true, JOLLY = true } }
local function sided(m)
  local cat = tostring(m and m.category or ""):upper()
  if not m or (m.power or 0) <= 1 or NO_SIDE[m.effect or ""] then return nil end
  if cat == "PHYSICAL" then return "physical" elseif cat == "SPECIAL" then return "special" end
  return nil
end
-- Counts one judged set; `examples` keeps the mostly off-side ones.
local offExamples = {}
local function countSide(tally, mon, ids, badges, label)
  local def = pokemon[mon.species] or {}
  local ability = Sets.ability(mon, def)
  local better = judgedSide(def.baseStats, ability)
  if not better then return end
  tally.judged = tally.judged + 1
  local attacks, off = 0, {}
  for _, id in ipairs(ids) do
    local s = sided(moves[id])
    if s then
      attacks = attacks + 1
      if s ~= better then off[#off + 1] = id end
    end
  end
  if AGAINST[better][mon.dvs and mon.dvs.nature or ""] then tally.nature = tally.nature + 1 end
  if #off == 0 then return end
  tally.any = tally.any + 1
  -- The reason each one is there: priority, nothing on its better side
  -- left in the pool, else coverage that passed the share.
  local onSideLeft = false
  local inSet = {}
  for _, id in ipairs(ids) do inSet[id] = true end
  for _, id in ipairs(Sets.pool(def, mon.level, badges, moves)) do
    local m = moves[id]
    if not inSet[id] and sided(m) == better and not Sets.AVOID[m.effect] then onSideLeft = true end
  end
  local reasons = {}
  for _, id in ipairs(off) do
    local why
    if (moves[id].priority or 0) > 0 then why = "priority"
    elseif not onSideLeft then why = "pool"
    else why = "share" end
    tally[why] = tally[why] + 1
    reasons[#reasons + 1] = id .. " (" .. why .. ")"
  end
  if #off * 2 > attacks then
    tally.most = tally.most + 1
    if tally == side then
      offExamples[#offExamples + 1] = label .. " " .. table.concat(ids, ", ") .. "; " .. table.concat(reasons, ", ")
    end
  end
  if #off == attacks then tally.all = tally.all + 1 end
end
local shapes, archetypes, tactics = {}, {}, {}
local function bump(t, k) t[k] = (t[k] or 0) + 1 end

-- Does the pool have a priority attack the set does not carry (and the
-- set carries none)?
local function priorityLeft(def, level, badges, ids)
  local function priority(id)
    local m = moves[id]
    return m and (m.power or 0) > 0 and (m.priority or 0) > 0
  end
  for _, id in ipairs(ids) do if priority(id) then return false end end
  for _, id in ipairs(Sets.pool(def, level, badges, moves)) do if priority(id) then return true end end
  return false
end

-- Variety (PR 2): the shares over the chosen sets.
local variety = { attract = 0, swagger = 0, twoTurn = 0, shaky = 0, short = 0, shortEarly = 0, early = 0,
  overCap = 0 }
local function countVariety(mon, ids, badges)
  local def = pokemon[mon.species] or {}
  local seen = {}
  for _, id in ipairs(ids) do
    local m = moves[id]
    if m then
      if m.effect == "EFFECT_ATTRACT" then seen.attract = true end
      if m.effect == "EFFECT_SWAGGER" then seen.swagger = true end
      if m.effect == "EFFECT_FLY" then seen.twoTurn = true end
      if (m.power or 0) > 0 and (m.accuracy or 100) > 0 and (m.accuracy or 100) < 85 then seen.shaky = true end
    end
  end
  for k in pairs(seen) do variety[k] = variety[k] + 1 end
  if badges <= 2 then variety.early = variety.early + 1 end
  if #ids < 4 and #Sets.pool(def, mon.level, badges, moves) >= 4 then
    variety.short = variety.short + 1
    if badges <= 2 then variety.shortEarly = variety.shortEarly + 1 end
  end
end
-- A team's non-STAB moves on three Pokemon or more.
local function countTeamCap(party)
  local n = {}
  for _, mon in ipairs(party) do
    local def = pokemon[mon.species] or {}
    for _, mv in ipairs(mon.moves) do
      local m = moves[mv.id]
      if m and not ((m.power or 0) > 0 and stab(def, m.type)) then n[mv.id] = (n[mv.id] or 0) + 1 end
    end
  end
  for _, c in pairs(n) do if c > 2 then variety.overCap = variety.overCap + 1 end end
end

-- Counts one chosen set.
local function countSet(mon, ids, badges)
  local def = pokemon[mon.species] or {}
  count.sets = count.sets + 1
  countVariety(mon, ids, badges)
  local j = judge(def, ids)
  if j.setup then count.setup = count.setup + 1 end
  if j.misfit then count.misfit = count.misfit + 1 end
  if not j.stab then count.nostab = count.nostab + 1 end
  bump(shapes, j.attacks .. " attacks + " .. (j.setup and "set-up" or (j.status > 0 and "status" or "-")))
  local arch = mon.cartArchetype or "-"
  bump(archetypes, arch)
  local left = priorityLeft(def, mon.level, badges, ids)
  if left then count.priorityUnused = count.priorityUnused + 1 end
  if arch == "fast" then
    count.fast = count.fast + 1
    if left then count.fastNoPriority = count.fastNoPriority + 1 end
  end
end

-- The party as the chain step sees it: the class's slot rule for the
-- ability (Stats.trainerMon), a neutral nature, no EVs.
local function partyOf(tr, member)
  local party, rows = {}, {}
  for j, row in ipairs(tr.party) do
    local def = pokemon[row.species]
    local slot = (row.personality and row.personality.abilitySlot)
      or (((def and def.index or 0) + j + member) % 2 + 1)
    local mon = { species = row.species, level = row.level, moves = {}, item = row.item,
      dvs = { abilitySlot = slot, nature = (row.personality and row.personality.nature) or "HARDY" },
      statExp = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0 } }
    for _, id in ipairs(row.moves or {}) do mon.moves[#mon.moves + 1] = { id = id } end
    party[#party + 1], rows[#rows + 1] = mon, row
  end
  return party, rows
end

local function trainer(cname, class, member, tr, badges)
  count.trainers = count.trainers + 1
  local party, rows = partyOf(tr, member)
  local env = { badges = badges, share = Sets.share("hard", badges), data = data, rows = rows,
    classIndex = class.index, member = member, archetypes = true, classId = cname }
  local tactic
  if Themes.team then
    tactic = select(3, Themes.team(party, env))
  else
    Sets.team(party, env)
  end
  bump(tactics, tactic or "none")
  local theme = Themes.of and Themes.of(cname) and "yes" or "-"
  Items.team(party, { badges = badges, classIndex = class.index, member = member,
    species = function(id) return pokemon[id] end, moveDef = function(id) return moves[id] end })
  for j, mon in ipairs(party) do
    count.mons = count.mons + 1
    local ids = {}
    for _, m in ipairs(mon.moves) do ids[#ids + 1] = m.id end
    local kind = mon.cartArchetype or "-"
    if type(rows[j].moves) == "table" and #rows[j].moves > 0 then
      count.own, kind = count.own + 1, "own"
      countSide(ownSide, mon, ids, badges, cname .. " " .. member)
    elseif #ids == 0 then
      count.kept, kind = count.kept + 1, "ROM"
    else
      countSet(mon, ids, badges)
      countSide(side, mon, ids, badges, ("%s %d %s %d:"):format(cname, member, mon.species, mon.level))
    end
    if not summaryOnly then
      print(("| %s | %s | %d | %d | %s | %d | %s | %s | %s | %s | %s |"):format(cname, theme, member, badges,
        mon.species, mon.level, kind, table.concat(ids, ", "), mon.item or "-", mon.dvs.nature or "-",
        mon.cartTactic or ""))
    end
  end
  countTeamCap(party)
  if Sets.clear then Sets.clear(party) end
end

if not summaryOnly then
  print("| Class | Theme | Trainer | Badges | Species | Level | Archetype | Moves | Item | Nature | Tactic |")
  print("|---|---|---|---|---|---|---|---|---|---|---|")
end
for _, cname in ipairs(sortedKeys(trainers.classes)) do
  local class = trainers.classes[cname]
  for member, tr in ipairs(class.trainers or {}) do
    local prebuilt, top, levelled = false, 0, true
    for _, row in ipairs(tr.party or {}) do
      if row.stats then prebuilt = true end
      if row.level then top = math.max(top, row.level) else levelled = false end
    end
    if not prebuilt and not Scaling.isBoss(class) and #(tr.party or {}) > 0 then
      if levelled then
        trainer(cname, class, member, tr, fixedBadges or badgesFor(top))
      else
        count.skipped = count.skipped + 1
      end
    end
  end
end

local function pct(n, d) return d > 0 and (100 * n / d) or 0 end
print()
print(("Ordinary trainers: %d (%d left out: a row without a level); Pokemon: %d, %d with their own moves,"
  .. " %d chosen sets, %d with no attack in the pool (the ROM's moves).")
  :format(count.trainers, count.skipped, count.mons, count.own, count.sets, count.kept))
print(("Sets with a set-up move: %d (%.0f%%); set-up moves that do not fit: %d."):format(count.setup,
  pct(count.setup, count.sets), count.misfit))
print(("Pokemon without a STAB attack: %d."):format(count.nostab))
print(("Sets that carry no priority attack their pool has: %d; fast attackers among them: %d of %d.")
  :format(count.priorityUnused, count.fastNoPriority, count.fast))
print("Shapes:")
local top = 0
for _, k in ipairs(sortedKeys(shapes)) do
  print(("  %-24s %5d  %3.0f%%"):format(k, shapes[k], pct(shapes[k], count.sets)))
  top = math.max(top, pct(shapes[k], count.sets))
end
print("Archetypes:")
for _, k in ipairs(sortedKeys(archetypes)) do
  print(("  %-24s %5d  %3.0f%%"):format(k, archetypes[k], pct(archetypes[k], count.sets)))
end
print(("Largest shape: %.0f%%."):format(top))
local function sideLine(name, s)
  print(("%s: %d judged, %d with an off-side attack, %d mostly off-side, %d all off-side;"
    .. " the off-side attacks by reason: priority %d, coverage past the share %d, nothing else in the pool %d;"
    .. " natures against the better side %d.")
    :format(name, s.judged, s.any, s.most, s.all, s.priority, s.share, s.pool, s.nature))
end
sideLine("Physical or special, chosen sets", side)
sideLine("Physical or special, rows with their own moves", ownSide)
if not summaryOnly then
  for _, line in ipairs(offExamples) do print("  mostly off-side: " .. line) end
end
print(("Variety, of %d chosen sets: Attract %d (%.1f%%), Swagger %d (%.1f%%), Dig or Fly %d (%.1f%%),"
  .. " an attack under 85 accuracy %d (%.1f%%); a non-STAB move on three or more of a team: %d;"
  .. " sets under four moves with four in the pool: %d (%d of %d with one or two badges).")
  :format(count.sets, variety.attract, pct(variety.attract, count.sets), variety.swagger,
    pct(variety.swagger, count.sets), variety.twoTurn, pct(variety.twoTurn, count.sets), variety.shaky,
    pct(variety.shaky, count.sets), variety.overCap, variety.short, variety.shortEarly, variety.early))
print("Team tactics (teams):")
for _, k in ipairs(sortedKeys(tactics)) do print(("  %-24s %5d"):format(k, tactics[k])) end
