-- The bytes of Polished's RAM that a script reads and the engine keeps in a
-- field of its own.
--
-- World:scriptReadMem answers a script's `readmem`; nil sends the VM to the
-- bytes the scripts wrote themselves.  Three of Polished 3.3.0's reads are
-- of bytes the engine owns, which the VM's store never saw:
--
--   wVariableSprites + n   who stands in a variable sprite's slot (the
--                          Fighting Dojo's daily rematches)
--   wPlayerState           on foot, on the bike, surfing (Route 18 West)
--   wTimeOfDay             the period (Lyra's calls)
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RAM = require(PREFIX .. "Addresses").ram
local EngineMemory = {}

EngineMemory.VARIABLE_SPRITES = 11 -- $100 - SPRITE_VARS
-- constants/wram_constants.asm, by the engine's World.playerState.
EngineMemory.PLAYER_STATE = { normal = 0, bike = 2, surf = 4 }
EngineMemory.PERIOD = { MORN = 0, DAY = 1, NITE = 2, EVE = 3 }

-- The byte at `address`, or nil when the engine does not own it.
-- `period()` is the cart's time of day.
function EngineMemory.read(world, address, period)
  local slot = address - RAM.wVariableSprites
  if slot >= 0 and slot < EngineMemory.VARIABLE_SPRITES then
    return world.variableSprites and world.variableSprites[slot]
  elseif address == RAM.wPlayerState then
    return EngineMemory.PLAYER_STATE[world.playerState or "normal"] or 0
  elseif address == RAM.wTimeOfDay then
    return EngineMemory.PERIOD[period()]
  end
  return nil
end

function EngineMemory.install(World, period)
  local read = Patch.original(World, "scriptReadMem")
  Patch.wrap(World, "scriptReadMem", function(self, address, ...)
    local value = address and EngineMemory.read(self, address, period)
    if value ~= nil then return value end
    return read(self, address, ...)
  end)
end

return EngineMemory
