-- The debug menu, PR 4: the world (docs/dev/debug-menu-plan.md, decision 8;
-- cart/debug/WorldEdit.lua).
--
-- 1. Money, coins and Battle Points are kept in their ranges.
-- 2. Badges one by one and counted.
-- 3. Items: a pocket's rows, a count set through the engine's Bag, "every"
--    of a pocket.
-- 4. The story: each step's writes (events set and cleared, engine flags,
--    scenes, items), and its numbers agree with the ones the cart already
--    names.
-- 5. The clock: an hour, a day, to an hour, to a weekday; the day change
--    runs when a midnight is crossed.
-- 6. The new game options: the start-only rows, cycled.
-- 7. The register and the items page's tabs fit the strip.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local WorldEdit = require("cart.debug.WorldEdit")

-- ------------------------------------------------------------ 1. numbers

do
  local save = { player = { money = 3000, coins = 0 } }
  eq(WorldEdit.commas(1234567), "1,234,567", "commas")
  eq(WorldEdit.commas(999), "999", "no comma under a thousand")
  eq(WorldEdit.commas(0), "0", "zero")
  WorldEdit.setMoney(save, 5000000)
  eq(WorldEdit.money(save), 999999, "money capped at 999,999")
  WorldEdit.setMoney(save, -4)
  eq(WorldEdit.money(save), 0, "money not below 0")
  WorldEdit.setCoins(save, 12345)
  eq(WorldEdit.coins(save), 9999, "coins capped at 9,999")
  WorldEdit.setBp(save, 250)
  eq(save.cartBattlePoints, 250, "Battle Points on the save's cartBattlePoints")
  WorldEdit.setBp(save, 100000)
  eq(WorldEdit.bp(save), WorldEdit.MAX_BP, "Battle Points capped")
end

-- ------------------------------------------------------------ 2. badges

do
  local save = { player = {} }
  eq(WorldEdit.badgeCount(save), 0, "no badges")
  WorldEdit.setBadge(save, "johto", "ZEPHYR", true)
  WorldEdit.setBadge(save, "kanto", "EARTH", true)
  check(save.player.badges.ZEPHYR == true, "a Johto badge on player.badges")
  check(save.player.kantoBadges.EARTH == true, "a Kanto badge on player.kantoBadges")
  eq(WorldEdit.badgeCount(save), 2, "two badges")
  WorldEdit.setBadge(save, "johto", "ZEPHYR", false)
  eq(save.player.badges.ZEPHYR, nil, "a badge taken is gone, not false")
  eq(#WorldEdit.JOHTO + #WorldEdit.KANTO, 16, "16 badges")
end

-- ------------------------------------------------------------ 3. items

do
  local Bag = require("src.inventory.Bag")
  local data = { items = {
    POTION = { name = "Potion", pocket = "MEDICINE" },
    SUPER_POTION = { name = "Super Potion", pocket = "MEDICINE" },
    ANTIDOTE = { name = "Antidote", pocket = "MEDICINE" },
    TM_THIEF = { name = "TM46", pocket = "TM_HM" },
    HM_SURF = { name = "HM03", pocket = "TM_HM" },
    BICYCLE = { name = "Bicycle", pocket = "KEY_ITEM" },
    ZEPHYRBADGE = { name = "Zephyr", pocket = "KEY_ITEM" },
    NOTHING = { name = "?", pocket = "KEY_ITEM" },
  } }
  local rows = WorldEdit.itemsOf(data.items, "MEDICINE")
  eq(#rows, 3, "the medicine pocket's three items")
  local tmData = { items = { TM_X = { name = "TM01", pocket = "TM_HM", teaches = "DYNAMICPUNCH" } },
    moves = { DYNAMICPUNCH = { name = "DYNAMICPUNCH" } } }
  eq(WorldEdit.itemLabel(tmData, { id = "TM_X", name = "TM01" }), "TM01 Dynamicpunch", "a TM's row names its move")
  eq(WorldEdit.itemLabel(data, { id = "POTION", name = "Potion" }), "Potion", "an item's row is its name")
  eq(rows[1].name, "Antidote", "by name")
  data.items.LEFTOVERS = { name = "Leftovers", pocket = "HELD" }
  data.items.REPEL = { name = "Repel", pocket = "ITEM" }
  local both = WorldEdit.itemsOf(data.items, "ITEM", "HELD")
  eq(#both, 2, "the first tab: the items and the held items")
  eq(both[1].name, "Leftovers", "together by name")
  data.items.LEFTOVERS, data.items.REPEL = nil, nil
  eq(#WorldEdit.itemsOf(data.items, "KEY_ITEM"), 1, "no badge and no nameless item in the key pocket")
  local save = { inventory = {} }
  check(WorldEdit.setCount(save, data, "POTION", 12, Bag), "set 12 potions")
  eq(WorldEdit.count(save, "POTION"), 12, "12 potions")
  WorldEdit.setCount(save, data, "POTION", 5, Bag)
  eq(WorldEdit.count(save, "POTION"), 5, "down to 5")
  WorldEdit.setCount(save, data, "POTION", 500, Bag)
  eq(WorldEdit.count(save, "POTION"), 99, "a count is capped at 99")
  WorldEdit.setCount(save, data, "POTION", 0, Bag)
  eq(WorldEdit.count(save, "POTION"), 0, "0 takes it out")
  local inOrder = false
  for _, id in ipairs(save.bagOrder or {}) do if id == "POTION" then inOrder = true end end
  check(not inOrder, "and out of the bag's order")
  eq(WorldEdit.everyOf(save, data, "TM_HM", Bag), 2, "every TM and HM: two added")
  eq(WorldEdit.everyOf(save, data, "TM_HM", Bag), 0, "again: none added")
  eq(WorldEdit.count(save, "HM_SURF"), 1, "one of each")
end

-- ------------------------------------------------------------ 4. the story

-- A world stand-in: events by number, engine flags, scenes.
local function standIn()
  local w = { flags = {}, engine = {}, mapScenes = {} }
  w.events = {
    get = function(_, id) return w.flags[id] == true end,
    set = function(_, id, v) w.flags[id] = v and true or false end,
  }
  function w:setEngineFlag(id, v) self.engine[id] = v end
  return w
end

do
  eq(#WorldEdit.STORY, 6, "six story steps")
  local keys = {}
  for _, step in ipairs(WorldEdit.STORY) do
    keys[#keys + 1] = step.key
    local setsDone = false
    for _, id in ipairs(step.set or {}) do
      check(type(id) == "number" and id >= 8 and id < 2400, step.key .. ": an event number in wEventFlags' range")
      if id == step.done then setsDone = true end
    end
    check(setsDone, step.key .. ": its done event is one it sets")
    for _, id in ipairs(step.clear or {}) do
      for _, s in ipairs(step.set or {}) do check(s ~= id, step.key .. ": no event both set and cleared") end
    end
  end
  eq(table.concat(keys, ","), "hideout,radio,league,ticket,power,silver", "the plan's six, in story order")

  -- The numbers the cart already names agree.
  local Heist = require("cart.runtime.Heist")
  eq(WorldEdit.storyByKey("radio").done, Heist.EVENT_CLEARED_RADIO_TOWER, "the Radio Tower's event is Heist's")
  local MysteryGift = require("cart.runtime.MysteryGift")
  local beat
  for _, g in pairs(MysteryGift) do
    if type(g) == "table" then
      for _, e in pairs(g) do
        if type(e) == "table" and e.keepName == "EVENT_BEAT_ELITE_FOUR" then beat = e.keepIf end
      end
    end
  end
  if beat then eq(WorldEdit.storyByKey("league").done, beat, "the League's event is MysteryGift's") end

  -- The writes.
  local Bag = require("src.inventory.Bag")
  local data = { items = { CLEAR_BELL = { name = "Clear Bell", pocket = "KEY_ITEM" },
    MACHINE_PART = { name = "Machine Part", pocket = "KEY_ITEM" } } }
  local world, save = standIn(), { inventory = {} }
  world.flags[1806] = true -- the Mahogany Mart owners hidden
  local ids = { ENGINE_ROCKETS_IN_RADIO_TOWER = 16, ENGINE_ROCKETS_IN_MAHOGANY = 23 }
  local env = { data = data, Bag = Bag, engineId = function(n) return ids[n] end }
  check(not WorldEdit.storyDone(world, WorldEdit.storyByKey("radio")), "the Radio Tower not done")
  local n = WorldEdit.applyStory(world, save, WorldEdit.storyByKey("radio"), env)
  check(n > 10, "the Radio Tower: its writes")
  check(WorldEdit.storyDone(world, WorldEdit.storyByKey("radio")), "the Radio Tower done")
  check(world.flags[1692] == true, "the takeover's people hidden (EVENT_RADIO_TOWER_ROCKET_TAKEOVER)")
  check(world.flags[1806] == false, "the Mahogany Mart owners back (cleared)")
  check(world.engine[16] == false and world.engine[23] == false, "the two Rocket engine flags cleared")
  eq(world.mapScenes.RADIO_TOWER_5F, 2, "the 5F's scene")
  eq(world.mapScenes.ECRUTEAK_HOUSE, 0, "Ecruteak House's scene")
  eq(WorldEdit.count(save, "CLEAR_BELL"), 1, "the Clear Bell given")
  save.inventory.MACHINE_PART = 1
  save.bagOrder = { "MACHINE_PART" }
  WorldEdit.applyStory(world, save, WorldEdit.storyByKey("power"), env)
  eq(WorldEdit.count(save, "MACHINE_PART"), 0, "the Machine Part taken")
  eq(world.mapScenes.ROUTE_10_NORTH, 1, "Route 10's scene")
  -- An item the data does not have is skipped (TM_THIEF here).
  WorldEdit.applyStory(world, save, WorldEdit.storyByKey("hideout"), env)
  eq(WorldEdit.count(save, "TM_THIEF"), 0, "an item not in the data is not given")
  check(world.flags[40] == true, "the hideout cleared")
end

-- ------------------------------------------------------------ 5. the clock

do
  local GameClock = require("cart.runtime.GameClock")
  local fired = 0
  local real = GameClock.dayChanged
  GameClock.dayChanged = function() fired = fired + 1 end
  local save = { gameClock = { day = 1, seconds = 22 * 3600 } } -- Monday 22:00
  eq(WorldEdit.clockText(save, GameClock), "Mon 22:00", "the clock's text")
  eq(WorldEdit.forward(save, 3600, GameClock), 0, "an hour: no midnight")
  eq(GameClock.hour(save), 23, "23:00")
  eq(fired, 0, "no day change")
  eq(WorldEdit.forward(save, 3600, GameClock), 1, "another hour: a midnight")
  eq(GameClock.day(save), 2, "Tuesday")
  eq(fired, 1, "the day change ran")
  eq(WorldEdit.forwardTo(save, 10, GameClock), 0, "to 10:00 the same day")
  eq(GameClock.hour(save), 10, "10:00")
  eq(WorldEdit.forwardTo(save, 4, GameClock), 1, "to 04:00: the next day")
  eq(GameClock.day(save), 3, "Wednesday")
  eq(fired, 2, "the day change ran again")
  eq(WorldEdit.forward(save, 86400, GameClock), 1, "a day")
  eq(GameClock.weekday(save), 4, "Thursday")
  eq(GameClock.hour(save), 4, "the same hour")
  eq(WorldEdit.toWeekday(save, 1, GameClock), 4, "to Monday: four days on, never back")
  eq(GameClock.weekday(save), 1, "Monday")
  eq(fired, 4, "the day change ran")
  eq(WorldEdit.toWeekday(save, 1, GameClock), 0, "to Monday on a Monday: nothing")
  eq(fired, 4, "and no day change")
  GameClock.dayChanged = real
end

-- ------------------------------------------------------------ 6. options

do
  local Options = require("cart.runtime.Options")
  local keys = {}
  for _, row in ipairs(WorldEdit.fixedOptions(Options)) do keys[row.key] = true end
  for _, k in ipairs({ "natures", "evs", "exp", "perfectStats", "nuzlocke", "randomizer", "starter", "challenge" }) do
    check(keys[k], "a new game fixes " .. k)
  end
  check(not keys.difficulty, "the difficulty is OPTIONS' own, not here")
  check(not keys.extras, "EXTRAS is OPTIONS' own, not here")
  local save = {}
  local row = Options.BY_KEY.challenge
  eq(Options.get(save, "challenge"), "off", "no challenge")
  eq(WorldEdit.nextOption(save, row, Options), "monotype", "the next value")
  eq(Options.get(save, "challenge"), "monotype", "kept on the save")
  for _ = 1, #row.values - 1 do WorldEdit.nextOption(save, row, Options) end
  eq(Options.get(save, "challenge"), "off", "the cycle comes round")
end

-- ------------------------------------------------------------ 7. the row, the tabs

do
  local rows = {}
  local Debug = { addRow = function(r) rows[#rows + 1] = r end }
  WorldEdit.register(Debug)
  eq(#rows, 1, "one row on the first page")
  eq(rows[1].label, "World", "called World")
  eq(rows[1].order, 40, "after the party (20) and the battles (30)")
  local save = { player = { money = 1500, badges = { ZEPHYR = true } } }
  eq(rows[1].value({ save = save }), "1,500  1 badges", "its value")
  local SmallFont = require("cart.runtime.ui.SmallFont")
  local x = 6
  for _, p in ipairs(WorldEdit.POCKETS) do x = x + SmallFont.width(p.tab) + 10 end
  check(x - 10 <= 160, "the pockets' tabs fit the strip (" .. (x - 10) .. " px)")
end

print(("polished cart debug world: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
