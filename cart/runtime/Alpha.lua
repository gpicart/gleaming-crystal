-- The daily alpha.
--
-- Not Polished's: the cart's, after the later games' alpha Pokemon.  Every
-- day one route has a stronger wild Pokemon standing on it:
--
--   * the route: a route with grass (Outbreaks.lua's pools: Johto, and
--     Kanto once the player has entered the Hall of Fame; never the Orange
--     Islands) that the player has entered (Visited.lua) and that has a
--     free grass cell (DailyObjects.tiles), from the hash of the day and
--     the trainer ID.  The draw is kept in save.gleamingDaily.alpha for the
--     day, so a route entered later in the day does not move it;
--   * the species: one of the route's grass species as the game has them
--     now (the randomizer's mapping and the outbreak included), raised to
--     the highest stage legal at the alpha's level (challenge/Generated);
--   * the level: the route's highest grass level plus 8, then WILD SCALING
--     when it is on; every DV 15 and the hidden ability (a species with
--     none keeps a regular one); a held item from LEFTOVERS, the type's
--     boosting item, LUM_BERRY and SITRUS_BERRY;
--   * A on it: the cry, a line, a wild battle.  One chance: however the
--     battle ends, the alpha is gone until tomorrow.  RECORDS 2 counts the
--     alphas caught (Counters' `alphas`).
--
-- It follows EXTRAS: with EXTRAS Off there is no alpha.
--
-- Mechanisms: DailyObjects (the World:setMap wrap), a one-command script
-- (ScriptLink's OWN table), Identity.state.wildBonus and afterWild (the
-- DexNav chain's seams) for the DVs, the ability and the item, the
-- `pokemon.caught` event.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Alpha"):gsub("Alpha$", "")

local Generated = require(ROOT .. "challenge.Generated")
local DailyObjects = require(ROOT .. "DailyObjects")

local Alpha = {}

Alpha.OP = "cart_alpha"
Alpha.SCRIPT = "cart:alpha"
Alpha.TAG = "alpha"
Alpha.PLUS = 8
Alpha.SALT = 41
Alpha.TODS = { "MORN", "DAY", "NITE" }
Alpha.ITEMS = { "LEFTOVERS", "TYPE", "LUM_BERRY", "SITRUS_BERRY" }
Alpha.TYPE_ITEMS = {
  NORMAL = "SILK_SCARF", FIGHTING = "BLACK_BELT", FLYING = "SHARP_BEAK", POISON = "POISON_BARB",
  GROUND = "SOFT_SAND", ROCK = "HARD_STONE", BUG = "SILVERPOWDER", GHOST = "SPELL_TAG",
  STEEL = "METAL_COAT", FIRE = "CHARCOAL", WATER = "MYSTIC_WATER", GRASS = "MIRACLE_SEED",
  ELECTRIC = "MAGNET", PSYCHIC = "TWISTEDSPOON", PSYCHIC_TYPE = "TWISTEDSPOON", ICE = "NEVERMELTICE",
  DRAGON = "DRAGON_FANG", DARK = "BLACKGLASSES", FAIRY = "FAIRYFEATHER",
}

-- ------------------------------------------------------------ the draw

-- The routes the alpha can stand on: the pools' grass routes the player
-- has entered.  `visited(map)`.
function Alpha.routes(pools, visited, kanto)
  local out = {}
  if not pools then return out end
  for _, region in ipairs({ "johto", "kanto" }) do
    if region == "johto" or kanto then
      for _, map in ipairs(pools.routes[region] or {}) do
        if visited(map) then out[#out + 1] = map end
      end
    end
  end
  return out
end

-- The distinct species of a grass row's slots (sorted) and the highest level.
function Alpha.slotSpecies(row)
  local seen, list, top = {}, {}, 0
  for _, tod in ipairs(Alpha.TODS) do
    for _, slot in ipairs(row and row.slots and row.slots[tod] or {}) do
      if type(slot.species) == "string" and not seen[slot.species] then
        seen[slot.species] = true
        list[#list + 1] = slot.species
      end
      top = math.max(top, tonumber(slot.level) or 0)
    end
  end
  table.sort(list)
  return list, top
end

-- The held item for `species`: one of ITEMS, TYPE being the species'
-- first type's boosting item.
function Alpha.itemFor(pokemon, species, h)
  local pick = Alpha.ITEMS[h % #Alpha.ITEMS + 1]
  if pick ~= "TYPE" then return pick end
  local def = pokemon and pokemon[species]
  local t = type(def) == "table" and def.types and def.types[1]
  return Alpha.TYPE_ITEMS[tostring(t)] or "LEFTOVERS"
end

-- The day's alpha: { map, x, y, species, level, top, item } or nil.  `env`:
-- routes (Alpha.routes), day, trainerId, grass (the live grass rows by
-- map), tiles(map) -> free grass cells, pokemon (the cache's rows).
function Alpha.pick(env)
  local routes = env.routes or {}
  if #routes == 0 then return nil end
  local h = Generated.hash(env.day or 0, env.trainerId or 0, Alpha.SALT)
  for k = 0, #routes - 1 do
    local map = routes[(h + k) % #routes + 1]
    local species, top = Alpha.slotSpecies(env.grass and env.grass[map])
    local tiles = #species > 0 and env.tiles(map) or {}
    if #tiles > 0 then
      local base = species[Generated.hash(h, 1) % #species + 1]
      local level = math.min(100, top + Alpha.PLUS)
      local id = Generated.stageAt(env.pokemon or {}, base, level, Generated.hash(h, 2))
      local tile = tiles[Generated.hash(h, 3) % #tiles + 1]
      return { map = map, x = tile.x, y = tile.y, species = id, level = level, top = top,
        item = Alpha.itemFor(env.pokemon, id, Generated.hash(h, 4)) }
    end
  end
  return nil
end

-- Every DV 15; the hidden ability when the species has one.
function Alpha.perfect(dvs, abilities)
  if type(dvs) ~= "table" then return dvs end
  for _, key in ipairs(Generated.STATS) do dvs[key] = 15 end
  if type(abilities) == "table" and abilities[3] then dvs.abilitySlot = 3 end
  return dvs
end

-- ------------------------------------------------------------ the day

Alpha.state = { pools = nil, pokemon = nil, pending = nil, battle = nil }

local function extrasOn(save)
  local ok, Options = pcall(require, ROOT .. "Options")
  return not ok or Options.extrasOn(save)
end

-- The alpha for the game in play (drawn once a day, then kept), or nil.
-- Needs the world (the maps and tilesets) for the first draw of the day.
function Alpha.today(save, world)
  if type(save) ~= "table" or not extrasOn(save) then return nil end
  local daily = DailyObjects.daily(save)
  if type(daily.alpha) == "table" then return daily.alpha end
  local data = world and world.game and world.game.data
  local grass = data and data.gen2Encounters and data.gen2Encounters.grass
  if not grass then return nil end
  local Visited = require(ROOT .. "Visited")
  local a = Alpha.pick({
    routes = Alpha.routes(Alpha.state.pools, function(m) return Visited.has(save, m) end,
      DailyObjects.hofEntered(save)),
    day = DailyObjects.today(), trainerId = DailyObjects.trainerId(save),
    grass = grass, pokemon = Alpha.state.pokemon,
    tiles = function(map) return DailyObjects.tilesOf(world, map, true) end,
  })
  if a then daily.alpha = a end
  return a
end

-- Whether the alpha is still standing (drawn and not fought).
function Alpha.waiting(save, world)
  local a = Alpha.today(save, world)
  return a ~= nil and not a.done, a
end

-- The line before the battle, 18 glyphs a line.
function Alpha.line(name)
  return ("The wild\n%s looks\vfar stronger than\nthe others!"):format(name)
end

-- The AGENDA's row (the Today page; ui/Agenda.lua's records).
function Alpha.agendaRows(save, world, placeName)
  local waiting, a = Alpha.waiting(save, world)
  if not a then return {} end
  if not waiting then return { { icon = "alpha", title = "Alpha", detail = "Gone", done = true } } end
  return { { icon = "alpha", title = "Alpha", detail = placeName(a.map), map = a.map } }
end

-- ------------------------------------------------------------ the wiring

function Alpha.object(world, mapId)
  local game = world and world.game
  local save = game and game.save
  local waiting, a = Alpha.waiting(save, world)
  if not (waiting and a.map == mapId) then return nil end
  local def = Alpha.state.pokemon and Alpha.state.pokemon[a.species]
  if not (def and def.index) then return nil end
  return DailyObjects.object({ x = a.x, y = a.y, sprite = "SPRITE_MON_ICON", movement = "POKEMON",
    scriptKey = Alpha.SCRIPT, monIcon = { species = def.index, form = 0, polished = true }, tag = Alpha.TAG })
end

-- The scene, inside the one-command script.  `run(op, row)`.
function Alpha.scene(vm, run, env)
  local save = env.save
  local waiting, a = Alpha.waiting(save, env.world)
  if not waiting then return "gone" end
  local def = Alpha.state.pokemon and Alpha.state.pokemon[a.species]
  if not (def and def.index) then return "gone" end
  local name = env.speciesName(a.species)
  run("cry", { id = def.index, species = def.index })
  vm:showRaw(Alpha.line(name))
  run("closetext", {})
  -- One chance: the mark goes on before the battle.
  a.done = true
  local level = a.level
  local ref = env.wildReference and env.wildReference()
  if ref then level = env.wildLevel(level, a.top or level, ref) end
  Alpha.state.pending = { species = a.species, item = a.item }
  run("loadwildmon", { species = def.index, level = level })
  run("startbattle", {})
  Alpha.state.pending = nil
  if vm.aborted then return "lost" end
  run("reloadmapafterbattle", {})
  if vm.aborted then return "lost" end
  run("disappear", { object = 0xfe })
  return "fought"
end

function Alpha.apply(mod, cache, link, Identity, Log)
  local ok, pokemon = pcall(cache.data, cache, "pokemon")
  pokemon = ok and type(pokemon) == "table" and (pokemon.pokemon or pokemon) or {}
  Alpha.state.pokemon = pokemon
  Alpha.state.pools = require(ROOT .. "Outbreaks").state.pools
  DailyObjects.install()
  DailyObjects.register(Alpha.TAG, Alpha.object)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Alpha.SCRIPT] = {
      { op = "opentext" }, { op = Alpha.OP }, { op = "closetext" }, { op = "end" },
    }
  end
  local Items = require(ROOT .. "Items")
  -- The alpha's DVs, ability and item, on the one wild mon the scene loads.
  local wildBonus = Identity.state.wildBonus
  Identity.state.wildBonus = function(species, dvs, opts, save)
    local b = wildBonus and wildBonus(species, dvs, opts, save)
    local p = Alpha.state.pending
    if p and p.species == species then
      Alpha.state.pending = nil
      local def = Identity.state.species and Identity.state.species[species] or pokemon[species]
      Alpha.perfect(dvs, def and def.abilities)
      b = b or {}
      b.alpha = p
    end
    return b
  end
  local afterWild = Identity.state.afterWild
  Identity.state.afterWild = function(mon, b, data)
    if afterWild then afterWild(mon, b, data) end
    if b and b.alpha and type(mon) == "table" then
      local id = Items.engineId and Items.engineId(b.alpha.item) or b.alpha.item
      if id and data and data.items and data.items[id] then mon.item = id end
      Alpha.state.battle = mon
    end
  end
  mod.events:on("pokemon.caught", function(p)
    local g = mod.game
    local mon = Alpha.state.battle
    if mon and g and g.save and (not p or not p.species or p.species == mon.species) then
      require(ROOT .. "Counters").add(g.save, "alphas")
      Alpha.state.battle = nil
    end
  end)
  mod.events:on("battle.ended", function() Alpha.state.battle = nil end)
  -- The AGENDA's row (the WORLD page).
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save, _, gear)
    local ok2, rd = pcall(function() return gear.radioData and gear.radioData(gear) end)
    local world = gear.game and gear.game.world
    return { today = Alpha.agendaRows(save, world, function(m)
      return DailyObjects.placeName(ok2 and rd or nil, m)
    end) }
  end
  if link and link.OWN then
    link.OWN[Alpha.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Scaling = require(ROOT .. "battle.Scaling")
      Alpha.state.last = Alpha.scene(vm, run, {
        save = g.save, world = world,
        speciesName = function(id)
          local def = g.data and g.data.pokemon and g.data.pokemon[id]
          return (def and def.name) or tostring(id)
        end,
        wildReference = Scaling.state and Scaling.state.wildReference,
        wildLevel = Scaling.wildLevel,
      })
      return nil
    end
  end
  if Log then Log.say("alpha: one stronger wild Pokemon a day on a visited grass route") end
  return true
end

return Alpha
