-- DIFFICULTY Hard and Ultra's trainer teams: the gate and the
-- step in the `trainer.party` chain, after Scaling (Identity's afterDress).
--
-- The gate:
--   * DIFFICULTY Hard or Ultra; Normal is Polished's teams, untouched.
--   * Not a prebuilt team (rows with `stats`: the Battle Tower, the Factory,
--     the Hall, the Arcade, Trial Isle), as Scaling.
--   * An ordinary trainer from one badge on (the Zephyr Badge): Sprout
--     Tower and Routes 30-31 stay the ROM's.  A boss (Scaling.isBoss) is
--     left to the boss tables (Bosses.lua, PRs 5-6), from Falkner on.
--
-- A boss whose battle has a team in BossSets.lua (the boss-sets plan) gets
-- that team whole and nothing else below.
--
-- On each team that passes: first Polished's own rows on their weaker side
-- get their reviewed moves (SideRows.lua, physical-special plan PR 3); then
-- (ai-wild PR 5) a third Pokemon for one in
-- three short teams (Company.lua), then the class theme and team tactic
-- (Themes.lua) with the movesets and spreads (Sets.lua, PR 4), then
-- the items (Items.lua, PR 3), which read the final moves.  A boss gets
-- its table instead (Bosses.lua, PRs 5-6); a named character of Polished's
-- with no table gets Items.lua's items on its bare slots.  The species and
-- levels are final by then (LEVEL SCALING ran), so both are chosen for the
-- Pokemon that will fight.  Nothing is stored: the same trainer gets the
-- same team every time, and a row switched mid-game changes the next battle.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local ROOT = BASE:match("^(.-)challenge%.$") or "cart.runtime.battle."
local Items = require(BASE .. "Items")
local Sets = require(BASE .. "Sets")
local Bosses = require(BASE .. "Bosses")
local Company = require(BASE .. "Company")
local Themes = require(BASE .. "Themes")
local SideRows = require(BASE .. "SideRows")
local BossSets = require(BASE .. "BossSets")
local Stats = require(ROOT .. "Stats")

local Challenge = {}

Challenge.state = { stats = { teams = 0, items = 0, sets = 0, spreads = 0 } }
local st = Challenge.state

function Challenge.hard(difficulty)
  return difficulty == "hard" or difficulty == "ultra"
end

function Challenge.prebuilt(entry)
  local rows = entry and entry.trainer and entry.trainer.party or {}
  for _, row in ipairs(rows) do if type(row) == "table" and row.stats then return true end end
  return false
end

-- Which rules a team gets: nil, "trainer" or "boss".
function Challenge.kind(entry, settings, badges)
  if not entry or not Challenge.hard(settings and settings.difficulty) then return nil end
  if Challenge.prebuilt(entry) then return nil end
  local Scaling = require(ROOT .. "Scaling")
  if Scaling.isBoss(entry.class) then return "boss" end
  if (badges or 0) < 1 then return nil end
  return "trainer"
end

-- The step.  `env`: settings ({ difficulty }), badges, data (the game's),
-- itemId(id), restat(mon), newMon and evolve (Bosses.extend).
-- Every Pokemon of a team the step dressed within the 510 EVs a player
-- can have (Stats.legalEVs): the boss share (Scaling.toughen) gives all six
-- stats the same EVs, the ordinary trainers' spread adds the role's two
-- stats to the class's flat value.  The stats kept are the role's
-- (Items.role on the final moves, Sets.spread), then HP.  Answers how many
-- changed.
function Challenge.legalSpreads(party, env)
  local data = env.data or {}
  local changed = 0
  for _, mon in ipairs(party or {}) do
    if not mon.isEgg and type(mon.statExp) == "table" then
      local def = Sets.defOf(data, mon)
      local role, facts = Items.role(mon, def, function(id) return data.moves and data.moves[id] end)
      local _, first = Sets.spread(role, facts, def and def.baseStats)
      if Stats.legalEVs(mon.statExp, first) then
        changed = changed + 1
        if env.restat then env.restat(mon) end
      end
    end
  end
  return changed
end

local dress

function Challenge.trainerParty(entry, party, env)
  local kind = dress(entry, party, env)
  if kind then
    st.stats.legalSpreads = (st.stats.legalSpreads or 0) + Challenge.legalSpreads(party, env)
  end
  return kind
end

dress = function(entry, party, env)
  if type(party) ~= "table" or #party == 0 then return nil end
  local kind = Challenge.kind(entry, env.settings, env.badges)
  if not kind then return nil end
  st.stats.teams = st.stats.teams + 1
  -- A boss with a team of ours (BossSets.lua, the boss-sets plan) fights
  -- with it whole: nothing below (Polished's rows, the tables) applies.
  if kind == "boss" then
    local written = BossSets.build(entry, party, {
      difficulty = env.settings.difficulty, johtoBadges = env.johtoBadges or env.badges, badges = env.badges,
      data = env.data or {}, itemId = env.itemId, newMon = env.newMon, evolve = env.evolve,
      rebuild = env.rebuild, abilitiesOf = env.abilitiesOf, setForm = env.setForm, restat = env.restat })
    if written then
      st.stats.bossSets = (st.stats.bossSets or 0) + written
      return kind
    end
  end
  -- Before any Pokemon is added: the party is still in the rows' order.
  st.stats.sideRows = (st.stats.sideRows or 0) + SideRows.apply(entry, party, env.data)
  if kind == "trainer" then
    local data = env.data or {}
    -- ai-wild plan, PR 5: the company first, so the sets and items see the
    -- final team; the ROM's rows move down by as many.
    local rows = entry.trainer and entry.trainer.party
    if env.company then
      local added = Company.team(entry, party, env.company)
      if added > 0 then
        local shifted = {}
        for i = 1, added do shifted[i] = false end
        for i, row in ipairs(rows or {}) do shifted[added + i] = row end
        rows = shifted
      end
    end
    -- Trainer-sets plan, PRs 1 and 3: the class's theme, the team tactic,
    -- the sets by archetype.
    local sets, spreads = Themes.team(party, {
      badges = env.badges, data = data, rows = rows,
      share = Sets.share(env.settings.difficulty, env.badges),
      classIndex = entry.class and entry.class.index, member = entry.member, archetypes = true,
      classId = entry.class and entry.class.id,
    })
    st.stats.sets, st.stats.spreads = st.stats.sets + sets, st.stats.spreads + spreads
    if env.restat and spreads > 0 then
      for _, mon in ipairs(party) do if not mon.isEgg then env.restat(mon) end end
    end
    local given = Items.team(party, {
      badges = env.badges, classIndex = entry.class and entry.class.index, member = entry.member,
      classId = entry.class and entry.class.id,
      species = function(id, mon) return mon and Sets.defOf(data, mon) or (data.pokemon and data.pokemon[id]) end,
      moveDef = function(id) return data.moves and data.moves[id] end,
      itemId = env.itemId,
    })
    st.stats.items = st.stats.items + given
    -- The role's two stats as the sets marked them (before the marks go).
    st.stats.legalSpreads = (st.stats.legalSpreads or 0) + Challenge.legalSpreads(party, env)
    Sets.clear(party)
  elseif kind == "boss" then
    -- The bigger teams, then the moves of the rows without any.
    if env.newMon then
      st.stats.extended = (st.stats.extended or 0) + Bosses.extend(entry, party, {
        difficulty = env.settings.difficulty, johtoBadges = env.johtoBadges or env.badges,
        newMon = env.newMon, itemId = env.itemId, evolve = env.evolve })
    end
    st.stats.bosses = (st.stats.bosses or 0) + Bosses.team(entry, party, {
      data = env.data or {}, badges = env.badges, itemId = env.itemId })
    -- A team of ours was not written over this party: Polished's named
    -- characters and Team Rocket's executives and Giovanni
    -- (Scaling.BOSS_CLASSES; Proton at the Slowpoke Well held nothing: AI
    -- and difficulty plan, PR 4) get the ordinary trainers' items on their
    -- bare slots, chosen on the final moves.
    local Scaling = require(ROOT .. "Scaling")
    local class = entry.class
    if type(class) == "table" and Scaling.BOSS_CLASSES[class.id] then
      local data = env.data or {}
      st.stats.items = st.stats.items + Items.team(party, {
        badges = env.badges, classIndex = class.index, member = entry.member,
        species = function(id, mon) return mon and Sets.defOf(data, mon) or (data.pokemon and data.pokemon[id]) end,
        moveDef = function(id) return data.moves and data.moves[id] end,
        itemId = env.itemId,
      })
    end
  end
  return kind
end

return Challenge
