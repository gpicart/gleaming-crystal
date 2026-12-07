-- The world's page of the debug menu (docs/dev/debug-menu-plan.md, decision
-- 8): one row on the menu's first page, World, that opens
--
--   Items            the bag by pocket (Select), any item to any count; the
--                    TM/HM pocket starts with "Every TM and HM", the key
--                    pocket with "Every key item"
--   Money, Coins,    numbers (debug/DebugNumber.lua)
--   Battle Points
--   Badges           the 16 one by one, all Johto, all Kanto, none
--   Story            a short list of the story's big steps, each written
--                    with the events the story's own closing script sets
--                    (WorldEdit.STORY)
--   Clock            the game clock (cart/runtime/GameClock.lua): forward an
--                    hour, a day, to a given hour, or to a weekday, through
--                    the clock's own setters, so the day change runs as it
--                    would
--   New game options the options a new game fixes (Options.lua's start
--                    rows the OPTIONS screen does not move)
--
-- Every change goes through Debug.protect first (the save's copy and the
-- DEBUG mark).  The pure parts (the rows, the story's writes on a world
-- stand-in, the clock's steps) are tested without LOVE
-- (tests/polished_cart_debugworld_test.lua); the driver debugworld runs
-- them in the game.
local MODULE = ...
local BASE = (MODULE or "cart.debug.WorldEdit"):gsub("debug%.WorldEdit$", "")
local DebugList = require(BASE .. "debug.DebugList")
local DebugNumber = require(BASE .. "debug.DebugNumber")

local WorldEdit = {}

WorldEdit.ORDER = 40
WorldEdit.MAX_MONEY = 999999
WorldEdit.MAX_COINS = 9999
WorldEdit.MAX_BP = 9999
WorldEdit.MAX_COUNT = 99

-- The bag's pockets as the items page shows them (Items.POCKET_ORDER's ids,
-- short labels so the tabs fit the strip; the held items share the first
-- tab with the items, sorted by name together).
WorldEdit.POCKETS = {
  { id = "ITEM", also = "HELD", tab = "Item" }, { id = "MEDICINE", tab = "Med" },
  { id = "BALL", tab = "Ball" }, { id = "TM_HM", tab = "TM" }, { id = "BERRIES", tab = "Berry" },
  { id = "KEY_ITEM", tab = "Key" },
}

-- The badges as the save keeps them (save.player.badges / kantoBadges),
-- in the gyms' order.
WorldEdit.JOHTO = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
WorldEdit.KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }

-- The weekdays as the clock counts them (day % 7, Sunday 0).
WorldEdit.WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

-- The hours "Forward to" offers: Polished's times of day begin at 4 (morning),
-- 10 (day), 17 (evening) and 18 (night); midnight rolls the day.
WorldEdit.HOURS = { 0, 4, 10, 17, 18 }

-- ------------------------------------------------------------ the story

-- Each step: the events its closing script sets and clears (by the number
-- the cart's wEventFlags uses, constants/event_flags.asm of Polished 3.2.3,
-- with the name beside it), the engine flags (by name, constants/
-- engine_flags.asm), the map scenes, and the items given or taken.  Only
-- the closing scripts: the steps before them (the trainers inside, the
-- earlier scenes) are not set (the plan's decision 4: no chapters).
-- `done` is the event that says the step is done.
WorldEdit.STORY = {
  { key = "hideout", label = "Rocket Hideout cleared", done = 40,
    -- maps/TeamRocketBaseB2F.asm: the boss battle, the electrodes and
    -- RocketBaseElectrodeScript.
    set = {
      1710, -- EVENT_TEAM_ROCKET_BASE_B2F_ARIANA
      1711, -- EVENT_TEAM_ROCKET_BASE_B2F_PETREL
      1703, -- EVENT_TEAM_ROCKET_BASE_B2F_LANCE
      1712, -- EVENT_TEAM_ROCKET_BASE_B2F_DRAGONITE
      1453, -- EVENT_BEAT_ARIANA_2
      1707, -- EVENT_TEAM_ROCKET_BASE_POPULATION
      1713, 1714, 1715, -- EVENT_TEAM_ROCKET_BASE_B2F_ELECTRODE_1..3
      297,  -- EVENT_GOT_TM46_THIEF_FROM_LANCE
      40,   -- EVENT_CLEARED_ROCKET_HIDEOUT
      1709, -- EVENT_ROUTE_43_GATE_ROCKETS
      1841, -- EVENT_MAHOGANY_TOWN_POKEFAN_M_BLOCKS_GYM
      622,  -- EVENT_TURNED_OFF_SECURITY_CAMERAS
      623, 624, 625, 626, 627, -- EVENT_SECURITY_CAMERA_1..5
    },
    clear = {
      1805, -- EVENT_LAKE_OF_RAGE_CIVILIANS
    },
    engineClear = { "ENGINE_ROCKET_SIGNAL_ON_CH20" },
    scenes = { TEAM_ROCKET_BASE_B2F = 3 },
    give = { "TM_THIEF" } },
  { key = "radio", label = "Radio Tower freed", done = 39,
    -- maps/RadioTower5F.asm: RadioTower5FRocketBossTrigger.
    set = {
      1450, -- EVENT_BEAT_ARCHER_1
      39,   -- EVENT_CLEARED_RADIO_TOWER
      1690, -- EVENT_GOLDENROD_CITY_ROCKET_SCOUT
      1691, -- EVENT_GOLDENROD_CITY_ROCKET_TAKEOVER
      1692, -- EVENT_RADIO_TOWER_ROCKET_TAKEOVER
      1716, -- EVENT_BLACKTHORN_CITY_DRAGON_TAMER_BLOCKS_GYM
      1697, -- EVENT_RADIO_TOWER_PETREL
      122,  -- EVENT_GOT_CLEAR_BELL
      1851, -- EVENT_TEAM_ROCKET_DISBANDED
    },
    clear = {
      1806, -- EVENT_MAHOGANY_MART_OWNERS
      1693, -- EVENT_GOLDENROD_CITY_CIVILIANS
      1694, -- EVENT_RADIO_TOWER_CIVILIANS_AFTER
      1717, -- EVENT_BLACKTHORN_CITY_DRAGON_TAMER_DOES_NOT_BLOCK_GYM
      1696, -- EVENT_RADIO_TOWER_DIRECTOR
    },
    engineClear = { "ENGINE_ROCKETS_IN_RADIO_TOWER", "ENGINE_ROCKETS_IN_MAHOGANY" },
    scenes = { RADIO_TOWER_5F = 2, ECRUTEAK_HOUSE = 0 },
    give = { "CLEAR_BELL" } },
  { key = "league", label = "League beaten", done = 73,
    -- maps/HallOfFame.asm: the entrance script before `halloffame`.
    set = {
      73,   -- EVENT_BEAT_ELITE_FOUR
      1677, -- EVENT_RIVAL_SPROUT_TOWER
      1807, -- EVENT_OLIVINE_PORT_SPRITES_BEFORE_HALL_OF_FAME
      703,  -- EVENT_BATTLE_TOWER_OPEN
    },
    clear = {
      1808, -- EVENT_OLIVINE_PORT_SPRITES_AFTER_HALL_OF_FAME
      704,  -- EVENT_BATTLE_TOWER_CLOSED
    },
    scenes = { HALL_OF_FAME = 1, SPROUT_TOWER_3F = 1 } },
  { key = "ticket", label = "S.S. Ticket from Elm", done = 42,
    -- maps/ElmsLab.asm: ElmGiveTicketScript.
    set = {
      1747, -- EVENT_LYRA_IN_HER_ROOM
      42,   -- EVENT_GOT_SS_TICKET_FROM_ELM
    },
    give = { "S_S_TICKET" } },
  { key = "power", label = "Kanto power restored", done = 318,
    -- maps/PowerPlant.asm: the manager, meeting and .FoundMachinePart.
    set = {
      315,  -- EVENT_MET_MANAGER_AT_POWER_PLANT
      2024, -- EVENT_ROUTE_5_6_POKEFAN_M_BLOCKS_UNDERGROUND_PATH
      2016, -- EVENT_ROUTE_24_ROCKET
      318,  -- EVENT_RESTORED_POWER_TO_KANTO
    },
    clear = {
      2025, -- EVENT_SAFFRON_TRAIN_STATION_POPULATION
      1825, -- EVENT_GOLDENROD_TRAIN_STATION_GENTLEMAN
      2053, -- EVENT_LAWRENCE_ROUTE_10
    },
    scenes = { POWER_PLANT = 1, ROUTE_10_NORTH = 1 },
    take = { "MACHINE_PART" } },
  { key = "silver", label = "Mt. Silver open", done = 1832,
    -- maps/OaksLab.asm: .BattleOak.
    set = {
      1831, -- EVENT_LISTENED_TO_OAK_INTRO
      1454, -- EVENT_BEAT_PROF_OAK
      1832, -- EVENT_OPENED_MT_SILVER
    } },
}

-- ------------------------------------------------------------ helpers

local function protect(game)
  local Debug = WorldEdit.Debug
  if Debug and Debug.protect then
    local done = Debug.protect(game and game.save)
    if Debug.log and done ~= "marked" then Debug.log("debug: save marked DEBUG (%s)", done) end
  end
end

local function log(fmt, ...)
  local Debug = WorldEdit.Debug
  if Debug and Debug.log then Debug.log(fmt, ...) end
end

local function player(save)
  save.player = save.player or {}
  return save.player
end

local function clamp(v, lo, hi)
  v = math.floor(tonumber(v) or 0)
  return math.max(lo, math.min(hi, v))
end

-- "1234567" -> "1,234,567".
function WorldEdit.commas(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

-- ------------------------------------------------------------ money

function WorldEdit.money(save) return tonumber(player(save).money) or 0 end
function WorldEdit.coins(save) return tonumber(player(save).coins) or 0 end
function WorldEdit.bp(save) return tonumber(save.cartBattlePoints) or 0 end

function WorldEdit.setMoney(save, v) player(save).money = clamp(v, 0, WorldEdit.MAX_MONEY) end
function WorldEdit.setCoins(save, v) player(save).coins = clamp(v, 0, WorldEdit.MAX_COINS) end
function WorldEdit.setBp(save, v) save.cartBattlePoints = clamp(v, 0, WorldEdit.MAX_BP) end

-- ------------------------------------------------------------ badges

function WorldEdit.hasBadge(save, region, name)
  local store = player(save)[region == "kanto" and "kantoBadges" or "badges"]
  return type(store) == "table" and store[name] == true
end

function WorldEdit.setBadge(save, region, name, on)
  local key = region == "kanto" and "kantoBadges" or "badges"
  local p = player(save)
  p[key] = p[key] or {}
  p[key][name] = on and true or nil
end

function WorldEdit.badgeCount(save)
  local n = 0
  for _, b in ipairs(WorldEdit.JOHTO) do if WorldEdit.hasBadge(save, "johto", b) then n = n + 1 end end
  for _, b in ipairs(WorldEdit.KANTO) do if WorldEdit.hasBadge(save, "kanto", b) then n = n + 1 end end
  return n
end

-- ------------------------------------------------------------ items

-- The items of a pocket (and of a second one, `also`), by name: { id,
-- name } for every item of the data in it that has a name to show.
function WorldEdit.itemsOf(items, pocket, also)
  local out = {}
  for id, def in pairs(items or {}) do
    if type(def) == "table" and (def.pocket == pocket or (also and def.pocket == also)) and type(def.name) == "string"
        and def.name ~= "" and def.name ~= "?" and not tostring(id):find("BADGE", 1, true) then
      out[#out + 1] = { id = id, name = def.name }
    end
  end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return tostring(a.id) < tostring(b.id)
  end)
  return out
end

-- A row's label: the item's name, and for a TM or HM the move it teaches
-- ("TM01 Dynamicpunch").
function WorldEdit.itemLabel(data, item)
  local def = data and data.items and data.items[item.id]
  local move = type(def) == "table" and def.pocket == "TM_HM" and def.teaches
  local rec = move and data.moves and data.moves[move]
  local name = type(rec) == "table" and rec.name or move
  if type(name) ~= "string" or name == "" then return item.name end
  name = name:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b:lower() end)
  return item.name .. " " .. name
end

function WorldEdit.count(save, id)
  return tonumber(save.inventory and save.inventory[id]) or 0
end

-- The bag's count of `id` set to `n` (0 takes it out), through the
-- engine's Bag so the pocket's order and stacks follow.  `Bag` is
-- src/inventory/Bag.lua (a stand-in in tests).
function WorldEdit.setCount(save, data, id, n, Bag)
  n = clamp(n, 0, WorldEdit.MAX_COUNT)
  local have = WorldEdit.count(save, id)
  if n == have then return true end
  if n < have then
    Bag.remove(save, id, have - n, data)
    return true
  end
  return Bag.add(save, id, n - have, data) ~= false
end

-- Each item of a pocket to at least one: answers how many were added.
function WorldEdit.everyOf(save, data, pocket, Bag)
  local added = 0
  for _, item in ipairs(WorldEdit.itemsOf(data and data.items, pocket)) do
    if WorldEdit.count(save, item.id) < 1 and WorldEdit.setCount(save, data, item.id, 1, Bag) then
      added = added + 1
    end
  end
  return added
end

-- ------------------------------------------------------------ the story

local function storyByKey(key)
  for _, step in ipairs(WorldEdit.STORY) do if step.key == key then return step end end
  return nil
end
WorldEdit.storyByKey = storyByKey

function WorldEdit.storyDone(world, step)
  return world and world.events and world.events:get(step.done) or false
end

-- Writes a story step on the world: the events, the engine flags, the
-- scenes, the items.  `env` lends what the world does not have in a test:
-- engineId(name) (EngineFlags.id), Bag, data.  Answers the number of writes.
function WorldEdit.applyStory(world, save, step, env)
  env = env or {}
  local n = 0
  for _, id in ipairs(step.set or {}) do world.events:set(id, true); n = n + 1 end
  for _, id in ipairs(step.clear or {}) do world.events:set(id, false); n = n + 1 end
  for _, name in ipairs(step.engineClear or {}) do
    local id = env.engineId and env.engineId(name)
    if id and world.setEngineFlag then world:setEngineFlag(id, false); n = n + 1 end
  end
  world.mapScenes = world.mapScenes or {}
  for map, scene in pairs(step.scenes or {}) do world.mapScenes[map] = scene; n = n + 1 end
  local items = env.data and env.data.items
  for _, id in ipairs(step.give or {}) do
    if env.Bag and (not items or items[id]) and WorldEdit.count(save, id) < 1 then
      WorldEdit.setCount(save, env.data, id, 1, env.Bag); n = n + 1
    end
  end
  for _, id in ipairs(step.take or {}) do
    if env.Bag and WorldEdit.count(save, id) > 0 then
      WorldEdit.setCount(save, env.data, id, 0, env.Bag); n = n + 1
    end
  end
  return n
end

-- The people on the map follow the new flags (the engine's own
-- onFlagsChanged does the same at a script's end).
local function refreshPeople(world)
  if world and world.rebuildPeople and not (world.scriptRunning and world:scriptRunning()) then
    pcall(world.rebuildPeople, world, { seamless = true })
  end
end

local function env(game)
  local okB, Bag = pcall(require, "src.inventory.Bag")
  local okE, EngineFlags = pcall(require, "src.core.gen2.EngineFlags")
  return {
    data = game.data, Bag = okB and Bag or nil,
    engineId = function(name)
      if not okE or not EngineFlags.has or not EngineFlags.has(name) then return nil end
      return EngineFlags.id(name)
    end,
  }
end

function WorldEdit.story(game, key)
  local step = storyByKey(key)
  local world = game and game.world
  if not (step and world and world.events) then return false end
  protect(game)
  local n = WorldEdit.applyStory(world, game.save, step, env(game))
  refreshPeople(world)
  log("debug: story %s (%d writes)", key, n)
  return true
end

-- ------------------------------------------------------------ the clock

local function clock()
  local ok, GameClock = pcall(require, BASE .. "runtime.GameClock")
  return ok and GameClock or nil
end
WorldEdit.clock = clock

-- "Mon 14:05".
function WorldEdit.clockText(save, GameClock)
  GameClock = GameClock or clock()
  if not (GameClock and save) then return "" end
  local wd, h, m = GameClock.weekday(save), GameClock.hour(save), GameClock.minute(save)
  if not (wd and h and m) then return "" end
  return ("%s %02d:%02d"):format(WorldEdit.WEEKDAYS[wd + 1]:sub(1, 3), h, m)
end

-- Forward `seconds` of game time; when a midnight was crossed the day
-- change runs (GameClock.dayChanged, once, as the clock's own tick does).
function WorldEdit.forward(save, seconds, GameClock)
  GameClock = GameClock or clock()
  if not GameClock then return 0 end
  local crossed = GameClock.advance(save, seconds)
  if crossed > 0 then GameClock.dayChanged(save) end
  return crossed
end

-- Forward to the next `hour`:00 (the bed's GameClock.advanceTo).
function WorldEdit.forwardTo(save, hour, GameClock)
  GameClock = GameClock or clock()
  if not GameClock then return 0 end
  return GameClock.advanceTo(save, hour)
end

-- Forward to the next `weekday` (0 .. 6 days, GameClock.setWeekday), the
-- day change run when the day moved.
function WorldEdit.toWeekday(save, weekday, GameClock)
  GameClock = GameClock or clock()
  if not GameClock then return 0 end
  local before = GameClock.day(save)
  GameClock.setWeekday(save, weekday)
  local moved = GameClock.day(save) - before
  if moved > 0 then GameClock.dayChanged(save) end
  return moved
end

-- ------------------------------------------------------------ options

local function options()
  local ok, Options = pcall(require, BASE .. "runtime.Options")
  return ok and Options or nil
end

-- The rows a new game fixes: the play style screen's rows that the
-- OPTIONS screen does not move (not on a page, or shown locked), active.
function WorldEdit.fixedOptions(Options)
  Options = Options or options()
  local out = {}
  if not Options then return out end
  for _, row in ipairs(Options.ROWS or {}) do
    if row.start and (not row.page or row.locked) and (not Options.ACTIVE or Options.ACTIVE[row.key]) then
      out[#out + 1] = row
    end
  end
  return out
end

-- The row's next value (its values in cycle order).
function WorldEdit.nextOption(save, row, Options)
  local now = Options.get(save, row.key)
  local at = 1
  for i, v in ipairs(row.values) do if v == now then at = i end end
  local value = row.values[at % #row.values + 1]
  Options.set(save, row.key, value)
  return value
end

-- ------------------------------------------------------------ the pages

local function number(game, parent, opts)
  return DebugNumber.open(game, {
    title = opts.title, label = opts.label, value = opts.value, min = 0, max = opts.max,
    step = opts.step, big = opts.big, format = opts.format,
    onDone = function(v)
      protect(game)
      opts.set(v)
      log("debug: %s = %d", opts.label, v)
      if parent then parent:refresh(); parent:say(opts.label .. " set") end
    end,
  })
end

function WorldEdit.openItems(game)
  local data, save = game.data or {}, game.save
  local okB, Bag = pcall(require, "src.inventory.Bag")
  local tabs = {}
  for _, p in ipairs(WorldEdit.POCKETS) do tabs[#tabs + 1] = p.tab end
  local list
  list = DebugList.new(game, {
    title = "Items", tabs = tabs, tab = WorldEdit.state.pocket,
    hint = "A Count   SEL Pocket   B Back",
    onTab = function(i) WorldEdit.state.pocket = i end,
    rows = function(l)
      local tab = WorldEdit.POCKETS[l.tab]
      local pocket = tab.id
      local rows = {}
      local every = pocket == "TM_HM" and "Every TM and HM" or pocket == "KEY_ITEM" and "Every key item" or nil
      if every then
        rows[#rows + 1] = { label = every, colour = DebugList.COL.gold, action = function(me)
          if not okB then return end
          protect(game)
          local n = WorldEdit.everyOf(save, data, pocket, Bag)
          log("debug: %s (%d added)", every, n)
          me:say(n .. " added")
        end }
      end
      for _, item in ipairs(WorldEdit.itemsOf(data.items, pocket, tab.also)) do
        local have = WorldEdit.count(save, item.id)
        local single = pocket == "TM_HM" or pocket == "KEY_ITEM"
        rows[#rows + 1] = {
          label = WorldEdit.itemLabel(data, item), value = have > 0 and (single and "Have" or ("x" .. have)) or nil,
          action = function(me)
            if not okB then return end
            if single then
              protect(game)
              WorldEdit.setCount(save, data, item.id, have > 0 and 0 or 1, Bag)
              me:say(item.name .. (have > 0 and " taken" or " added"))
              return
            end
            number(game, me, { title = "Items", label = item.name, value = have, max = WorldEdit.MAX_COUNT,
              set = function(v) WorldEdit.setCount(save, data, item.id, v, Bag) end })
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

function WorldEdit.openBadges(game)
  local save = game.save
  local list = DebugList.new(game, {
    title = "Badges", hint = "A Toggle   B Back",
    rows = function()
      local rows = {}
      local function all(label, region, names, on)
        rows[#rows + 1] = { label = label, colour = DebugList.COL.gold, action = function(me)
          protect(game)
          for _, b in ipairs(names) do WorldEdit.setBadge(save, region, b, on) end
          me:say(label)
        end }
      end
      all("All Johto", "johto", WorldEdit.JOHTO, true)
      all("All Kanto", "kanto", WorldEdit.KANTO, true)
      rows[#rows + 1] = { label = "None", colour = DebugList.COL.gold, action = function(me)
        protect(game)
        for _, b in ipairs(WorldEdit.JOHTO) do WorldEdit.setBadge(save, "johto", b, false) end
        for _, b in ipairs(WorldEdit.KANTO) do WorldEdit.setBadge(save, "kanto", b, false) end
        me:say("No badges")
      end }
      local function one(region, name)
        local on = WorldEdit.hasBadge(save, region, name)
        rows[#rows + 1] = {
          label = name:sub(1, 1) .. name:sub(2):lower() .. " Badge", value = on and "On" or "Off",
          colour = on and DebugList.COL.green or nil,
          action = function()
            protect(game)
            WorldEdit.setBadge(save, region, name, not on)
          end,
        }
      end
      for _, b in ipairs(WorldEdit.JOHTO) do one("johto", b) end
      for _, b in ipairs(WorldEdit.KANTO) do one("kanto", b) end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

function WorldEdit.openStory(game)
  local list = DebugList.new(game, {
    title = "Story", hint = "A Set (no undo)   B Back",
    rows = function()
      local rows = {}
      for _, step in ipairs(WorldEdit.STORY) do
        local done = WorldEdit.storyDone(game.world, step)
        rows[#rows + 1] = {
          label = step.label, value = done and "Done" or "Not yet",
          colour = done and DebugList.COL.green or nil,
          action = function(me)
            if done then return me:say("Already done") end
            if WorldEdit.story(game, step.key) then me:say(step.label) end
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

function WorldEdit.openWeekdays(game, parent)
  local save = game.save
  local list = DebugList.new(game, {
    title = "Weekday", hint = "A Go forward to it   B Back",
    rows = function()
      local GameClock = clock()
      local today = GameClock and GameClock.weekday(save)
      local rows = {}
      for i, name in ipairs(WorldEdit.WEEKDAYS) do
        rows[#rows + 1] = {
          label = name, value = today == i - 1 and "Today" or nil,
          action = function(me)
            protect(game)
            local moved = WorldEdit.toWeekday(save, i - 1)
            log("debug: weekday %s (+%d days)", name, moved)
            me:close()
            if parent then parent:refresh(); parent:say(name .. ", +" .. moved .. " days") end
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

function WorldEdit.openClock(game)
  local save = game.save
  local list = DebugList.new(game, {
    title = "Clock", hint = "A Go   B Back", index = 2,
    rows = function()
      local GameClock = clock()
      local rows = {
        { label = "Now", dim = true,
          value = WorldEdit.clockText(save) .. "  day " .. tostring(GameClock and GameClock.day(save) or "?") },
      }
      local function go(label, fn)
        rows[#rows + 1] = { label = label, action = function(me)
          protect(game)
          local crossed = fn()
          log("debug: clock %s (%d midnights) -> %s", label, crossed or 0, WorldEdit.clockText(save))
          me:say(crossed and crossed > 0 and "A new day" or "Done")
        end }
      end
      go("Forward 1 hour", function() return WorldEdit.forward(save, 3600) end)
      go("Forward 1 day", function() return WorldEdit.forward(save, 86400) end)
      for _, h in ipairs(WorldEdit.HOURS) do
        go(("Forward to %02d:00"):format(h), function() return WorldEdit.forwardTo(save, h) end)
      end
      rows[#rows + 1] = { label = "Weekday",
        value = GameClock and WorldEdit.WEEKDAYS[GameClock.weekday(save) + 1] or "",
        action = function(me) WorldEdit.openWeekdays(game, me) end }
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

function WorldEdit.openOptions(game)
  local save = game.save
  local list = DebugList.new(game, {
    title = "Options", hint = "A Next value   B Back",
    rows = function()
      local Options = options()
      local rows = {}
      if not Options then return rows end
      for _, row in ipairs(WorldEdit.fixedOptions(Options)) do
        rows[#rows + 1] = {
          label = row.label or row.upper or row.key,
          value = Options.showValue and Options.showValue(row.key, Options.get(save, row.key))
            or tostring(Options.get(save, row.key)),
          action = function()
            protect(game)
            local v = WorldEdit.nextOption(save, row, Options)
            log("debug: option %s = %s", row.key, tostring(v))
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

WorldEdit.state = { pocket = 1 }

-- The world's page.
function WorldEdit.open(game)
  local save = game.save
  local list = DebugList.new(game, {
    title = "World",
    rows = function()
      local rows = {
        { label = "Items", action = function() WorldEdit.openItems(game) end },
        { label = "Money", value = WorldEdit.commas(WorldEdit.money(save)), action = function(me)
          number(game, me, { title = "Money", label = "Money", value = WorldEdit.money(save),
            max = WorldEdit.MAX_MONEY, step = 100, big = 10000,
            format = WorldEdit.commas,
            set = function(v) WorldEdit.setMoney(save, v) end })
        end },
        { label = "Coins", value = WorldEdit.commas(WorldEdit.coins(save)), action = function(me)
          number(game, me, { title = "Coins", label = "Coins", value = WorldEdit.coins(save),
            max = WorldEdit.MAX_COINS, step = 10, big = 1000, format = WorldEdit.commas,
            set = function(v) WorldEdit.setCoins(save, v) end })
        end },
        { label = "Battle Points", value = WorldEdit.commas(WorldEdit.bp(save)) .. " BP", action = function(me)
          number(game, me, { title = "Battle Points", label = "Battle Points", value = WorldEdit.bp(save),
            max = WorldEdit.MAX_BP, step = 1, big = 100,
            format = function(v) return WorldEdit.commas(v) .. " BP" end,
            set = function(v) WorldEdit.setBp(save, v) end })
        end },
        { label = "Badges", value = WorldEdit.badgeCount(save) .. " of 16",
          action = function() WorldEdit.openBadges(game) end },
        { label = "Story", action = function() WorldEdit.openStory(game) end },
        { label = "Clock", value = WorldEdit.clockText(save), action = function() WorldEdit.openClock(game) end },
        { label = "New game options", action = function() WorldEdit.openOptions(game) end },
      }
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

-- The row on the menu's first page (Debug.loadModules calls this).
function WorldEdit.register(Debug)
  WorldEdit.Debug = Debug
  Debug.addRow({
    order = WorldEdit.ORDER, label = "World",
    value = function(game)
      local save = game and game.save
      if not save then return nil end
      -- (the small font has no currency sign)
      return WorldEdit.commas(WorldEdit.money(save)) .. "  " .. WorldEdit.badgeCount(save) .. " badges"
    end,
    action = function(_, game) WorldEdit.open(game) end,
  })
end

return WorldEdit
