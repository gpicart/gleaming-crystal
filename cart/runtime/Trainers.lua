-- Polished's trainers.
--
-- The `trainers` registry holds Gen 2's trainer classes, each with every
-- trainer of the class and its party, keyed by class id; the engine finds a
-- class by its `index`, the number a map's trainer struct and `loadtrainer`
-- carry (src/world/gen2/Trainers.lua).  Polished has 147 classes to
-- Crystal's 67 and numbers them in its own order (Polished's YOUNGSTER is
-- 32, Crystal's 22).  The engine's `constants.trainerClassOrder` is
-- Polished's already (DataRouting merges Polished's constants), and the
-- battle screen finds a class's art and palette through it, so the cart
-- gives every class Polished's own index: the operands in Polished's
-- scripts and map structs then need no renumbering.  Crystal's classes
-- Polished does not have are removed, so no two classes share an index.
--
-- A party mon is { level, species, moves, item } in the engine's shape:
--   * species and moves are Polished's ids, which Species.lua registered;
--   * the item is the engine id for Polished's (Items.engineId);
--   * a level above 100 is relative to the badges, as in the wild
--     (Encounters.level): those rows are rewritten for the player's badges
--     on every `map.entered`, like the wild slots (a write into
--     data.trainers, listed in docs/dev/cart-seams.md);
--   * forms, nicknames, EVs, DVs and personality are not kept: the engine's
--     trainer mons have none of them.
local Encounters = require((...):match("^(.-)[^%.]+$") .. "Encounters")

local Trainers = {}

-- Palette rows the engine also reads for something else: kept as Crystal's.
Trainers.PALETTE_KEEP = { FALKNER = "the female player's row" }

Trainers.TYPES = {
  [false] = { [false] = "TRAINERTYPE_NORMAL", [true] = "TRAINERTYPE_ITEM" },
  [true] = { [false] = "TRAINERTYPE_MOVES", [true] = "TRAINERTYPE_ITEM_MOVES" },
}

-- Polished's class names carry text codes ("<PK><MN> Trainer").
function Trainers.displayName(name)
  return (tostring(name or ""):gsub("<PK><MN>", "PKMN"):gsub("<PKMN>", "PKMN"))
end

-- One class's record.  `known` answers whether the engine has a species,
-- a move; `itemId` maps a Polished item id; `asset` rebases a cache path.
-- Returns the record and the badge-relative rows ({ row, byte }).
function Trainers.record(id, class, env)
  local relative = {}
  local counts = { trainers = 0, mons = 0, dropped = 0, relative = 0 }
  local trainers = {}
  for member, tr in pairs(class.trainers or {}) do
    local party, anyMoves, anyItem = {}, false, false
    for _, mon in ipairs(tr.party or {}) do
      if env.known("pokemon", mon.species) then
        local row = { level = mon.level, species = mon.species }
        if mon.moves then
          local moves = {}
          for _, move in ipairs(mon.moves) do
            if env.known("moves", move) then moves[#moves + 1] = move end
          end
          row.moves = moves
          anyMoves = true
        end
        if mon.item then
          row.item = env.itemId(mon.item)
          anyItem = true
        end
        if mon.level > Encounters.MAX_LEVEL then
          relative[#relative + 1] = { row = row, byte = mon.level }
          row.level = Encounters.level(mon.level, 0, env.baseLevels)
          counts.relative = counts.relative + 1
        end
        party[#party + 1] = row
        counts.mons = counts.mons + 1
      else
        counts.dropped = counts.dropped + 1
      end
    end
    trainers[member] = {
      id = tr.id, index = member, name = tr.name, party = party,
      trainerType = Trainers.TYPES[anyMoves][anyItem],
    }
    counts.trainers = counts.trainers + 1
  end
  local items = {}
  for i, item in ipairs(class.items or {}) do items[i] = env.itemId(item) end
  return {
    id = id, name = Trainers.displayName(class.name), index = class.index,
    baseMoney = class.baseMoney, attributes = class.attributes, items = items,
    -- A few classes name no song (a number the extractor could not name,
    -- or Music_Nothing, which is not a registered song): no encounter music.
    encounterMusic = type(class.encounterMusic) == "string" and class.encounterMusic ~= "Music_Nothing"
      and class.encounterMusic or nil,
    pic = class.pic and env.asset(class.pic) or nil,
    -- A class's own battle song (World:modBattleTheme): only the cart's
    -- extra rivals carry one (Rivals.lua); Polished's classes go by
    -- PlayBattleMusic's ladder.
    battleTheme = class.battleTheme,
    trainers = trainers,
  }, relative, counts
end

-- A map's trainer objects in the shape the engine reads: the struct as
-- `trainer = { class, member, event, seenText, winText, lossText,
-- scriptKey }`.  A `generictrainer` has no after-battle script, only a line
-- (LoadTrainer_continue shows it): it gets a two-command script,
-- "cart:trainer:<map>:<n>".  Writes into the cart's own routed tables.
function Trainers.normalize(mapId, def, scripts)
  local n = 0
  for i, obj in ipairs(def.objects or {}) do
    local t = obj.trainer
    if t and t.member == nil and t.id then
      t.member = t.id
      t.event = t.eventFlag
      t.scriptKey = t.afterScript
      if not t.scriptKey and t.afterText then
        local key = "cart:trainer:" .. tostring(mapId) .. ":" .. tostring(obj.index or i)
        -- home/trainers.asm .generic_trainer_script: `endifjustbattled`
        -- then the line, so the trainer says it only when talked to again,
        -- not straight after the battle (playtest, 2026-11-16).
        scripts[key] = { { op = "endifjustbattled" }, { op = "jumptext", text = t.afterText } }
        t.scriptKey = key
      end
      n = n + 1
    end
  end
  return n
end

function Trainers.apply(mod, cache, Items, Log)
  local polished = cache:data("trainers")
  local registry = mod.content.trainers
  local pokemon, moves = mod.content.pokemon, mod.content.moves
  local function known(kind, id)
    local reg = kind == "pokemon" and pokemon or moves
    local ok, def = pcall(reg.get, reg, id)
    return ok and def ~= nil
  end
  local baseLevels = (cache:data("encounters") or {}).badgeBaseLevels or {}
  local env = {
    known = known, baseLevels = baseLevels,
    itemId = function(id) return Items.engineId(id) end,
    asset = function(path) return cache:assetPath(path) end,
  }
  local stats = { overridden = 0, added = 0, removed = 0, failed = 0, trainers = 0, mons = 0,
    dropped = 0, relative = 0, palettes = 0 }
  local failures = {}
  local relative = {}
  local mine = {}
  for id, class in pairs(polished.classes or {}) do
    if type(class) == "table" and class.index then
      mine[id] = true
      local record, rel, counts = Trainers.record(id, class, env)
      for _, r in ipairs(rel) do relative[#relative + 1] = { class = id, member = r.row, byte = r.byte } end
      for k, v in pairs(counts) do stats[k] = stats[k] + v end
      local exists = registry:get(id) ~= nil
      local ok, err = pcall(exists and registry.override or registry.register, registry, id, record)
      if ok then
        local key = exists and "overridden" or "added"
        stats[key] = stats[key] + 1
      else
        stats.failed = stats.failed + 1
        if #failures < 8 then failures[#failures + 1] = id .. ": " .. tostring(err) end
      end
    end
  end
  local stale = {}
  for id in registry:each() do if not mine[id] then stale[#stale + 1] = id end end
  for _, id in ipairs(stale) do
    local ok, err = pcall(registry.remove, registry, id)
    if ok then stats.removed = stats.removed + 1 else
      stats.failed = stats.failed + 1
      if #failures < 8 then failures[#failures + 1] = id .. ": " .. tostring(err) end
    end
  end

  -- Polished's trainer palettes, through the `palettes` registry's
  -- `trainers` map (the battle screen reads a class's pair by its id).
  -- FALKNER keeps Crystal's: the engine draws the female player with that
  -- row too (Palettes, "Chris shares Cal's", Kris Falkner's), and Polished's
  -- Falkner differs; a player row of its own would free it.
  local pals = {}
  for id, pair in pairs(polished.palettes or {}) do
    if Trainers.PALETTE_KEEP[id] == nil and type(pair) == "table" and pair[1] and pair[2] then
      pals[id] = { pair[1], pair[2] }
      stats.palettes = stats.palettes + 1
    end
  end
  local okPal, errPal = pcall(mod.content.palettes.patch, mod.content.palettes, "trainers", pals)
  if not okPal then
    stats.failed = stats.failed + 1
    if #failures < 8 then failures[#failures + 1] = "palettes: " .. tostring(errPal) end
  end

  -- The registry hands the engine copies, so the relative rows are found
  -- again in data.trainers once the game is up (as Encounters does).
  local live, lastBadges
  mod.events:on("map.entered", function()
    local game = mod.game
    local classes = game and game.data and game.data.trainers and game.data.trainers.classes
    if not classes then return end
    if not live then
      live = {}
      for id, class in pairs(polished.classes or {}) do
        local engine = classes[id]
        for member, tr in pairs(type(class) == "table" and class.trainers or {}) do
          local rows = engine and engine.trainers and engine.trainers[member]
          local k = 0
          for _, mon in ipairs(tr.party or {}) do
            if known("pokemon", mon.species) then
              k = k + 1
              local row = rows and rows.party and rows.party[k]
              if row and mon.level > Encounters.MAX_LEVEL then
                live[#live + 1] = { slot = row, byte = mon.level }
              end
            end
          end
        end
      end
    end
    local save = game.save
    local player = save and save.player
    local badges = 0
    for _, set in ipairs({ player and player.badges, player and player.kantoBadges }) do
      for _, has in pairs(set or {}) do if has then badges = badges + 1 end end
    end
    if badges ~= lastBadges then
      Encounters.relevel(live, badges, baseLevels)
      lastBadges = badges
    end
  end)

  stats.failures = failures
  if Log then
    Log.say("trainers: %d classes given Polished's (index and parties), %d new, %d of Crystal's removed, %d refused;"
      .. " %d trainers, %d mons (%d relative to the badges, %d of species the engine lacks dropped); %d palettes",
      stats.overridden, stats.added, stats.removed, stats.failed, stats.trainers, stats.mons, stats.relative,
      stats.dropped, stats.palettes)
    for _, line in ipairs(failures) do Log.say("  trainers refused: %s", line) end
  end
  return stats
end

return Trainers
