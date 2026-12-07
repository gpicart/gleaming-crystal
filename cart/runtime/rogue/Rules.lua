-- Trial Isle's rules: the run's state, the doors,
-- the levels, the points, the picks, the ??? rooms and the prize.  Plain table work, no LOVE and no engine:
-- Rogue.lua runs the maps, the scenes and the battles on top of it.
--
-- Not in Polished Crystal 3.2.3: gpicart's design (his earlier port's
-- Trial Isle plan; docs/dev/phase15-plan.md, criterion 8).
--
-- Every roll comes from the run's `seed` and the floor, so a run saved in a
-- hallway and resumed finds the same doors, and a room entered again would
-- hold the same trainer, mon or items.
local R = {}

R.FLOORS = 10
R.BOSS_FLOORS = { [5] = true, [10] = true }
-- A heal door always, before each boss.
R.HEAL_FLOORS = { [4] = true, [9] = true }
-- The hallway's open doors (its x on BATTLE_TOWER_HALLWAY's top row), and
-- the boss floor's one.
R.DOOR_X = { 5, 9, 13 }
R.BOSS_DOOR_X = 9
-- The door kinds by weight.
R.WEIGHTS = { { "trainer", 40 }, { "wild", 20 }, { "heal", 15 }, { "item", 15 }, { "mystery", 10 } }
R.LABELS = { trainer = "TRAINER", wild = "WILD", heal = "HEAL", item = "ITEM", boss = "BOSS",
  mystery = "???" }
-- What a ??? door holds, rolled when it is opened: a Battle Point vendor, a
-- hard trainer, a strong wild mon, a trainee nurse who heals one mon, or
-- nothing.
R.MYSTERY = { { "vendor", 25 }, { "hard", 25 }, { "strong", 20 }, { "trainee", 15 }, { "empty", 15 } }
-- The strong wild mon's levels over a wild room's.
R.STRONG_LEVELS = 5
-- The hard trainer: one mon, one tier and three floors of EVs more.
R.HARD_EXTRA_FLOORS = 3
R.MAX_PARTY = 6
-- Battle Points per room won, doubled without the bag.
R.POINTS = { trainer = 2, wild = 1, hard = 4, strong = 2 }
R.BOSS_POINTS = { [5] = 5, [10] = 10 }
R.MAX_LEVEL = 100
R.MIN_LEVEL = 2
R.MAX_BP = 65535
R.MAX_EV = 252

-- The boss pools: a Johto or Kanto gym leader on floor 5 (Blue is
-- Viridian's), an Elite Four member, Lance or Red on floor 10.  Their
-- rematch team (member 2) when the class has one.
R.BOSSES = {
  [5] = { "FALKNER", "BUGSY", "WHITNEY", "MORTY", "CHUCK", "JASMINE", "PRYCE", "CLAIR",
    "BROCK", "MISTY", "LT_SURGE", "ERIKA", "JANINE", "SABRINA", "BLAINE", "BLUE", "YELLOW" },
  -- Green (Polished's LEAF), Cap and Laser too (gpicart 2026-12-07).
  [10] = { "WILL", "KOGA", "BRUNO", "KAREN", "CHAMPION", "RED", "LEAF", "CAP", "LASER" },
}

-- No legendary in a wild room.
R.LEGENDARY = { ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HO_OH = true, CELEBI = true }

-- The item rooms' lists: the low floors, and from floor 6 the caps too.
-- An Exp. Candy goes into the Candy Jar's counts (CandyJar.lua).
R.ITEMS = {
  low = { "SITRUS_BERRY", "LUM_BERRY", "EXP_CANDY_S", "PP_UP", "RARE_CANDY", "MINT_LEAF" },
  high = { "SITRUS_BERRY", "LUM_BERRY", "EXP_CANDY_M", "PP_UP", "RARE_CANDY", "MINT_LEAF",
    "BOTTLE_CAP", "ABILITY_CAP" },
}
R.HIGH_FLOOR = 6

-- The ??? vendor's list, in Battle Points (the tower's clerks' own prices
-- for Rare Candy, the cart's for the rest).
R.VENDOR = { { "SITRUS_BERRY", 2 }, { "LUM_BERRY", 2 }, { "LEPPA_BERRY", 2 }, { "FULL_RESTORE", 4 },
  { "MAX_REVIVE", 5 }, { "MAX_ELIXIR", 5 }, { "RARE_CANDY", 16 } }

-- Floor 10 won: one of three of these at level 10, the cache's absences
-- skipped.
R.PRIZES = { "DRAGONITE", "TYRANITAR", "GYARADOS", "SCIZOR", "GENGAR", "ALAKAZAM", "SNORLAX",
  "HERACROSS", "LAPRAS", "KINGDRA", "MACHAMP", "STARMIE", "SKARMORY", "BLISSEY", "ESPEON", "UMBREON",
  "WEAVILE", "MAMOSWINE", "MAGNEZONE", "RHYPERIOR", "TOGEKISS", "GLISCOR", "ANNIHILAPE", "HONCHKROW" }
R.PRIZE_LEVEL = 10
-- While the player's Pokedex lacks one of these, the third choice is one of
-- them (Rogue.lua gives it its hidden ability): Polished gives one Johto
-- starter and two of Kanto's, so three or more are missing from every save.
R.STARTERS = { "BULBASAUR", "CHARMANDER", "SQUIRTLE", "CHIKORITA", "CYNDAQUIL", "TOTODILE" }
R.STARTER = {}
for _, id in ipairs(R.STARTERS) do R.STARTER[id] = true end

-- ------------------------------------------------------------ the rolls

local PRIME = 2147483647

-- A generator from the seed and any number of salts (the floor, the roll's
-- kind): Park-Miller, whose products stay inside a double's exact range.
-- Returns rand(n), 0..n-1.
function R.rng(seed, ...)
  local x = math.floor(tonumber(seed) or 1) % (PRIME - 1) + 1
  for _, salt in ipairs({ ... }) do
    x = (x * 16807 + (math.floor(salt) % 65536) * 7919) % PRIME
    if x == 0 then x = 1 end
  end
  return function(n)
    x = x * 16807 % PRIME
    if not n or n <= 0 then return 0 end
    return x % n
  end
end

-- One entry of a { { value, weight }, ... } list.
function R.pick(weights, rand)
  local total = 0
  for _, w in ipairs(weights) do total = total + w[2] end
  local r = rand(total)
  for _, w in ipairs(weights) do
    if r < w[2] then return w[1] end
    r = r - w[2]
  end
  return weights[#weights][1]
end

local function count(list, value)
  local n = 0
  for _, v in ipairs(list) do if v == value then n = n + 1 end end
  return n
end
R.count = count

-- The floor's doors: one boss on 5 and 10; else three by weight, never three
-- heals, and a heal on 4 and 9.
function R.rollDoors(seed, floor)
  if R.BOSS_FLOORS[floor] then return { "boss" } end
  local rand = R.rng(seed, floor, 1)
  local doors
  repeat
    doors = {}
    for i = 1, 3 do doors[i] = R.pick(R.WEIGHTS, rand) end
  until count(doors, "heal") < 3
  if R.HEAL_FLOORS[floor] and count(doors, "heal") == 0 then doors[rand(3) + 1] = "heal" end
  return doors
end

-- The door at hallway column x: its number and kind, or nil (shut).
function R.doorAt(state, x)
  local doors = state and state.doors or {}
  if #doors == 1 then
    if x == R.BOSS_DOOR_X then return 1, doors[1] end
    return nil
  end
  for i, dx in ipairs(R.DOOR_X) do
    if dx == x then return i, doors[i] end
  end
  return nil
end

-- ------------------------------------------------------------ the levels

local function clamp(level)
  return math.max(R.MIN_LEVEL, math.min(R.MAX_LEVEL, math.floor(level)))
end
R.clamp = clamp

-- The reference: the floor of the mean of the three highest levels in the
-- party, eggs left out (Scaling.referenceOf's rule), with LEVEL SCALING on
-- or off.
function R.reference(party)
  local levels = {}
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg and tonumber(mon.level) then levels[#levels + 1] = mon.level end
  end
  if #levels == 0 then return 0 end
  table.sort(levels, function(a, b) return a > b end)
  local n = math.min(3, #levels)
  local sum = 0
  for i = 1, n do sum = sum + levels[i] end
  return math.floor(sum / n)
end

function R.trainerLevel(ref, floor) return clamp(ref - 5 + floor) end
function R.wildLevel(ref, floor) return clamp(ref - 3 + math.floor(floor / 2)) end
function R.bossLevel(ref, floor) return clamp(ref + (floor >= 10 and 5 or 2)) end

-- A trainer's team: three mons on floors 1-4, four on 6-9.
function R.partySize(floor) return floor < 5 and 3 or 4 end
-- The tower's tier (0-3) rises with the floor.
R.TIERS = { 0, 0, 1, 1, 1, 2, 2, 3, 3, 3 }
function R.tier(floor) return R.TIERS[floor] or 3 end
-- The sets' EVs, as the tower's grow with the streak (16 a battle).
function R.evs(floor) return math.min(R.MAX_EV, floor * 16) end

-- ------------------------------------------------------------ the points

-- What a room won pays: `kind` "trainer", "wild", "boss", or a ??? room's
-- "hard" or "strong" (double a trainer's or a wild's).
function R.points(kind, floor, bag)
  local base = kind == "boss" and (R.BOSS_POINTS[floor] or 0) or (R.POINTS[kind] or 0)
  return bag and base or base * 2
end

-- An outcome of the engine's battle: "lose", a win that pays ("win",
-- "caught"), or one that only clears the room (a wild mon run from).
function R.outcome(result)
  if result == "lose" or result == nil then return "lose" end
  if result == "win" or result == "caught" then return "win" end
  return "cleared"
end

-- ------------------------------------------------------------ the picks

-- The wild pool: every species of Johto's and Kanto's grass and water
-- tables, no legendary, with the lowest level it is met at.
function R.wildPool(encounters)
  local pool, at = {}, {}
  local regions = encounters and encounters.regions or {}
  local function add(species, level)
    if type(species) ~= "string" or R.LEGENDARY[species] then return end
    level = tonumber(level) or 1
    if not at[species] then
      at[species] = { species = species, level = level }
      pool[#pool + 1] = at[species]
    elseif level < at[species].level then
      at[species].level = level
    end
  end
  local function walk(slots)
    for _, slot in pairs(slots or {}) do
      if type(slot) == "table" then
        if slot.species then add(slot.species, slot.level) end
        for _, sub in pairs(slot) do
          if type(sub) == "table" and sub.species then add(sub.species, sub.level) end
        end
      end
    end
  end
  for _, kind in ipairs({ "grass", "water" }) do
    for mapId, entry in pairs(encounters and encounters[kind] or {}) do
      local region = regions[mapId]
      if region == "JOHTO" or region == "KANTO" then
        local slots = entry.slots or entry
        if slots.DAY or slots.MORN or slots.NITE then
          for _, time in ipairs({ "MORN", "DAY", "NITE" }) do walk(slots[time]) end
        else
          walk(slots)
        end
      end
    end
  end
  table.sort(pool, function(a, b) return a.species < b.species end)
  return pool
end

function R.wildPick(pool, seed, floor)
  if #pool == 0 then return nil end
  local rand = R.rng(seed, floor, 2)
  return pool[rand(#pool) + 1]
end

function R.bossPick(seed, floor)
  local list = R.BOSSES[floor >= 10 and 10 or 5]
  return list[R.rng(seed, floor, 4)(#list) + 1]
end

-- A boss team from the leader's rows: the same mons, moves and items, the
-- ace at `target` and the others moved by as much (up or down), at most
-- 100; a mon raised past its evolution evolves as LEVEL SCALING's do
-- (`evolve(species, from, to, item)`), a lowered one stays.
function R.bossParty(rows, target, evolve)
  local highest = 0
  for _, row in ipairs(rows or {}) do highest = math.max(highest, row.level or 0) end
  local shift = target - highest
  local out = {}
  for i, row in ipairs(rows or {}) do
    local level = clamp((row.level or 1) + shift)
    local species = row.species
    if evolve and level > (row.level or 1) then species = evolve(species, row.level or 1, level, row.item) or species end
    local moves = {}
    for j, m in ipairs(row.moves or {}) do moves[j] = m end
    out[i] = { level = level, species = species, item = row.item, moves = moves }
  end
  return out
end

-- The tower trainer of the room (0-based, of `n`).
function R.trainerPick(seed, floor, n)
  return R.rng(seed, floor, 3)(n)
end

-- The tower sets of a trainer's team: `size` of the floor's tier, no two of
-- one species or one held item (the tower's clauses).  `tiers` is the
-- cache's tier list (each a list of sets).  Returns { tier, index } picks.
function R.setPicks(tiers, seed, floor, size, tier)
  local rand = R.rng(seed, floor, 5)
  local sets = tiers[math.min(tier, #tiers - 1) + 1] or {}
  local picks, species, items = {}, {}, {}
  for _ = 1, 500 do
    if #picks >= size or #sets == 0 then break end
    local index = rand(#sets)
    local set = sets[index + 1] or {}
    if set.species and not species[set.species] and not (set.item and items[set.item]) then
      picks[#picks + 1] = { tier = math.min(tier, #tiers - 1), index = index }
      species[set.species] = true
      if set.item then items[set.item] = true end
    end
  end
  return picks
end

-- The item room's three, distinct.
function R.itemChoices(seed, floor)
  local list = floor >= R.HIGH_FLOOR and R.ITEMS.high or R.ITEMS.low
  local rand = R.rng(seed, floor, 6)
  local pool = {}
  for i, id in ipairs(list) do pool[i] = id end
  local out = {}
  for i = 1, 3 do
    local k = rand(#pool) + 1
    out[i] = table.remove(pool, k)
  end
  return out
end

-- What the ??? door `index` of the floor holds.
function R.mysteryKind(seed, floor, index)
  return R.pick(R.MYSTERY, R.rng(seed, floor, 8, index or 1))
end

-- The hard trainer's team: one mon more (at most six), one tier up (at
-- most the top one), the EVs of three floors on.
function R.hardSize(floor) return math.min(R.MAX_PARTY, R.partySize(floor) + 1) end
function R.hardTier(floor) return math.min(3, R.tier(floor) + 1) end
function R.hardEvs(floor) return R.evs(floor + R.HARD_EXTRA_FLOORS) end
function R.strongLevel(ref, floor) return clamp(R.wildLevel(ref, floor) + R.STRONG_LEVELS) end

-- The prize's three, distinct, of the species `known(id)` accepts.  With
-- `missing` (true for a species the player has not caught), the last of the
-- three is a starter it accepts, while there is one; the first two are the
-- draw's own either way.
function R.prizeChoices(seed, known, missing)
  local pool = {}
  for _, id in ipairs(R.PRIZES) do
    if not known or known(id) then pool[#pool + 1] = id end
  end
  local rand = R.rng(seed, R.FLOORS, 9)
  local out = {}
  for i = 1, math.min(3, #pool) do out[i] = table.remove(pool, rand(#pool) + 1) end
  if missing then
    local starters = {}
    for _, id in ipairs(R.STARTERS) do
      if (not known or known(id)) and missing(id) then starters[#starters + 1] = id end
    end
    if #starters > 0 then
      out[math.max(1, math.min(3, #out + 1))] = starters[R.rng(seed, R.FLOORS, 10)(#starters) + 1]
    end
  end
  return out
end

-- ------------------------------------------------------------ the state

-- save.gleamingRogue: the run (`active`, `floor`, `doors`, `room`, `bag`,
-- `seed`, `bp`), the records (`best`, `wins`, `runs`, `noBag`, `mostBp`)
-- and a prize not yet taken (`prize` true, `prizeChoices` its three);
-- `last` is how the last run ended, for the lobby's line.
function R.state(save)
  local s = save.gleamingRogue
  if type(s) ~= "table" then
    s = {}
    save.gleamingRogue = s
  end
  s.best, s.wins, s.runs = s.best or 0, s.wins or 0, s.runs or 0
  s.noBag, s.mostBp = s.noBag or 0, s.mostBp or 0
  return s
end

function R.active(save)
  local s = save and save.gleamingRogue
  return type(s) == "table" and s.active and true or false
end

function R.start(save, bag, seed)
  local s = R.state(save)
  s.active, s.floor, s.bag, s.seed, s.bp, s.room = true, 1, bag and true or false, seed, 0, nil
  s.runs = s.runs + 1
  s.best = math.max(s.best, 1)
  s.doors = R.rollDoors(seed, 1)
  s.last = nil
  return s
end

-- Through door `index`: the room the run is in, until it is cleared.
-- A ??? door's room is rolled here, and kept with the room.
function R.enter(save, index)
  local s = R.state(save)
  s.room = { door = index, kind = s.doors[index] }
  if s.room.kind == "mystery" then s.room.mystery = R.mysteryKind(s.seed, s.floor, index) end
  return s.room
end

-- Points paid now, into the tower's Battle Points.
function R.pay(save, points)
  if (points or 0) <= 0 then return 0 end
  local s = R.state(save)
  s.bp = (s.bp or 0) + points
  save.cartBattlePoints = math.min(R.MAX_BP, (save.cartBattlePoints or 0) + points)
  return points
end

-- The run over: "won", "lost" or "quit".
function R.finish(save, how)
  local s = R.state(save)
  if not s.active then return s end
  s.active, s.room = false, nil
  if how == "won" then
    s.wins = s.wins + 1
    if not s.bag then s.noBag = s.noBag + 1 end
  end
  s.mostBp = math.max(s.mostBp, s.bp or 0)
  s.last = { how = how, floor = s.floor, bp = s.bp or 0 }
  return s
end

-- A room cleared: "next" (the next floor's doors rolled) or "won" (the
-- prize's three drawn, `known` and `missing` as R.prizeChoices takes them).
function R.cleared(save, known, missing)
  local s = R.state(save)
  s.room = nil
  if s.floor >= R.FLOORS then
    R.finish(save, "won")
    s.prizeChoices = R.prizeChoices(s.seed, known, missing)
    s.prize = #s.prizeChoices > 0 or nil
    return "won"
  end
  s.floor = s.floor + 1
  s.best = math.max(s.best, s.floor)
  s.doors = R.rollDoors(s.seed, s.floor)
  return "next"
end

-- The prize taken (or nothing left to take).
function R.prizeTaken(save)
  local s = R.state(save)
  s.prize, s.prizeChoices = nil, nil
end

-- The bag on the run's maps: the Escape Rope never, anything else only when
-- the run took the bag.  `inside` the building, `running` a run's hallway
-- or room.
function R.itemRefused(itemId, inside, running, bag)
  if inside and itemId == "ESCAPE_ROPE" then return true end
  if running and not bag then return true end
  return false
end

return R
