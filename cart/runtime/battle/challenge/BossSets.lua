-- The bosses' own teams on DIFFICULTY Hard and Ultra
-- (docs/dev/boss-sets-plan.md).
--
-- On Hard and Ultra every boss battle with an entry here fights with a team
-- written by hand: species, item, ability, nature and four moves per slot,
-- nothing of Polished's.  Normal keeps Polished's teams.  Hard and Ultra
-- share the table; Ultra's identity is its size (always six) and its
-- levels (the reference plus two, Scaling.lua).
--
-- The teams live in one file per wave under challenge/bosssets/ (the plan's
-- PRs: the Johto leaders and Prof. Elm first).  A wave file answers
-- { [trainer id] = team }, a team being:
--
--   {
--     badges = 0,        -- the fewest badges the player has at this battle
--                        -- (the early limits of decision 6 read it)
--     six = true,        -- optional: six on Hard whatever the badges
--                        -- (the rivals from Ecruteak on)
--     strict = true,     -- optional: written only over the very species
--                        -- the rows expect (the Rocket teams of #651: with
--                        -- EXTRAS Off the ROM's rows play, and the old path)
--     order = { 4, 1, 2, 3 }, -- optional: the ROM row each of ours takes,
--                        -- when ours fight in another order than Polished's
--     plan = "...",      -- the team's game plan, one line
--     { "SPECIES", item = "ITEM", ability = "ABILITY", nature = "NATURE",
--       moves = { four ids }, add = n, was = "ROM_SPECIES", why = "...",
--       up = { MOVE = { "STRONGER", "STRONGEST" } } },
--     ...
--   }
--
-- The rows are in battle order.  A row without `add` is one of the ROM's
-- rows, in the ROM's order (or in the team's `order`): its level is the ROM row's (LEVEL SCALING raises
-- it as today) and its species is ours (`was` and `why` say which species
-- it replaced and the reason; decision 5).  `kept = true` beside them: the
-- species is the one the team had before Polished 3.3.0 changed the row,
-- and it does not count as one of the two changes a team may have.  A row with `add = n` is the
-- n-th slot of a bigger team (Bosses.size: Hard grows one a Johto badge up
-- to six, Ultra is six); it is left out while the team has fewer than n
-- added slots, and comes at a level between the team's lowest and the ace
-- (Bosses.extraLevel).
--
-- A written species is final: LEVEL SCALING does not evolve it nor teach it
-- moves.  Only when the team was raised EVOLVE_RAISE levels or more and
-- the species is past an evolution does it evolve; then it takes the set
-- picker's moves (Sets.moves) and a fitting item (Items.refit).
--
-- The early gyms' power cap (gpicart, 2026-12-02): 60 up to Bugsy, 65 at
-- Whitney, 80 at Morty, none from Chuck on.  The cap reads the player's
-- effective badges: the most of the team's `badges`, the player's Johto
-- badges and the badges the ace's level stands for (BossSets.LEVEL_BADGES:
-- LEVEL SCALING raises a boss to the player's level, so a player who comes
-- to Bugsy at Morty's level meets Morty's cap).  A row's `up` swaps a move
-- for the strongest of its list whose power the effective cap allows: the
-- same set with the moves the player could have too.
--
-- The icons (bosssets/icons.lua): each boss's species that never change.
-- tests/polished_cart_boss_sets_test.lua checks the rows against the ROM.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local Sets = require(BASE .. "Sets")
local Bosses = require(BASE .. "Bosses")

local BossSets = {}

-- The waves, in the plan's order.  Each is challenge/bosssets/<name>.lua.
BossSets.WAVES = { "johto_leaders", "elm", "rivals", "rematches", "league_kanto", "specials_a", "specials_b" }
BossSets.EVOLVE_RAISE = 8

-- trainer id -> team
BossSets.TEAMS = {}
-- trainer id -> the wave it came from
BossSets.WAVE_OF = {}
for _, wave in ipairs(BossSets.WAVES) do
  for id, team in pairs(require(BASE .. "bosssets." .. wave)) do
    assert(BossSets.TEAMS[id] == nil, "BossSets: " .. id .. " written twice")
    BossSets.TEAMS[id] = team
    BossSets.WAVE_OF[id] = wave
  end
end
BossSets.ICONS = require(BASE .. "bosssets.icons")

-- The team for a trainer entry, or nil.
function BossSets.of(entry)
  local tr = entry and entry.trainer
  return tr and tr.id and BossSets.TEAMS[tr.id] or nil
end

-- The team's rows split: the ROM's rows (in order) and the added ones (by
-- their `add`).
function BossSets.split(team)
  local rom, added = {}, {}
  for _, row in ipairs(team or {}) do
    if row.add then added[row.add] = row else rom[#rom + 1] = row end
  end
  return rom, added
end

-- A list with one entry for every ROM row (a party, the trainer's rows) in
-- the order the team fights in.
function BossSets.ordered(team, list)
  if not team.order then return list end
  local out = {}
  for i, k in ipairs(team.order) do out[i] = list[k] end
  return out
end

local function moveList(ids, data)
  local out = {}
  for _, id in ipairs(ids or {}) do
    local m = data.moves and data.moves[id]
    out[#out + 1] = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
  end
  return out
end

-- The ability slot (1-3) of `name` in a list, or nil.
function BossSets.abilitySlot(list, name)
  for i, a in ipairs(list or {}) do if a == name then return i end end
  return nil
end

-- The row's nature and ability (by its slot in the species' three).
local function personality(mon, row, env)
  if type(mon.dvs) ~= "table" then return end
  if row.nature then mon.dvs.nature = row.nature end
  local list = env.abilitiesOf and env.abilitiesOf(mon)
  local slot = row.ability and BossSets.abilitySlot(list, row.ability)
  if slot then mon.dvs.abilitySlot = slot end
end

-- One Pokemon as its row writes it.  `raise`: how many levels LEVEL
-- SCALING raised the team.
-- The row's moves under `cap` (nil: no cap): each move with an `up` list
-- becomes the strongest of the list that fits, else stays.
function BossSets.movesUnder(row, cap, data)
  local out = {}
  for i, id in ipairs(row.moves or {}) do
    out[i] = id
    for _, up in ipairs(row.up and row.up[id] or {}) do
      local def = data and data.moves and data.moves[up]
      if not cap or BossSets.power(up, def) <= cap then out[i] = up end
    end
  end
  return out
end

local function dress(mon, row, raise, env, cap)
  local data = env.data or {}
  local species, level = row[1], mon.level or 1
  local evolved
  if raise >= BossSets.EVOLVE_RAISE and env.evolve then
    -- The row's form, else the ROM's mon's: a signature form never evolves
    -- (Scaling.NEVER_EVOLVE, Yellow's Chuchu).
    local form = row.form or mon.form or (type(mon.dvs) == "table" and mon.dvs.form) or nil
    local into = env.evolve(species, level, form)
    if into and into ~= species then evolved, species = species, into end
  end
  if mon.species ~= species then
    if env.rebuild then env.rebuild(mon, species, level) else mon.species = species end
  end
  if row.form and env.setForm then env.setForm(mon, row.form) end
  mon.cartScaledEvolved = evolved
  if evolved then
    local ids = Sets.moves(species, level, env.badges or 0, data, { form = Sets.formOf(mon) })
    mon.moves = moveList(ids, data)
  else
    mon.moves = moveList(BossSets.movesUnder(row, cap, data), data)
  end
  mon.item = row.item and (env.itemId and env.itemId(row.item) or row.item) or nil
  mon.cartChallengeItem = row.item and true or nil
  if evolved and mon.cartChallengeItem then Bosses.refit({ mon }, env) end
  personality(mon, row, env)
  mon.cartBossSet = true
  if env.restat then env.restat(mon) end
  return mon
end

-- Marks each ROM row's place; answers the team's lowest level.
local function markRows(party)
  local low = math.huge
  for i, mon in ipairs(party) do
    mon.cartBossRow = i
    low = math.min(low, mon.level or 1)
  end
  return low
end

-- Builds the boss team in `party` (in place) from its written team.
-- `env`: difficulty, johtoBadges, badges, data, itemId(id), newMon(species,
-- level, ace), evolve(species, level), rebuild(mon, species, level),
-- abilitiesOf(mon), setForm(mon, form), restat(mon).  Answers how many
-- Pokemon were written, or nil when the team is not ours to write (no
-- entry, a randomized team, the ROM's rows not as the table expects).
function BossSets.build(entry, party, env)
  local team = BossSets.of(entry)
  if not team or type(party) ~= "table" or #party == 0 then return nil end
  local romRows, added = BossSets.split(team)
  if #party ~= #romRows then return nil end
  local fighters = BossSets.ordered(team, party)
  for i, mon in ipairs(fighters) do
    if mon.isEgg or mon.cartRandomized then return nil end
    if team.strict and mon.species ~= romRows[i][1] and mon.species ~= romRows[i].was then return nil end
  end
  local addCount = #added
  local want = Bosses.size(env.difficulty, env.johtoBadges or env.badges, #romRows, team.six and { six = true } or nil)
  local nAdd = math.max(0, math.min(want - #romRows, addCount))
  local ace = fighters[#fighters]
  local raise = math.max(0, (ace.level or 1) - (ace.cartRaisedFrom or ace.level or 1))
  local cap = BossSets.powerCap(BossSets.effectiveBadges(team, env.johtoBadges or env.badges, ace.level))
  local low = markRows(party)
  local out, k = {}, 0
  for _, row in ipairs(team) do
    if row.add then
      if row.add <= nAdd and env.newMon then
        local level = Bosses.extraLevel(row.add, addCount, low, ace.level or 1)
        local mon = env.newMon(row[1], level, ace)
        if mon then
          mon.cartBossExtra = true
          if raise > 0 then mon.cartRaisedFrom = math.max(1, level - raise) end
          out[#out + 1] = dress(mon, row, raise, env, cap)
        end
      end
    else
      k = k + 1
      out[#out + 1] = dress(fighters[k], row, raise, env, cap)
    end
  end
  for i = #party, 1, -1 do party[i] = nil end
  for i, mon in ipairs(out) do party[i] = mon end
  return #out
end

-- ------------------------------------------------------------ the rules
-- What tests/polished_cart_boss_sets_test.lua and tools/boss_report.lua
-- check every row against (the plan's decisions 5 and 6 and "How a team
-- is written").

-- Items and moves no boss set carries.
BossSets.OUT_ITEMS = { FOCUS_BAND = true, BRIGHTPOWDER = true, KINGS_ROCK = true, QUICK_CLAW = true }
BossSets.OUT_MOVES = { DOUBLE_TEAM = true, MINIMIZE = true, MUD_SLAP = true, FORESIGHT = true, SWIFT = true }
-- Koga and Janine keep evasion on one Pokemon each, their signature.
BossSets.EVASION_KEPT = { KOGA = 1, JANINE = 1 }
BossSets.EVASION_MOVES = { DOUBLE_TEAM = true, MINIMIZE = true }
-- Two-turn attacks: only with their item (Power Herb) or their weather.
BossSets.TWO_TURN = { EFFECT_SOLAR_BEAM = "sun", EFFECT_FLY = false, EFFECT_RAZOR_WIND = false,
  EFFECT_SKY_ATTACK = false, EFFECT_SKULL_BASH = false }
BossSets.SUN = { SUNNY_DAY = true }
BossSets.SUN_ABILITIES = { DROUGHT = true }

-- A leader's or Elite Four member's type (decision 5): an added slot is of
-- it, and a team has no more Pokemon off it than the ROM's (one at most).
BossSets.LEADER_TYPES = {
  FALKNER = "FLYING", BUGSY = "BUG", WHITNEY = "NORMAL", MORTY = "GHOST", CHUCK = "FIGHTING", JASMINE = "STEEL",
  PRYCE = "ICE", CLAIR = "DRAGON", WILL = "PSYCHIC", KOGA = "POISON", BRUNO = "FIGHTING", KAREN = "DARK",
  CHAMPION = "DRAGON", BROCK = "ROCK", MISTY = "WATER", LT_SURGE = "ELECTRIC", ERIKA = "GRASS", JANINE = "POISON",
  SABRINA = "PSYCHIC", BLAINE = "FIRE",
}

-- The early limits (decision 6): the strongest attack by badges, the items
-- that wait.  A move's power for the cap: Return at full happiness.
BossSets.POWER_CAP = { { 2, 60 }, { 3, 65 }, { 4, 80 } }
-- The ROM aces' levels of Bugsy, Whitney, Morty and Chuck: a boss whose ace
-- is at one of them (or above) is fought at that leader's badges.
BossSets.LEVEL_BADGES = { { 31, 4 }, { 26, 3 }, { 21, 2 }, { 17, 1 } }
BossSets.ITEM_FROM = { LEFTOVERS = 3, CHOICE_BAND = 5, CHOICE_SPECS = 5, CHOICE_SCARF = 5, LIFE_ORB = 5 }
BossSets.CAP_POWER = { RETURN = 102, FRUSTRATION = 102 }

-- The highest power allowed below `badges`, or nil (no cap).
function BossSets.powerCap(badges)
  for _, cap in ipairs(BossSets.POWER_CAP) do
    if (badges or 0) < cap[1] then return cap[2] end
  end
  return nil
end

-- The badges a level stands for.
function BossSets.levelBadges(level)
  for _, lb in ipairs(BossSets.LEVEL_BADGES) do
    if (level or 0) >= lb[1] then return lb[2] end
  end
  return 0
end

-- The badges the cap reads: the team's, the player's, the ace's level's.
function BossSets.effectiveBadges(team, badges, aceLevel)
  return math.max(team and team.badges or 0, badges or 0, BossSets.levelBadges(aceLevel))
end

-- The lowest level at which `badges` are the effective ones by level.
function BossSets.badgeLevel(badges)
  local best = 0
  for _, lb in ipairs(BossSets.LEVEL_BADGES) do
    if lb[2] <= badges then best = math.max(best, lb[1]) end
  end
  return best
end

function BossSets.power(id, def)
  return BossSets.CAP_POWER[id] or (def and def.power) or 0
end

return BossSets
