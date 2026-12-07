-- The wandering trainer.
--
-- Not Polished's: the cart's.  From the second badge, every day one
-- trainer waits on a route the player has entered (never the alpha's):
--
--   * the route: a Johto route (and Kanto's once the player has entered the
--     Hall of Fame) in save.gleamingVisited with a free cell outside the
--     grass (DailyObjects.tiles), from the hash of the day and the trainer
--     ID; kept for the day in save.gleamingDaily.wanderer;
--   * the trainer: a class of the pool below (their ROM pictures, sprites
--     and songs) and a name of the cart's;
--   * the team (challenge/Generated): 3 Pokemon with two or three badges, 4
--     with four or five, 5 with six or seven, 6 from eight on, at the
--     party's highest level; the species met in the wild in the regions the
--     player can reach, each at its highest legal stage; phase 18's Hard
--     sets and items on every difficulty (Ultra's on Ultra);
--   * the trainer does not see the player: A starts the fight.  One fight a
--     day, won or lost.  Winning pays the class's money and 3 BP; losing is
--     a normal loss (the white-out, the Nuzlocke's rules).
--
-- It follows EXTRAS: with EXTRAS Off there is no wanderer.
--
-- Mechanisms: DailyObjects (the World:setMap wrap), a one-command script
-- (ScriptLink's OWN table), the VM's own `startbattle` with a trainer
-- record of the cart's, and the `trainer.party` hook (the party built
-- here, ahead of the cart's other steps).
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Wanderer"):gsub("Wanderer$", "")

local Generated = require(ROOT .. "challenge.Generated")
local DailyObjects = require(ROOT .. "DailyObjects")

local Wanderer = {}

Wanderer.OP = "cart_wanderer"
Wanderer.SCRIPT = "cart:wanderer"
Wanderer.TAG = "wanderer"
Wanderer.MEMBER = "GLEAMING_WANDERER"
Wanderer.SALT = 53
Wanderer.FROM_BADGES = 2
Wanderer.BP = 3

-- { class, overworld sprite, "m" or "f" }.
Wanderer.CLASSES = {
  { "COOLTRAINERM", "SPRITE_ACE_TRAINER_M", "m" },
  { "COOLTRAINERF", "SPRITE_ACE_TRAINER_F", "f" },
  { "VETERANM", "SPRITE_VETERAN_M", "m" },
  { "VETERANF", "SPRITE_VETERAN_F", "f" },
  { "BLACKBELT_T", "SPRITE_BLACK_BELT", "m" },
  { "BATTLE_GIRL", "SPRITE_BATTLE_GIRL", "f" },
  { "DRAGON_TAMER", "SPRITE_DRAGON_TAMER", "m" },
  { "PSYCHIC_T", "SPRITE_PSYCHIC", "m" },
  { "BIRD_KEEPER", "SPRITE_BIRD_KEEPER", "m" },
  { "GENTLEMAN", "SPRITE_GENTLEMAN", "m" },
}
Wanderer.NAMES = {
  m = { "Arlo", "Bram", "Cyril", "Dario", "Emil", "Felix", "Gideon", "Hugo", "Ivo", "Joel" },
  f = { "Ada", "Bea", "Cleo", "Dana", "Elin", "Faye", "Gwen", "Hana", "Ines", "Jade" },
}

-- The cart's lines, 18 glyphs a line.
Wanderer.GREETINGS = {
  "I walk a new road\nevery day. Today\vit's this one!\nLet's battle!",
  "Strong trainers\npass this way.\vAre you one of\nthem? Let's see!",
  "I've been waiting\nfor a real fight.\vShow me yours!",
}
Wanderer.WIN = "Well fought! I'll\nfind another road\vtomorrow."
Wanderer.LOSS = "The road was\nmine today."
Wanderer.PAID = "Take these too:\n3 BP for a great\vbattle!"
Wanderer.TEXT_WIN = "cart:wanderer:win"
Wanderer.TEXT_LOSS = "cart:wanderer:loss"

-- ------------------------------------------------------------ the draw

-- The team's size for a badge count.
function Wanderer.size(badges)
  badges = badges or 0
  if badges >= 8 then return 6 end
  if badges >= 6 then return 5 end
  if badges >= 4 then return 4 end
  return 3
end

-- The routes of the regions open to the player that they have entered:
-- `regions` is the cache's encounters.regions; `visited(map)`; `isRoute(map)`.
function Wanderer.routes(regions, visited, kanto, isRoute)
  local out = {}
  for map, region in pairs(regions or {}) do
    region = tostring(region):lower()
    if (region == "johto" or (kanto and region == "kanto")) and map:match("^ROUTE_")
        and visited(map) and (not isRoute or isRoute(map)) then
      out[#out + 1] = map
    end
  end
  table.sort(out)
  return out
end

-- The day's wanderer: { map, x, y, class, sprite, name, greeting } or nil.
-- `env`: routes, day, trainerId, avoid (the alpha's map), tiles(map).
function Wanderer.pick(env)
  local routes = {}
  for _, m in ipairs(env.routes or {}) do
    if m ~= env.avoid then routes[#routes + 1] = m end
  end
  if #routes == 0 then return nil end
  local h = Generated.hash(env.day or 0, env.trainerId or 0, Wanderer.SALT)
  for k = 0, #routes - 1 do
    local map = routes[(h + k) % #routes + 1]
    local tiles = env.tiles(map)
    if #tiles > 0 then
      local tile = tiles[Generated.hash(h, 1) % #tiles + 1]
      local row = Wanderer.CLASSES[Generated.hash(h, 2) % #Wanderer.CLASSES + 1]
      local names = Wanderer.NAMES[row[3]]
      return { map = map, x = tile.x, y = tile.y, class = row[1], sprite = row[2],
        name = names[Generated.hash(h, 3) % #names + 1],
        greeting = Generated.hash(h, 4) % #Wanderer.GREETINGS + 1,
        seed = h }
    end
  end
  return nil
end

-- ------------------------------------------------------------ the day

Wanderer.state = { encounters = nil, pokemon = nil, pools = {}, party = nil }

local function options() return require(ROOT .. "Options") end

local function badges(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

function Wanderer.today(save, world)
  if type(save) ~= "table" or not options().extrasOn(save) then return nil end
  if badges(save) < Wanderer.FROM_BADGES then return nil end
  local daily = DailyObjects.daily(save)
  if type(daily.wanderer) == "table" then return daily.wanderer end
  if not (world and world.maps) then return nil end
  local Visited = require(ROOT .. "Visited")
  local Alpha = require(ROOT .. "Alpha")
  local alpha = Alpha.today(save, world)
  local enc = Wanderer.state.encounters or {}
  local w = Wanderer.pick({
    routes = Wanderer.routes(enc.regions, function(m) return Visited.has(save, m) end,
      DailyObjects.hofEntered(save), function(m)
        local def = world.maps[m]
        return type(def) == "table" and def.environment == "ROUTE"
      end),
    day = DailyObjects.today(), trainerId = DailyObjects.trainerId(save),
    avoid = alpha and alpha.map,
    tiles = function(map) return DailyObjects.tilesOf(world, map, false) end,
  })
  if w then daily.wanderer = w end
  return w
end

function Wanderer.waiting(save, world)
  local w = Wanderer.today(save, world)
  return w ~= nil and not w.done, w
end

-- The AGENDA's row (the Today page; ui/Agenda.lua's records).
function Wanderer.agendaRows(save, world, placeName)
  local waiting, w = Wanderer.waiting(save, world)
  if not w then return {} end
  if not waiting then return { { icon = "wanderer", title = "Wanderer", detail = "Gone", done = true } } end
  return { { icon = "wanderer", title = "Wanderer", detail = placeName(w.map), map = w.map } }
end

-- The pool for the regions the player can reach (kept per region set).
function Wanderer.pool(kanto)
  local key = kanto and "kanto" or "johto"
  local hit = Wanderer.state.pools[key]
  if hit then return hit end
  local list = Generated.pool(Wanderer.state.encounters, Wanderer.state.pokemon,
    { johto = true, kanto = kanto and true or nil })
  Wanderer.state.pools[key] = list
  return list
end

-- The party's highest level.
function Wanderer.partyLevel(party)
  local top = 1
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg then top = math.max(top, tonumber(mon.level) or 1) end
  end
  return top
end

-- The wanderer's dressed party: `env` = { save, data, newMon, restat, itemId }.
function Wanderer.party(w, env)
  local save = env.save
  local n = badges(save)
  local team = Generated.team({
    size = Wanderer.size(n), level = Wanderer.partyLevel(save.party),
    pool = Wanderer.pool(DailyObjects.hofEntered(save)), pokemon = Wanderer.state.pokemon,
    seed = w.seed,
  })
  local classes = env.data and env.data.trainers and env.data.trainers.classes or {}
  local class = classes[w.class] or {}
  return Generated.dress(team, {
    data = env.data, badges = n, seed = w.seed,
    difficulty = options().get(save, "difficulty"),
    itemId = env.itemId, newMon = env.newMon, restat = env.restat, cls = class.index,
  }), class
end

-- ------------------------------------------------------------ the wiring

function Wanderer.object(world, mapId)
  local game = world and world.game
  local save = game and game.save
  local waiting, w = Wanderer.waiting(save, world)
  if not (waiting and w.map == mapId) then return nil end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  return DailyObjects.object({ x = w.x, y = w.y, sprite = w.sprite, movement = "STANDING_DOWN",
    scriptKey = Wanderer.SCRIPT, tag = Wanderer.TAG }, sprites)
end

-- The scene, inside the one-command script.  `run(op, row)`.
function Wanderer.scene(vm, run, env)
  local save = env.save
  local waiting, w = Wanderer.waiting(save, env.world)
  if not waiting then return "gone" end
  run("faceplayer", {})
  vm:showRaw(Wanderer.GREETINGS[w.greeting] or Wanderer.GREETINGS[1])
  run("closetext", {})
  local party, class = Wanderer.party(w, env)
  if #party == 0 or not class.index then return "gone" end
  -- One fight a day, won or lost.
  w.done = true
  Wanderer.state.party = party
  run("winlosstext", { winText = Wanderer.TEXT_WIN, lossText = Wanderer.TEXT_LOSS,
    args = { Wanderer.TEXT_WIN, Wanderer.TEXT_LOSS } })
  local roster = {}
  for i, mon in ipairs(party) do roster[i] = { species = mon.species, level = mon.level } end
  vm.trainer = {
    class = class.index, classId = w.class, className = class.name, member = Wanderer.MEMBER,
    id = Wanderer.MEMBER, name = w.name, roster = roster,
    attributes = class.attributes, items = {}, baseMoney = class.baseMoney,
  }
  run("startbattle", {})
  Wanderer.state.party = nil
  if vm.aborted then return "lost" end
  run("reloadmapafterbattle", {})
  if vm.aborted then return "lost" end
  save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + Wanderer.BP)
  run("opentext", {})
  vm:showRaw(Wanderer.PAID)
  run("closetext", {})
  DailyObjects.teleportOut(vm, run, env.world)
  return "won"
end

function Wanderer.apply(mod, cache, link, Log)
  local okE, enc = pcall(cache.data, cache, "encounters")
  local okP, pokemon = pcall(cache.data, cache, "pokemon")
  Wanderer.state.encounters = okE and type(enc) == "table" and enc or {}
  Wanderer.state.pokemon = okP and type(pokemon) == "table" and (pokemon.pokemon or pokemon) or {}
  DailyObjects.install()
  DailyObjects.register(Wanderer.TAG, Wanderer.object)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Wanderer.SCRIPT] = {
      { op = "opentext" }, { op = Wanderer.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  if d and d.gen2Text then
    d.gen2Text[Wanderer.TEXT_WIN] = Wanderer.WIN .. "{DONE}"
    d.gen2Text[Wanderer.TEXT_LOSS] = Wanderer.LOSS .. "{DONE}"
  end
  -- The party built here, ahead of every other step of the chain.
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    if memberId == Wanderer.MEMBER and Wanderer.state.party then return Wanderer.state.party end
    return nextFn(classId, memberId, party)
  end, HookOrder.of("trainer.party", "Wanderer"))
  local Items = require(ROOT .. "Items")
  local Identity = require(ROOT .. "battle.Identity")
  -- The AGENDA's row (the WORLD page).
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save, _, gear)
    local ok, rd = pcall(function() return gear.radioData and gear.radioData(gear) end)
    local world = gear.game and gear.game.world
    return { today = Wanderer.agendaRows(save, world, function(m)
      return DailyObjects.placeName(ok and rd or nil, m)
    end) }
  end
  if link and link.OWN then
    link.OWN[Wanderer.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Mon = require("src.battle.gen2.Mon")
      Wanderer.state.last = Wanderer.scene(vm, run, {
        save = g.save, world = world, data = g.data,
        newMon = function(species, level) return Mon.new(g.data, species, level, {}) end,
        restat = function(mon) Identity.restat(mon, g.data) end,
        itemId = function(id) return Items.engineId and Items.engineId(id) or id end,
      })
      return nil
    end
  end
  if Log then Log.say("wanderer: one trainer a day on a visited route, from the second badge") end
  return true
end

return Wanderer
