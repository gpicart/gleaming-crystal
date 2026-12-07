-- The achievements: seventeen marks computed from the save
-- when the trainer card's Records card opens (ui/TrainerCardScreen.lua),
-- and the two counters the save did not keep before this phase:
-- save.gleamingRecords.shinies (a shiny caught) and .hardHallOfFame (the
-- Hall of Fame entered with DIFFICULTY Hard or Ultra).  The names are the
-- cart's own and fit their column of the card (52 px; "16 Badges" and
-- "20 Badges" only fit the left one).
local MODULE = ...
local ROOT = (MODULE or ""):gsub("Records$", "")

local Records = {}

Records.EVENT_BEAT_ELITE_FOUR_AGAIN = 2180
Records.STREAK = 21

-- { key, the page's name }, in the page's order: six a column, left to
-- right.  "gyms" is the sixteen leaders' gym rematches after Red, not the
-- badges ("Gyms 16" before; read as the badges).
Records.LIST = {
  { "champion", "Champion" }, { "badges", "16 Badges" }, { "badges20", "20 Badges" }, { "orange", "Orange" },
  { "red", "Red" }, { "leagueAgain", "E4 Again" }, { "dex", "Pokédex" }, { "shiny", "Shiny" },
  { "tower", "Tower 21" }, { "factory", "Factory" }, { "hall", "Hall" }, { "arcade", "Arcade" },
  { "trial", "Trial" }, { "rivals", "Rivals" }, { "hard", "Hard HoF" }, { "nuzlocke", "Nuzlocke" },
  { "gyms", "Rematch" },
}

local function count(set)
  local n = 0
  for _, v in pairs(type(set) == "table" and set or {}) do if v then n = n + 1 end end
  return n
end

-- RECORDS 2's achievements (the challenges of PR 7, the
-- DexNav chain of fifty, an outbreak's species caught), in its order: the
-- left column, then the right one.
Records.LIST2 = {
  { "monotype", "Monotype" }, { "solo", "Solo" }, { "noItems", "No Items" },
  { "hardcore", "Hardcore" }, { "inverse", "Inverse" }, { "chain50", "Chain 50" }, { "outbreak", "Outbreak" },
  -- Cap and Laser beaten at Mt. Silver's summit (EXTRAS).
  { "summit", "Summit" },
  -- Drake, the Orange League's champion, beaten on Ice Island's roof
  -- (EXTRAS; docs/dev/orange-treasures-plan.md, PR 2).
  { "drake", "Drake" },
}
Records.CHAIN = 50

-- RECORDS 2's marks: { key -> true/false }.
function Records.compute2(save)
  save = type(save) == "table" and save or {}
  local done = type(save.gleamingChallenge) == "table" and save.gleamingChallenge.completed or {}
  done = type(done) == "table" and done or {}
  local dexnav = type(save.gleamingDexNav) == "table" and save.gleamingDexNav or {}
  local outbreak = type(save.gleamingOutbreak) == "table" and save.gleamingOutbreak or {}
  return {
    monotype = done.monotype and true or false,
    solo = done.solo and true or false,
    noItems = done.noItems and true or false,
    hardcore = done.hardcore and true or false,
    inverse = done.inverse and true or false,
    chain50 = (tonumber(dexnav.best) or 0) >= Records.CHAIN,
    outbreak = outbreak.caught and true or false,
    summit = type(save.gleamingFinale) == "table" and save.gleamingFinale.won and true or false,
    drake = save.gleamingOrangeChampion and true or false,
  }
end

function Records.state(save)
  save.gleamingRecords = save.gleamingRecords or {}
  return save.gleamingRecords
end

-- The marks: { key -> true/false }.  `env`:
--   hofEntered       the Hall of Fame entered
--   event(n)         an event flag
--   orangeBadges     the Orange badges won (0-4)
--   rivalsRetired    Cap's and Laser's last battles won
--   brain(key)       the gold medal of a Frontier Brain ("argenta", "dahlia")
--   caught, species  the Pokedex's caught count and the species to catch
--   swept            the sixteen leaders beaten in their gym rematches
function Records.compute(save, env)
  save = type(save) == "table" and save or {}
  local player = save.player or {}
  local r = save.gleamingRecords or {}
  local streaks = save.cartTowerStreaks or {}
  local rogue = save.gleamingRogue or {}
  local nuz = save.gleamingNuzlocke or {}
  return {
    champion = env.hofEntered and true or false,
    badges = count(player.badges) + count(player.kantoBadges) >= 16,
    badges20 = count(player.badges) + count(player.kantoBadges) >= 16 and (env.orangeBadges or 0) >= 4,
    orange = (env.orangeBadges or 0) >= 4,
    red = save.gleamingRedBeaten and true or false,
    leagueAgain = env.event and env.event(Records.EVENT_BEAT_ELITE_FOUR_AGAIN) and true or false,
    dex = (env.species or 0) > 0 and (env.caught or 0) >= env.species,
    shiny = (tonumber(r.shinies) or 0) > 0,
    tower = (tonumber(streaks.towerTop) or 0) >= Records.STREAK,
    factory = (tonumber(streaks.factoryTop) or 0) >= Records.STREAK,
    hall = env.brain and env.brain("argenta") and true or false,
    arcade = env.brain and env.brain("dahlia") and true or false,
    trial = (tonumber(rogue.wins) or 0) > 0,
    rivals = env.rivalsRetired and true or false,
    hard = r.hardHallOfFame and true or false,
    nuzlocke = nuz.completed ~= nil,
    gyms = env.swept and true or false,
  }
end

-- The memorial (the Nuzlocke's fallen, newest first) or nil.
function Records.memorial(save)
  local fallen = type(save) == "table" and save.gleamingNuzlocke and save.gleamingNuzlocke.fallen
  if type(fallen) ~= "table" or #fallen == 0 then return nil end
  local out = {}
  for i = #fallen, 1, -1 do out[#out + 1] = fallen[i] end
  return out
end

-- A shiny caught.
function Records.noteCaught(save, mon)
  if type(mon) ~= "table" then return end
  if mon.shiny == true or (type(mon.dvs) == "table" and mon.dvs.shiny == true) then
    local r = Records.state(save)
    r.shinies = (tonumber(r.shinies) or 0) + 1
  end
end

-- A new Hall of Fame team seen with DIFFICULTY Hard or Ultra.  `teams` is
-- the Hall of Fame's team count now; the first look only remembers it (a
-- team from before this phase is not judged).
function Records.noteHallOfFame(save, teams, difficulty)
  local r = Records.state(save)
  teams = tonumber(teams) or 0
  if r.hofTeams ~= nil and teams > r.hofTeams and (difficulty == "hard" or difficulty == "ultra") then
    r.hardHallOfFame = true
  end
  r.hofTeams = teams
end

-- The env for a game.
function Records.env(game)
  local save = game and game.save
  local data = game and game.data
  local env = {}
  local okH, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  env.hofEntered = okH and HallOfFame.hasEntered and HallOfFame.hasEntered(save) or false
  local events = game and game.world and game.world.events
  env.event = function(n) return events and events:get(n) end
  local okO, OrangeGyms = pcall(require, ROOT .. "OrangeGyms")
  env.orangeBadges = okO and OrangeGyms.badgeCount and OrangeGyms.badgeCount(save) or 0
  local okR, Rivals = pcall(require, ROOT .. "Rivals")
  if okR and Rivals.list and Rivals.won then
    local all = true
    local ok = pcall(function()
      for _, rival in ipairs(Rivals.list()) do
        if not Rivals.won(save, rival, #rival.battles) then all = false end
      end
    end)
    env.rivalsRetired = ok and all
  end
  local okB, Brains = pcall(require, ROOT .. "annex.Brains")
  env.brain = function(key) return okB and Brains.beaten(save, key, "gold") end
  local caught = 0
  for _, has in pairs(save and save.pokedex and save.pokedex.caught or {}) do if has then caught = caught + 1 end end
  env.caught = caught
  local species = 0
  for id, def in pairs(data and data.pokemon or {}) do
    if type(id) == "string" and id ~= "EGG" and type(def) == "table" and def.baseStats then species = species + 1 end
  end
  env.species = species
  local okL, Rematches = pcall(require, ROOT .. "LeaderRematches")
  env.swept = okL and select(2, Rematches.swept(save)) or false
  return env
end

function Records.apply(mod, Options, Log)
  mod.events:on("pokemon.caught", function(p)
    local save = mod.game and mod.game.save
    if save and p then Records.noteCaught(save, p.mon) end
  end)
  mod.events:on("map.entered", function()
    local save = mod.game and mod.game.save
    if not save then return end
    local okH, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
    if okH and HallOfFame.teamCount then
      Records.noteHallOfFame(save, HallOfFame.teamCount(save), Options.get(save, "difficulty"))
    end
  end)
  if Log then Log.say("records: seventeen achievements on the trainer card's RECORDS page") end
end

return Records
