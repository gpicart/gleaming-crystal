-- Puts Polished's world data where the engine reads it.
--
-- Gen 2's Game2:load reads every content table into game.data BEFORE the
-- mods load, and everything after that (World:dataTable, the menus, the VM)
-- takes those tables by reference from game.data.  So there is one door, and
-- the cart uses it two ways:
--
--   * Whole tables.  For the world's own tables (maps, tilesets, scripts...)
--     a registry would mean 605 per-record overrides through schemas built
--     for Crystal's shapes, plus removing every Crystal id that Polished does
--     not have.  The cart replaces game.data[key] instead, while the mods
--     load and before anything holds the table.  Engine-state write: listed
--     in docs/dev/cart-seams.md.
--   * Keyed merges through the public registries, for tables the engine also
--     reads keys from that Polished does not have (constants, the engine's
--     own text): Polished's keys win, Crystal's other keys stay.
--
-- Image paths in the cache are relative to a game cache (`assets/generated/
-- ...`); the cart's images live in its own mod cache, so every such path in
-- a routed table is rewritten to the cart's root.
local here = (...):match("^(.-)[^%.]+$")
local Log = require(here .. "Log")
local Tilesets = require(here .. "Tilesets")
local MapEvents = require(here .. "MapEvents")
local Objects = require(here .. "Objects")
local FruitTrees = require(here .. "FruitTrees")
local FieldRocks = require(here .. "FieldRocks")
local FacingCells = require(here .. "FacingCells")
local RecordPlayerSprite = require(here .. "RecordPlayerSprite")
local TutorSprite = require(here .. "TutorSprite")
local Trainers = require(here .. "Trainers")
local PaletteSwaps = require(here .. "PaletteSwaps")
local RomTextFixes = require(here .. "RomTextFixes")

local DataRouting = {}

-- game.data key -> cache module.  Order matters only for the log.
DataRouting.WHOLE = {
  { key = "gen2Maps", file = "maps" },
  -- Converted by Convert.lua into Crystal's shape (Tilesets.lua).
  { key = "gen2Tilesets", file = Tilesets.DATA },
  { key = "gen2Roofs", file = "roofs" },
  { key = "gen2Sprites", file = "sprites" },
  { key = "gen2Scripts", file = "scripts" },
  { key = "gen2StdScripts", file = "std_scripts" },
  -- `labels`: see DataRouting.textLabels.
  { key = "gen2Text", file = "text", labels = true },
  -- `fill`: a key the cache's table lacks is kept from the engine's own
  -- (Crystal's) table.  gen1recomp v0.4.7 reads the side tables it used to
  -- hand-port (the phone's non-trainer names, the trades, the elevator's
  -- floors, the Magikarp lengths ...) from events.lua and stops if one is
  -- missing; v0.4.2 used its own copies of Crystal's.  Crystal's rows keep
  -- what v0.4.2 did; where Polished differs, the cart's own module already
  -- answers (Magikarp.lua, BugContest.lua, ...).  Phase 35, PR 2.
  { key = "gen2EventTables", file = "events", fill = true },
  { key = "gen2InitialEvents", file = "initial_events" },
  { key = "gen2Landmarks", file = "landmarks", fill = true },
}

-- registry name -> cache module, merged key by key
DataRouting.MERGED = {
  { registry = "constants", file = "constants" },
  { registry = "rom_text", file = "rom_text" },
}

local ASSET_PREFIX = "assets/generated/"

-- Rewrites every "assets/generated/..." string in `value`, in place.
function DataRouting.rebase(value, root, seen)
  seen = seen or {}
  if type(value) ~= "table" or seen[value] then return value end
  seen[value] = true
  for k, v in pairs(value) do
    if type(v) == "string" then
      if v:sub(1, #ASSET_PREFIX) == ASSET_PREFIX then value[k] = root .. v end
    elseif type(v) == "table" then
      DataRouting.rebase(v, root, seen)
    end
  end
  return value
end

-- Polished's SpecialsPointers labels carry a `Special_` prefix
-- (Special_InitialSetDSTFlag); the engine's handlers are keyed by the bare
-- name (InitialSetDSTFlag), which is Crystal's label.  Without this no
-- Polished `special` found its handler: Mom's DST question looped on NO
-- because its confirmation never printed (gpicart, 2026-11-03).
-- A few more carry `Special` inside the label (SpecialNameRival is
-- Crystal's NameRival): those take the bare name when the engine has it.
-- `handlers` is the engine's dispatch table (Specials.ALL).
function DataRouting.specialNames(order, handlers)
  local out = {}
  for i, name in ipairs(order) do
    if type(name) == "string" then
      name = name:gsub("^Special_", "")
      local bare = name:match("^Special(%u%w*)$")
      if handlers and not handlers[name] and bare and handlers[bare] then name = bare end
    end
    out[i] = name
  end
  return out
end

-- Copies into `value` every string key of `engine` that `value` lacks;
-- returns the keys copied, sorted.
function DataRouting.fill(value, engine)
  local filled = {}
  if type(value) ~= "table" or type(engine) ~= "table" then return filled end
  for k, v in pairs(engine) do
    if type(k) == "string" and value[k] == nil then
      value[k] = v
      filled[#filled + 1] = k
    end
  end
  table.sort(filled)
  return filled
end

-- The markers CommonText.fill knows how to splice, in order of appearance.
local function markers(body)
  local out = {}
  for name in body:gmatch("{(%u+)}") do
    if name ~= "DONE" and name ~= "PROMPT" then out[#out + 1] = name end
  end
  return table.concat(out, ",")
end

-- Crystal's text.lua carries `labels` (pokecrystal label -> "bank:addr") for
-- the strings asm prints by name (the Day-Care, the marts, the Hall of Fame,
-- the pack's CANCEL ...); gen1recomp v0.4.7 looks those up through
-- CommonText.get and stops when the table is missing.  Polished's text.lua
-- is keyed by address only, so each label is answered here: by Polished's
-- own line of the same name (rom_text) when it splices the same markers,
-- otherwise by Crystal's, which is what v0.4.2 printed.  Returns the counts.
function DataRouting.textLabels(value, engine, polished)
  local counts = { polished = 0, crystal = 0 }
  if type(value) ~= "table" or type(engine) ~= "table" then return counts end
  if type(engine.labels) ~= "table" then return counts end
  polished = type(polished) == "table" and polished or {}
  local labels = type(value.labels) == "table" and value.labels or {}
  for label, key in pairs(engine.labels) do
    if labels[label] == nil then
      local crystal = engine[key]
      local own = polished[label]
      if type(own) == "string" and (type(crystal) ~= "string" or markers(own) == markers(crystal)) then
        value["polished:" .. label] = own
        labels[label] = "polished:" .. label
        counts.polished = counts.polished + 1
      elseif type(crystal) == "string" then
        value["crystal:" .. label] = crystal
        labels[label] = "crystal:" .. label
        counts.crystal = counts.crystal + 1
      end
    end
  end
  value.labels = labels
  return counts
end

-- Polished's special_calls.asm names a call's condition (ONLY_WHEN_OUTSIDE,
-- WHEREVER_YOU_ARE); the engine's Phone reads Crystal's `when` ("outside",
-- "anywhere"), so without it every call rings indoors too (Elm's Master
-- Ball call in Dragon's Den).  Returns how many rows got a `when`.
DataRouting.CALL_WHEN = { ONLY_WHEN_OUTSIDE = "outside", WHEREVER_YOU_ARE = "anywhere" }
function DataRouting.specialCallWhen(events)
  local n = 0
  for _, row in ipairs(type(events) == "table" and events.specialCalls or {}) do
    if row.when == nil and DataRouting.CALL_WHEN[row.condition] then
      row.when = DataRouting.CALL_WHEN[row.condition]
      n = n + 1
    end
  end
  return n
end

-- game.data key -> the keys `fill` kept from Crystal's table (the data
-- driver leaves them out of its count).
DataRouting.filled = {}
-- rom_text labels whose Polished line was fitted to Crystal's slots, or
-- left Crystal's (RomTextFixes.fit).
DataRouting.fitted = {}

-- The bag's submenu words in mixed case, in place: "GIVE" -> "Give".
function DataRouting.packWords(words)
  for i, word in ipairs(type(words) == "table" and words or {}) do
    if not word:find("%l") then words[i] = word:sub(1, 1) .. word:sub(2):lower() end
  end
end

function DataRouting.apply(mod, cache)
  local game = mod.game
  local data = game and game.data
  if not data then
    Log.say("no game.data to route into (mod.game is %s)", tostring(game))
    return false
  end
  local report = {}
  for _, route in ipairs(DataRouting.WHOLE) do
    local value = DataRouting.rebase(cache:data(route.file), cache.root)
    local engine = data[route.key]
    local filled = route.fill and DataRouting.fill(value, engine) or {}
    DataRouting.filled[route.key] = filled
    if route.labels then
      local counts = DataRouting.textLabels(value, engine, cache:data("rom_text"))
      filled[#filled + 1] = ("labels: %d Polished, %d Crystal"):format(counts.polished, counts.crystal)
    end
    data[route.key] = value
    report[#report + 1] = #filled > 0 and ("%s (Crystal's %s)"):format(route.key, table.concat(filled, ", "))
      or route.key
  end
  -- The pack's submenu words come from Crystal's packSubmenu (Polished's
  -- extractor writes none): "USE" reads Use, as Polished writes them.
  DataRouting.packWords(data.gen2EventTables and data.gen2EventTables.packSubmenu)
  report[#report + 1] = ("%d special calls given a when"):format(DataRouting.specialCallWhen(data.gen2EventTables))
  -- Maps in a group with a roof draw the tileset variant baked with it.
  local retargeted = Tilesets.retarget(data.gen2Maps, data.gen2Tilesets, data.gen2Roofs)
  report[#report + 1] = ("%d maps on roof variants"):format(retargeted)
  -- The colours by place on the map (PaletteSwaps.lua).
  report[#report + 1] = ("%d maps with palette swaps"):format(PaletteSwaps.install(data.gen2Maps, data.gen2Scripts))
  -- Polished's bg_event kinds in Crystal's numbering (MapEvents.lua).
  local bg = MapEvents.apply(data.gen2Maps, data.gen2Scripts)
  report[#report + 1] = ("bg events: %d jumptext, %d jumpstd, %d conditional, %d off"):format(
    bg.jumptext, bg.jumpstd, bg.conditional, bg.off)
  -- Polished's object_event movement names and time-of-day bits (Objects.lua).
  local obj = Objects.apply(data.gen2Maps, data.gen2Scripts)
  report[#report + 1] = ("objects: %d movements by name, %d nearest, %d unknown, %d timed, %d given a script"):format(
    obj.same, obj.nearest, obj.unknown, obj.timed, obj.scripted)
  -- The fruit trees on sheets of their own (FruitTrees.lua).
  report[#report + 1] = ("%d fruit trees"):format(FruitTrees.apply(data.gen2Sprites, data.gen2Maps))
  -- The breakable rocks and the boulders on sprites of their own (FieldRocks.lua).
  report[#report + 1] = ("%d rocks and boulders"):format(FieldRocks.apply(data.gen2Sprites, data.gen2Maps))
  -- The objects that are not one 16x16 frame (FacingCells.lua).
  report[#report + 1] = ("%d objects drawn in cells"):format(FacingCells.apply(data.gen2Sprites, data.gen2Maps))
  -- The house's record player on a sheet of the cart's (RecordPlayerSprite.lua).
  if RecordPlayerSprite.apply(data.gen2Sprites) then report[#report + 1] = "the record player's sprite" end
  -- The move tutors on a sprite of their own, in purple (TutorSprite.lua).
  report[#report + 1] = ("%d move tutors on their sprite"):format(
    TutorSprite.apply(data.gen2Sprites, data.gen2Maps, data.gen2Scripts))
  -- Trainer objects in the struct shape the engine reads (Trainers.lua);
  -- the classes themselves go through the `trainers` registry.
  local structs = 0
  for id, def in pairs(data.gen2Maps) do
    if type(def) == "table" then structs = structs + Trainers.normalize(id, def, data.gen2Scripts) end
  end
  report[#report + 1] = ("%d trainer objects"):format(structs)

  for _, route in ipairs(DataRouting.MERGED) do
    local registry = mod.content[route.registry]
    local merged, failed, kept = 0, 0, 0
    -- rom_text: a shared label whose slots differ keeps Crystal's line unless
    -- RomTextFixes.fit can fit Polished's.
    local crystalText = route.registry == "rom_text" and type(data.text) == "table" and data.text or nil
    for id, value in pairs(cache:data(route.file)) do
      if route.registry == "constants" and id == "specialOrder" then value = DataRouting.specialNames(value, require("src.script.gen2.Specials").ALL) end
      if crystalText and crystalText[id] ~= nil then
        local fitted = RomTextFixes.fit(id, value, crystalText[id])
        if fitted ~= value then DataRouting.fitted[id] = true end
        value = fitted
      end
      local ok, err = true, nil
      if value == nil then kept = kept + 1 else ok, err = pcall(registry.override, registry, id, value) end
      if value == nil then -- Crystal's line stays
      elseif ok then merged = merged + 1 else
        failed = failed + 1
        if failed <= 5 then Log.say("%s %s: %s", route.registry, tostring(id), tostring(err)) end
      end
    end
    report[#report + 1] = ("%s (%d keys%s%s)"):format(route.registry, merged,
      failed > 0 and (", " .. failed .. " refused") or "",
      kept > 0 and (", " .. kept .. " kept Crystal's: slots differ") or "")
  end
  Log.say("routed: %s", table.concat(report, ", "))
  return true
end

return DataRouting
