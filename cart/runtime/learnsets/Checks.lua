-- The checks of the learnset audit (docs/dev/learnset-audit-plan.md,
-- decisions 3 to 7) on one level-up list, for tools/learnset_report.lua and
-- the tests; the game does not use them.
--
-- A list is { { level, move }, ... }; `moves` is the game's move table
-- (id -> { type, category, power, accuracy, effect, priority }), the ROM's
-- with the cart's own moves (NewMoves.lua).  Each check answers a list of
-- problems, { code, text }; an empty list passes.
local Checks = {}

-- No row above this level (decision 4).
Checks.MAX_LEVEL = 65

-- Decision 3, for attackers: the levels by which a move of the Pokemon's
-- type on its side must come, and the power each needs.
Checks.STAB_EARLY = { level = 15, power = 1 }
Checks.STAB_MID = { level = 32, power = 60 }
Checks.STAB_STRONG = { level = 55, power = 90 }
Checks.COVERAGE_POWER = 60
Checks.SETUP_BY = 45
Checks.SUPPORT_BY = 20
-- Decision 6: nothing above `power` before `level` (rows after level 1).
Checks.POWER_CURVE = {
  { level = 20, above = 65 },
  { level = 30, above = 90 },
  { level = 45, above = 99 },
}
-- Decision 7: rows after level 1.
Checks.SIZE = { min = 12, max = 16 }
-- Decision 5: the levels the last four rows are read at.
Checks.LAST_FOUR_LEVELS = { 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65 }

-- The effects that count as recovery, and as a status or hazard move.
Checks.RECOVERY = {
  EFFECT_HEAL = true, EFFECT_ROOST = true, EFFECT_HEALING_LIGHT = true, EFFECT_PAIN_SPLIT = true,
}
Checks.STATUS = {
  EFFECT_TOXIC = true, EFFECT_SLEEP = true, EFFECT_PARALYZE = true, EFFECT_BURN = true,
  EFFECT_POISON = true, EFFECT_CONFUSE = true, EFFECT_SPIKES = true, EFFECT_TOXIC_SPIKES = true,
  EFFECT_LEECH_SEED = true, EFFECT_LIGHT_SCREEN = true, EFFECT_REFLECT = true, EFFECT_ENCORE = true,
  EFFECT_SAFEGUARD = true, EFFECT_HEAL_BELL = true, EFFECT_YAWN = true,
}

local function power(move)
  local p = move and tonumber(move.power) or 0
  if p and p > 1 then return p end
  return nil
end
Checks.power = power

-- Moves on both sides whatever their category: Foul Play hits with the
-- foe's own Attack, so it serves a special attacker as well as a physical
-- one (Alolan Persian's strong Dark move; no special Dark move of 90+).
Checks.BOTH_SIDES = { FOUL_PLAY = true }

-- Whether `move` is on `side` ("physical", "special" or "mixed").
local function onSide(move, side)
  local cat = move and move.category and tostring(move.category):upper()
  if cat == "STATUS" or not cat then return false end
  if side == "mixed" or side == nil or Checks.BOTH_SIDES[move.id] then return true end
  return cat == side:upper()
end
Checks.onSide = onSide

local function isStatus(move)
  return move and (tostring(move.category or ""):upper() == "STATUS" or (tonumber(move.power) or 0) == 0)
end

local function problem(out, code, fmt, ...)
  out[#out + 1] = { code = code, text = fmt:format(...) }
end

-- Sorted, nothing above the cap, every move known (`moves` given).
function Checks.hard(rows, moves, cap)
  local out = {}
  cap = cap or Checks.MAX_LEVEL
  for i, r in ipairs(rows or {}) do
    if i > 1 and r.level < rows[i - 1].level then
      problem(out, "SORT", "%s at %d after %d", r.move, r.level, rows[i - 1].level)
    end
    if r.level > cap then problem(out, "CAP", "%s at %d (cap %d)", r.move, r.level, cap) end
    if moves and not moves[r.move] then problem(out, "MOVE", "%s is not a move of the game", r.move) end
  end
  return out
end

-- The first row (level, move) that `test(move, row)` accepts.
local function first(rows, moves, test)
  for _, r in ipairs(rows or {}) do
    local move = moves[r.move]
    if move and test(move, r) then return r end
  end
  return nil
end

-- Decision 3, by role.  `info` is { role, side, setup } (learnsets/Roles.lua)
-- and `types` the Pokemon's types.
local ROLE = {}

function ROLE.attacker(out, rows, moves, stab, side)
  local function stabOn(min)
    return function(m) return stab[m.type] and onSide(m, side) and (power(m) or 0) >= min end
  end
  local function at(r) return r and (r.move .. " " .. r.level) or "none" end
  local early = first(rows, moves, stabOn(Checks.STAB_EARLY.power))
  if not early or early.level > Checks.STAB_EARLY.level then
    problem(out, "STAB_EARLY", "no %s move of its type by %d (first: %s)", side, Checks.STAB_EARLY.level, at(early))
  end
  for _, c in ipairs({ { "STAB_MID", Checks.STAB_MID }, { "STAB_STRONG", Checks.STAB_STRONG } }) do
    local r = first(rows, moves, stabOn(c[2].power))
    if not r or r.level > c[2].level then
      problem(out, c[1], "no %s move of its type of %d+ by %d (first: %s)", side, c[2].power, c[2].level, at(r))
    end
  end
  local cover = first(rows, moves, function(m)
    return not stab[m.type] and onSide(m, side) and (power(m) or 0) >= Checks.COVERAGE_POWER
  end)
  if not cover then problem(out, "COVERAGE", "no %s coverage move of %d+", side, Checks.COVERAGE_POWER) end
  if not first(rows, moves, function(m, r) return r.level > 1 and isStatus(m) end) then
    problem(out, "UTILITY", "no status move after level 1")
  end
end

function ROLE.setup(out, rows, moves, stab, side, setup)
  ROLE.attacker(out, rows, moves, stab, side)
  local s = setup and first(rows, moves, function(_, r) return r.move == setup end)
  if not s or s.level > Checks.SETUP_BY then
    problem(out, "SETUP", "%s not by %d (%s)", tostring(setup), Checks.SETUP_BY, s and s.level or "not learned")
  end
end

function ROLE.defensive(out, rows, moves, stab)
  if not first(rows, moves, function(m) return Checks.RECOVERY[m.effect] end) then
    problem(out, "RECOVERY", "no recovery move")
  end
  if not first(rows, moves, function(m) return Checks.STATUS[m.effect] end) then
    problem(out, "STATUS", "no status or hazard move")
  end
  if not first(rows, moves, function(m)
    return stab[m.type] and (power(m) or 0) >= 60 and (tonumber(m.accuracy) or 100) >= 90
  end) then
    problem(out, "STAB_RELIABLE", "no reliable attack of its type (60+, 90%+)")
  end
end

function ROLE.support(out, rows, moves, stab)
  local s = first(rows, moves, function(m) return Checks.STATUS[m.effect] end)
  if not s or s.level > Checks.SUPPORT_BY then
    problem(out, "SUPPORT_EARLY", "no support move by %d (first: %s)", Checks.SUPPORT_BY,
      s and (s.move .. " " .. s.level) or "none")
  end
  if not first(rows, moves, function(m) return stab[m.type] and (power(m) or 0) >= 40 end) then
    problem(out, "ATTACK", "no attack of its type of 40+")
  end
end

function Checks.role(rows, info, types, moves)
  local out = {}
  local check = ROLE[info[1]]
  if not check then return out end
  local stab = {}
  for _, t in ipairs(types or {}) do stab[t] = true end
  check(out, rows, moves, stab, info[2], info[3])
  return out
end

-- Decision 6: power by the stage of the game (rows after level 1).
function Checks.curve(rows, moves)
  local out = {}
  for _, r in ipairs(rows or {}) do
    local p = power(moves[r.move])
    if p and r.level > 1 then
      for _, c in ipairs(Checks.POWER_CURVE) do
        if r.level < c.level and p > c.above then
          problem(out, "CURVE", "%s (%d) at %d, before %d", r.move, p, r.level, c.level)
          break
        end
      end
    end
  end
  return out
end

-- Decision 7: the size of the list after level 1.
function Checks.size(rows)
  local n = 0
  for _, r in ipairs(rows or {}) do if r.level > 1 then n = n + 1 end end
  if n < Checks.SIZE.min or n > Checks.SIZE.max then
    local text = ("%d rows after level 1 (%d to %d)"):format(n, Checks.SIZE.min, Checks.SIZE.max)
    return { { code = "SIZE", text = text } }
  end
  return {}
end

-- The last four moves at `level`, as the engine's Mon.movesAtLevel builds a
-- wild or trainer mon: each row up to `level` in turn, a move it already
-- has skipped, the oldest dropped past four.
function Checks.lastFour(rows, level)
  local out = {}
  for _, r in ipairs(rows or {}) do
    if r.level <= level then
      local known = false
      for _, m in ipairs(out) do
        if m == r.move then known = true break end
      end
      if not known then
        out[#out + 1] = r.move
        if #out > 4 then table.remove(out, 1) end
      end
    end
  end
  return out
end

-- Decision 5: the last four at each level of LAST_FOUR_LEVELS from
-- `fromLevel` (the level the stage is met at, default 10).
function Checks.sets(rows, info, moves, fromLevel)
  local out = {}
  local role, side = info[1], info[2]
  if role == "fixed" then return out end
  for _, level in ipairs(Checks.LAST_FOUR_LEVELS) do
    if level >= (fromLevel or 10) then
      local four = Checks.lastFour(rows, level)
      local strong, types, attacks, support = 0, {}, 0, false
      for _, id in ipairs(four) do
        local m = moves[id]
        local p = power(m)
        if p then
          attacks = attacks + 1
          types[m.type] = (types[m.type] or 0) + 1
          if p >= 60 and onSide(m, side) then strong = strong + 1 end
        elseif m and (Checks.RECOVERY[m.effect] or Checks.STATUS[m.effect]) then
          support = true
        end
      end
      local oneType
      for t, n in pairs(types) do if n >= 4 then oneType = t end end
      if (role == "attacker" or role == "setup") and level >= 30 and strong == 0 then
        problem(out, "SET_WEAK", "at %d: %s (no %s attack of 60+)", level, table.concat(four, " "), side)
      end
      if oneType then problem(out, "SET_ONE_TYPE", "at %d: four %s attacks", level, oneType) end
      if (role == "defensive" or role == "support") and level == Checks.MAX_LEVEL and not support then
        problem(out, "SET_ROLE", "at %d: %s (no recovery or status move)", level, table.concat(four, " "))
      end
    end
  end
  return out
end

-- The plan's rule on a line: a move both stages learn after level 1 comes
-- to the later stage at the same level or later.
function Checks.stages(earlier, later)
  local out = {}
  local at = {}
  for _, r in ipairs(earlier or {}) do
    if r.level > 1 and not at[r.move] then at[r.move] = r.level end
  end
  for _, r in ipairs(later or {}) do
    if r.level > 1 and at[r.move] and r.level < at[r.move] then
      problem(out, "STAGES", "%s at %d, the earlier stage at %d", r.move, r.level, at[r.move])
    end
  end
  return out
end

-- Every check of a final stage's list, in one list.
function Checks.all(rows, info, types, moves)
  local out = {}
  for _, list in ipairs({ Checks.hard(rows, moves), Checks.role(rows, info, types, moves),
      Checks.curve(rows, moves), Checks.size(rows), Checks.sets(rows, info, moves) }) do
    for _, p in ipairs(list) do out[#out + 1] = p end
  end
  return out
end

return Checks
