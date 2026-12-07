-- The Battle Arcade's rules: docs/dev/phase17-plan.md,
-- criterion 3.  Pure tables and functions over `save.gleamingArcade`; the
-- scenes are Annex.lua's, the battles TowerChallenge's.
--
-- Three Pokemon at level 50.  A challenge is seven battles against the
-- Tower's trainers with the Tower's tiers and points.  Before each battle a
-- roulette lands on a panel, and the panel's effect is applied to that
-- battle only: to the two parties' copies before it (HP, status, level,
-- item, the swap), to the battle's field as it opens (weather, a stat
-- stage), or to the challenge's points.
local Arcade = {}

Arcade.BATTLES = 7
Arcade.PARTY = 3
Arcade.LEVEL = 50
Arcade.LEVEL_UP = 55
Arcade.LEVEL_DOWN = 45
Arcade.BP_STEP = 3
Arcade.PRIZE = "PP_MAX"
Arcade.BERRY = "SITRUS_BERRY"
Arcade.MAX_BP = 65535
Arcade.MAX_STREAK = 65535
Arcade.MAX_POINTS = 8
Arcade.SLEEP_TURNS = 3

-- The effects.  `who` lists the sides a panel of the effect can hit:
-- "player", "foe" or "both".  `label` is the board's (6 glyphs at most).
Arcade.EFFECTS = {
  HP_DOWN = { label = "HP DN", who = { "player", "foe", "both" }, mons = "halfHp" },
  POISON = { label = "POISON", who = { "player", "foe", "both" }, mons = "status", status = "poison" },
  BURN = { label = "BURN", who = { "player", "foe", "both" }, mons = "status", status = "burn" },
  PARALYZE = { label = "PARA", who = { "player", "foe", "both" }, mons = "status", status = "paralyze" },
  SLEEP = { label = "SLEEP", who = { "player", "foe", "both" }, mons = "status", status = "sleep" },
  SUN = { label = "SUN", who = { "both" }, weather = "sun" },
  RAIN = { label = "RAIN", who = { "both" }, weather = "rain" },
  SAND = { label = "SAND", who = { "both" }, weather = "sandstorm" },
  HAIL = { label = "HAIL", who = { "both" }, weather = "hail" },
  ATK_UP = { label = "ATK UP", who = { "player", "foe" }, stage = "attack" },
  DEF_UP = { label = "DEF UP", who = { "player", "foe" }, stage = "defense" },
  SPEED_UP = { label = "SPD UP", who = { "player", "foe" }, stage = "speed" },
  BERRY = { label = "BERRY", who = { "player", "foe" }, mons = "berry" },
  LEVEL_UP = { label = "LV UP", who = { "player", "foe" }, level = Arcade.LEVEL_UP },
  LEVEL_DOWN = { label = "LV DN", who = { "player", "foe" }, level = Arcade.LEVEL_DOWN },
  BP_UP = { label = "BP UP", who = { "player" }, bp = Arcade.BP_STEP },
  BP_DOWN = { label = "BP DN", who = { "player" }, bp = -Arcade.BP_STEP },
  SWAP = { label = "SWAP", who = { "both" }, swap = true },
  NOTHING = { label = "NONE", who = { "both" } },
}
Arcade.ORDER = { "HP_DOWN", "POISON", "BURN", "PARALYZE", "SLEEP", "SUN", "RAIN", "SAND", "HAIL", "ATK_UP",
  "DEF_UP", "SPEED_UP", "BERRY", "LEVEL_UP", "LEVEL_DOWN", "BP_UP", "BP_DOWN", "SWAP", "NOTHING" }

-- Rules.STATUS_IMMUNE's types (CanStatusTarget); sleep has none.
Arcade.IMMUNE = {
  burn = { FIRE = true }, paralyze = { ELECTRIC = true },
  poison = { POISON = true, STEEL = true },
}

-- A panel's id is "EFFECT:who" ("HP_DOWN:foe"); a panel of one side only
-- may leave the side out ("SUN", "BP_UP").
function Arcade.panel(id)
  if type(id) ~= "string" then return nil end
  local effect, who = id:match("^([%u_]+):?(%l*)$")
  local def = effect and Arcade.EFFECTS[effect]
  if not def then return nil end
  if who == "" then who = def.who[1] end
  local fits = false
  for _, w in ipairs(def.who) do if w == who then fits = true end end
  if not fits then return nil end
  return { id = id, effect = effect, who = who, def = def }
end

function Arcade.hits(panel, side)
  return panel ~= nil and (panel.who == side or panel.who == "both")
end

-- Every panel id: each effect with each of its sides.
function Arcade.allPanels()
  local out = {}
  for _, effect in ipairs(Arcade.ORDER) do
    local def = Arcade.EFFECTS[effect]
    for _, who in ipairs(def.who) do
      out[#out + 1] = #def.who == 1 and effect or (effect .. ":" .. who)
    end
  end
  return out
end

-- ------------------------------------------------------------ the numbers

-- The Tower's points for the battle (0-based) of a challenge begun on
-- `streak` (BattleTower.pointsForTrainer, not rental): 1, 2, 2, 3, 3, 4, 5
-- in the first challenge, one more per challenge, 8 at most.
function Arcade.points(streak, battle)
  local sum = (streak or 0) + (battle or 0)
  if sum > 255 then return Arcade.MAX_POINTS end
  local run = math.floor(sum / 7) + 1
  local t = sum % 7 + 1
  if t == 7 then t = 8 end
  return math.min(Arcade.MAX_POINTS, math.floor(t / 2) + run)
end

-- The levels of the two sides' Pokemon under `panel`.
function Arcade.levels(panel)
  local out = { player = Arcade.LEVEL, foe = Arcade.LEVEL }
  if panel and panel.def.level then out[panel.who] = panel.def.level end
  return out
end

-- ------------------------------------------------------------ the effects

local function alive(mon) return type(mon) == "table" and not mon.isEgg end

local function immune(status, types)
  local list = Arcade.IMMUNE[status]
  if not list then return false end
  for _, t in ipairs(types or {}) do if list[t] then return true end end
  return false
end

-- HP halved as the engine rounds it (down, at least 1).
function Arcade.halfHp(mon)
  local max = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp or 1
  return math.max(1, math.floor(max / 2))
end

-- The panel on the built copies: `sides` = { player = mons, foe = mons }.
-- `ctx` = { typesOf(mon) -> { t1, t2 }, itemId(id), random(n) }.  Returns
-- how many Pokemon it touched (a Pokemon immune to a status is skipped).
function Arcade.applyMons(panel, sides, ctx)
  local def = panel and panel.def
  if not (def and def.mons) then return 0 end
  ctx = ctx or {}
  local n = 0
  for _, side in ipairs({ "player", "foe" }) do
    if Arcade.hits(panel, side) then
      for _, mon in ipairs(sides[side] or {}) do
        if alive(mon) then
          if def.mons == "halfHp" then
            mon.hp = Arcade.halfHp(mon)
            n = n + 1
          elseif def.mons == "status" then
            local types = ctx.typesOf and ctx.typesOf(mon) or {}
            if not immune(def.status, types) then
              mon.status = def.status
              mon.toxicCounter = nil
              if def.status == "sleep" then
                mon.statusTurns = ctx.random and (ctx.random(Arcade.SLEEP_TURNS) + 1) or Arcade.SLEEP_TURNS
              end
              n = n + 1
            end
          elseif def.mons == "berry" then
            if mon.item == nil or mon.item == 0 or mon.item == "NO_ITEM" then
              mon.item = ctx.itemId and ctx.itemId(Arcade.BERRY) or Arcade.BERRY
              n = n + 1
            end
          end
        end
      end
    end
  end
  return n
end

-- SWAP: the player fights with the foe's built team and the foe with the
-- player's copies.  Returns the two lists in their new places.
function Arcade.swap(panel, mine, foes)
  if panel and panel.def.swap then return foes, mine end
  return mine, foes
end

-- What the battle's field gets as it opens: { weather, stages = { side =
-- { stat = 1 } } }, or nil.
function Arcade.field(panel)
  local def = panel and panel.def
  if not def then return nil end
  if def.weather then return { weather = def.weather } end
  if def.stage then
    local side = panel.who == "foe" and "enemy" or "player"
    return { stages = { [side] = { [def.stage] = 1 } } }
  end
  return nil
end

-- BP UP and BP DOWN on the challenge's points so far (never below 0).
-- Returns the change made.
function Arcade.applyPoints(panel, active)
  local d = panel and panel.def.bp
  if not (d and active) then return 0 end
  local before = active.points or 0
  active.points = math.max(0, before + d)
  return active.points - before
end

-- ------------------------------------------------------------ the boards

-- The five boards (PR 5), by the streak at the challenge's start: 0-6,
-- 7-13, 14-20, 21-41, 42 and up.  Each holds sixteen panels: the first
-- nine that help the player (or hit the foe), three that hurt the player
-- and four neutral ones; the fifth three, nine and four; NOTHING and BP UP
-- thin out as the bands rise.
Arcade.BANDS = { 0, 7, 14, 21, 42 }
Arcade.BOARDS = {
  { "HP_DOWN:foe", "POISON:foe", "PARALYZE:foe", "SLEEP:foe", "LEVEL_DOWN:foe", "ATK_UP:player", "SPEED_UP:player",
    "BERRY:player", "BP_UP", "BURN:player", "DEF_UP:foe", "LEVEL_UP:foe", "NOTHING", "NOTHING", "SUN", "RAIN" },
  { "HP_DOWN:foe", "POISON:foe", "BURN:foe", "SLEEP:foe", "LEVEL_DOWN:foe", "DEF_UP:player", "BERRY:player", "BP_UP",
    "PARALYZE:player", "HP_DOWN:player", "ATK_UP:foe", "BP_DOWN", "NOTHING", "SAND", "HAIL", "SWAP" },
  { "POISON:foe", "PARALYZE:foe", "LEVEL_DOWN:foe", "SPEED_UP:player", "BERRY:player", "BP_UP", "POISON:player",
    "SLEEP:player", "LEVEL_UP:foe", "SPEED_UP:foe", "BERRY:foe", "BP_DOWN", "SUN", "RAIN", "SWAP", "BURN:both" },
  { "HP_DOWN:foe", "SLEEP:foe", "ATK_UP:player", "LEVEL_UP:player", "HP_DOWN:player", "BURN:player",
    "PARALYZE:player", "LEVEL_DOWN:player", "ATK_UP:foe", "DEF_UP:foe", "BERRY:foe", "BP_DOWN", "SAND", "HAIL",
    "SWAP", "POISON:both" },
  { "PARALYZE:foe", "DEF_UP:player", "BERRY:player", "HP_DOWN:player", "POISON:player", "BURN:player",
    "SLEEP:player", "LEVEL_DOWN:player", "ATK_UP:foe", "SPEED_UP:foe", "LEVEL_UP:foe", "BP_DOWN", "SWAP", "HAIL",
    "SLEEP:both", "HP_DOWN:both" },
}
Arcade.BOARD = Arcade.BOARDS[1]

function Arcade.band(streak)
  local band = 1
  for i, from in ipairs(Arcade.BANDS) do if (streak or 0) >= from then band = i end end
  return band
end

function Arcade.board(streak) return Arcade.BOARDS[Arcade.band(streak)] end

-- How a panel leans: "good" (helps the player or hits the foe), "bad" or
-- "neutral" (both sides, the weather, SWAP, NOTHING).
function Arcade.lean(panel)
  local def = panel and panel.def
  if not def or panel.who == "both" then return "neutral" end
  if def.bp then return def.bp > 0 and "good" or "bad" end
  local helps = def.stage or def.mons == "berry" or def.level == Arcade.LEVEL_UP
  if panel.who == "player" then return helps and "good" or "bad" end
  return helps and "bad" or "good"
end

-- The roulette's step time in frames, by the challenge's number (1-based):
-- 24, 18, 12, 8 and 5 from the fifth on.
Arcade.SPEEDS = { 24, 18, 12, 8, 5 }
function Arcade.speed(challenge)
  return Arcade.SPEEDS[math.max(1, math.min(#Arcade.SPEEDS, challenge or 1))]
end

-- The challenge's number from the streak it began on (seven a challenge).
function Arcade.challengeOf(streak)
  return math.floor((streak or 0) / Arcade.BATTLES) + 1
end

-- Dahlia, the Arcade Star (PR 5): the seventh opponent of the challenge
-- begun on a streak of 14, 35, 56... (the third and every third after, as
-- the Tower's brain); silver the first time, gold after.
Arcade.BRAIN = "dahlia"
Arcade.BRAIN_FIRST = 14
Arcade.BRAIN_EVERY = 21
function Arcade.brainFor(startStreak, battle)
  local st = startStreak or 0
  if battle ~= Arcade.BATTLES - 1 or st < Arcade.BRAIN_FIRST then return nil end
  if (st - Arcade.BRAIN_FIRST) % Arcade.BRAIN_EVERY ~= 0 then return nil end
  return st < Arcade.BRAIN_FIRST + Arcade.BRAIN_EVERY and "silver" or "gold"
end

-- One panel of `board`, `random(n)` -> 0..n-1.
function Arcade.roll(board, random)
  return board[random(#board) + 1]
end

-- ------------------------------------------------------------ the state

function Arcade.state(save)
  save.gleamingArcade = save.gleamingArcade or {}
  local s = save.gleamingArcade
  s.streak = s.streak or 0
  s.record = s.record or 0
  s.challenges = s.challenges or 0
  s.wins = s.wins or 0
  return s
end

function Arcade.active(save)
  local s = save and save.gleamingArcade
  return s and s.active or nil
end

-- A challenge begun: `slots` the three entered mons' party slots, `owners`
-- their identities (Hall.ownerOf) to find them again on a resume.
function Arcade.start(save, slots, owners)
  local s = Arcade.state(save)
  s.active = {
    battle = 0, points = 0, trainers = {}, otParties = {}, slots = slots, owners = owners,
    streak = s.streak, where = "room",
  }
  s.challenges = math.min(Arcade.MAX_STREAK, s.challenges + 1)
  return s.active
end

-- A win: the battle's points (by the streak the challenge began on), the
-- streak and its record.  Returns the points and true when the challenge
-- is won.
function Arcade.win(save)
  local s = Arcade.state(save)
  local a = s.active
  local points = Arcade.points(a and a.streak or s.streak, a and a.battle or 0)
  s.streak = math.min(Arcade.MAX_STREAK, s.streak + 1)
  if s.streak > s.record then s.record = s.streak end
  s.wins = math.min(Arcade.MAX_STREAK, s.wins + 1)
  if a then
    a.battle = a.battle + 1
    a.points = a.points + points
  end
  return points, a ~= nil and a.battle >= Arcade.BATTLES
end

-- The challenge over ("won", "lost", "void"), as the Hall's.
function Arcade.finish(save, how)
  local s = Arcade.state(save)
  local a = s.active
  local points = (how ~= "void" and a and a.points) or 0
  if how ~= "won" then s.streak = 0 end
  s.active = nil
  s.lastPoints = points
  return points
end

-- The foe's team kept among the last parties (the Tower's three).
function Arcade.remember(active, picks, keep)
  active.otParties = active.otParties or {}
  table.insert(active.otParties, picks)
  while #active.otParties > (keep or 3) do table.remove(active.otParties, 1) end
end

return Arcade
