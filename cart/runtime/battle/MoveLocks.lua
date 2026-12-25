-- Polished Crystal 3.3.0's Encore and Disable: how long they last.
--
--   encore, disable   DoEncoreDisable: a fixed count, 4 for Encore and 5 for
--                     Disable (Crystal's 3-6 and 2-9 are rolled)
--   after the move    TickDisableAndEncoreAfterMove: a count still whole once
--                     the mon has had its go loses one, so Encore covers three
--                     uses and Disable four whoever was faster
--   end of turn       HandleEncore, HandleDisable: one less, and the line
--                     when it is over (Crystal counts Disable down as the mon
--                     moves; Rules.canAct no longer does)
--
-- Every rule is read from Polished's move_effects/encore_disable.asm and
-- endturn.asm (tag v3.3.0).
--
-- Mechanisms (docs/dev/cart-seams.md lists the patches):
--
--   Effects.encoreTurns, Effects.disableTurns, Battle.canAct,
--   Battle.useMove, Battle.tickCounters                         (patches)
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local M = {}

M.ENCORE_TURNS = 4
M.DISABLE_TURNS = 5

-- The move being run, so that a move called by another one does not count.
local depth = 0

-- TickDisableAndEncoreAfterMove.
function M.afterMove(b, mon)
  if not Util.alive(mon) then return end
  local v = b:volatile(mon)
  if v.disabledTurns == M.DISABLE_TURNS then v.disabledTurns = v.disabledTurns - 1 end
  if v.encoreTurns == M.ENCORE_TURNS then v.encoreTurns = v.encoreTurns - 1 end
end

-- HandleEncore: a move out of PP ends it at once (the engine's own tick
-- counts and says so).
function M.endSpentEncore(b, mon)
  local v = b:volatile(mon)
  if not v.encoreTurns then return end
  for _, m in ipairs(mon.moves or {}) do
    if m.id == v.encore and (m.pp or 0) <= 0 then v.encoreTurns = 1 end
  end
end

-- HandleDisable, after the engine's Encore.
function M.tickDisable(b, mon)
  local v = b:volatile(mon)
  if not v.disabledTurns or not Util.alive(mon) then return end
  v.disabledTurns = v.disabledTurns - 1
  if v.disabledTurns > 0 then return end
  v.disabled, v.disabledTurns = nil, nil
  b:emit({ kind = "message", text = b:romText("DisabledNoMoreText", mon, mon) })
end

function M.patch(Battle, Effects)
  Patch.replace(Effects, "encoreTurns", function() return M.ENCORE_TURNS end)
  Patch.replace(Effects, "disableTurns", function() return M.DISABLE_TURNS end)

  -- A mon that could not move had its go too.
  local canAct = Patch.original(Battle, "canAct")
  Patch.wrap(Battle, "canAct", function(self, mon, moveId)
    local can = canAct(self, mon, moveId)
    if not can then M.afterMove(self, mon) end
    return can
  end)
  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    depth = depth + 1
    local ok, r = pcall(useMove, self, attacker, defender, moveId)
    depth = depth - 1
    if not ok then error(r, 0) end
    if depth == 0 and attacker then M.afterMove(self, attacker) end
    return r
  end)
  local tickCounters = Patch.original(Battle, "tickCounters")
  Patch.wrap(Battle, "tickCounters", function(self, mon)
    M.endSpentEncore(self, mon)
    tickCounters(self, mon)
    if not self.over then M.tickDisable(self, mon) end
  end)
end

function M.apply(Log)
  M.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"))
  if Log then Log.say("move locks: Encore and Disable last as long as in Polished") end
end

return M
