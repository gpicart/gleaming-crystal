-- The new game's initial events, under Polished's "already seeded" flag.
--
-- World:loadPlayerData (src/world/gen2/World.lua) sets every flag of the
-- initial_events table while EVENT_INITIALIZED_EVENTS is clear, and reads
-- that flag as Crystal's number, 54, a module local.  The table it seeds
-- from is Polished's (DataRouting routes initial_events), and Polished's
-- InitialEvents list ends with its own EVENT_INITIALIZED_EVENTS, which is
-- not 54.  Left alone, a new game seeds correctly, but 54 is never set, so
-- every CONTINUE would seed again: Mom back at her first spot, Lyra hidden
-- again, and the player's progress undone.
--
-- The plan expected a copy of loadPlayerData.  A wrap is enough: the cart
-- calls the engine's function with empty seed lists, so it restores the
-- save and does everything else as before, and then seeds the lists itself
-- while Polished's flag is clear.  Polished's flag is read from the data,
-- not written here: it is the last entry of the seed list, because
-- InitializeEvents sets it as its last flag (Polished's
-- data/events/initialize_events.asm), just as Crystal's script does.
--
-- A patch of an engine module: docs/dev/cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local InitialEvents = {}

-- Polished's flag: the last one the seed list sets.
function InitialEvents.doneFlag(list)
  return type(list) == "table" and list[#list] or nil
end

function InitialEvents.patch(World)
  local original = Patch.original(World, "loadPlayerData")
  Patch.wrap(World, "loadPlayerData", function(self, save)
    local events, engineFlags = self.initialEvents, self.initialEngineFlags
    self.initialEvents, self.initialEngineFlags = {}, {}
    local ok, result = pcall(original, self, save)
    self.initialEvents, self.initialEngineFlags = events, engineFlags
    if not ok then error(result, 0) end
    local done = InitialEvents.doneFlag(events)
    if done and not self.events:get(done) then
      for _, id in ipairs(events) do self.events:set(id, true) end
      for _, id in ipairs(engineFlags or {}) do self:setEngineFlag(id, true) end
    end
    return result
  end)
  return original
end

return InitialEvents
