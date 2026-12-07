-- Polished's caught data (engine/pokemon/caught_data.asm), phase 5, PR 4.
--
-- Polished keeps four facts per mon, which its summary's orange page prints
-- ("Morning at Lv5 / New Bark Town"): the time of day, the ball, the level
-- and the landmark.  The engine keeps Crystal's two packed bytes instead
-- (caughtTime, caughtLevel, caughtLocation, no ball, three times of day, a
-- 7-bit landmark), written by Mon.setCaughtData and Mon.setGiftCaughtData
-- from every place a mon arrives: wild catches, the bug contest, givepoke,
-- the hatch, the in-game trades, the Pokemon Mania's Shuckie.  The cart
-- wraps those two setters and writes Polished's four beside Crystal's:
--
--   mon.caught = { time = 0-3, level = 0-255, location = 0-255, ball = id }
--
--   time      (wTimeOfDay + 1) & 3: 0 EVE, 1 MORN, 2 DAY, 3 NITE, from the
--             cart's clock (Polished's four periods)
--   level     the level; 0 for a gift with an OT (SetGiftMonCaughtData,
--             "by trade"); 255 for a hatched mon (SetEggMonCaughtData,
--             "from Egg")
--   location  the landmark's index, 0 for none; 255 is LANDMARK_EVENT
--   place     (optional) a place of the cart's own the summary prints
--             instead of the landmark's name (Trial Isle's prizes)
--   ball      the item id of the ball: the one thrown (the pushCaught
--             wrap), givepoke's own byte (ScriptLink), the egg's on a hatch,
--             a Poke Ball otherwise
--
-- A mon from before this PR has no `caught`; CaughtData.of reads Crystal's
-- bytes for it.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local CaughtData = {}

CaughtData.LEVEL_TRADED, CaughtData.LEVEL_HATCHED = 0, 255
CaughtData.LANDMARK_NONE, CaughtData.LANDMARK_EVENT = 0, 255
-- (wTimeOfDay + 1) & CAUGHT_TIME_MASK, wTimeOfDay being MORN 0, DAY 1,
-- NITE 2, EVE 3.
CaughtData.TIME = { EVE = 0, MORN = 1, DAY = 2, NITE = 3 }
-- PlaceCaughtTimeOfDayString (engine/rtc/timeset.asm).
CaughtData.TIME_NAMES = { [0] = "Evening", "Morning", "Day", "Night" }

-- The engine's own values: CAUGHT_EGG_LEVEL is not told apart from a level
-- 1 catch, and its gift and event landmarks are $7e and $7f.
local ENGINE_GIFT, ENGINE_EVENT = 0x7e, 0x7f

-- Polished's four facts of a mon, from `mon.caught` or Crystal's bytes; nil
-- when the mon has neither.
function CaughtData.of(mon)
  if type(mon) ~= "table" then return nil end
  if type(mon.caught) == "table" then return mon.caught end
  if mon.caughtLevel == nil and mon.caughtLocation == nil then return nil end
  local location = tonumber(mon.caughtLocation) or 0
  if location == ENGINE_GIFT then
    location = CaughtData.LANDMARK_NONE
  elseif location == ENGINE_EVENT then
    location = CaughtData.LANDMARK_EVENT
  end
  -- Crystal's 1-3 are MORN, DAY, NITE; its 0 (a gift) has no time, which
  -- Polished would print as Evening.
  local time = tonumber(mon.caughtTime) or 0
  return {
    time = time % 4, level = tonumber(mon.caughtLevel) or 0, location = location,
    ball = mon.caughtBall or "POKE_BALL",
  }
end

local function landmarkIndex(landmark, landmarks)
  if type(landmark) == "number" then return math.floor(landmark) % 256 end
  if type(landmark) == "string" then
    local record = landmarks and landmarks.landmarks and landmarks.landmarks[landmark]
    return record and tonumber(record.index) or 0
  end
  return 0
end
CaughtData.landmarkIndex = landmarkIndex

-- The wraps.  `env.period()` is Polished's period now ("MORN", "DAY",
-- "EVE" or "NITE"); `env.landmarks()` the landmark table.
function CaughtData.apply(_mod, env, Log)
  local Mon = require("src.battle.gen2.Mon")
  local Breeding = require("src.core.gen2.Breeding")
  local BattleState = require("src.ui.gen2.BattleState")
  local function now()
    return CaughtData.TIME[env.period and env.period() or "DAY"] or CaughtData.TIME.DAY
  end

  -- Breeding.hatch builds the hatchling and calls setCaughtData on it; the
  -- egg it came from is still in the party slot while it runs.
  local hatching
  local hatch = Patch.original(Breeding, "hatch")
  Patch.wrap(Breeding, "hatch", function(data, save, index, ...)
    local party = save and save.party
    hatching = party and party[index]
    local ok, a, b, c = pcall(hatch, data, save, index, ...)
    hatching = nil
    if not ok then error(a, 0) end
    return a, b, c
  end)

  -- SetBoxmonOrEggmonCaughtData, through the engine's every SetCaughtData.
  local setCaughtData = Patch.original(Mon, "setCaughtData")
  Patch.wrap(Mon, "setCaughtData", function(mon, opts, ...)
    local result = setCaughtData(mon, opts, ...)
    if type(mon) == "table" then
      opts = opts or {}
      local ball = mon.caughtBall
      local level = math.floor(tonumber(opts.level or mon.level) or 0) % 256
      if hatching then
        ball = (CaughtData.of(hatching) or {}).ball
        level = CaughtData.LEVEL_HATCHED
      end
      mon.caught = {
        time = now(), level = level,
        location = landmarkIndex(opts.landmark, env.landmarks and env.landmarks()),
        ball = ball or "POKE_BALL",
      }
      mon.caughtBall = nil
    end
    return result
  end)

  -- SetGiftMonCaughtData: the time and the ball, level 0, no landmark.
  local setGiftCaughtData = Patch.original(Mon, "setGiftCaughtData")
  Patch.wrap(Mon, "setGiftCaughtData", function(mon, ...)
    local result = setGiftCaughtData(mon, ...)
    if type(mon) == "table" then
      mon.caught = {
        time = now(), level = CaughtData.LEVEL_TRADED, location = CaughtData.LANDMARK_NONE,
        ball = mon.caughtBall or "POKE_BALL",
      }
      mon.caughtBall = nil
    end
    return result
  end)

  -- PokeBallEffect writes wEnemyMonCaughtBall; the engine keeps no ball, so
  -- the thrown one rides on the mon until its caught tail stamps it.
  local pushCaught = Patch.original(BattleState, "pushCaught")
  Patch.wrap(BattleState, "pushCaught", function(self, enemy, itemId, ...)
    if type(enemy) == "table" and itemId then enemy.caughtBall = itemId end
    return pushCaught(self, enemy, itemId, ...)
  end)
  if Log then Log.say("caught data: Polished's time, level, landmark and ball") end
  return true
end

return CaughtData
