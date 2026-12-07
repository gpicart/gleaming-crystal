-- Polished's species, moves and type chart, through the public registries
-- (mod.content.pokemon, moves, type_chart).  From the cart spike
-- (docs/dev/cart-spike.md, measurement 2), where all of it went in with
-- no engine function touched.
--
-- What does not fit Crystal's engine is dropped and counted, not invented:
-- move effects the engine does not know run as plain hits, and evolutions
-- with a method or item the engine does not have are left out.  The
-- physical/special split per move needs the `battle.damage` hook; battles
-- are out of phase 2's milestone, so it comes with them in phase 3.
local Log = require((...):match("^(.-)[^%.]+$") .. "Log")
local Moves = require((...):match("^(.-)[^%.]+$") .. "battle.Moves")
local Evolutions = require((...):match("^(.-)[^%.]+$") .. "Evolutions")
local DayCare = require((...):match("^(.-)[^%.]+$") .. "DayCare")

local Species = {}

-- The egg counter a species' egg starts at, in 256-step cycles: Polished's
-- 5 * (hatch rate + 1), as the Day Care's eggs (DayCare.lua).  The engine's
-- World:giveEgg reads it as `eggSteps` for the eggs a script gives (Elm's
-- aide's Togepi, the Odd Egg); without it they started at 0 and hatched on
-- the first step.  A species that lays no egg keeps the engine's.
function Species.eggSteps(hatch, base)
  local rate = DayCare.HATCH[hatch or ""]
  if rate then return (rate + 1) * 5 end
  return base and base.eggSteps or nil
end

-- Crystal spells the Psychic type PSYCHIC_TYPE (the move owns PSYCHIC), and
-- the ??? type CURSE_TYPE.
local TYPE_IDS = { PSYCHIC = "PSYCHIC_TYPE", UNKNOWN_T = "CURSE_TYPE" }
local function typeId(name) return TYPE_IDS[name] or name end
Species.typeId = typeId

function Species.apply(mod, cache)
  local stats, failures = {}, {}
  local function count(key) stats[key] = (stats[key] or 0) + 1 end
  local function try(key, fn, ...)
    local ok, err = pcall(fn, ...)
    if ok then count(key) else
      count(key .. "Failed")
      if #failures < 8 then failures[#failures + 1] = key .. ": " .. tostring(err) end
    end
    return ok
  end
  local function exists(registry, id) return registry:get(id) ~= nil end

  -- Types: Polished's 18 (no BIRD, CURSE_TYPE as ???), and its whole chart.
  local types = mod.content.type_chart
  local rows = {}
  for id in types:each() do if id:find(">", 1, true) then rows[#rows + 1] = id end end
  for _, id in ipairs(rows) do try("matchupsRemoved", types.remove, types, id) end
  if not exists(types, "FAIRY") then
    try("typesAdded", types.register, types, "FAIRY", { name = "FAIRY", category = "special", index = 19 })
  end
  -- The rows after `db -2` (Normal and Fighting into Ghost) apply unless
  -- Foresight is up (Battle:matchupsAgainst drops them then): they are
  -- matchups like the rest.  Until phase 18 the cart left them out, so
  -- Normal and Fighting moves hit Ghost types.
  local chart = cache:data("type_chart")
  for _, list in ipairs({ chart.matchups, chart.foresightMatchups or {} }) do
    for _, row in ipairs(list) do
      try("matchups", types.register, types, typeId(row.attacker) .. ">" .. typeId(row.defender),
        { multiplier = row.multiplier })
    end
  end

  local knownEffects = {}
  for id in mod.content.move_effects:each() do knownEffects[id] = true end
  local moves = mod.content.moves
  for id, move in pairs(cache:data("moves")) do
    if type(move) == "table" and move.type then
      local record = {
        id = id, name = move.name, type = typeId(move.type), power = move.power,
        accuracy = math.min(100, move.accuracy or 100), pp = move.pp,
        -- A percent, as Polished's ROM has it; the moves registry's Gen 2
        -- write turns it into the byte the battle reads (effectChanceRaw).
        -- Without it every secondary effect stopped the battle (PR 5).
        effectChance = move.effectChance or 0,
        -- Polished's own effects are registered by now; the
        -- ones it renamed run as the Crystal effect (Moves.ALIASES).
        effect = Moves.effectFor(move, knownEffects),
        category = move.category and move.category:lower(), priority = move.priority,
        anim = move.animation,
      }
      if record.effect == "EFFECT_NORMAL_HIT" and move.effect ~= "EFFECT_NORMAL_HIT" then
        count("movesWithUnknownEffect")
      end
      if exists(moves, id) then
        try("movesOverridden", function()
          record.index = moves:get(id).index
          moves:override(id, record)
        end)
      else
        try("movesAdded", moves.register, moves, id, record)
      end
    end
  end

  local knownItems, knownMethods = {}, {}
  for id in mod.content.items:each() do knownItems[id] = true end
  for id in mod.content.evolution_methods:each() do knownMethods[id] = true end
  local pokemon = mod.content.pokemon
  local mons = cache:data("pokemon")
  local function moveList(list)
    local out = {}
    for _, name in ipairs(list or {}) do if exists(moves, name) then out[#out + 1] = name end end
    return out
  end
  local function record(id, mon, base)
    local learnset = {}
    for _, row in ipairs(mon.levelMoves or {}) do
      if exists(moves, row.move) then learnset[#learnset + 1] = { level = math.max(1, row.level), move = row.move } end
    end
    local evolutions = {}
    for _, evo in ipairs(mon.evolutions or {}) do
      -- Every Polished method is registered (Evolutions.lua),
      -- which also keeps the parameters the row has no field for.
      local row = knownMethods[evo.method] and Evolutions.row(id, evo, function(kind, key)
        if kind == "items" then return knownItems[key] end
        return mons[key] ~= nil
      end)
      if row then evolutions[#evolutions + 1] = row else count("evolutionsDropped") end
    end
    local typesOut = {}
    for i, t in ipairs(mon.types) do typesOut[i] = typeId(t) end
    return {
      id = id, name = mon.name, dex = base and base.dex or mon.index,
      index = base and base.index or nil,
      types = typesOut, baseStats = mon.baseStats,
      catchRate = mon.catchRate, baseExp = math.min(255, mon.baseExp),
      growthRate = mon.growthRate, levelMoves = learnset,
      eggSteps = Species.eggSteps(mon.hatch, base),
      -- A species that lays no egg has none (caches before phase 19 read
      -- the list after its bare $ff: src/polished/Pokemon.lua).
      tmhm = moveList(mon.tmhm), eggMoves = (mon.egg and mon.egg.species == "EGG") and {} or moveList(mon.eggMoves),
      -- The move tutors' list, which the engine's tutor screen reads.
      tutorMoves = moveList(mon.tutorMoves),
      evolutions = evolutions, items = {},
      eggGroups = mon.eggGroups,
      spriteFront = cache:assetPath(mon.spriteFront), spriteBack = cache:assetPath(mon.spriteBack),
      picSize = mon.picSize,
      anim = Species.anim(cache, mon.anim),
    }
  end
  -- New species take the engine's next free index, so they go in in
  -- Polished's own order to get stable ones; evolutions go in on a second
  -- pass, once every target exists.
  local ids = {}
  for id, mon in pairs(mons) do
    if type(mon) == "table" and mon.baseStats and id ~= "EGG" then ids[#ids + 1] = id end
  end
  table.sort(ids, function(a, b) return mons[a].index < mons[b].index end)
  for _, id in ipairs(ids) do
    local mon = mons[id]
    if exists(pokemon, id) then
      try("speciesOverridden", function() pokemon:override(id, record(id, mon, pokemon:get(id))) end)
    else
      local new = record(id, mon, nil)
      new.evolutions = {}
      try("speciesAdded", pokemon.register, pokemon, id, new)
    end
  end
  for _, id in ipairs(ids) do
    local mon = mons[id]
    if #(mon.evolutions or {}) > 0 then
      local current = pokemon:get(id)
      if current and #(current.evolutions or {}) == 0 then
        try("evolutionsPatched", function()
          pokemon:patch(id, { evolutions = record(id, mon, current).evolutions })
        end)
      end
    end
  end

  -- Polished's battle colours, through the `palettes` registry's `pokemon`
  -- map, which the battle screen, the summary and the 3D battle read.
  -- Without it the new species had none (grey: Sylveon, playtest
  -- 2026-11-16) and 70 recoloured ones kept Crystal's.
  local pals = Species.palettes(mons)
  for _ in pairs(pals) do count("palettes") end
  if mod.content.palettes then
    try("palettesPatched", mod.content.palettes.patch, mod.content.palettes, "pokemon", pals)
  end

  local keys = {}
  for key, value in pairs(stats) do keys[#keys + 1] = key .. "=" .. value end
  table.sort(keys)
  Log.say("species: %s", table.concat(keys, " "))
  for _, line in ipairs(failures) do Log.say("  refused: %s", line) end
  return stats
end

-- The engine's pic animation row (`pokemon[species].anim`, read by
-- BattleState.animData and MonAnimView) from the cache's: the same row with
-- the sheet's path in the cache (classic pic loop plan, PR 1).  nil for a
-- pic whose animation did not read back.
function Species.anim(cache, anim)
  if type(anim) ~= "table" or type(anim.sheet) ~= "string" then return nil end
  local out = {}
  for key, value in pairs(anim) do out[key] = value end
  out.sheet = cache:assetPath(anim.sheet)
  return out
end

-- The `pokemon` palette map from the cache's species: id -> { normal =
-- { light, dark }, shiny = { light, dark } }, each colour { r, g, b }.
function Species.palettes(mons)
  local out = {}
  local function pair(p)
    if type(p) ~= "table" or type(p[1]) ~= "table" or type(p[2]) ~= "table" then return nil end
    return { { p[1][1], p[1][2], p[1][3] }, { p[2][1], p[2][2], p[2][3] } }
  end
  for id, mon in pairs(mons or {}) do
    local pals = type(mon) == "table" and mon.baseStats and mon.palettes
    local normal = pals and pair(pals.normal)
    if normal then out[id] = { normal = normal, shiny = pair(pals.shiny) or normal } end
  end
  return out
end

return Species
