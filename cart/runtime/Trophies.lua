-- The house's trophy case (docs/dev/house-life-plan.md, PR 5, decisions 7
-- to 10): every trophy read from the save, nothing counted anew, nothing
-- paid.
--
-- Two kinds:
--   marks   won once: the rows of RECORDS and RECORDS 2 (Records.compute,
--           Records.compute2), but Badges, Pokédex and Shiny, which are
--           tiered trophies here
--   tiers   a counter with tiers; the trophy's colour is the highest tier
--           reached: bronze, silver, gold, platinum, and crystal for the
--           last tier whatever their number.  The six counters of the
--           achievements keep the achievements' tiers (Achievements.TIERS);
--           Badges, Pokédex, Shinies, Cups and Defenses have their own.
--
-- Each trophy: { key, name (the case's line), what (what it is for, the
-- small font, one line), kind, figure (ui/TrophyFigures.lua), tiers }.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Trophies"):gsub("Trophies$", "")

local Trophies = {}

Trophies.PER_PAGE = 12
Trophies.COLOURS = { "bronze", "silver", "gold", "platinum" }
Trophies.TIER_NAMES = { bronze = "Bronze", silver = "Silver", gold = "Gold", platinum = "Platinum",
  crystal = "Crystal" }

local function achievementTiers(key)
  local out = {}
  for _, t in ipairs(require(ROOT .. "Achievements").TIERS[key] or {}) do out[#out + 1] = t.at end
  return out
end

local function mark(key, name, what, figure)
  return { key = key, name = name, what = what, kind = "mark", figure = figure or name }
end
local function tier(key, name, what, figure, tiers)
  return { key = key, name = name, what = what, kind = "tier", figure = figure or name, tiers = tiers }
end

-- In the case's order: the story, the counters and facilities, the
-- challenges.  Pokédex's last tier is the species count (Records.env).
Trophies.LIST = {
  mark("champion", "Champion", "Enter the HALL OF FAME."),
  tier("badges", "Badges", "Gym badges won.", nil, { 8, 16, 20 }),
  mark("orange", "Orange", "All four Orange badges."),
  mark("red", "Red", "Beat RED on Mt. Silver."),
  mark("leagueAgain", "E4 Again", "Beat the League again."),
  mark("rivals", "Rivals", "Cap and Laser's last battles."),
  mark("summit", "Summit", "Beat both at the summit."),
  mark("drake", "Drake", "The Orange League's trophy."),
  mark("gyms", "Rematch", "Every gym rematch won.", "Gyms 16"),
  mark("hard", "Hard HoF", "HALL OF FAME on Hard."),
  mark("nuzlocke", "Nuzlocke", "Finish a Nuzlocke."),
  tier("dex", "Pokédex", "Species caught.", "Pokedex", { 50, 100, 150, 200, "species" }),
  tier("shinies", "Shinies", "Shiny Pokémon caught.", nil, { 1, 5, 10, 25, 50 }),
  tier("trainerWins", "Trainers", "Trainer battles won.", nil, achievementTiers("trainerWins")),
  tier("wildKOs", "Wild KOs", "Wild Pokémon beaten.", nil, achievementTiers("wildKOs")),
  tier("caught", "Caught", "Pokémon caught.", nil, achievementTiers("caught")),
  tier("hatched", "Hatched", "Eggs hatched.", nil, achievementTiers("hatched")),
  tier("alphas", "Alphas", "Alpha Pokémon caught.", nil, achievementTiers("alphas")),
  tier("steps", "Steps", "Steps walked.", nil, achievementTiers("steps")),
  tier("cups", "Cups", "Weekly cups won.", nil, { 1, 5, 10, 25, 50 }),
  tier("defenses", "Defenses", "Title defenses in a row.", nil, { 1, 10, 25, 50, 100 }),
  mark("tower", "Tower 21", "21 Tower wins in a row."),
  mark("factory", "Factory", "21 Factory wins in a row."),
  mark("hall", "Hall", "Argenta's gold medal."),
  mark("arcade", "Arcade", "Dahlia's gold medal."),
  mark("trial", "Trial", "Clear the Trial Isle."),
  mark("monotype", "Monotype", "Win a Monotype run."),
  mark("solo", "Solo", "Win a Solo run."),
  mark("noItems", "No Items", "Win a No Items run."),
  mark("hardcore", "Hardcore", "Win a Hardcore run."),
  mark("inverse", "Inverse", "Win an Inverse run."),
  mark("chain50", "Chain 50", "A DexNav chain of 50."),
  mark("outbreak", "Outbreak", "Catch an outbreak's Pokémon."),
}

function Trophies.pages() return math.ceil(#Trophies.LIST / Trophies.PER_PAGE) end

-- A tiered trophy's value, from the save and Records.env's `env`.
function Trophies.value(key, save, env)
  save = type(save) == "table" and save or {}
  env = env or {}
  local Counters = require(ROOT .. "Counters")
  if key == "badges" then
    local n = 0
    local player = type(save.player) == "table" and save.player or {}
    for _, set in ipairs({ player.badges, player.kantoBadges }) do
      for _, v in pairs(type(set) == "table" and set or {}) do if v then n = n + 1 end end
    end
    return n + (tonumber(env.orangeBadges) or 0)
  elseif key == "dex" then
    return tonumber(env.caught) or 0
  elseif key == "shinies" then
    local r = type(save.gleamingRecords) == "table" and save.gleamingRecords or {}
    return tonumber(r.shinies) or 0
  elseif key == "cups" then
    return tonumber(require(ROOT .. "Cup").recordsValue(save)) or 0
  elseif key == "defenses" then
    local Challenger = require(ROOT .. "Challenger")
    local r = type(save[Challenger.KEY]) == "table" and save[Challenger.KEY] or {}
    return math.max(tonumber(r.best) or 0, tonumber(r.streak) or 0)
  end
  return Counters.get(save, key)
end

-- A trophy's tiers with "species" read from `env`.
function Trophies.tiersOf(t, env)
  local out = {}
  for i, at in ipairs(t.tiers or {}) do
    out[i] = at == "species" and math.max(t.tiers[i - 1] or 1, tonumber(env and env.species) or 251) or at
  end
  return out
end

-- The colour of tier n of `count` tiers: the last is crystal.
function Trophies.colour(n, count)
  if not n or n < 1 then return nil end
  if n >= count then return "crystal" end
  return Trophies.COLOURS[n]
end

-- Every trophy's state: { trophy, won, colour, tier, value, nextAt, prevAt }.
-- `env` is Records.env's (hofEntered, event, orangeBadges, rivalsRetired,
-- brain, caught, species, swept).
function Trophies.state(save, env)
  local Records = require(ROOT .. "Records")
  env = env or {}
  local marks = Records.compute(save, env)
  for k, v in pairs(Records.compute2(save)) do marks[k] = v end
  local out = {}
  for _, t in ipairs(Trophies.LIST) do
    local s = { trophy = t }
    if t.kind == "mark" then
      s.won = marks[t.key] and true or false
      s.colour = s.won and "gold" or nil
    else
      local tiers = Trophies.tiersOf(t, env)
      local v = Trophies.value(t.key, save, env)
      local n = 0
      for _, at in ipairs(tiers) do if v >= at then n = n + 1 end end
      s.value, s.tier, s.won = v, n, n > 0
      s.colour = Trophies.colour(n, #tiers)
      s.nextAt = tiers[n + 1]
      s.prevAt = tiers[n] or 0
    end
    out[#out + 1] = s
  end
  return out
end

function Trophies.wonCount(states)
  local n = 0
  for _, s in ipairs(states) do if s.won then n = n + 1 end end
  return n
end

-- The cursor's step on the case: { page, index } (index 1..12, four to a
-- board).  Left from the first column and right from the last turn the
-- page; up and down stay on the page.
function Trophies.step(page, index, key, total)
  total = total or #Trophies.LIST
  local pages = math.ceil(total / Trophies.PER_PAGE)
  local onPage = function(p) return math.min(Trophies.PER_PAGE, total - (p - 1) * Trophies.PER_PAGE) end
  local col, row = (index - 1) % 4, math.floor((index - 1) / 4)
  if key == "left" then
    if col > 0 then return page, index - 1 end
    if page > 1 then
      local p = page - 1
      return p, math.min(onPage(p), row * 4 + 4)
    end
  elseif key == "right" then
    if col < 3 and index < onPage(page) then return page, index + 1 end
    if page < pages then
      local p = page + 1
      return p, math.min(onPage(p), row * 4 + 1)
    end
  elseif key == "up" then
    if row > 0 then return page, index - 4 end
  elseif key == "down" then
    if index + 4 <= onPage(page) then return page, index + 4 end
  end
  return page, index
end

-- 100000 -> "100,000".
function Trophies.number(n)
  return require(ROOT .. "Achievements").number(n)
end

return Trophies
