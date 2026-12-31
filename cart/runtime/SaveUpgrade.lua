-- A save of Gleaming 1.x (Polished Crystal 3.2.3) turned into one of 2.0
-- (3.3.0), or only its Pokemon (docs/dev/old-saves-plan.md).
--
-- Pure: tables in, a new table out, and the save given is never written.
-- It takes the save as the engine loads it (decoded, migrated, normalized).
-- Species, moves and items are kept by name, so what changes is little:
-- numbers of flags, names of maps, one item, two scenes, and the place the
-- player starts in.  The tables, and whose rules they are, are in
-- SaveUpgradeData.lua.  Nothing here reads the ROM or the engine.
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)") or "cart.runtime."
local Data = require(PREFIX .. "SaveUpgradeData")
local SaveUpgrade = {}

SaveUpgrade.LINE = 2
SaveUpgrade.KEY = "gleamingCart"
SaveUpgrade.NUM_BOXES, SaveUpgrade.MONS_PER_BOX = 20, 20

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end

-- ------------------------------------------------------------ event flags

function SaveUpgrade.getEvent(save, flag)
  local byte = (save.events or {})[math.floor(flag / 8)] or 0
  return math.floor(byte / 2 ^ (flag % 8)) % 2 == 1
end

function SaveUpgrade.setEvent(save, flag, on)
  if SaveUpgrade.getEvent(save, flag) == (on and true or false) then return end
  save.events = save.events or {}
  local index = math.floor(flag / 8)
  save.events[index] = (save.events[index] or 0) + (on and 1 or -1) * 2 ^ (flag % 8)
end

local getEvent, setEvent = SaveUpgrade.getEvent, SaveUpgrade.setEvent

local function caught(save, flag)
  return (save.engineFlags or {})[flag] == true
end

-- How far Eusine's story went, from what the old save shows (patchEusine).
local function eusine(save)
  local E, F = Data.EVENT, Data.ENGINE
  local suicune = getEvent(save, E.FOUGHT_SUICUNE)
  local beasts = caught(save, F.CAUGHT_RAIKOU) and caught(save, F.CAUGHT_ENTEI) and caught(save, F.CAUGHT_SUICUNE)
  local eligible = getEvent(save, E.GOT_RAINBOW_WING) or (getEvent(save, E.BEAT_ELITE_FOUR) and beasts)
  local farewell = getEvent(save, E.ABRA_DOLL)
  local met = farewell or caught(save, F.CAUGHT_HO_OH) or getEvent(save, E.FOUGHT_HO_OH)
  local left = met or (suicune and getEvent(save, E.HOUSE_EUSINE_HIDDEN) and eligible)
  setEvent(save, E.EUSINE_LEFT, left)
  setEvent(save, E.EUSINE_ENCOUNTER, met)
  setEvent(save, E.EUSINE_FAREWELL, farewell)
  setEvent(save, E.HOUSE_EUSINE_HIDDEN, not suicune or left)
  setEvent(save, E.TOWER_EUSINE_HIDDEN, not met or farewell)
end

-- Reads engine flags by 3.3.0's numbers: after SaveUpgrade.engineFlags.
function SaveUpgrade.events(save)
  local E = Data.EVENT
  local emergency = getEvent(save, E.OLD_EMERGENCY_SWITCH)
  for _, range in ipairs(Data.CLEARED_EVENTS) do
    for flag = range[1], range[2] do setEvent(save, flag, false) end
  end
  setEvent(save, E.EMERGENCY_DOOR, emergency)
  setEvent(save, E.BOULDERS_IN_CIANWOOD_GYM, getEvent(save, E.BEAT_CHUCK))
  setEvent(save, E.BETA_IN_NAVEL_ROCK, true)
  setEvent(save, E.CINNABAR_LAB_BETA, true)
  setEvent(save, E.FIREBREATHER_ASHES, true)
  eusine(save)
end

-- ------------------------------------------------------------ engine flags

-- The League's Fly point is new: open to whoever reached the gate.
local function reachedLeague(save)
  local scenes = save.mapScenes or {}
  local badgesChecked = tonumber(scenes.ROUTE_23) or 0
  return scenes.POKEMON_LEAGUE_GATE == 1 or (badgesChecked >= 1 and badgesChecked <= 8)
end

-- Reads 3.2.3's map names in mapScenes: before SaveUpgrade.maps.
function SaveUpgrade.engineFlags(save)
  local F, flags = Data.ENGINE, {}
  for id, value in pairs(save.engineFlags or {}) do
    flags[id >= F.FLY_LEAGUE and id + 1 or id] = value
  end
  if flags[F.FLY_INDIGO] or reachedLeague(save) then flags[F.FLY_LEAGUE] = true end
  save.engineFlags = flags
end

-- ------------------------------------------------------------ names

-- Map ids and items kept as a value, anywhere in a table of the save.
local function renameValues(node)
  for key, value in pairs(node) do
    if type(value) == "table" then
      renameValues(value)
    elseif Data.MAPS[value] then
      node[key] = Data.MAPS[value][1]
    elseif Data.ITEMS[value] then
      node[key] = Data.ITEMS[value]
    end
  end
end

-- A table keyed by map: `place(out, names, value)` says where a map that
-- went away leaves its value.
local function rekey(keyed, place)
  if type(keyed) ~= "table" then return keyed end
  local out = {}
  for map, value in pairs(keyed) do
    if not Data.MAPS[map] then out[map] = value end
  end
  for map, value in pairs(keyed) do
    if Data.MAPS[map] then place(out, Data.MAPS[map], value) end
  end
  return out
end

local function furthestScene(out, names, scene)
  out[names[1]] = math.max(tonumber(out[names[1]]) or 0, tonumber(scene) or 0)
end

local function allVisited(out, names, value)
  for _, name in ipairs(names) do out[name] = value end
end

function SaveUpgrade.maps(save)
  save.mapScenes = rekey(save.mapScenes or {}, furthestScene)
  for map, moved in pairs(Data.SCENES) do
    local scene = save.mapScenes[map]
    save.mapScenes[map] = moved[scene] or scene
  end
  save.gleamingVisited = rekey(save.gleamingVisited, allVisited)
end

-- The bag and the PC's items, kept as [item] = how many.
local function renameItems(items)
  if type(items) ~= "table" then return end
  for old, new in pairs(Data.ITEMS) do
    if items[old] then
      items[new] = (tonumber(items[new]) or 0) + items[old]
      items[old] = nil
    end
  end
end

-- Every value of the save, but not other mods' data nor the settings.
function SaveUpgrade.names(save)
  for key, value in pairs(save) do
    if type(value) == "table" and key ~= "modData" and key ~= "options" and key ~= "player" then
      renameValues(value)
    elseif Data.MAPS[value] then
      save[key] = Data.MAPS[value][1]
    end
  end
  renameItems(save.inventory)
  renameItems(save.pcItems)
end

-- ------------------------------------------------------------ the rest

-- 3.3.0 put Orange Arbok third, before the three the trainers have.
function SaveUpgrade.arbok(save)
  local forms = (save.gleamingDexFormsSeen or {}).ARBOK
  if type(forms) ~= "table" then return end
  forms["6"], forms["5"], forms["4"], forms["3"] = forms["5"], forms["4"], forms["3"], nil
end

function SaveUpgrade.sprites(save)
  for slot, sprite in pairs(save.variableSprites or {}) do
    if sprite == Data.OLD_MON_ICON then save.variableSprites[slot] = Data.MON_ICON end
  end
end

-- A Pokemon Center, or the bedroom, on foot.  Reads 3.2.3's or 3.3.0's name.
function SaveUpgrade.place(save)
  save.position = copy(Data.CENTERS[save.blackoutMap] or Data.HOME)
  save.playerState = "normal"
  save.swarmMaps = {}
  for _, key in ipairs(Data.DROPPED) do save[key] = nil end
end

-- ------------------------------------------------------------ the two ways

-- The whole save, for 2.0.  nil and a reason when it is not a 1.x one.
function SaveUpgrade.whole(old)
  if type(old) ~= "table" or type(old.player) ~= "table" then return nil, "not a save" end
  local stamp = type(old[SaveUpgrade.KEY]) == "table" and old[SaveUpgrade.KEY] or {}
  if stamp.foreign then return nil, "not Gleaming's" end
  if (tonumber(stamp.v) or 1) >= SaveUpgrade.LINE then return nil, "already 2.0's" end
  local save = copy(old)
  SaveUpgrade.engineFlags(save)
  SaveUpgrade.events(save)
  SaveUpgrade.maps(save)
  SaveUpgrade.place(save)
  SaveUpgrade.names(save)
  SaveUpgrade.arbok(save)
  SaveUpgrade.sprites(save)
  save[SaveUpgrade.KEY] = { v = SaveUpgrade.LINE, from = 1 }
  return save
end

local function addDayCare(out, dayCare)
  if type(dayCare) ~= "table" then return end
  for _, side in ipairs({ "man", "lady" }) do
    if type(dayCare[side]) == "table" and dayCare[side].mon then out[#out + 1] = copy(dayCare[side].mon) end
  end
  if dayCare.hasEgg and dayCare.egg then out[#out + 1] = copy(dayCare.egg) end
end

-- Every Pokemon of a 1.x save, in order: the team, the boxes, the two Day
-- Cares and the eggs waiting there.  And the letters the team carried.
function SaveUpgrade.pokemon(old)
  local out, letters = {}, {}
  local mail = type(old.mail) == "table" and old.mail.party or {}
  for slot, mon in ipairs(old.party or {}) do
    local new = copy(mon)
    if mail[slot] then
      letters[#letters + 1] = copy(mail[slot])
      new.item = nil
    end
    out[#out + 1] = new
  end
  for box = 1, SaveUpgrade.NUM_BOXES do
    for _, mon in ipairs((old.boxes or {})[box] or {}) do out[#out + 1] = copy(mon) end
  end
  addDayCare(out, old.dayCare)
  addDayCare(out, old.gleamingHouseDayCare)
  renameValues(out)
  for _, mon in ipairs(out) do mon.boxSlot = nil end
  return out, letters
end

-- Puts a 1.x save's Pokemon in the boxes of a new 2.0 one, and its letters
-- in the mailbox.  How many, or nil and "full" with nothing written.
function SaveUpgrade.givePokemon(old, new)
  local mons, letters = SaveUpgrade.pokemon(old)
  local boxes, room = new.boxes or {}, 0
  for box = 1, SaveUpgrade.NUM_BOXES do room = room + SaveUpgrade.MONS_PER_BOX - #(boxes[box] or {}) end
  if #mons > room then return nil, "full" end
  local box = 1
  for _, mon in ipairs(mons) do
    while #(boxes[box] or {}) >= SaveUpgrade.MONS_PER_BOX do box = box + 1 end
    boxes[box] = boxes[box] or {}
    table.insert(boxes[box], mon)
  end
  new.boxes = boxes
  new.mail = new.mail or { party = {}, box = {} }
  for _, letter in ipairs(letters) do table.insert(new.mail.box, letter) end
  return #mons
end

return SaveUpgrade
