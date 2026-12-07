-- The Battle Tower's challenge: engine/events/battle_tower/
-- battle_tower.asm, load_trainer.asm and trainer_text.asm, and
-- BT_PartySelect (engine/pokemon/party_menu.asm).
--
-- The state is PR 5's (BattleTower.lua: the save's SRAM block and the
-- streaks); the data is the cache's battle_tower.lua (the trainers, the tier
-- table, the four tiers of sets, the classes' sprites and genders, the
-- trainers' lines, the banned species).
--
--   SelectParticipants   the party menu in PARTYMENUACTION_BATTLE_TOWER
--                        dress: "Banned", "Able", "First".. beside each mon;
--                        A on an entered mon takes it out, on another opens
--                        Enter / Summary / Cancel (Summary / Cancel for a
--                        banned one); at three, the Species and Item Clauses,
--                        then "Enter battle?"
--   BeginChallenge       the selections kept, the count and the last
--                        parties cleared, seven distinct trainers of the 132;
--                        the seventh is the Tycoon (the Head in rental mode)
--                        when the streak modulo 21 is 14
--   LoadOpponent...      the opponent's sprite on the room's first object
--   battletowertext n    1 the greeting (a line drawn at random for the
--                        class's gender, kept for 2 and 3), 2 the player
--                        lost, 3 the player won
--   Battle               the three entered at L50, against three sets of the
--                        tiers BT_GetTierTable picks for the trainer's points,
--                        legal and not among the last three parties, at L50
--                        with the spread's DVs, the set's nature and ability
--                        and BT_GetEVsForTrainer's EVs; the party back as it
--                        was, healed.  NEXT, FACILITYBRAIN, WON or LOST; the
--                        points in the string buffer, the next number for
--                        the {NUM}
--
-- The Battle Factory (PR 7) is the same challenge in rental mode:
--   GenerateNextOpponent the lineup (six new rentals, or the player's three
--                        and the last foe's), then the opponent
--   NextRentalBattle     what is known of the opponent; the three rentals
--                        chosen, or a trade with the last foe's three
--   Battle               the three rentals at L50 for the party
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TowerChallenge"):match("^(.-)[^%.]+$")
local BattleTower = require(ROOT .. "BattleTower")

local RomLines = require(ROOT .. "RomLines")

local T = {}

T.FORCED_LEVEL = 50
T.PARTY_LENGTH = 3
T.SAVED_PARTIES = 3
T.MAX_EV = 252
-- BTCHALLENGE_*, constants/battle_tower_constants.asm.
T.NEXT, T.FACILITYBRAIN, T.WON, T.LOST = 0, 1, 2, 3

-- The party selection's lines (engine/pokemon/party_menu.asm) and the
-- Factory's (Special_BattleTower_NextRentalBattle, BT_SwapRentals), from the
-- ROM (RomLines); the menus' short labels are the cart's.
local RN, PROMPT = "Special_BattleTower_NextRentalBattle.", "{PROMPT}"
T.TEXT = require(ROOT .. "RomLines").table({
  tooMany = "BT_PartySelect.too_many_mons_text",
  sameSpecies = "BTText_SameSpecies",
  sameItem = "BTText_SameItem",
  three = { RN .. "ExpectThese3", after = PROMPT },
  two = { RN .. "ExpectThese2", after = PROMPT },
  exact = { RN .. "ExactMonUsingMove", after = PROMPT },
  some = { RN .. "SomeMonUsingMove", after = PROMPT },
  noType = { RN .. "NoTypePreference", after = PROMPT },
  favors = { RN .. "PrefersType", after = PROMPT },
  newRentals = { RN .. "NewRentalsText", after = PROMPT },
  trade = RN .. "TradeBeforeBattle",
  mustSwap = "BT_SwapRentals.MustSwapBetweenTeams",
}, {
  prompt = "Choose 3 battle <PK><MN>",
  confirm = "Enter battle?",
  tradeWhich = "Trade which <PK><MN>?",
})
T.LABELS = { "First", "Second", "Third" }

-- 0..n-1.  Tests replace it.
function T.random(n)
  if n <= 0 then return 0 end
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- The cache's table, set by apply.
T.data = nil

-- ------------------------------------------------------------ the rules

-- BT_CheckEnterState's ban: an egg, or a species of UberMons.
function T.banned(mon, bannedList)
  if type(mon) ~= "table" then return true end
  if mon.isEgg or mon.species == "EGG" then return true end
  for _, row in ipairs(bannedList or {}) do
    if row.species == mon.species then return true end
  end
  return false
end

-- BT_LegalityCheck over { species, item } rows: 0 legal, 1 two share a
-- species, 2 two share a held item (not in rental mode; no item is no item).
function T.legality(mons, rental)
  for i = 1, #mons - 1 do
    for j = i + 1, #mons do
      local a, b = mons[i], mons[j]
      if a.species == b.species then return 1 end
      if not rental and a.item and a.item ~= 0 and a.item == b.item then return 2 end
    end
  end
  return 0
end

-- The three 2-bit tiers of a tier table byte, low bits first.
function T.tiersOf(byte)
  local out = {}
  for i = 1, T.PARTY_LENGTH do
    out[i] = byte % 4
    byte = math.floor(byte / 4)
  end
  return out
end

-- Shuffle16: for c from n-1 down to 1, swap c with one of 0..c.
function T.shuffle(list, random)
  random = random or T.random
  for c = #list - 1, 1, -1 do
    local a = random(c + 1)
    list[a + 1], list[c + 1] = list[c + 1], list[a + 1]
  end
  return list
end

-- BT_GetTierTable: the row of the trainer's points (at most 8), one of its
-- two bytes at random, the tiers shuffled.
function T.tierPicks(save, data, random)
  return T.tierPicksFor(data, BattleTower.pointsForTrainer(save, BattleTower.curTrainer(save)), random)
end

-- The same for a battle worth `bp` points (the Battle Arcade's).
function T.tierPicksFor(data, bp, random)
  random = random or T.random
  if bp > 8 then bp = 8 end
  local row = (data.tierTable or {})[bp] or { 0, 0 }
  local byte = row[random(2) + 1] or 0
  local picks = {}
  for i, tier in ipairs(T.tiersOf(byte)) do picks[i] = { tier = tier } end
  return T.shuffle(picks, random)
end

-- BT_GetTargetTier: the tier, the last one past the end.
function T.tier(data, tier)
  local tiers = data.tiers or {}
  return tiers[math.min(tier, #tiers - 1) + 1] or {}
end

-- CheckSetRepeats: a (tier, index) pair of `picks` found in `seen`.
function T.repeats(picks, seen)
  for _, p in ipairs(picks) do
    for _, q in ipairs(seen or {}) do
      if p.tier == q.tier and p.index == q.index then return true end
    end
  end
  return false
end

-- Palmer's and Thorton's fixed teams (gpicart's decision for
-- his port, gpicart's earlier port's battle-frontier-plan.md; 3.2.3 draws them random
-- sets as anyone).  Silver the first time a brain is met (the room begun on
-- a streak of 14), gold after.  Each member is a set of the ROM's own pool:
-- gpicart's tier A and B are the pool's top two tiers (3 and 2), his numbers
-- the 0-based index, and each carries the species and item it is checked
-- against.
T.BRAIN_TEAMS = {
  TOWERTYCOON = {
    silver = { { 3, 9, "GYARADOS", "CHOICE_BAND" }, { 2, 108, "RHYPERIOR", "ASSAULT_VEST" },
      { 3, 82, "DRAGONITE", "LUM_BERRY" } },
    gold = { { 3, 17, "ALAKAZAM", "FOCUS_SASH" }, { 3, 58, "SNORLAX", "LEFTOVERS" },
      { 3, 25, "HERACROSS", "LIFE_ORB" } },
  },
  FACTORYHEAD = {
    silver = { { 3, 23, "SCIZOR", "CHOICE_BAND" }, { 3, 31, "MAGNEZONE", "ASSAULT_VEST" },
      { 2, 102, "SKARMORY", "LEFTOVERS" } },
    gold = { { 3, 86, "TYRANITAR", "LUM_BERRY" }, { 3, 30, "MAGNEZONE", "CHOICE_SPECS" },
      { 2, 43, "SCIZOR", "LIFE_ORB" } },
  },
}
-- The first brain room starts on a streak of 14; a later one on 35, 56...
T.BRAIN_SILVER_BELOW = 21

-- The brain's team for a room begun on `roomStart`: { tier, index } picks,
-- or nil (not a brain, or a member the pool does not hold, so the brain
-- draws random sets as 3.2.3's does).  A member whose number is off is the
-- one set of its tier with its species and item.
function T.brainTeam(data, class, roomStart)
  local teams = T.BRAIN_TEAMS[class]
  if not teams then return nil end
  local team = (roomStart or 0) < T.BRAIN_SILVER_BELOW and teams.silver or teams.gold
  local picks = {}
  for i, m in ipairs(team) do
    local tier, index, species, item = m[1], m[2], m[3], m[4]
    local sets = T.tier(data, tier)
    local set = sets[index + 1]
    if not (set and set.species == species and set.item == item) then
      index = nil
      for j, other in ipairs(sets) do
        if other.species == species and other.item == item then
          if index then return nil end
          index = j - 1
        end
      end
      if not index then return nil end
    end
    picks[i] = { tier = tier, index = index }
  end
  return picks
end

-- GenerateOpponentTrainer: random sets of the picked tiers until the team is
-- legal and repeats none of the last parties (nor, in rental mode, the six of
-- `lineup`: the rentals offered, or the player's three and the last foe's);
-- then the team becomes the newest of the saved parties.  Palmer and
-- Thorton bring their fixed team instead (T.brainTeam).
function T.generateOpponent(save, data, random, lineup)
  random = random or T.random
  local sram = BattleTower.sram(save)
  local rental = BattleTower.inRentalMode(save)
  local tiers = T.tierPicks(save, data, random)
  local seen = {}
  for _, party in ipairs(sram.otParties or {}) do
    for _, p in ipairs(party) do seen[#seen + 1] = p end
  end
  local _, trainer = T.currentTrainer(save, data)
  -- The streak is the room's start until the room ends (T.afterWin).
  -- With EXTRAS off they draw random sets, as 3.2.3's do.
  local extras = require(ROOT .. "Options").extrasOn(save)
  local picks = trainer and extras and T.brainTeam(data, trainer.class, (BattleTower.curStreak(save)))
  for _ = 1, picks and 0 or 1000 do
    picks = {}
    local mons = {}
    for i, t in ipairs(tiers) do
      local sets = T.tier(data, t.tier)
      local index = random(#sets)
      picks[i] = { tier = t.tier, index = index }
      local set = sets[index + 1] or {}
      mons[i] = { species = set.species, item = set.item }
    end
    local ok = T.legality(mons, rental) == 0
    if ok and rental and T.repeats(picks, lineup) then ok = false end
    if ok and T.repeats(picks, seen) then ok = false end
    if ok then break end
  end
  sram.otParties = sram.otParties or {}
  table.insert(sram.otParties, picks)
  while #sram.otParties > T.SAVED_PARTIES do table.remove(sram.otParties, 1) end
  return picks
end

-- A legal team of `tiers` (T.tierPicksFor's) repeating none of `seen`'s
-- sets, as GenerateOpponentTrainer draws one (the Battle Arcade's foes,
-- phase 17).  The picks, or the last draw after 1000 tries.
function T.drawTeam(data, tiers, random, seen)
  random = random or T.random
  local picks
  for _ = 1, 1000 do
    picks = {}
    local mons = {}
    for i, t in ipairs(tiers) do
      local sets = T.tier(data, t.tier)
      local index = random(#sets)
      picks[i] = { tier = t.tier, index = index }
      local set = sets[index + 1] or {}
      mons[i] = { species = set.species, item = set.item }
    end
    if T.legality(mons) == 0 and not T.repeats(picks, seen) then break end
  end
  return picks
end

-- NewRentalTeam: six rentals from both bytes of the tier table's row for the
-- sixth trainer's points plus one per six swaps (at most 8), the tiers
-- shuffled, one random set of each until no two share a species.
function T.newRentalTeam(save, data, random)
  random = random or T.random
  local swaps = BattleTower.streaks(save).swapCount or 0
  local bp = BattleTower.pointsForTrainer(save, 5) + math.floor(swaps / 6)
  if bp > 8 then bp = 8 end
  local row = (data.tierTable or {})[bp] or { 0, 0 }
  local tiers = {}
  for _, byte in ipairs({ row[1] or 0, row[2] or 0 }) do
    for _, tier in ipairs(T.tiersOf(byte)) do tiers[#tiers + 1] = tier end
  end
  T.shuffle(tiers, random)
  local picks
  for _ = 1, 1000 do
    picks = {}
    local mons = {}
    for i, tier in ipairs(tiers) do
      local sets = T.tier(data, tier)
      local index = random(#sets)
      picks[i] = { tier = tier, index = index }
      local set = sets[index + 1] or {}
      mons[i] = { species = set.species, item = set.item }
    end
    if T.legality(mons, true) == 0 then break end
  end
  return picks
end

-- Special_BattleTower_GenerateNextOpponent's lineup: new rentals before the
-- first battle; after it, the player's three (sBT_MonParty) and the last
-- foe's (sBT_OTMonParty3).
function T.rentalLineup(save, data, random)
  if BattleTower.curTrainer(save) == 0 then return T.newRentalTeam(save, data, random) end
  local sram = BattleTower.sram(save)
  local out = {}
  for _, p in ipairs(sram.monParty or {}) do out[#out + 1] = { tier = p.tier, index = p.index } end
  local last = (sram.otParties or {})[#(sram.otParties or {})] or {}
  for _, p in ipairs(last) do out[#out + 1] = { tier = p.tier, index = p.index } end
  return out
end

-- How much NextRentalBattle tells of the next opponent, by the Factory
-- streak: the three names, two names, the first mon and its first move, a
-- mon with that move, then the favoured type.
function T.revealKind(streak)
  streak = streak or 0
  if streak > 255 then return "type" end
  if streak < 7 then return "three" end
  if streak < 14 then return "two" end
  if streak < 21 then return "exact" end
  if streak < 28 then return "some" end
  return "type"
end

-- NextRentalBattle's most common type, as the ROM computes it: the loop
-- never moves its pointer (`ld a, [de]` with `de` fixed), so it counts the
-- first foe's first type among the six type slots (a second type equal to
-- the first is -1).  Twice or more: that type; once: no preference.
function T.favoredType(typesList)
  local slots = {}
  for _, types in ipairs(typesList or {}) do
    local a, b = types[1], types[2]
    slots[#slots + 1] = a
    slots[#slots + 1] = (b ~= nil and b ~= a) and b or false
  end
  local first = slots[1]
  if not first then return nil end
  local count = 0
  for _, t in ipairs(slots) do if t == first then count = count + 1 end end
  return count > 1 and first or nil
end

-- A legal swap of BT_SwapRentals: one of the player's three for one of the
-- last foe's three.  Returns the error text or nil.
function T.swapError(from, to)
  if (from <= T.PARTY_LENGTH) == (to <= T.PARTY_LENGTH) then return T.TEXT.mustSwap end
  return nil
end

-- Special_BattleTower_BeginChallenge.
function T.beginChallenge(save, selections, random)
  random = random or T.random
  local sram = BattleTower.sram(save)
  local rental = BattleTower.inRentalMode(save)
  sram.selections = {}
  if not rental then
    for i, v in ipairs(selections or {}) do sram.selections[i] = v end
  else
    -- In rental mode sBT_MonParty is blanked; the rentals come later.
    sram.monParty = {}
  end
  T.lineup = nil
  sram.curTrainerAndSwap = 0
  sram.otParties = {}
  local trainers = {}
  while #trainers < BattleTower.STREAK_LENGTH do
    local pick = random(BattleTower.NUM_TRAINERS)
    local dup = false
    for _, t in ipairs(trainers) do if t == pick then dup = true end end
    if not dup then trainers[#trainers + 1] = pick end
  end
  local streak = BattleTower.curStreak(save)
  if streak % (BattleTower.STREAK_LENGTH * 3) == BattleTower.STREAK_LENGTH * 2 then
    trainers[BattleTower.STREAK_LENGTH] = rental and BattleTower.FACTORYHEAD or BattleTower.TOWERTYCOON
  end
  sram.trainers = trainers
  local commit = BattleTower.env.writeThrough
  if commit then commit(save) end
  return trainers
end

-- The current opponent's index (0-based) and its row.
function T.currentTrainer(save, data)
  local sram = BattleTower.sram(save)
  local index = (sram.trainers or {})[BattleTower.curTrainer(save) + 1] or 0
  return index, (data and data.trainers or {})[index + 1]
end

-- BT_GetEVsForTrainer, before DivideModernEVs: (streak + trainer) * 16 in
-- the Tower, below 16 of them; 252 past that and always in the Factory.
function T.evs(save, trainer)
  if BattleTower.inRentalMode(save) then return T.MAX_EV end
  local streak = BattleTower.streaks(save).towerCur or 0
  if streak > 255 then return T.MAX_EV end
  local a = streak + (trainer or 0)
  if a >= 16 then return T.MAX_EV end
  return a * 16
end

-- BattleTowerText's line: the class's table (the Tycoon's and the Head's
-- have one), `kind` 1 greeting, 2 the player lost, 3 the player won.
function T.lineLabel(data, class, kind, index)
  local texts = data.texts or {}
  local list
  if class == "TOWERTYCOON" then list = texts.BTTycoonTexts
  elseif class == "FACTORYHEAD" then list = texts.BFHeadTexts
  elseif (data.classFemale or {})[class] then list = texts.BTFemaleTrainerTexts
  else list = texts.BTMaleTrainerTexts end
  list = list or {}
  local rows = (kind == 1 and list.greeting) or (kind == 2 and list.lost) or list.won or {}
  return rows[(index or 0) + 1], #(list.greeting or {})
end

-- ------------------------------------------------------------ the mons

local function moveRows(gameData, moves)
  local out = {}
  for _, id in ipairs(moves or {}) do
    local def = gameData.moves and gameData.moves[id]
    if def then out[#out + 1] = { id = id, pp = def.pp or 0, maxPp = def.pp or 0 } end
  end
  return out
end

-- BT_AppendOTMon and BT_SetLevel for one set: an engine mon at `level`.
-- `env` = { Mon, Stats, Identity, Forms, itemId }.
function T.buildMon(gameData, set, level, ev, env)
  local mon = env.Mon.new(gameData, set.species, level, {
    moves = moveRows(gameData, set.moves),
    item = set.item and env.itemId(set.item) or nil,
    dvs = { attack = 15, defense = 15, speed = 15, special = 15 },
    happiness = 255,
  })
  if not mon then return nil end
  local def = env.Identity.state.species[set.species] or {}
  local info = env.Stats.trainerMon({ evs = ev },
    { dvs = set.dvs, personality = set.personality, gender = set.gender }, 1, 0, def.index or 0)
  mon.dvs = info.dvs
  mon.statExp = info.evs
  -- If Speed DV is zero, also set Speed EV to zero.
  if (info.dvs.speed or 0) == 0 and type(mon.statExp) == "table" then mon.statExp.speed = 0 end
  mon.happiness = 255
  mon.shiny = info.dvs.shiny
  if set.form and env.Forms then
    env.Forms.set(mon, set.form)
    local formDef = env.Forms.def(gameData, mon.species, set.form)
    if formDef then mon.types = formDef.types end
  end
  local speciesDef = gameData.pokemon and gameData.pokemon[mon.species]
  mon.gender = env.Mon.gender(speciesDef, mon.dvs, { species = mon.species, level = mon.level })
  mon.hp = nil
  env.Identity.restat(mon, gameData)
  mon.status = nil
  return mon
end

local function copy(t, seen)
  if type(t) ~= "table" then return t end
  seen = seen or {}
  if seen[t] then return seen[t] end
  local out = {}
  seen[t] = out
  for k, v in pairs(t) do out[copy(k, seen)] = copy(v, seen) end
  return setmetatable(out, getmetatable(t))
end
T.copy = copy

-- A party mon entered, at `level` (BT_SetLevel: the level, its experience,
-- the stats from them), healed.  The party itself is not touched.
function T.entrant(gameData, mon, level, env)
  local c = copy(mon)
  c.level = level
  local def = gameData.pokemon and gameData.pokemon[c.species]
  local growth = def and env.Mon.growthFor(gameData, def.growthRate)
  if growth then c.experience = env.Mon.experienceForLevel(growth, level) end
  c.hp = nil
  env.Identity.restat(c, gameData)
  c.hp = c.maxHp
  c.status = nil
  for _, m in ipairs(c.moves or {}) do if m.maxPp then m.pp = m.maxPp end end
  return c
end

-- HealParty.
function T.heal(party)
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg then
      mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
      mon.status = nil
      for _, m in ipairs(mon.moves or {}) do if m.maxPp then m.pp = m.maxPp end end
    end
  end
end

-- The engine mons of a list of (tier, index) picks, at `level`.
function T.buildSets(gameData, picks, level, ev)
  local out = {}
  for _, pick in ipairs(picks or {}) do
    local set = T.data and T.tier(T.data, pick.tier)[pick.index + 1]
    local mon = set and T.buildMon(gameData, set, level, ev, T.env)
    if mon then out[#out + 1] = mon end
  end
  return out
end

-- NextRentalBattle's line about the opponent.
function T.revealText(gameData, foes, streak, Specials)
  local function name(mon)
    local def = mon and gameData.pokemon and gameData.pokemon[mon.species]
    return (mon and mon.nickname) or (def and def.name) or tostring(mon and mon.species)
  end
  local function moveName(mon)
    local id = mon and mon.moves and mon.moves[1] and mon.moves[1].id
    local def = id and gameData.moves and gameData.moves[id]
    return (def and def.name) or tostring(id)
  end
  local kind = T.revealKind(streak)
  local text = T.TEXT[kind]
  if kind == "type" then
    local types = {}
    for i, mon in ipairs(foes or {}) do
      local def = gameData.pokemon and gameData.pokemon[mon.species]
      types[i] = mon.types or (def and def.types) or {}
    end
    local favored = T.favoredType(types)
    if not favored then return T.TEXT.noType end
    local names = Specials and Specials.state and Specials.state.typeNames or {}
    return RomLines.fill(T.TEXT.favors, names[favored] or tostring(favored))
  end
  -- The {STRBUF} slots in order: the names, or the name then the move.
  if kind == "three" then
    text = RomLines.fill(text, name(foes[1]), name(foes[2]), name(foes[3]))
  elseif kind == "two" then
    text = RomLines.fill(text, name(foes[1]), name(foes[2]))
  elseif kind == "exact" then
    text = RomLines.fill(text, name(foes[1]), moveName(foes[1]))
  elseif kind == "some" then
    text = RomLines.fill(text, moveName(foes[1]))
  end
  return text
end

-- ------------------------------------------------------------ the result

-- _RunBattleTowerTrainer after a win: the trainer counted, the points it
-- gave, and the next battle's number and kind.
function T.afterWin(save)
  local points = BattleTower.pointsForTrainer(save, BattleTower.curTrainer(save))
  local sram = BattleTower.sram(save)
  sram.curTrainerAndSwap = (sram.curTrainerAndSwap or 0) + 1
  local commit = BattleTower.env.writeThrough
  if commit then commit(save) end
  local beaten = BattleTower.curTrainer(save)
  if beaten >= BattleTower.STREAK_LENGTH then return T.WON, points end
  local nextNumber = BattleTower.curStreak(save) + beaten + 1
  local index = (sram.trainers or {})[beaten + 1] or 0
  if index >= BattleTower.NUM_TRAINERS then return T.FACILITYBRAIN, points, nextNumber end
  return T.NEXT, points, nextNumber
end

-- ------------------------------------------------------------ the screen

-- BT_PartySelect over the party menu.  done(selections) with three party
-- slots, or done(nil) on B / Cancel.  `list`: the six rentals in rental
-- mode (LoadRentalParty puts them in the party), else the party.
-- `length`: how many are entered (3; 1 in the Battle Hall, phase 17, with
-- no clause to check and its own prompt).
function T.selectParticipants(game, done, list, length, prompt)
  local data = T.data or {}
  length = length or T.PARTY_LENGTH
  local Screens = require("src.ui.Screens")
  local stack = game and game.stack
  local party = list or (game.save and game.save.party) or {}
  local sel = {}
  local finished = false
  local function finish(value)
    if finished then return end
    finished = true
    if stack then stack:pop() end
    done(value)
  end
  local function entry(slot)
    for n, s in ipairs(sel) do if s == slot then return n end end
  end
  local ok, menu = pcall(Screens.push, game, "Gen2PartyMenu", {
    battleSubmenu = true,
    party = list,
    prompt = prompt or T.TEXT.prompt,
    onCancel = function() finish(nil) end,
  })
  menu = ok and (menu or (stack and stack:top())) or nil
  if not (menu and stack and stack:top() == menu) then return done(nil) end
  menu.cartLabel = function(i, mon)
    if T.banned(mon, data.banned) then return "Banned" end
    local n = entry(i)
    return n and T.LABELS[n] or "Able"
  end
  local function confirm(m)
    m.submenu = { index = 1, battle = true, left = 14, top = 13, prompt = T.TEXT.confirm, items = {
      { id = "BT_YES", label = "Yes", onSelect = function()
        local out = {}
        for i = 1, length do out[i] = sel[i] end
        finish(out)
      end },
      { id = "BT_NO", label = "No", onSelect = function() end },
    } }
  end
  local function enter(m, slot)
    if #sel >= length then return m:refuse(T.TEXT.tooMany:gsub("[\n\v]", " ")) end
    sel[#sel + 1] = slot
    if #sel < length then return end
    local rows = {}
    for i, s in ipairs(sel) do rows[i] = { species = party[s].species, item = party[s].item } end
    local rule = T.legality(rows, list ~= nil)
    if rule ~= 0 then
      sel = {}
      return m:refuse((rule == 1 and T.TEXT.sameSpecies or T.TEXT.sameItem):gsub("[\n\v]", " "))
    end
    confirm(m)
  end
  menu.openSubmenu = function(m)
    local slot = m.index
    local mon = m.party[slot]
    if not mon then return end
    if entry(slot) then
      -- BT_RemoveCurSelection: the later ones move up.
      table.remove(sel, entry(slot))
      return
    end
    local items = {}
    if not T.banned(mon, data.banned) then
      items[#items + 1] = { id = "BT_ENTER", label = "Enter", onSelect = function() enter(m, slot) end }
    end
    items[#items + 1] = { id = "STATS", label = "Summary" }
    items[#items + 1] = { id = "BT_CANCEL", label = "Cancel", onSelect = function() end }
    m.submenu = { items = items, index = 1, mon = mon, slot = slot, battle = true,
      left = 10, top = 17 - 2 * #items }
  end
  return menu
end

-- BT_SwapRentals over the party menu: the player's three (First, Second,
-- Third) and the last foe's three.  A picks one, A again the other; a swap
-- within one team is refused; a swap that breaks the Species Clause is
-- undone; "Enter battle?" Yes keeps it, No (or B) undoes it.  done(true)
-- once a swap is kept (`mons` and `picks` swapped in place), done(false) on
-- B at the first pick.
function T.swapRentals(game, mons, picks, done)
  local Screens = require("src.ui.Screens")
  local stack = game and game.stack
  local finished = false
  local function finish(value)
    if finished then return end
    finished = true
    if stack then stack:pop() end
    done(value)
  end
  local ok, menu = pcall(Screens.push, game, "Gen2PartyMenu", {
    battleSubmenu = true,
    party = mons,
    prompt = T.TEXT.tradeWhich,
    onCancel = function() finish(false) end,
  })
  menu = ok and (menu or (stack and stack:top())) or nil
  if not (menu and stack and stack:top() == menu) then return done(false) end
  menu.switchPrompt = T.TEXT.tradeWhich
  menu.cartLabel = function(i)
    return i <= T.PARTY_LENGTH and T.LABELS[i] or "Able"
  end
  local function swap(a, b)
    mons[a], mons[b] = mons[b], mons[a]
    picks[a], picks[b] = picks[b], picks[a]
  end
  menu.openSubmenu = function(m)
    if m.party[m.index] then m.switchFrom = m.index end
  end
  menu.finishSwitch = function(m)
    local from, to = m.switchFrom, m.index
    m.switchFrom = nil
    if not (from and to) or from == to then return end
    local err = T.swapError(from, to)
    if err then return m:refuse(err:gsub("[\n\v]", " ")) end
    swap(from, to)
    local rows = {}
    for i = 1, T.PARTY_LENGTH do rows[i] = { species = mons[i].species, item = mons[i].item } end
    local rule = T.legality(rows, true)
    if rule ~= 0 then
      swap(from, to)
      return m:refuse((rule == 1 and T.TEXT.sameSpecies or T.TEXT.sameItem):gsub("[\n\v]", " "))
    end
    local function back() swap(from, to) end
    m.submenu = { index = 1, battle = true, left = 14, top = 13, prompt = T.TEXT.confirm, onBack = back, items = {
      { id = "BT_YES", label = "Yes", onSelect = function() finish(true) end },
      { id = "BT_NO", label = "No", onSelect = back },
    } }
  end
  local updateSubmenu = Patch.original(menu, "updateSubmenu")
  Patch.wrap(menu, "updateSubmenu", function(m, input)
    local sub = m.submenu
    local b = input and input.wasPressed and input:wasPressed("b")
    updateSubmenu(m, input)
    if b and sub and sub.onBack then sub.onBack() end
  end)
  return menu
end

-- ------------------------------------------------------------ apply

function T.apply(_mod, cache, Specials, Items, Log)
  local data = cache and cache:data("battle_tower")
  if not (data and data.trainers and #data.trainers > 0) then
    if Log then Log.say("battle tower: no battle_tower.lua in the cache, the challenge is off") end
    return false
  end
  T.data = data
  local romText = cache:data("rom_text") or {}
  local EngineSpecials = require("src.script.gen2.Specials")
  local env = {
    Mon = require("src.battle.gen2.Mon"),
    Stats = require(ROOT .. "battle.Stats"),
    Identity = require(ROOT .. "battle.Identity"),
    Forms = require(ROOT .. "Forms"),
    itemId = function(id) return Items and Items.engineId and Items.engineId(id) or id end,
  }
  T.env = env
  local function gameOf(vm) local w = vm and vm.specials and vm.specials.world return w and w.game end
  local function answer(vm, v) vm.scriptVar = (v or 0) % 256 end
  local textIndex = 0

  local H = Specials.HANDLERS
  H.BattleTower_SelectParticipants = function(vm)
    local game = gameOf(vm)
    if not game then return answer(vm, 0) end
    local picked = EngineSpecials.block(vm, function(done) T.selectParticipants(game, done) end)
    if type(picked) == "table" and #picked == T.PARTY_LENGTH then
      T.pending = picked
      return answer(vm, 1)
    end
    answer(vm, 0)
  end
  H.BattleTower_BeginChallenge = function(vm)
    local game = gameOf(vm)
    if not game then return end
    T.beginChallenge(game.save, T.pending)
  end
  H.BattleTower_LoadOpponentTrainerAndPokemonsWithOTSprite = function(vm)
    local game = gameOf(vm)
    local world = game and game.world
    if not world then return end
    local _, trainer = T.currentTrainer(game.save, data)
    local sprite = trainer and (data.classSprites or {})[trainer.class]
    local def = world.map and world.map.def
    local obj = def and def.objects and def.objects[1]
    if obj and sprite then obj.sprite = sprite end
  end
  H.BattleTower_Battle = function(vm)
    local game = gameOf(vm)
    local world = game and game.world
    if not world then return answer(vm, T.LOST) end
    local save, gameData = game.save, game.data
    local sram = BattleTower.sram(save)
    local rental = BattleTower.inRentalMode(save)
    T.heal(save.party)
    local beaten = BattleTower.curTrainer(save)
    local ev = T.evs(save, beaten)
    local mine = {}
    if rental then
      -- PopulateBattleTowerTeam's .rental arm: the three of sBT_MonParty.
      mine = T.buildSets(gameData, sram.monParty, T.FORCED_LEVEL, ev)
    else
      for i, slot in ipairs(sram.selections or {}) do
        local mon = save.party[slot]
        if mon then mine[i] = T.entrant(gameData, mon, T.FORCED_LEVEL, env) end
      end
    end
    -- The Factory's opponent was drawn by GenerateNextOpponent; the Tower's
    -- is drawn here.
    local picks = rental and (sram.otParties or {})[#(sram.otParties or {})]
      or T.generateOpponent(save, data, T.random)
    -- T.foeLevel: a driver's stand-in only (logged there), never set here.
    local foes = T.buildSets(gameData, picks, T.foeLevel or T.FORCED_LEVEL, ev)
    local commit = BattleTower.env.writeThrough
    if commit then commit(save) end
    local _, trainer = T.currentTrainer(save, data)
    trainer = trainer or { name = "?", class = "TOWERTYCOON" }
    local classes = gameData.trainers and gameData.trainers.classes or {}
    local class = classes[trainer.class] or {}
    local className = class.name or trainer.class
    local won = romText[T.lineLabel(data, trainer.class, 3, textIndex) or ""]
    local lost = romText[T.lineLabel(data, trainer.class, 2, textIndex) or ""]
    local outcome = EngineSpecials.block(vm, function(done)
      world:startBattle({
        battleTower = true,
        party = mine,
        trainer = {
          class = class.index, classId = trainer.class, memberId = "BATTLE_TOWER",
          name = className .. " " .. trainer.name, trainerName = trainer.name, className = className,
          party = foes, baseMoney = 0, attributes = class.attributes, items = {},
          winText = won, lossText = lost,
        },
      }, function(result) done(result or "lose") end)
    end)
    -- LoadPokemonData, HealParty: the party as it was, healed.
    T.heal(save.party)
    if outcome == "lose" then return answer(vm, T.LOST) end
    local result, points, nextNumber = T.afterWin(save)
    vm:setStringBuffer(tostring(points))
    vm.cartNum = nextNumber
    answer(vm, result)
  end
  -- Special_BattleTower_GenerateNextOpponent: the lineup, then the opponent.
  H.BattleTower_GenerateNextOpponent = function(vm)
    local game = gameOf(vm)
    if not game then return end
    T.lineup = T.rentalLineup(game.save, data, T.random)
    T.generateOpponent(game.save, data, T.random, T.lineup)
    local commit = BattleTower.env.writeThrough
    if commit then commit(game.save) end
  end
  -- Special_BattleTower_NextRentalBattle: what is known of the opponent,
  -- then the rentals chosen (first battle) or a trade offered.  TRUE to
  -- battle, FALSE when the player backs out of the choice.
  H.BattleTower_NextRentalBattle = function(vm)
    local game = gameOf(vm)
    if not game then return answer(vm, 0) end
    local save, gameData = game.save, game.data
    local sram = BattleTower.sram(save)
    if not T.lineup then T.lineup = T.rentalLineup(save, data, T.random) end
    while true do
      local ev = T.evs(save, BattleTower.curTrainer(save))
      local mons = T.buildSets(gameData, T.lineup, T.FORCED_LEVEL, ev)
      local foes = T.buildSets(gameData, (sram.otParties or {})[#(sram.otParties or {})], T.FORCED_LEVEL, ev)
      vm:showRaw(T.revealText(gameData, foes, BattleTower.streaks(save).factoryCur, Specials))
      if BattleTower.curTrainer(save) == 0 then
        vm:showRaw(T.TEXT.newRentals)
        local picked = EngineSpecials.block(vm, function(done) T.selectParticipants(game, done, mons) end)
        if type(picked) ~= "table" or #picked ~= T.PARTY_LENGTH then return answer(vm, 0) end
        sram.monParty = {}
        for i, slot in ipairs(picked) do
          local p = T.lineup[slot]
          sram.monParty[i] = { tier = p.tier, index = p.index }
        end
        local commit = BattleTower.env.writeThrough
        if commit then commit(save) end
        return answer(vm, 1)
      end
      EngineSpecials.shared.showRawHeld(vm, T.TEXT.trade)
      if not coroutine.yield({ kind = "yesorno" }) then return answer(vm, 1) end
      local swapped = EngineSpecials.block(vm, function(done) T.swapRentals(game, mons, T.lineup, done) end)
      if swapped then
        sram.monParty = {}
        for i = 1, T.PARTY_LENGTH do
          local p = T.lineup[i]
          sram.monParty[i] = { tier = p.tier, index = p.index }
        end
        -- BT_IncrementCurSwaps.
        sram.curTrainerAndSwap = (sram.curTrainerAndSwap or 0) + 8
        local commit = BattleTower.env.writeThrough
        if commit then commit(save) end
        return answer(vm, 1)
      end
      -- B at the first pick: the whole dialog again.
    end
  end
  H.BattleTower_GetBattleResult = function(vm)
    local game = gameOf(vm)
    if not game then return end
    local save = game.save
    local beaten = BattleTower.curTrainer(save)
    if beaten >= BattleTower.STREAK_LENGTH then return answer(vm, T.WON) end
    vm.cartNum = BattleTower.curStreak(save) + beaten + 1
    local index = (BattleTower.sram(save).trainers or {})[beaten + 1] or 0
    answer(vm, index >= BattleTower.NUM_TRAINERS and T.FACILITYBRAIN or T.NEXT)
  end

  -- `battletowertext n` (Script_battletowertext): the opponent's line.
  local ScriptLink = require(ROOT .. "ScriptLink")
  ScriptLink.battleTowerText = function(vm, n)
    local game = gameOf(vm)
    if not game then return end
    local _, trainer = T.currentTrainer(game.save, data)
    local class = trainer and trainer.class or "TOWERTYCOON"
    if n == 1 then
      local _, count = T.lineLabel(data, class, 1, 0)
      textIndex = (class == "TOWERTYCOON" or class == "FACTORYHEAD") and 0 or T.random(count)
    end
    local body = romText[T.lineLabel(data, class, n, textIndex) or ""]
    if body then vm:showRaw(body) end
  end
  if Log then
    Log.say("battle tower: the challenge (%d trainers, %d tiers of sets, the selection, the battles at L%d)",
      #data.trainers, #(data.tiers or {}), T.FORCED_LEVEL)
  end
  return true
end

return T
