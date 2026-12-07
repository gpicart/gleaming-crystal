-- Polished's happiness over the engine's.
--
-- The engine's src/core/gen2/Happiness.lua is Crystal's: nineteen events,
-- tiers at 100 and 200, a step that adds 1.  Polished changed the numbers
-- (constants/pokemon_data_constants.asm, data/events/happiness_changes.asm,
-- engine/events/happiness_egg.asm):
--
--   * Twenty-three events, from 0: an EV-lowering berry after the X items,
--     and a photograph, a blessing (Rei's, at the Ecruteak shrine) and the
--     step cycle after the level at home.  Most rows changed too: a level
--     gives +3/+2/+0 where Crystal gives +5/+3/+2, the haircuts +4 to +32.
--   * The tiers at 100 and 160 (HAPPINESS_THRESHOLD_1 and 2).
--   * GetExtraHappiness: a gain that did not overflow the byte gets +1 for a
--     held Soothe Bell and +1 for a Luxury Ball, even when the row's step is
--     +0 (`add [hl] / jr nc, .extra` runs on a zero too; the cart follows
--     the code).  A loss gets nothing.
--   * StepHappiness: the party walks through ChangeHappiness with
--     HAPPINESS_STEP (+2/+1/+0, so the extras apply), every other step
--     cycle as Crystal's.
--   * HAPPINESS_TO_EVOLVE is 160 (Crystal 220), and Return's power is
--     happiness * 102 / 160, at most 102 (MAX_RETURN_HAPPINESS; there is no
--     Frustration in Polished).
--
-- Unchanged and so the engine's: the base (70), the hatched value (120),
-- the egg gate, the clamps at 0 and 255, the step counter and its toggle.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Happiness = {}

-- The HAPPINESS_* enum, `const_def` from 0, as the engine's 1-based index.
Happiness.ORDER = {
  "GAINLEVEL", "USEDVITAMIN", "USEDXITEM", "USEDEVBERRY", "GYMBATTLE", "LEARNMOVE", "FAINTED",
  "POISONFAINT", "BEATENBYSTRONGFOE", "OLDERCUT1", "OLDERCUT2", "OLDERCUT3", "YOUNGCUT1",
  "YOUNGCUT2", "YOUNGCUT3", "BITTERPOWDER", "ENERGYROOT", "REVIVALHERB", "GROOMING",
  "GAINLEVELATHOME", "PHOTOGRAPH", "BLESSING", "STEP",
}
-- data/events/happiness_changes.asm: under 100, under 160, otherwise.
Happiness.CHANGES = {
  { 3, 2, 0 }, { 3, 1, 0 }, { 1, 1, 0 }, { 10, 5, 0 }, { 5, 3, 0 }, { 1, 1, 0 }, { -1, -1, -1 },
  { -5, -5, -10 }, { -5, -5, -10 }, { 4, 4, 4 }, { 8, 8, 8 }, { 16, 16, 16 }, { 8, 8, 8 },
  { 16, 16, 16 }, { 32, 32, 32 }, { -5, -5, -10 }, { -10, -10, -15 }, { -15, -15, -20 }, { 3, 3, 1 },
  { 6, 4, 0 }, { 5, 3, 2 }, { 5, 3, 2 }, { 2, 1, 0 },
}
Happiness.THRESHOLD_1 = 100
Happiness.THRESHOLD_2 = 160
Happiness.TO_EVOLVE = 160
Happiness.MAX_RETURN = 160
-- The engine's callers' names for Polished's rows.
Happiness.ALIASES = { USEDITEM = "USEDVITAMIN" }

-- GetExtraHappiness on a value the row raised (before the 255 clamp).
function Happiness.extra(mon, value)
  local item = mon and (mon.item or mon.heldItem)
  if value < 255 and item == "SOOTHE_BELL" then value = value + 1 end
  local ball = mon and ((type(mon.caught) == "table" and mon.caught.ball) or mon.caughtBall)
  if value < 255 and ball == "LUXURY_BALL" then value = value + 1 end
  return value
end

-- ChangeHappiness: the new value from `current` for the event's row, or
-- nil for an unknown event.
function Happiness.apply(mon, row, current)
  local tier = current < Happiness.THRESHOLD_1 and 1 or (current < Happiness.THRESHOLD_2 and 2 or 3)
  local step = row[tier]
  local value = current + step
  if step >= 0 then
    if value > 255 then return 255 end
    return Happiness.extra(mon, value)
  end
  if value < 0 then return 0 end
  return value
end

-- BattleCommand_happinesspower.
function Happiness.returnPower(happiness)
  local h = math.max(0, math.min(255, math.floor(happiness or 0)))
  return math.min(102, math.floor(h * 102 / Happiness.MAX_RETURN))
end

function Happiness.install(Log)
  local Engine = require("src.core.gen2.Happiness")
  local event = {}
  for i, name in ipairs(Happiness.ORDER) do event[name] = i end
  for alias, name in pairs(Happiness.ALIASES) do event[alias] = event[name] end
  Engine.EVENT = event
  Engine.CHANGES = Happiness.CHANGES
  Engine.NUM_EVENTS = #Happiness.ORDER
  Engine.THRESHOLD_1, Engine.THRESHOLD_2 = Happiness.THRESHOLD_1, Happiness.THRESHOLD_2
  Engine.TO_EVOLVE = Happiness.TO_EVOLVE

  local change = Patch.original(Engine, "change")
  Patch.wrap(Engine, "change", function(mon, ev, ...)
    if type(mon) ~= "table" or mon.isEgg == true then return change(mon, ev, ...) end
    local index = Engine.eventIndex(ev)
    local row = index and Happiness.CHANGES[index]
    if not row then return change(mon, ev, ...) end
    -- The engine's own change does the tier, the step and the clamps, and
    -- raises happiness.changed; the extras go on after a gain.
    local before = mon.happiness or 0
    local step = row[Engine.tier(before)]
    local result = change(mon, ev, ...)
    if result and step >= 0 and before + step <= 255 then
      mon.happiness = Happiness.extra(mon, result)
      result = mon.happiness
    end
    return result
  end)
  -- StepHappiness through ChangeHappiness's STEP row.
  Patch.replace(Engine, "stepCycle", function(save)
    if type(save) ~= "table" then return false end
    save.happinessStepCount = ((save.happinessStepCount or 0) + 1) % 2
    if save.happinessStepCount ~= 0 then return false end
    for _, mon in ipairs(save.party or {}) do Engine.change(mon, "STEP") end
    return true
  end)

  local Evolution = require("src.core.gen2.Evolution")
  Evolution.HAPPINESS_TO_EVOLVE = Happiness.TO_EVOLVE
  local Effects = require("src.battle.gen2.Effects")
  local power = Patch.original(Effects, "happinessPower")
  Patch.wrap(Effects, "happinessPower", function(h, frustration)
    if frustration then return power(h, frustration) end
    return Happiness.returnPower(h)
  end)
  if Log then Log.say("happiness: Polished's 23 events, tiers 100/160, evolution at 160") end
end

return Happiness
