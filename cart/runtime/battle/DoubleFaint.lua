-- The double faint (PR 2: docs/dev/phase34.md, "The double
-- faint").
--
-- When the foe's move knocks out the player's Pokemon and the end of the
-- turn (the sandstorm) then knocks out the trainer's last one, the engine's
-- Battle:resolveFaints has already queued the forced "Which PKMN?" list
-- (the `choose-switch` event, ForcePlayerMonChoice) for the first faint, and
-- the screen opens it over a battle that is won.  Polished's ROM does not:
-- it says the player's Pokemon fainted, runs the end of the turn, and the
-- foe's faint wins the battle with no list (tools/rom/double_faint.py).
--
-- The guard: when a turn ends with the battle won, its `choose-switch`
-- events are dropped and the pending switch cleared.  A turn that does not
-- win keeps the engine's list where the engine put it.
--
-- Mechanism (docs/dev/cart-seams.md): a patch of Battle.closeTurn
-- (src/battle/gen2/Battle.lua), which every turn's events pass through
-- (takeTurn and takeLinkTurn).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local DoubleFaint = {}

DoubleFaint.state = { dropped = 0 }

-- `events` without the choose-switch rows when `battle` is won.
function DoubleFaint.filter(battle, events)
  if not (type(battle) == "table" and battle.over and battle.outcome == "win" and type(events) == "table") then
    return events
  end
  local out, dropped = {}, 0
  for _, e in ipairs(events) do
    if type(e) == "table" and e.kind == "choose-switch" then
      dropped = dropped + 1
    else
      out[#out + 1] = e
    end
  end
  if dropped == 0 then return events end
  battle.pendingSwitch = nil
  DoubleFaint.state.dropped = DoubleFaint.state.dropped + dropped
  return out
end

function DoubleFaint.patch(Battle)
  if Battle.cartDoubleFaintPatched then return end
  Battle.cartDoubleFaintPatched = true
  local closeTurn = Patch.original(Battle, "closeTurn")
  Patch.wrap(Battle, "closeTurn", function(self, events, ...)
    return closeTurn(self, DoubleFaint.filter(self, events), ...)
  end)
end

function DoubleFaint.apply(Log)
  DoubleFaint.patch(require("src.battle.gen2.Battle"))
  if Log then Log.say("double faint: no forced list over a won battle") end
end

return DoubleFaint
