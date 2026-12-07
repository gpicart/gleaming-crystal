-- Polished's daily reset.
--
-- CheckDailyResetTimer (engine/overworld/time.asm) clears, once a day,
-- wDailyFlags1 to 4, wWeeklyFlags, wWeeklyFlags2, wSwarmFlags,
-- wLuckyNumberShowFlag, wDailyRematchFlags, wDailyPhoneItemFlags and
-- wDailyPhoneTimeOfDayFlags.  The engine's reset (Apricorns.dailyReset)
-- clears Crystal's list, by name through the world's resolver, and falls back
-- to Crystal's own number when a name is not Polished's: those numbers are
-- Polished's fly points of Mahogany, the Yellow Forest and the Lake of Rage
-- (ENGINE_QWILFISH_SWARM, ENGINE_TIME_CAPSULE, ENGINE_ALL_FRUIT_TREES), Kurt's
-- and the Bug Contest's.  And Polished's own daily flags (Red in Mt. Silver,
-- Leaf in Navel Rock, the restaurant, the Leftovers, Inver...) never cleared.
--
-- The cart hands the engine's reset a resolver that knows only Polished's
-- names, then clears Polished's daily flags by name: the constants' order
-- from ENGINE_KURT_MAKING_BALLS to ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON
-- (the four daily bytes, the weekly ones and the first swarm byte),
-- ENGINE_LUCKY_NUMBER_SHOW, and ENGINE_JACK_READY_FOR_REMATCH to
-- ENGINE_YANMA_SWARM (the rematches, the phone's items and times of day, the
-- swarms), which leaves out ENGINE_HAVE_EXAMINED_GS_BALL between them.
--
-- Not the phone's offers: a trainer's rematch (ENGINE_<WHO>_READY_FOR_REMATCH)
-- and the item a trainer keeps for the player (ENGINE_<WHO>_HAS_<ITEM>) wait
-- until the player goes for them.  Polished drops both at midnight, which
-- read as lost once the Pokegear listed them (gpicart, 2026-11-25).  The
-- engine's own reset clears them by name on a Crystal save, so the ones set
-- before the reset are put back after it.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PhoneBook = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".PhoneBook")
local Daily = {}

Daily.RANGES = {
  { "ENGINE_KURT_MAKING_BALLS", "ENGINE_GOLDENROD_DEPT_STORE_SALE_IS_ON" },
  { "ENGINE_LUCKY_NUMBER_SHOW", "ENGINE_LUCKY_NUMBER_SHOW" },
  { "ENGINE_JACK_READY_FOR_REMATCH", "ENGINE_YANMA_SWARM" },
}

-- No flag answers this id; the engine's `resolve(name, id) or id` cannot
-- fall back on it to one of Polished's.
Daily.NONE = -1

-- A phone offer that waits for the player: a rematch or a kept item.
function Daily.isOffer(name)
  local p = PhoneBook.parse(name)
  return p ~= nil and (p.kind == "rematch" or p.kind == "item")
end

-- The ids of Polished's daily flags, from the constants' order (0-based ids,
-- as World:engineFlagId counts them), the phone's offers left out.
function Daily.ids(order)
  local index = {}
  for i, name in ipairs(order or {}) do index[name] = i - 1 end
  local out = {}
  for _, range in ipairs(Daily.RANGES) do
    local from, to = index[range[1]], index[range[2]]
    if from and to then
      for id = from, to do
        if not Daily.isOffer(order[id + 1]) then out[#out + 1] = id end
      end
    end
  end
  return out
end

-- The ids of the phone's offers, from the constants' order.
function Daily.offerIds(order)
  local out = {}
  for i, name in ipairs(order or {}) do
    if Daily.isOffer(name) then out[#out + 1] = i - 1 end
  end
  return out
end

-- A resolver that answers only Polished's names.
function Daily.strict(order)
  local index = {}
  for i, name in ipairs(order or {}) do index[name] = i - 1 end
  return function(name) return index[name] or Daily.NONE end
end

function Daily.apply(_mod, cache, Log)
  local order = cache and (cache:data("constants") or {}).engineFlagOrder
  if type(order) ~= "table" then
    if Log then Log.say("daily: no engine flag order in the cache, the engine's reset as it is") end
    return false
  end
  local ids = Daily.ids(order)
  local offers = Daily.offerIds(order)
  local strict = Daily.strict(order)
  local Apricorns = require("src.core.gen2.Apricorns")
  local dailyReset = Patch.original(Apricorns, "dailyReset")
  Patch.wrap(Apricorns, "dailyReset", function(save, _, ...)
    local kept = {}
    local before = type(save) == "table" and type(save.engineFlags) == "table" and save.engineFlags
    if before then
      for _, id in ipairs(offers) do
        if before[id] then kept[#kept + 1] = id end
      end
    end
    local r = dailyReset(save, strict, ...)
    if type(save) == "table" then
      local flags = save.engineFlags
      if flags then
        for _, id in ipairs(ids) do flags[id] = nil end
        flags[Daily.NONE] = nil
        for _, id in ipairs(kept) do flags[id] = true end
      end
      -- The cart's own daily marks (the Orange leaders' rematches,
      -- phase 15).
      save.gleamingDaily = nil
    end
    return r
  end)
  -- TryResetFruitTrees: Crystal gates the refill on ENGINE_ALL_FRUIT_TREES,
  -- which Polished's flag table has not (gen1recomp v0.4.7 looks it up by
  -- name and stops; v0.4.2 read flag 83, another of Polished's).  The day's
  -- mark is the cart's own, cleared with the rest above.  Phase 35.
  Patch.replace(Apricorns, "tryResetFruitTrees", function(save)
    if type(save) ~= "table" then return false end
    local marks = save.gleamingDaily
    if marks and marks.fruitTrees then return false end
    save.fruitTrees = {}
    save.gleamingDaily = marks or {}
    save.gleamingDaily.fruitTrees = true
    return true
  end)
  if Log then
    Log.say("daily: Polished's %d daily flags cleared each day, no flag of Crystal's number; %d phone offers kept",
      #ids, #offers)
  end
  return true
end

return Daily
