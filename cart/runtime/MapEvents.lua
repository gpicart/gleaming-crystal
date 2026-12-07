-- Polished's bg_events in the shape Crystal's engine reads.
--
-- Polished renumbered BGEventJumptable from IFNOTSET on (facts file,
-- "bg_events renumerados"): 7 is JUMPTEXT (the word is the sign's text),
-- 8 is JUMPSTD, 9 is the grotto's item, and $0A and up are hidden items whose
-- item id is the kind minus $0A.  Crystal's engine (World:bgEventAt,
-- HiddenItems) knows 0-6 as Polished does, 7 as a hidden item with a
-- `hiddenItem` table and 8 as COPY.  So, once per load, on the routed maps:
--
--   * JUMPTEXT becomes READ (0) with a one-command script, `jumptext <text>`,
--     added to the scripts table under "cart:bg:<map>:<n>".
--   * JUMPSTD becomes READ: the cache already points its scriptKey at the
--     std script's body.  Polished's .jumpstd puts `setval <arg>` before the
--     jump (engine/overworld/events.asm), which is how the grotto trees name
--     their grotto; a row with `stdArg` gets "cart:bg:<map>:<n>", the two
--     commands.
--   * The grotto's item (GROTTOITEM) is IFNOTSET on its flag, as Polished's
--     table runs it.
--   * IFSET and IFNOTSET keep their kind; their flag moves to `event`, where
--     the engine reads it (the cache keeps the BGEVENT_* name there).
--   * Hidden items are switched off (kind -1) here; Items.placeOnMaps turns
--     the ones the engine has back on.
--
-- The cache's own kind and name stay in `polishedKind` and `polishedEvent`,
-- so running this twice changes nothing.  It writes into tables the cart
-- itself put in game.data (DataRouting), so it adds no seam of its own.
local MapEvents = {}

MapEvents.READ, MapEvents.IFSET, MapEvents.IFNOTSET = 0, 5, 6
MapEvents.OFF = -1
MapEvents.SCRIPT_PREFIX = "cart:bg:"

function MapEvents.normalize(mapId, def, scripts)
  local counts = { jumptext = 0, jumpstd = 0, conditional = 0, off = 0 }
  for n, ev in ipairs(def.bgEvents or {}) do
    if ev.polishedKind == nil then
      ev.polishedKind, ev.polishedEvent = ev.kind, ev.event
      local name = ev.event
      if name == "BGEVENT_JUMPTEXT" and ev.text then
        local key = MapEvents.SCRIPT_PREFIX .. mapId .. ":" .. n
        scripts[key] = { { op = "jumptext", text = ev.text } }
        ev.kind, ev.scriptKey = MapEvents.READ, key
        counts.jumptext = counts.jumptext + 1
      elseif name == "BGEVENT_JUMPSTD" and ev.scriptKey then
        ev.kind = MapEvents.READ
        if ev.stdArg ~= nil then
          local key = MapEvents.SCRIPT_PREFIX .. mapId .. ":" .. n
          scripts[key] = { { op = "setval", value = ev.stdArg }, { op = "sjump", script = ev.scriptKey } }
          ev.stdScriptKey, ev.scriptKey = ev.scriptKey, key
        end
        counts.jumpstd = counts.jumpstd + 1
      elseif name == "BGEVENT_GROTTOITEM" then
        ev.kind, ev.event = MapEvents.IFNOTSET, ev.eventFlag
        counts.conditional = counts.conditional + 1
      elseif name == "BGEVENT_IFSET" or name == "BGEVENT_IFNOTSET" then
        ev.event = ev.eventFlag
        counts.conditional = counts.conditional + 1
      elseif name == "BGEVENT_ITEM" then
        ev.kind = MapEvents.OFF
        counts.off = counts.off + 1
      end
    end
  end
  return counts
end

function MapEvents.apply(maps, scripts)
  local total = { jumptext = 0, jumpstd = 0, conditional = 0, off = 0 }
  for id, def in pairs(maps) do
    if type(def) == "table" then
      local c = MapEvents.normalize(id, def, scripts)
      for k, v in pairs(c) do total[k] = total[k] + v end
    end
  end
  return total
end

return MapEvents
