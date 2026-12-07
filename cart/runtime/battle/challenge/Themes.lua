-- Class themes and one team tactic for ordinary trainers on DIFFICULTY
-- Hard and Ultra (docs/dev/trainer-sets-plan.md, PR 3).  None of
-- this is Polished's.
--
-- The class table (Themes.CLASSES) is the one hand-made piece: per
-- generic class, the archetypes it favours (their weight in Sets.moves
-- grows by Themes.FAVOUR; "even" makes every eligible archetype weigh the
-- same), the moves it likes (they win near-ties: an attack within a tenth
-- of the best, a status move within one rank, a fitting set-up move), and
-- its team tactic.  A class without a row is plain: Sets.lua's weights,
-- no likes, no tactic.
--
-- The team tactic, from Themes.TACTIC_FROM badges on a team of three or
-- more Pokemon (after Company.lua):
--   * a weather (rain, sun, sandstorm, hail) only when at least two of the
--     team gain from it: a type of theirs is the weather's (Water, Fire,
--     Rock, Ice) or their ability reads it (Themes.WEATHER[kind].abilities,
--     all served by the cart's Abilities);
--   * "screens": Reflect or Light Screen;
--   * "team": the first weather of rain, sun, sandstorm, hail that helps,
--     else nothing.
-- The setter is the first Pokemon in party order, without moves of its
-- own in its row, whose pool (Sets.pool) has the move; the move goes in
-- its last slot (a fast attacker's third, so it keeps its priority
-- attack).  A team where none learns it has no tactic.  The party order
-- is never changed: AI_Smart's weather and screen handlers decide
-- when to use the move (Ai.lua, S.EFFECT_RAIN_DANCE ... S.EFFECT_REFLECT).
-- The weather is known before the sets are picked, so a sun team may
-- carry Solar Beam and a rain team values Thunder as a sure hit (Sets).
--
-- Spikes and Toxic Spikes are not tactics: Ai.lua has no AI_Smart handler
-- that asks for them (only the "already up" check in AI_Basic), so a
-- setter would use them at random (the plan's rule: dropped, not given a
-- new handler).
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local Sets = require(BASE .. "Sets")

local Themes = {}

Themes.state = { tactics = {} }

Themes.TACTIC_FROM = 4
Themes.TEAM_SIZE = 3
Themes.FAVOUR = 2

Themes.WEATHER = {
  rain = { move = "RAIN_DANCE", type = "WATER",
    abilities = { SWIFT_SWIM = true, RAIN_DISH = true, DRY_SKIN = true, HYDRATION = true } },
  sun = { move = "SUNNY_DAY", type = "FIRE",
    abilities = { CHLOROPHYLL = true, SOLAR_POWER = true, LEAF_GUARD = true } },
  sandstorm = { move = "SANDSTORM", type = "ROCK",
    abilities = { SAND_RUSH = true, SAND_VEIL = true, SAND_FORCE = true } },
  hail = { move = "HAIL", type = "ICE",
    abilities = { SNOW_CLOAK = true, ICE_BODY = true, SLUSH_RUSH = true } },
}
Themes.WEATHER_ORDER = { "rain", "sun", "sandstorm", "hail" }
Themes.SCREENS = { "REFLECT", "LIGHT_SCREEN" }

-- Likes, as predicates over a move definition and its id.
local function types(...)
  local set = {}
  for _, t in ipairs({ ... }) do set[t] = true end
  return function(m) return (m.power or 0) > 0 and set[m.type] == true end
end
local function effects(...)
  local set = {}
  for _, e in ipairs({ ... }) do set[e] = true end
  return function(m) return set[m.effect] == true end
end
local function ids(...)
  local set = {}
  for _, id in ipairs({ ... }) do set[id] = true end
  return function(_, id) return set[id] == true end
end
local function any(...)
  local list = { ... }
  return function(m, id)
    for _, f in ipairs(list) do if f(m, id) then return true end end
    return false
  end
end

local ROCKS = { favour = { wall = true }, likes = types("ROCK", "GROUND"), tactic = "sandstorm" }
local WATER = { favour = { fast = true }, likes = types("WATER"), tactic = "rain" }
local ICE = { favour = { fast = true }, likes = types("ICE"), tactic = "hail" }
local MYSTIC = { favour = { disruptor = true }, likes = ids("CONFUSE_RAY", "HYPNOSIS", "CALM_MIND"),
  tactic = "screens" }
local NERDS = { favour = { disruptor = true }, likes = effects("EFFECT_PARALYZE"), tactic = "screens" }
local FIGHTERS = { favour = { sweeper = true, fast = true }, likes = ids("BULK_UP") }
local BUGS = { favour = { disruptor = true }, likes = effects("EFFECT_POISON", "EFFECT_TOXIC", "EFFECT_PARALYZE") }
-- The only classes that take Attract (CHARM) or Swagger (THUGS): Sets.lua
-- leaves them out of every other set (AI and difficulty plan, PR 2).
local THUGS = { favour = { disruptor = true }, likes = ids("TOXIC", "SCREECH", "GLARE", "SWAGGER") }
local CHARM = { favour = { disruptor = true }, likes = ids("ATTRACT", "SING") }
local POSH = { favour = { wall = true }, likes = any(effects("EFFECT_HEAL", "EFFECT_ROOST", "EFFECT_HEALING_LIGHT"),
  ids("PROTECT")), tactic = "screens" }
local BIRDS = { favour = { fast = true }, likes = ids("ROOST") }
local ACES = { even = true, tactic = "team" }
local KIDS = { favour = { fast = true, sweeper = true } }

-- The first draft of the plan, for gpicart to review with the report.
Themes.CLASSES = {
  HIKER = ROCKS, RUIN_MANIAC = ROCKS,
  SWIMMERM = WATER, SWIMMERF = WATER, SAILOR = WATER, FISHER = WATER,
  FIREBREATHER = { favour = { sweeper = true }, likes = effects("EFFECT_BURN"), tactic = "sun" },
  SKIER = ICE, BOARDER = ICE,
  PSYCHIC_T = MYSTIC, MEDIUM = MYSTIC, SAGE = MYSTIC, ELDER = MYSTIC, HEX_MANIAC = MYSTIC,
  SUPER_NERD = NERDS, SCIENTIST = NERDS, ROCKET_SCIENTIST = NERDS, ENGINEER = NERDS, JUGGLER = NERDS,
  BLACKBELT_T = FIGHTERS, BATTLE_GIRL = FIGHTERS,
  BUG_CATCHER = BUGS, BUG_MANIAC = BUGS,
  GRUNTM = THUGS, GRUNTF = THUGS, BIKER = THUGS, ROUGHNECK = THUGS, BURGLAR = THUGS,
  BEAUTY = CHARM, LASS = CHARM, AROMA_LADY = CHARM, COSPLAYER = CHARM, KIMONO_GIRL = CHARM,
  GENTLEMAN = POSH, RICH_BOY = POSH, LADY = POSH, TEACHER_F = POSH, TEACHER_M = POSH, NURSE = POSH,
  BIRD_KEEPER = BIRDS,
  COOLTRAINERM = ACES, COOLTRAINERF = ACES, VETERANM = ACES, VETERANF = ACES, ACE_DUO = ACES,
  DRAGON_TAMER = ACES,
  YOUNGSTER = KIDS, SCHOOLBOY = KIDS, SCHOOLGIRL = KIDS, CAMPER = KIDS, PICNICKER = KIDS, TWINS = KIDS,
  POKEFANM = KIDS, POKEFANF = KIDS,
}

-- The theme of a class id, or nil.
function Themes.of(classId)
  return classId and Themes.CLASSES[classId] or nil
end

-- The archetypes' weights for a theme (nil: Sets.WEIGHTS).
function Themes.weights(theme)
  if not theme then return nil end
  local out = {}
  for _, name in ipairs(Sets.ARCHETYPES) do
    if theme.even then out[name] = 1
    else out[name] = Sets.WEIGHTS[name] + ((theme.favour and theme.favour[name]) and Themes.FAVOUR or 0) end
  end
  return out
end

-- Does a weather help this Pokemon?
function Themes.gains(kind, def, ability)
  local w = Themes.WEATHER[kind]
  if not (w and def) then return false end
  for _, t in ipairs(def.types or {}) do if t == w.type then return true end end
  return ability ~= nil and w.abilities[ability] == true
end

-- How many of the team gain from a weather.
function Themes.gainers(kind, party, data)
  local n = 0
  for _, mon in ipairs(party) do
    local def = Sets.defOf(data, mon)
    if not mon.isEgg and Themes.gains(kind, def, Sets.ability(mon, def)) then n = n + 1 end
  end
  return n
end

-- The team's tactic before the sets: nil, a weather kind, or "screens".
function Themes.tactic(theme, party, env)
  if not (theme and theme.tactic) then return nil end
  if (env.badges or 0) < Themes.TACTIC_FROM then return nil end
  local size = 0
  for _, mon in ipairs(party) do if not mon.isEgg then size = size + 1 end end
  if size < Themes.TEAM_SIZE then return nil end
  local data = env.data or {}
  if theme.tactic == "screens" then return "screens" end
  if theme.tactic == "team" then
    for _, kind in ipairs(Themes.WEATHER_ORDER) do
      if Themes.gainers(kind, party, data) >= 2 then return kind end
    end
    return nil
  end
  if Themes.gainers(theme.tactic, party, data) >= 2 then return theme.tactic end
  return nil
end

-- The tactic's moves, in the order a setter looks for them.
local function tacticMoves(tactic)
  if tactic == "screens" then return Themes.SCREENS end
  local w = Themes.WEATHER[tactic]
  return w and { w.move } or {}
end

-- Puts a move in a set's last slot (a fast attacker's third, so it keeps
-- its priority attack), unless the set already carries it.
local function place(mon, id, moves)
  for _, m in ipairs(mon.moves) do if m.id == id then return end end
  local m = moves[id]
  local record = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
  if #mon.moves < 4 then
    mon.moves[#mon.moves + 1] = record
    return
  end
  local last = moves[mon.moves[4].id]
  local keep = mon.cartArchetype == "fast" and last and (last.priority or 0) > 0
  mon.moves[keep and 3 or 4] = record
end

-- The tactic's move a Pokemon can set, or nil.
local function setterMove(tactic, mon, row, env)
  local own = row and type(row.moves) == "table" and #row.moves > 0
  if mon.isEgg or own or type(mon.moves) ~= "table" or #mon.moves == 0 then return nil end
  local data = env.data or {}
  local def = Sets.defOf(data, mon)
  local pool = {}
  for _, id in ipairs(Sets.pool(def, mon.level or 1, env.badges or 0, data.moves or {})) do pool[id] = true end
  for _, id in ipairs(tacticMoves(tactic)) do
    if pool[id] then return id end
  end
  return nil
end

-- Puts the tactic's move in the setter's last slot.  Answers the setter's
-- party slot, or nil when no Pokemon of the team learns it.
function Themes.setter(tactic, party, env)
  local moves = (env.data or {}).moves or {}
  for slot, mon in ipairs(party) do
    local id = setterMove(tactic, mon, env.rows and env.rows[slot], env)
    if id then
      place(mon, id, moves)
      mon.cartTactic = tactic
      return slot
    end
  end
  return nil
end

-- The team: the tactic, the sets (with the theme), the setter.  `env` is
-- Sets.team's plus classId.  Answers sets, spreads, the tactic given (or
-- nil).
function Themes.team(party, env)
  local theme = Themes.of(env.classId)
  local tactic = Themes.tactic(theme, party, env)
  local weather = tactic ~= "screens" and tactic or nil
  env.theme = theme and { weights = Themes.weights(theme), likes = theme.likes } or nil
  env.weather = weather
  local sets, spreads = Sets.team(party, env)
  local given
  if tactic and Themes.setter(tactic, party, env) then
    given = tactic
    Themes.state.tactics[tactic] = (Themes.state.tactics[tactic] or 0) + 1
  end
  return sets, spreads, given
end

return Themes
