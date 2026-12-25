-- Crystal's engine flag names that Polished calls something else.
--
-- gen1recomp v0.4.7 reads several engine flags by name (EngineFlags.id) and
-- stops when the bound order lacks one.  Polished's engine_flags.asm renames
-- the fishing swarm (ENGINE_QWILFISH_SWARM -> ENGINE_FISH_SWARM: the swarm
-- can be Qwilfish or Remoraid there), so a lookup by Crystal's name answers
-- with Polished's flag.  Flags Polished has no counterpart for are handled
-- where they are read (battle/AfterBattleGate.lua).  Phase 35, PR 2.

local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local EngineFlagAliases = {}

EngineFlagAliases.ALIASES = {
  ENGINE_QWILFISH_SWARM = "ENGINE_FISH_SWARM",
  -- 3.3.0: the item Tiffany keeps for the player is a Fairy Feather.
  ENGINE_TIFFANY_HAS_PINK_BOW = "ENGINE_TIFFANY_HAS_FAIRYFEATHER",
  -- The Ruins of Alph's four letter sets, which Polished splits A-J, K-Q,
  -- R-W, X-? (the engine's Unown.lua keeps Crystal's letter ranges).
  ENGINE_UNLOCKED_UNOWNS_A_TO_K = "ENGINE_UNLOCKED_UNOWNS_A_TO_J",
  ENGINE_UNLOCKED_UNOWNS_L_TO_R = "ENGINE_UNLOCKED_UNOWNS_K_TO_Q",
  ENGINE_UNLOCKED_UNOWNS_S_TO_W = "ENGINE_UNLOCKED_UNOWNS_R_TO_W",
  ENGINE_UNLOCKED_UNOWNS_X_TO_Z = "ENGINE_UNLOCKED_UNOWNS_X_TO_QUESTION",
}

-- Crystal's flags Polished has no counterpart for, which the engine writes
-- or clears by name without asking EngineFlags.has first (Wilton's phone
-- day in Apricorns.dailyReset): each gets an id of its own past the table,
-- which nothing else reads, so the write lands nowhere.  `has` still says
-- no.
EngineFlagAliases.ABSENT = {
  "ENGINE_WILTON_THURSDAY_MORNING",
}
EngineFlagAliases.ABSENT_BASE = 100000

-- Whether the wrapper below is on the engine's EngineFlags now.  Asked of
-- the function itself, not of a mark on the module: a mark outlives
-- Patch.rollback (a load that stopped partway puts `id` back but not a
-- plain field), and the next load then skipped the wrapper and stopped at
-- the first daily reset with "engineFlagOrder has no
-- ENGINE_WILTON_THURSDAY_MORNING" (playtest 2026-11-27).  Not by asking
-- `id` for the names either: at load the engine's table may still be
-- Crystal's, which has them all.
function EngineFlagAliases.on(EngineFlags)
  return Patch.installed(EngineFlags.id) and Patch.installed(EngineFlags.has)
end

function EngineFlagAliases.apply(Log)
  local EngineFlags = require("src.core.gen2.EngineFlags")
  if EngineFlagAliases.on(EngineFlags) then return false end
  local id = Patch.original(EngineFlags, "id")
  local has = Patch.original(EngineFlags, "has")
  local function name(n)
    local alias = EngineFlagAliases.ALIASES[n]
    if alias and has(alias) and not has(n) then return alias end
    return n
  end
  local absent = {}
  for i, n in ipairs(EngineFlagAliases.ABSENT) do absent[n] = EngineFlagAliases.ABSENT_BASE + i end
  Patch.wrap(EngineFlags, "id", function(n)
    if absent[n] and not has(n) then return absent[n] end
    return id(name(n))
  end)
  Patch.wrap(EngineFlags, "has", function(n) return has(name(n)) end)
  local count = 0
  for _ in pairs(EngineFlagAliases.ALIASES) do count = count + 1 end
  if Log then Log.say("engine flags: %d Crystal names answered by Polished's, %d with no counterpart", count, #EngineFlagAliases.ABSENT) end
  return true
end

return EngineFlagAliases
