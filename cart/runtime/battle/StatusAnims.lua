-- Polished's status animations (gpicart's playtest, 2026-11-18: a mon
-- confused before it moved seemed to attack as if it were not, since the
-- check showed a line and nothing else).
--
-- Polished plays a shared animation with each status line:
--   * CheckTurn (engine/battle/effect_commands.asm): ANIM_SLP before
--     FastAsleepText; ANIM_FRZ after FrozenSolidText; ANIM_CONFUSED after
--     IsConfusedText; ANIM_IN_LOVE after InLoveWithText; ANIM_PAR after
--     FullyParalyzedText.  Each on the mon whose turn it is.
--   * DisplayStatusProblem (StatusProblemTable) and BattleCommand_sleep:
--     the status's animation on the target, then its line (ANIM_PSN for
--     both poisons, ANIM_PAR, ANIM_FRZ, ANIM_BRN, ANIM_SLP).
--   * FinishConfusingTargetAnim: ANIM_CONFUSED on the target, then
--     BecameConfusedText.
-- The engine plays none of them.  The battle side emits a "cart-anim"
-- event in the right place ({ kind, anim = "ANIM_*", side }), with no text;
-- the screen side (StatusAnims.patchState, a wrap on advanceQueue) plays it
-- when it reaches the head of the queue, through BattleState.animForId, so
-- Polished's script plays where the cart has it (anims/Play.lua) and
-- nothing plays with BATTLE SCENE off.  A screen without the wrap skips the
-- event: it has no text.
local StatusAnims = {}

StatusAnims.KIND = "cart-anim"

-- StatusProblemTable, by the engine's status names.
StatusAnims.INFLICT = {
  poison = "ANIM_PSN", toxic = "ANIM_PSN", paralyze = "ANIM_PAR",
  freeze = "ANIM_FRZ", burn = "ANIM_BRN", sleep = "ANIM_SLP",
}

StatusAnims.stats = { emitted = 0, played = 0 }

function StatusAnims.event(battle, mon, anim)
  return { kind = StatusAnims.KIND, anim = anim, side = battle:sideOf(mon) }
end

function StatusAnims.emit(battle, mon, anim)
  if not (anim and mon) then return nil end
  StatusAnims.stats.emitted = StatusAnims.stats.emitted + 1
  return battle:emit(StatusAnims.event(battle, mon, anim))
end

-- Puts the animation in front of the first event emitted since `mark`
-- (the length of battle.events before the call) that `match` accepts.
function StatusAnims.insertBefore(battle, mark, mon, anim, match)
  local events = battle.events
  if not (anim and mon and type(events) == "table") then return false end
  for i = mark + 1, #events do
    if match(events[i]) then
      StatusAnims.stats.emitted = StatusAnims.stats.emitted + 1
      table.insert(events, i, StatusAnims.event(battle, mon, anim))
      return true
    end
  end
  return false
end

-- The inflicting side: applyStatus and applyConfusion, wrapped so every
-- path that lands a status (moves, secondary effects, abilities, items)
-- gets its animation before its line.
function StatusAnims.patchBattle(Battle, Patch)
  if Battle.cartStatusAnims then return end
  Battle.cartStatusAnims = true
  local applyStatus = Patch.original(Battle, "applyStatus")
  Patch.wrap(Battle, "applyStatus", function(self, mon, status, ...)
    if status == "confuse" then return applyStatus(self, mon, status, ...) end
    local mark = #(self.events or {})
    local landed = applyStatus(self, mon, status, ...)
    if landed and mon.status == status then
      local side = self:sideOf(mon)
      StatusAnims.insertBefore(self, mark, mon, StatusAnims.INFLICT[status], function(e)
        return e.kind == "status" and e.side == side and e.status == status
      end)
    end
    return landed
  end)
  local applyConfusion = Patch.original(Battle, "applyConfusion")
  Patch.wrap(Battle, "applyConfusion", function(self, mon, ...)
    local had = self:volatile(mon).confuseCount
    local mark = #(self.events or {})
    local landed = applyConfusion(self, mon, ...)
    if landed and not had and self:volatile(mon).confuseCount then
      StatusAnims.insertBefore(self, mark, mon, "ANIM_CONFUSED", function(e)
        return e.kind == "message" and e.text ~= nil
      end)
    end
    return landed
  end)
end

-- The screen side: a "cart-anim" event at the head of the queue starts its
-- animation and leaves the queue; the next event waits for it to end, as
-- after any animation.
function StatusAnims.patchState(BattleState, Patch)
  if BattleState.cartStatusAnims then return end
  BattleState.cartStatusAnims = true
  local advanceQueue = Patch.original(BattleState, "advanceQueue")
  Patch.wrap(BattleState, "advanceQueue", function(self, ...)
    local event = self.queue and self.queue[1]
    while event and event.kind == StatusAnims.KIND and not self.anim and not self.pendingSendOut do
      table.remove(self.queue, 1)
      if self:animForId(event.anim, event.side) then
        self.messagePages, self.messageCarry, self.messageDone = nil, nil, nil
        StatusAnims.stats.played = StatusAnims.stats.played + 1
        return
      end
      event = self.queue[1]
    end
    return advanceQueue(self, ...)
  end)
end

return StatusAnims
