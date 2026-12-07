-- The battle's level-up stats box as Polished's PrintStatDifferences
-- (ui/StatDiff.lua): after "X grew to level N!", the stats as they were
-- with "+" and what each gained; A or B turns to the new stats, and A or
-- B again closes it.  The engine's box (BattleState:drawStatsBox, Crystal's
-- PrintTempMonStats) shows the new stats only, without the Health.
--
--   * Mon.gainExperience (wrap): the stats before the award, kept for the
--     mon in a weak table (never on the mon, which is saved).  A jump of
--     several levels in one award is one box, from the first stats to the
--     last, as the engine has one "grew to level" line for it.
--   * BattleState:drawStatsBox (replace): the shared box at the battle's
--     wide-screen offset (the voxel battle draws it through drawBottom).
--   * BattleState:update (wrap): the first A or B that would close the
--     box turns it to the totals page instead.
local ROOT = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Patch = require(ROOT .. "Patch")
local StatDiff = require(ROOT .. "ui.StatDiff")

local LevelStats = {}

-- mon -> its stats before the last award that levelled it.
LevelStats.before = setmetatable({}, { __mode = "k" })

-- The box's state for one battle screen and one mon: the rows, the width
-- and the page ("diff" or "totals").
function LevelStats.boxFor(mon, before)
  local old = before and before[mon]
  local rows, width = StatDiff.rows(old or StatDiff.statsOf(mon), StatDiff.statsOf(mon))
  return { mon = mon, rows = rows, width = width, phase = old and "diff" or "totals" }
end

-- The box's step on A or B: "totals" when it turns the page, "close"
-- when it closes.
function LevelStats.press(box)
  if box and box.phase == "diff" then
    box.phase = "totals"
    return "totals"
  end
  return "close"
end

function LevelStats.apply(Log)
  local Mon = require("src.battle.gen2.Mon")
  local BattleState = require("src.ui.gen2.BattleState")
  if BattleState.cartLevelStats then return end
  BattleState.cartLevelStats = true
  local before = LevelStats.before

  local gain = Patch.original(Mon, "gainExperience")
  Patch.wrap(Mon, "gainExperience", function(mon, amount, data, ...)
    local old = type(mon) == "table" and mon.stats and StatDiff.statsOf(mon) or nil
    local result = gain(mon, amount, data, ...)
    if old and result and (result.levels or 0) > 0 then before[mon] = old end
    return result
  end)

  Patch.replace(BattleState, "drawStatsBox", function(self, mon, ox)
    if not mon then return end
    local box = self.cartStatsBox
    if not box or box.mon ~= mon then
      box = LevelStats.boxFor(mon, before)
      self.cartStatsBox = box
    end
    StatDiff.draw(box.rows, box.width, box.phase, ox or 0)
  end)

  local update = Patch.original(BattleState, "update")
  Patch.wrap(BattleState, "update", function(self, ...)
    local mon = self.phase == "stats-box" and self.statsBoxMon or nil
    local result = update(self, ...)
    -- The engine closed the box on A or B: the first press only turns
    -- the page.
    if mon and self.statsBoxMon == nil and self.phase == "resolving" then
      local box = self.cartStatsBox
      if not box or box.mon ~= mon then box = LevelStats.boxFor(mon, before) end
      if LevelStats.press(box) == "totals" then
        self.cartStatsBox = box
        self.statsBoxMon = mon
        self.phase = "stats-box"
      else
        self.cartStatsBox = nil
        before[mon] = nil
      end
    end
    return result
  end)
  if Log then Log.say("level-up stats: Polished's PrintStatDifferences in battle (+N, then the stats)") end
end

return LevelStats
