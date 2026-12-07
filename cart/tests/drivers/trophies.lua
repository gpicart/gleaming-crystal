-- The house's trophy case in the running game (docs/dev/house-life-plan.md,
-- PR 5; Trophies.lua, ui/TrophyCase.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/trophies.lua
--
--   1. The table's menu: TROPHIES opens the case on an empty save: nothing
--      won, every trophy a silhouette (a shot).
--   2. A save with things done: the case again, the cursor walked across
--      the three pages (shots of each, one on a tiered trophy's progress).
--   3. Everything won: the full case (shots of the three pages).
--
-- Stand-ins, all logged: the house owned, the warp, the save's records.
-- Shots in SHOT_DIR: trophies-<name>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "trophies")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value, key
    end
  end
end

-- A module of the cart's runtime by its name, loaded if it is not yet.
local function runtime(name)
  local _, key = module("runtime.House", "makeMaps")
  return key and require(key:gsub("House$", "") .. name)
end

return function(game)
  L.open("trophies")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Trophies = runtime("Trophies")
  L.check(House and Trophies, "the cart's modules are loaded")
  game.world.checkTrainerBattle = function() return false end
  save.gleamingHouse = { owned = true, plots = {} }
  L.say("stand-in: the house owned")
  local T = House.TABLE[1]

  -- Opens the case from the table and walks `moves` (keys, with "shot:<name>"
  -- for a screenshot), then closes it.  Answers the case seen.
  local function openCase(label, moves)
    game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
    P.settle(game)
    local seen
    local queue = {}
    for _, m in ipairs(moves) do queue[#queue + 1] = m end
    P.input = function(top)
      local id = top and top.screenId
      if id == "Gen2ScriptMenu" then
        if (top.row or 1) < 3 then return "down" end
        if (top.row or 1) > 3 then return "up" end
        return "a"
      end
      if id == "GleamingTrophyCase" then
        seen = top
        local m = table.remove(queue, 1)
        if not m then return "b" end
        if m:sub(1, 5) == "shot:" then
          L.U.wait(6)
          L.U.still(game, L.out .. "/trophies-" .. m:sub(6) .. ".png")
          return nil
        end
        return m
      end
    end
    P.talkAt(game, T[1], T[2], label)
    P.settle(game)
    P.input = nil
    return seen
  end

  -- ------------------------------------------------ 1: empty
  local case = openCase("the table, TROPHIES (empty)", { "shot:empty" })
  L.check(case ~= nil, "TROPHIES opened the case")
  L.check(House.state.last == "trophies", "the table's TROPHIES (%s)", tostring(House.state.last))
  L.check(case and Trophies.wonCount(case.states) == 0, "an empty save: nothing won (%d)",
    case and Trophies.wonCount(case.states) or -1)
  L.check(game.stack:top() == nil or game.stack:top().screenId ~= "GleamingTrophyCase", "B closes it")

  -- ------------------------------------------------ 2: halfway
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true, MINERAL = true,
    GLACIER = true, RISING = true }
  save.gleamingCounters = { caught = 180, trainerWins = 312, wildKOs = 540, steps = 42000, hatched = 7, alphas = 2 }
  save.gleamingRecords = { shinies = 3 }
  save.gleamingRedBeaten = true
  save.gleamingCup = { wins = 4 }
  L.say("stand-in: eight badges, the counters, three shinies, Red beaten, four cups")
  case = openCase("the table, TROPHIES (halfway)", { "shot:half-1", "down", "down", "right", "right",
    "shot:half-1-dex", "up", "right", "right", "shot:half-2", "right", "right", "right", "right", "shot:half-3" })
  local won = case and Trophies.wonCount(case.states) or 0
  L.check(won >= 10, "halfway: %d won", won)
  L.check(case and case.page == 3, "the cursor walked to page 3 (%s)", tostring(case and case.page))

  -- ------------------------------------------------ 3: full
  local all = {}
  for _, t in ipairs(Trophies.LIST) do all[t.key] = true end
  local Records = runtime("Records")
  local compute, compute2 = Records.compute, Records.compute2
  Records.compute = function() return all end
  Records.compute2 = function() return {} end
  save.player.kantoBadges = { BOULDER = true, CASCADE = true, THUNDER = true, RAINBOW = true, SOUL = true,
    MARSH = true, VOLCANO = true, EARTH = true }
  save.gleamingCounters = { caught = 999, trainerWins = 999, wildKOs = 999, steps = 999999, hatched = 99, alphas = 99 }
  save.gleamingRecords = { shinies = 99 }
  save.gleamingCup = { wins = 99 }
  save.gleamingChallenger = { streak = 100, best = 100 }
  L.say("stand-in: every mark, every counter past its last tier")
  local Trophies_ = Trophies
  local value = Trophies_.value
  Trophies_.value = function(key, s, env)
    if key == "badges" then return 20 end
    if key == "dex" then return 999 end
    return value(key, s, env)
  end
  case = openCase("the table, TROPHIES (full)", { "shot:full-1", "right", "right", "right", "right", "shot:full-2",
    "right", "right", "right", "right", "shot:full-3" })
  Trophies_.value = value
  Records.compute, Records.compute2 = compute, compute2
  L.check(case and Trophies.wonCount(case.states) == #Trophies.LIST, "everything won (%d/%d)",
    case and Trophies.wonCount(case.states) or -1, #Trophies.LIST)
  local crystal = 0
  for _, s in ipairs(case and case.states or {}) do if s.colour == "crystal" then crystal = crystal + 1 end end
  L.check(crystal == 11, "every tiered trophy crystal (%d)", crystal)

  L.pass("the trophy case: from the table, empty, halfway and full, the cursor across the pages")
end
