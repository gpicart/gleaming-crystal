-- The map's completion marks.
--
-- Not Polished's: the cart's.  On the Pokegear's map card, with the cursor
-- on a landmark the player has visited (a map of it in
-- save.gleamingVisited), the trainers and the items in the bar under the
-- map (ui/MapBar.lua: "[cap] 3/5  [ball] 1/2", green when complete); the
-- log and the drivers read them as two rows:
--
--   TRAINERS 3/5
--   ITEMS 1/2
--
-- Trainers: the trainer objects of the landmark's maps (every floor of a
-- cave or a building that shares the landmark), counted as beaten by their
-- own trainer flag.  Items: the visible item balls, counted as taken by
-- their flag.  Hidden items, berry trees and gifts are not counted.  A
-- landmark with neither shows nothing; a complete part gets a ★.
--
-- The totals are built once from the cache's object lists (maps.lua) and
-- kept for the session; only the flags are read each time.
--
-- Mechanisms: ui/Pokegear.lua's state.marks (the map card's view).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.MapMarks"):gsub("MapMarks$", "")

local MapMarks = {}

MapMarks.TRAINER_TYPES = { OBJECTTYPE_TRAINER = true, OBJECTTYPE_GENERICTRAINER = true }
MapMarks.ITEM_TYPES = { OBJECTTYPE_ITEMBALL = true }
MapMarks.STAR = "★"

-- { [landmark] = { maps = {...}, trainers = { flag... }, items = { flag... } } }
-- from the cache's maps (each map's `landmark` and objects).
function MapMarks.build(maps)
  local out = {}
  local ids = {}
  for id in pairs(maps or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local def = maps[id]
    local mark = type(def) == "table" and def.landmark
    if mark ~= nil then
      local row = out[mark]
      if not row then
        row = { maps = {}, trainers = {}, items = {}, seen = {} }
        out[mark] = row
      end
      row.maps[#row.maps + 1] = id
      for _, obj in ipairs(def.objects or {}) do
        local flag
        if MapMarks.TRAINER_TYPES[obj.type] and type(obj.trainer) == "table" then
          flag = obj.trainer.eventFlag
          if flag and not row.seen["t" .. flag] then
            row.seen["t" .. flag] = true
            row.trainers[#row.trainers + 1] = flag
          end
        elseif MapMarks.ITEM_TYPES[obj.type] and obj.eventFlag then
          flag = obj.eventFlag
          if not row.seen["i" .. flag] then
            row.seen["i" .. flag] = true
            row.items[#row.items + 1] = flag
          end
        end
      end
    end
  end
  for _, row in pairs(out) do row.seen = nil end
  return out
end

-- The numbers for a landmark, or nil: { trainers = { done, all },
-- items = { done, all } }, a part only when the landmark has any.  Nil
-- when no map of it was visited or it has neither.  `visited(map)`,
-- `flag(id)`.
function MapMarks.counts(entry, visited, flag)
  if not entry then return nil end
  local any = false
  for _, m in ipairs(entry.maps) do
    if visited(m) then any = true break end
  end
  if not any then return nil end
  local out, some = {}, false
  local function part(key, list)
    if #list == 0 then return end
    local n = 0
    for _, f in ipairs(list) do if flag(f) then n = n + 1 end end
    out[key] = { n, #list }
    some = true
  end
  part("trainers", entry.trainers)
  part("items", entry.items)
  if not some then return nil end
  return out
end

-- The two rows for a landmark, or nil (the log's and the drivers' form of
-- MapMarks.counts).
function MapMarks.rows(entry, visited, flag)
  local c = MapMarks.counts(entry, visited, flag)
  if not c then return nil end
  local out = {}
  for _, p in ipairs({ { "TRAINERS", c.trainers }, { "ITEMS", c.items } }) do
    local n = p[2]
    if n then out[#out + 1] = ("%s %d/%d%s"):format(p[1], n[1], n[2], n[1] == n[2] and MapMarks.STAR or "") end
  end
  return out
end

MapMarks.state = { totals = nil }

-- The rows for the Pokegear `gear` with the cursor on landmark `index`,
-- then the counts (MapMarks.counts).
function MapMarks.forGear(gear, index)
  local totals = MapMarks.state.totals
  if not (totals and index ~= nil) then return nil end
  local game = gear.game
  local save = gear.save or (game and game.save)
  local events = game and game.world and game.world.events
  if not (save and events) then return nil end
  local Visited = require(ROOT .. "Visited")
  local function visited(m) return Visited.has(save, m) end
  local function flag(f)
    local ok, v = pcall(events.get, events, f)
    return ok and v and true or false
  end
  return MapMarks.rows(totals[index], visited, flag), MapMarks.counts(totals[index], visited, flag)
end

function MapMarks.apply(cache, gearState, Log)
  local ok, maps = pcall(cache.data, cache, "maps")
  maps = ok and type(maps) == "table" and (maps.maps or maps) or {}
  MapMarks.state.totals = MapMarks.build(maps)
  if gearState then gearState.marks = MapMarks.forGear end
  local n = 0
  for _ in pairs(MapMarks.state.totals) do n = n + 1 end
  if Log then Log.say("map marks: trainers and item balls for %d landmarks", n) end
  return true
end

return MapMarks
