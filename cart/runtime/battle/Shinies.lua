-- Some trainers carry a shiny Pokemon (docs/dev/trainer-shinies-plan.md).
--
-- Looks only: the shiny bit of Polished's personality byte, which changes
-- no stat.  Fixed, never rolled: the same trainer shows the same shiny in
-- every battle and every save.  One per team at most.
--
--   * The bosses (Shinies.BOSSES): every battle of the class whose ROM
--     rows have the named species line shows its last Pokemon of that line
--     shiny.  The rivals (Silver, Lyra, Cap, Laser) are here too, with
--     their starter's line, so the house visits and the summit (the same
--     classes, through `loadtrainer`) agree.
--   * Ordinary trainers: one in Shinies.RATE, by a hash of the class and
--     the trainer's name (so the phone rematches of one trainer agree;
--     a generic name such as "Grunt" by the trainer's id), shows its last
--     Pokemon shiny.
--   * Left out: the Hard third Pokemon (Company.lua) and the leaders'
--     added slots (Bosses.EXTRA), the prebuilt facility rows (`stats`), the
--     cart's own fighters that answer the chain before it (Wanderer,
--     Challenger, Heist) and parties with no row (the cup), the classes of
--     Company.EXEMPT, and every boss class not in BOSSES.
--   * A ROM row that is already shiny stays shiny and is the team's one.
--   * EXTRAS Off: none added (Polished's own only).
--
-- The slot is chosen on the ROM's rows, so under the RANDOMIZER and LEVEL
-- SCALING the shiny is whatever stands in that slot.
--
-- One link on `trainer.party`, outside Identity's (HookOrder.lua): it reads
-- the team Identity dressed and the challenge step grew.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."
local RUNTIME = BASE:match("^(.-)battle%.$") or "cart.runtime."

local Shinies = {}

Shinies.RATE = 40

local STARTERS = { "CHIKORITA", "CYNDAQUIL", "TOTODILE" }

-- Class id -> the species lines (any member names its line).
Shinies.BOSSES = {
  -- The rivals: the ace, from the first battle (RIVAL0 is Silver's
  -- Cherrygrove battle, before his name is known).
  RIVAL0 = STARTERS,
  RIVAL1 = STARTERS,
  RIVAL2 = STARTERS,
  LYRA1 = STARTERS,
  LYRA2 = STARTERS,
  CAP = { "SQUIRTLE" },
  LASER = { "CHARMANDER" },
  -- The leaders (gpicart's OK, 2026-11-18).
  BUGSY = { "SCYTHER" },
  MORTY = { "GENGAR" },
  CLAIR = { "KINGDRA" },
  MISTY = { "STARMIE" },
  BLAINE = { "RAPIDASH" },
  SABRINA = { "ALAKAZAM" },
  -- Chosen in the PR (gpicart's OK, 2026-11-18).  Lance (CHAMPION) and Red
  -- already have Polished's own (Dragonite, Gyarados): they keep those.
  KAREN = { "HOUNDOOM" },
  LEAF = { "VENUSAUR" },
  BLUE = { "ARCANINE" },
}

-- The classes never picked: Company.EXEMPT's scripted single Pokemon.
Shinies.EXEMPT = require(BASE .. "challenge.Company").EXEMPT

-- A string hash, with arithmetic only (the same on LuaJIT and Lua 5.4):
-- sdbm's multiplier modulo a prime below 2^31, then one more mixing step
-- so that the low digits spread.
local PRIME = 2147483629
function Shinies.hash(s)
  local h = 0
  for i = 1, #s do h = (h * 65599 + s:byte(i)) % PRIME end
  return (h * 40503 + 12345) % PRIME
end

-- Is the ordinary trainer `key` of class `classId` picked?
function Shinies.picked(classId, key)
  return Shinies.hash(tostring(classId) .. ":" .. tostring(key)) % Shinies.RATE == 0
end

-- A phone rematch chain is five battles at most (Joey, Wade, ...); a name
-- that more trainers of a class share is a generic one (31 Rocket Grunts
-- named "Grunt"), and those are drawn one by one.
Shinies.GENERIC = 6
local nameCounts = setmetatable({}, { __mode = "k" })

-- The draw's key for a trainer: its name, or its id for a generic name.
function Shinies.key(class, trainer)
  local counts = nameCounts[class]
  if not counts then
    counts = {}
    for _, tr in pairs(type(class) == "table" and class.trainers or {}) do
      if type(tr) == "table" and tr.name then counts[tr.name] = (counts[tr.name] or 0) + 1 end
    end
    nameCounts[class] = counts
  end
  local name = trainer and trainer.name
  if name == nil or (counts[name] or 0) >= Shinies.GENERIC then return "#" .. tostring(trainer and trainer.id) end
  return name
end

-- The root of a species' line, from the species table's `evolutions`.
function Shinies.roots(pokemon)
  local prev = {}
  for id, def in pairs(pokemon or {}) do
    if type(def) == "table" then
      for _, evo in ipairs(def.evolutions or {}) do
        local into = type(evo) == "table" and (evo.into or evo.species) or nil
        if into and prev[into] == nil then prev[into] = id end
      end
    end
  end
  local cache = {}
  return function(species)
    if cache[species] then return cache[species] end
    local s, seen = species, {}
    while prev[s] and not seen[s] do seen[s] = true s = prev[s] end
    cache[species] = s
    return s
  end
end

-- Is the class an ordinary one (in the 1-in-RATE draw)?
function Shinies.ordinary(class, isBoss)
  if type(class) ~= "table" then return false end
  if Shinies.BOSSES[class.id] or Shinies.EXEMPT[class.id] then return false end
  if class.boss or class.cartRival or class.cartOrange then return false end
  if isBoss and isBoss(class) then return false end
  -- Polished's own classes only: the cart's start at $E8 (Rivals.FIRST_INDEX).
  local index = tonumber(class.index)
  return index ~= nil and index < 0xE8
end

local function prebuilt(rows)
  for _, row in ipairs(rows) do if type(row) == "table" and row.stats then return true end end
  return false
end

-- The ROM row (1-based) to make shiny, or nil.  `class` and `trainer` are
-- the cache's records; `root(species)` the line's root (Shinies.roots).
-- `opts.isBoss(class)`.
function Shinies.slot(class, trainer, root, opts)
  opts = opts or {}
  local rows = trainer and trainer.party or {}
  if type(class) ~= "table" or #rows == 0 or prebuilt(rows) then return nil end
  local lines = Shinies.BOSSES[class.id]
  if lines then
    local want = {}
    for _, s in ipairs(lines) do want[root(s)] = true end
    for i = #rows, 1, -1 do
      if rows[i].species and want[root(rows[i].species)] then return i end
    end
    return nil
  end
  if Shinies.ordinary(class, opts.isBoss) and Shinies.picked(class.id, Shinies.key(class, trainer)) then
    return #rows
  end
  return nil
end

local function setShiny(mon, on)
  mon.shiny = on
  if type(mon.dvs) == "table" then mon.dvs.shiny = on end
end

-- The built team's Pokemon by the ROM's row they were built from
-- (Identity's `cartRow`; in order when no mon carries one), and the added
-- ones (Company's third, the leaders' extra slots), which are no row's.
function Shinies.rowMons(party)
  local byRow, added, n = {}, {}, 0
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" then
      if mon.cartCompany or mon.cartBossExtra then
        added[#added + 1] = mon
      else
        n = n + 1
        byRow[mon.cartRow or n] = mon
      end
    end
  end
  return byRow, added
end

-- The step on a dressed team.  `entry` is Identity's { class, trainer,
-- member }; `env`: root, isBoss, extras (bool).  Answers the shiny mon or
-- nil.
function Shinies.apply(entry, party, env)
  if not (entry and type(party) == "table") then return nil end
  local mons, added = Shinies.rowMons(party)
  -- Copies of a shiny ace's DVs (Bosses.extend) or a lucky roll: never a
  -- second one.
  for _, mon in ipairs(added) do setShiny(mon, false) end
  for _, mon in pairs(mons) do
    if mon.shiny then return mon end
  end
  if env.extras == false then return nil end
  local i = Shinies.slot(entry.class, entry.trainer, env.root, env)
  local mon = i and mons[i]
  if not mon or mon.isEgg then return nil end
  setShiny(mon, true)
  return mon
end

function Shinies.install(mod, HookOrder, Log)
  local Identity = require(BASE .. "Identity")
  local Scaling = require(BASE .. "Scaling")
  local root
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    local result = nextFn(classId, memberId, party) or party
    local byClass = Identity.state.trainers[classId]
    local entry = byClass and byClass[memberId]
    if entry then
      root = root or Shinies.roots(Identity.state.species)
      local game = mod.game
      local Options = Identity.state.options or require(RUNTIME .. "Options")
      Shinies.apply(entry, result, { root = root, isBoss = Scaling.isBoss,
        extras = Options.extrasOn(game and game.save) })
    end
    return result
  end, HookOrder.of("trainer.party", "Shinies"))
  if Log then Log.say("shinies: %d boss classes, ordinary trainers 1 in %d", Shinies.count(), Shinies.RATE) end
end

function Shinies.count()
  local n = 0
  for _ in pairs(Shinies.BOSSES) do n = n + 1 end
  return n
end

return Shinies
