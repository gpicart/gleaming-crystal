-- The Battle Hall's rules: docs/dev/phase17-plan.md,
-- criterion 2.  Pure tables and functions over `save.gleamingHall`; the
-- scenes are Annex.lua's, the battles TowerChallenge's.
--
-- One Pokemon at level 50.  A challenge is ten battles; before each the
-- player picks one of the eighteen types, and the opponent is a trainer of
-- the Tower's 132 whose one Pokemon is a set of the pool whose species has
-- that type, at level 45 + the type's rank, its tiers and EVs by the rank,
-- not a set of the last three battles.  A win raises that type's rank (10
-- at most) and pays points by the new rank.  The ranks belong to the
-- entered Pokemon: another resets them all to 1.
local Hall = {}

-- Polished's type order (constants.types, TypeIconGFX), without ???.
Hall.TYPES = { "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
  "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC", "ICE", "DRAGON", "DARK", "FAIRY" }
Hall.BATTLES = 10
Hall.MAX_RANK = 10
Hall.BASE_LEVEL = 45
Hall.PLAYER_LEVEL = 50
Hall.LAST = 3
Hall.PRIZE = "BOTTLE_CAP"
Hall.MAX_BP = 65535
Hall.MAX_STREAK = 65535
Hall.MAX_EV = 252
-- Argenta, the Hall Matron (PR 3): the opponent of the 50th win (silver)
-- and the 170th (gold) of the Hall's streak.
Hall.BRAIN = "argenta"
Hall.BRAIN_AT = { silver = 50, gold = 170 }

-- The pool's tiers (0 D .. 3 A) by rank.
Hall.TIERS = {
  { 0, 1 }, { 0, 1 }, { 0, 1 },
  { 1, 2 }, { 1, 2 }, { 1, 2 },
  { 2, 3 }, { 2, 3 },
  { 3 }, { 3 },
}
-- The points a win pays, by the new rank.
Hall.POINTS = { 1, 1, 1, 2, 2, 3, 3, 4, 4, 5 }

function Hall.clampRank(rank)
  rank = math.floor(tonumber(rank) or 1)
  if rank < 1 then return 1 end
  if rank > Hall.MAX_RANK then return Hall.MAX_RANK end
  return rank
end

function Hall.level(rank) return Hall.BASE_LEVEL + Hall.clampRank(rank) end
function Hall.tiers(rank) return Hall.TIERS[Hall.clampRank(rank)] end
function Hall.points(rank) return Hall.POINTS[Hall.clampRank(rank)] end

-- BT_GetEVsForTrainer with the rank in the streak's place: (rank + the
-- battle's number, 0-based) * 16, 252 from 16 up.
function Hall.evs(rank, battle)
  local a = Hall.clampRank(rank) + (battle or 0)
  if a >= 16 then return Hall.MAX_EV end
  return a * 16
end

-- ------------------------------------------------------------ the state

function Hall.state(save)
  save.gleamingHall = save.gleamingHall or {}
  local s = save.gleamingHall
  s.ranks = s.ranks or {}
  s.streak = s.streak or 0
  s.record = s.record or 0
  s.challenges = s.challenges or 0
  s.wins = s.wins or 0
  return s
end

function Hall.rank(s, typeId)
  return Hall.clampRank(s and s.ranks and s.ranks[typeId] or 1)
end

-- The DVs as a key: the stored six (Save.lua's shape: attack, defense,
-- speed, specialAttack, specialDefense, with `special` for the first
-- special one), so a mon read back from the file matches itself.
Hall.DV_KEYS = { "attack", "defense", "speed", "specialAttack", "specialDefense" }
local function dvKey(dvs)
  if type(dvs) ~= "table" then return tostring(dvs) end
  local out = {}
  for i, k in ipairs(Hall.DV_KEYS) do
    local v = dvs[k]
    if v == nil and k == "specialAttack" then v = dvs.special end
    if v == nil and k == "specialDefense" then v = dvs.special end
    out[i] = tostring(v)
  end
  return table.concat(out, ",")
end

-- The entered Pokemon's identity: species, DVs and OT id.
function Hall.ownerOf(mon)
  if type(mon) ~= "table" then return nil end
  return { species = mon.species, dvs = dvKey(mon.dvs), otId = mon.otId }
end

function Hall.isOwner(s, mon)
  local o, m = s and s.owner, Hall.ownerOf(mon)
  -- An OT id the engine fills in later (a stand-in's nil) does not count.
  return o ~= nil and m ~= nil and o.species == m.species and o.dvs == m.dvs
    and (o.otId == nil or m.otId == nil or o.otId == m.otId)
end

-- Some rank above 1.
function Hall.hasRanks(s)
  for _, r in pairs(s and s.ranks or {}) do if (r or 1) > 1 then return true end end
  return false
end

-- The Pokemon entered: its ranks kept, or every rank back to 1 for another.
-- True when they were reset.
function Hall.enter(save, mon)
  local s = Hall.state(save)
  if Hall.isOwner(s, mon) then return false end
  local reset = s.owner ~= nil and Hall.hasRanks(s)
  s.owner = Hall.ownerOf(mon)
  s.ranks = {}
  return reset
end

-- The party slot of the owner, or nil.
function Hall.ownerSlot(s, party)
  for i, mon in ipairs(party or {}) do
    if not (type(mon) == "table" and mon.isEgg) and Hall.isOwner(s, mon) then return i end
  end
  return nil
end

-- A challenge begun: `slot` the entered mon's party slot.
function Hall.start(save, slot)
  local s = Hall.state(save)
  s.active = { battle = 0, points = 0, trainers = {}, last = {}, slot = slot, where = "room" }
  s.challenges = math.min(Hall.MAX_STREAK, s.challenges + 1)
  return s.active
end

function Hall.active(save)
  local s = save and save.gleamingHall
  return s and s.active or nil
end

-- A win on `typeId`: the rank up, the points by the new rank, the streak
-- and its record.  Returns the new rank, the points and true when the
-- challenge is won.
function Hall.win(save, typeId)
  local s = Hall.state(save)
  local a = s.active
  local rank = math.min(Hall.MAX_RANK, Hall.rank(s, typeId) + 1)
  s.ranks[typeId] = rank
  local points = Hall.points(rank)
  s.streak = math.min(Hall.MAX_STREAK, s.streak + 1)
  if s.streak > s.record then s.record = s.streak end
  s.wins = math.min(Hall.MAX_STREAK, s.wins + 1)
  if a then
    a.battle = a.battle + 1
    a.points = a.points + points
  end
  return rank, points, a ~= nil and a.battle >= Hall.BATTLES
end

-- The challenge over ("won", "lost", "void"): the streak back to 0 unless
-- won.  Returns the points it earned (none when void).
function Hall.finish(save, how)
  local s = Hall.state(save)
  local a = s.active
  local points = (how ~= "void" and a and a.points) or 0
  if how ~= "won" then s.streak = 0 end
  s.active = nil
  s.lastPoints = points
  return points
end

-- The brain's medal when the next win is the 50th or the 170th of the
-- streak, or nil.
function Hall.brainFor(streak)
  local next = (streak or 0) + 1
  for _, medal in ipairs({ "silver", "gold" }) do
    if next == Hall.BRAIN_AT[medal] then return medal end
  end
  return nil
end

-- ------------------------------------------------------------ the sets

-- The pool's sets by type: { [typeId] = { [tier] = { { tier, index } } } },
-- a set under both its species' types.  `typesOf(species)` -> { t1, t2 }.
function Hall.setsByType(tiers, typesOf)
  local out = {}
  for t, sets in ipairs(tiers or {}) do
    for i, set in ipairs(sets) do
      local types = typesOf(set.species) or {}
      local seen = {}
      for _, ty in ipairs(types) do
        if ty and not seen[ty] then
          seen[ty] = true
          out[ty] = out[ty] or {}
          out[ty][t - 1] = out[ty][t - 1] or {}
          local list = out[ty][t - 1]
          list[#list + 1] = { tier = t - 1, index = i - 1 }
        end
      end
    end
  end
  return out
end

local function inLast(p, last)
  for _, q in ipairs(last or {}) do
    if p.tier == q.tier and p.index == q.index then return true end
  end
  return false
end

-- One set of `typeId` for `rank`: of the rank's tiers, not among `last`;
-- with none left, any of the type's other tiers (nearest first), and the
-- last-three rule dropped only if the type has nothing else.
-- `random(n)` -> 0..n-1.
function Hall.pickSet(byType, typeId, rank, last, random)
  local tiersOf = byType and byType[typeId] or {}
  local function from(tierList, rule)
    local pool = {}
    for _, t in ipairs(tierList) do
      for _, p in ipairs(tiersOf[t] or {}) do
        if not (rule and inLast(p, last)) then pool[#pool + 1] = p end
      end
    end
    if #pool == 0 then return nil end
    return pool[random(#pool) + 1]
  end
  local want = Hall.tiers(rank)
  local p = from(want, true)
  if p then return p end
  -- The nearest other tiers.
  local others = {}
  for t = 0, 3 do
    local near = true
    for _, w in ipairs(want) do if w == t then near = false end end
    if near then others[#others + 1] = t end
  end
  local mid = (want[1] + want[#want]) / 2
  table.sort(others, function(a, b) return math.abs(a - mid) < math.abs(b - mid) end)
  for _, t in ipairs(others) do
    p = from({ t }, true)
    if p then return p end
  end
  return from({ 0, 1, 2, 3 }, false)
end

-- A trainer of `count` (0-based), not one this challenge met.
function Hall.pickTrainer(active, count, random)
  local met = {}
  for _, t in ipairs(active and active.trainers or {}) do met[t] = true end
  local free = {}
  for i = 0, count - 1 do if not met[i] then free[#free + 1] = i end end
  if #free == 0 then return random(count) end
  return free[random(#free) + 1]
end

-- The set fought, kept among the last three.
function Hall.remember(active, pick)
  active.last = active.last or {}
  table.insert(active.last, { tier = pick.tier, index = pick.index })
  while #active.last > Hall.LAST do table.remove(active.last, 1) end
end

return Hall
