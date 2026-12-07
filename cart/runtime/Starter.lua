-- ANY STARTER.
--
-- Not Polished's: a start row STARTER on the play style screen, Classic or
-- Any (Classic by default).  On Any, A opens a list (ui/StarterList.lua) of
-- every species that is the first stage of a line that evolves at least
-- once, without legendaries and without the baby stages: a line that starts
-- with a baby is offered from its second stage (Pikachu, not Pichu).  The
-- list comes from the data:
--
--   * a baby is a species of the "no eggs" group (EGG_NONE) that evolves;
--     a legendary (or Unown) is one of that group that does not;
--   * a first stage is a species nothing evolves into, or whose only
--     pre-evolutions are babies;
--   * its line must evolve at least once (a baby's evolution counts, so
--     Hitmonlee is offered from Tyrogue's line).
--
-- In Elm's lab the three balls all hold the chosen species (the
-- randomizer's row rewrite, Randomizer.applyStarters, with a one-species
-- map), at the ROM's level and with the ROM's held berry.  The rival takes
-- the Johto starter whose type beats the chosen one's first type (Totodile
-- when none does), and the story's variable for "which starter" reads that
-- rival's counterpart, so every later script sees one of its three values.
-- With RANDOMIZER All the row is forced to Classic (Options.FORCED).  The
-- choice is made at NEW GAME and kept in `save.gleamingStarter`.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Starter"):gsub("Starter$", "")

local Starter = {}

Starter.KEY = "gleamingStarter"
Starter.CLASSIC = { "CHIKORITA", "CYNDAQUIL", "TOTODILE" }
Starter.COUNTER = { GRASS = "CYNDAQUIL", FIRE = "TOTODILE", WATER = "CHIKORITA" }

local function noEggs(def)
  for _, g in ipairs(type(def) == "table" and def.eggGroups or {}) do
    if tostring(g):match("NONE") then return true end
  end
  return false
end

local function evolutionsOf(def)
  local out = {}
  for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do
    if type(e) == "table" and type(e.into) == "string" then out[#out + 1] = e.into end
  end
  return out
end

-- The species `pokemon` (the cache's rows, by id) offers: { id, ... } in
-- Pokedex order.
function Starter.list(pokemon)
  pokemon = pokemon or {}
  local from = {}  -- species -> { pre-evolutions }
  for id, def in pairs(pokemon) do
    if type(def) == "table" and def.baseStats then
      for _, into in ipairs(evolutionsOf(def)) do
        from[into] = from[into] or {}
        from[into][#from[into] + 1] = id
      end
    end
  end
  local function isBaby(id)
    local def = pokemon[id]
    return noEggs(def) and #evolutionsOf(def) > 0
  end
  local out = {}
  for id, def in pairs(pokemon) do
    if type(def) == "table" and def.baseStats and id ~= "EGG" and not noEggs(def) then
      local pre = from[id] or {}
      local first = true
      local babyLine = false
      for _, p in ipairs(pre) do
        if isBaby(p) then babyLine = true else first = false end
      end
      if first and (#evolutionsOf(def) > 0 or babyLine) then out[#out + 1] = id end
    end
  end
  table.sort(out, function(a, b)
    local da, db = tonumber(pokemon[a].index) or 0, tonumber(pokemon[b].index) or 0
    if da ~= db then return da < db end
    return a < b
  end)
  return out
end

-- The rival's starter for the player's `species`: the Johto starter whose
-- type beats its first type, Totodile when none does.
function Starter.rival(pokemon, species)
  local def = pokemon and pokemon[species]
  local t = def and def.types and def.types[1]
  return Starter.COUNTER[t] or "TOTODILE"
end

-- The Johto starter the rival's pick implies the player took (the one the
-- rival's beats): Cyndaquil's rival is Totodile, so "the player took
-- Cyndaquil".
Starter.TAKEN_FOR_RIVAL = { CHIKORITA = "TOTODILE", CYNDAQUIL = "CHIKORITA", TOTODILE = "CYNDAQUIL" }

function Starter.chosen(save)
  local s = type(save) == "table" and save[Starter.KEY]
  return type(s) == "string" and s or nil
end

-- The species in Elm's balls, or nil for the ROM's three.
function Starter.species(save, Options)
  if not (Options and Options.get(save, "starter") == "any") then return nil end
  return Starter.chosen(save)
end

-- ------------------------------------------------------------ the lab

Starter.ASK_TEXT = "cart:starter:ask"

-- Elm's three ball scripts: { species, givepoke, ask, event, lyra, nick },
-- each with its original values.  `toName(n)` turns Polished's number into
-- the species' name.  `ask` is the "You'll take Cyndaquil?" line before the
-- yes/no, `event` the EVENT_GOT_*_FROM_ELM it sets, `lyra` the getmonname
-- of the ball Lyra takes, `nick` the line she names it with.
function Starter.collectLab(scripts, toName)
  local classic = {}
  for _, id in ipairs(Starter.CLASSIC) do classic[id] = true end
  local out = {}
  local keys = {}
  for key in pairs(scripts or {}) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, key in ipairs(keys) do
    local list = scripts[key]
    local entry
    if type(list) == "table" then
      for _, row in ipairs(list) do
        if type(row) == "table" and row.op == "givepoke" and type(row.species) == "number"
            and classic[toName(row.species)] then
          entry = { key = key, species = toName(row.species) }
        end
      end
    end
    if entry then
      local lastText, afterLyra = nil, 0
      for _, row in ipairs(list) do
        if type(row) == "table" then
          if row.op == "writetext" then
            lastText = row
            if entry.lyra then
              afterLyra = afterLyra + 1
              if afterLyra == 2 then entry.nick = { row = row, text = row.text } end
            end
          elseif row.op == "yesorno" and lastText and not entry.ask then
            entry.ask = { row = lastText, text = lastText.text }
          elseif row.op == "setevent" and not entry.event then
            entry.event = { row = row, event = row.event, arg = type(row.args) == "table" and row.args[1] or nil }
          elseif row.op == "getmonname" and entry.event and not entry.lyra then
            entry.lyra = { row = row, species = row.species, arg = type(row.args) == "table" and row.args[1] or nil }
          end
        end
      end
      out[#out + 1] = entry
    end
  end
  return out
end

local function setEvent(e, event, arg)
  e.row.event = event
  if e.arg ~= nil and type(e.row.args) == "table" then e.row.args[1] = arg end
end

local function setSpecies(e, n, arg)
  e.row.species = n
  if e.arg ~= nil and type(e.row.args) == "table" then e.row.args[1] = arg end
end

-- Rewrites the three scripts for `species` (nil puts the ROM's back):
-- every ball sets the event of the Johto starter the rival's pick implies,
-- Lyra takes and names that starter's partner, and Elm asks for `species`.
-- `texts` is the game's text table (the ask line's key goes in it).
function Starter.applyLab(lab, species, pokemon, texts)
  local byTaken = {}
  for _, e in ipairs(lab or {}) do byTaken[e.species] = e end
  local src
  if species then
    src = byTaken[Starter.TAKEN_FOR_RIVAL[Starter.rival(pokemon, species)]]
  end
  for _, e in ipairs(lab or {}) do
    local from = src or e
    if e.event and from.event then setEvent(e.event, from.event.event, from.event.arg) end
    if e.lyra and from.lyra then setSpecies(e.lyra, from.lyra.species, from.lyra.arg) end
    if e.nick and from.nick then e.nick.row.text = from.nick.text end
    if e.ask then e.ask.row.text = src and Starter.ASK_TEXT or e.ask.text end
  end
  if src and type(texts) == "table" then
    local def = pokemon and pokemon[species]
    texts[Starter.ASK_TEXT] = "Elm: You'll take\n" .. ((def and def.name) or species) .. "?{DONE}"
  end
  return src ~= nil
end

return Starter
