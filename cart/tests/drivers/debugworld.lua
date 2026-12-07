-- The debug menu, PR 4: the world (docs/dev/debug-menu-plan.md, decision
-- 8; cart/debug/WorldEdit.lua), in the running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debugworld.lua
--
-- 1. World is a row of the menu's first page; A opens it (shots:
--    debug-root, debug-world).
-- 2. Items: a medicine's count set through the number page (shot:
--    debug-number), every TM and HM, every key item (shot: debug-items);
--    every pocket has rows and every story item is an item of the data.
-- 3. Money through the number page; badges: all Johto (shot: debug-badges).
-- 4. The story: each step through the menu (shot: debug-story); its done
--    event set, its engine flags known to the engine and cleared, its
--    scenes set, its items given or taken.
-- 5. The clock across midnight (shot: debug-clock): from 23:30, "Forward 1
--    hour" crosses it, the game's day goes up by one, and the day's events
--    run: the daily reset clears a daily flag (Kurt's balls) that
--    the same check left alone before midnight.  Then a weekday.
-- 6. The new game options (shot: debug-options): one row cycled and put
--    back.
--
-- Stand-ins, all logged: the start on Route 29 with a Totodile, no badges,
-- $3,000, the clock at 23:30.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function debugModule(game, name)
  return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".debug." .. name)
end

local function runtimeModule(game, name)
  return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name)
end

local function top(game) return game.stack:top() end

local function isList(screen) return type(screen) == "table" and screen.screenId == "GleamingDebugList" end

-- Moves an open debug list's cursor to the row labelled `label` and
-- presses A.
local function pick(game, label)
  local list = top(game)
  if not isList(list) then return false end
  local at
  for i, row in ipairs(list.rows) do if row.label == label then at = i end end
  if not at then return false end
  for _ = 1, 400 do
    if list.index == at then break end
    L.U.tap(game, list.index < at and "down" or "up"); L.U.wait(2)
  end
  L.U.tap(game, "a"); L.U.wait(10)
  return true
end

local function rowValue(game, label)
  local list = top(game)
  for _, row in ipairs(isList(list) and list.rows or {}) do
    if row.label == label then return row.value end
  end
  return nil
end

local function back(game, n)
  for _ = 1, n or 1 do
    if top(game) then L.U.tap(game, "b"); L.U.wait(8) end
  end
end

return function(game)
  L.open("debugworld")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Debug = debugModule(game, "Debug")
  local WorldEdit = debugModule(game, "WorldEdit")
  local GameClock = runtimeModule(game, "GameClock")
  local EngineFlags = require("src.core.gen2.EngineFlags")

  -- The stand-in.
  save.party = { Mon.new(data, "TOTODILE", 12, {}) }
  save.gleamingDebug = nil
  save.player.money = 3000
  save.player.badges, save.player.kantoBadges = {}, {}
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(90)
  L.say("stand-in: Route 29, a Totodile, no badges, $3,000")
  local path, fs = Debug.saveFile(save)
  local before = fs and path and fs.read(path) or nil
  if fs and path then fs.remove(path .. Debug.COPY_SUFFIX) end

  -- 1. The row.
  L.startPick(game, "Debug", 16)
  L.check(isList(top(game)), "the debug menu opens")
  local value = rowValue(game, "World")
  L.check(value ~= nil, "World is a row of the first page (%s)", tostring(value))
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-root")
  L.check(pick(game, "World"), "World opens")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-world")

  -- 2. Items.
  local empty = {}
  for _, p in ipairs(WorldEdit.POCKETS) do
    local n = #WorldEdit.itemsOf(data.items, p.id, p.also)
    if n == 0 then empty[#empty + 1] = p.id end
    L.say("pocket %s: %d items", p.id, n)
  end
  L.check(#empty == 0, "every pocket has items%s", #empty > 0 and (": none in " .. table.concat(empty, ", ")) or "")
  local missing = {}
  for _, step in ipairs(WorldEdit.STORY) do
    for _, id in ipairs(step.give or {}) do if not data.items[id] then missing[#missing + 1] = id end end
    for _, id in ipairs(step.take or {}) do if not data.items[id] then missing[#missing + 1] = id end end
  end
  L.check(#missing == 0, "the story's items are items of the data%s",
    #missing > 0 and (": " .. table.concat(missing, ", ")) or "")
  local potion
  for _, item in ipairs(WorldEdit.itemsOf(data.items, "MEDICINE")) do
    if item.id == "POTION" then potion = item end
  end
  L.check(potion ~= nil, "Potion is in the medicine pocket")
  L.check(pick(game, "Items"), "the items' page opens")
  local items = top(game)
  for _ = 1, 8 do
    if WorldEdit.POCKETS[items.tab].id == "MEDICINE" then break end
    L.U.tap(game, "r"); L.U.wait(4)
  end
  L.check(WorldEdit.POCKETS[items.tab].id == "MEDICINE", "R reaches the medicine pocket")
  local had = WorldEdit.count(save, "POTION")
  if potion and pick(game, potion.name) then
    L.check(isList(top(game)) and top(game) ~= items, "a medicine opens the number page")
    L.U.tap(game, "right"); L.U.wait(4)
    L.U.tap(game, "up"); L.U.wait(4)
    L.U.wait(4)
    L.U.shot(game, L.out .. "/debug-number")
    L.U.tap(game, "a"); L.U.wait(8)
  end
  L.check(WorldEdit.count(save, "POTION") == math.min(99, had + 11), "Potion: %d -> %d", had,
    WorldEdit.count(save, "POTION"))
  L.check(save.gleamingDebug == true, "the first change marked the save DEBUG")
  for _ = 1, 8 do
    if WorldEdit.POCKETS[items.tab].id == "TM_HM" then break end
    L.U.tap(game, "r"); L.U.wait(4)
  end
  local tms = #WorldEdit.itemsOf(data.items, "TM_HM")
  L.check(pick(game, "Every TM and HM"), "Every TM and HM")
  local have = 0
  for _, item in ipairs(WorldEdit.itemsOf(data.items, "TM_HM")) do
    if WorldEdit.count(save, item.id) > 0 then have = have + 1 end
  end
  L.check(have == tms, "every TM and HM in the bag (%d of %d)", have, tms)
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-items")
  for _ = 1, 8 do
    if WorldEdit.POCKETS[items.tab].id == "KEY_ITEM" then break end
    L.U.tap(game, "r"); L.U.wait(4)
  end
  L.check(pick(game, "Every key item"), "Every key item")
  local keys, keysHave = WorldEdit.itemsOf(data.items, "KEY_ITEM"), 0
  for _, item in ipairs(keys) do if WorldEdit.count(save, item.id) > 0 then keysHave = keysHave + 1 end end
  L.check(keysHave == #keys, "every key item in the bag (%d of %d)", keysHave, #keys)
  back(game)

  -- 3. Money and badges.
  L.check(pick(game, "Money"), "Money opens its number page")
  L.U.tap(game, "right"); L.U.wait(4)
  L.U.tap(game, "a"); L.U.wait(8)
  L.check(WorldEdit.money(save) == 13000, "money $3,000 + $10,000 = $%s", WorldEdit.commas(WorldEdit.money(save)))
  L.check(pick(game, "Badges"), "the badges' page opens")
  L.check(pick(game, "All Johto"), "All Johto")
  L.check(WorldEdit.badgeCount(save) == 8, "eight badges (%d)", WorldEdit.badgeCount(save))
  L.check(pick(game, "Boulder Badge") and WorldEdit.hasBadge(save, "kanto", "BOULDER"), "a Kanto badge by hand")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-badges")
  back(game)

  -- 4. The story.
  L.check(pick(game, "Story"), "the story's page opens")
  L.U.wait(6)
  for _, step in ipairs(WorldEdit.STORY) do
    for _, name in ipairs(step.engineClear or {}) do
      L.check(EngineFlags.has(name), "%s: the engine knows %s", step.key, name)
      if EngineFlags.has(name) then world:setEngineFlag(EngineFlags.id(name), true) end
    end
    if step.key == "power" then
      WorldEdit.setCount(save, data, "MACHINE_PART", 1, require("src.inventory.Bag"))
    end
    L.check(not WorldEdit.storyDone(world, step), "%s: not done before", step.key)
    L.check(pick(game, step.label), "%s: its row", step.label)
    L.check(WorldEdit.storyDone(world, step), "%s: done", step.key)
    local wrong = {}
    for _, id in ipairs(step.set or {}) do if not world.events:get(id) then wrong[#wrong + 1] = "set " .. id end end
    for _, id in ipairs(step.clear or {}) do if world.events:get(id) then wrong[#wrong + 1] = "clear " .. id end end
    for _, name in ipairs(step.engineClear or {}) do
      if EngineFlags.has(name) and world:engineFlags()[EngineFlags.id(name)] then wrong[#wrong + 1] = name end
    end
    for map, scene in pairs(step.scenes or {}) do
      if not world.maps[map] then wrong[#wrong + 1] = "no map " .. map end
      if world.mapScenes[map] ~= scene then wrong[#wrong + 1] = map .. " scene" end
    end
    for _, id in ipairs(step.give or {}) do
      if WorldEdit.count(save, id) < 1 then wrong[#wrong + 1] = "give " .. id end
    end
    for _, id in ipairs(step.take or {}) do
      if WorldEdit.count(save, id) > 0 then wrong[#wrong + 1] = "take " .. id end
    end
    L.check(#wrong == 0, "%s: every write%s", step.key, #wrong > 0 and (": " .. table.concat(wrong, ", ")) or "")
  end
  L.check(pick(game, WorldEdit.STORY[1].label) and WorldEdit.storyDone(world, WorldEdit.STORY[1]),
    "a done step stays done")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-story")
  back(game)

  -- 5. The clock across midnight.
  GameClock.setTime(save, 23, 30)
  local fruit, fruitName
  for _, name in ipairs({ "ENGINE_KURT_MAKING_BALLS", "ENGINE_DAILY_BUG_CONTEST", "ENGINE_ALL_FRUIT_TREES" }) do
    if not fruit and EngineFlags.has(name) then fruit, fruitName = EngineFlags.id(name), name end
  end
  L.check(fruit ~= nil, "a daily flag the engine knows (%s)", tostring(fruitName))
  world:checkTimeEvents()
  if fruit then world:setEngineFlag(fruit, true) end
  world:checkTimeEvents()
  L.check(fruit and world:engineFlags()[fruit] == true, "before midnight the daily check keeps the daily flag")
  local day = GameClock.day(save)
  L.say("stand-in: the clock at 23:30, day %d, the daily flag %s set", day, tostring(fruitName))
  L.check(pick(game, "Clock"), "the clock's page opens")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-clock")
  L.check(pick(game, "Forward 1 hour"), "Forward 1 hour")
  L.check(GameClock.day(save) == day + 1, "a new day (%d -> %d)", day, GameClock.day(save))
  L.check(GameClock.hour(save) == 0 and GameClock.minute(save) == 30, "00:30 (%s)", WorldEdit.clockText(save))
  world:checkTimeEvents()
  L.check(fruit and not world:engineFlags()[fruit], "the day's events ran: the daily reset cleared the daily flag")
  local weekday = GameClock.weekday(save)
  local target = (weekday + 3) % 7
  L.check(pick(game, "Weekday"), "the weekdays' page opens")
  L.check(pick(game, WorldEdit.WEEKDAYS[target + 1]), "%s", WorldEdit.WEEKDAYS[target + 1])
  L.check(GameClock.weekday(save) == target and GameClock.day(save) == day + 4, "three days on, %s",
    WorldEdit.clockText(save))
  L.check(pick(game, "Forward to 10:00") and GameClock.hour(save) == 10, "forward to 10:00 (%s)",
    WorldEdit.clockText(save))
  back(game)

  -- 6. The new game options.
  local Options = runtimeModule(game, "Options")
  local was = Options.get(save, "natures")
  L.check(pick(game, "New game options"), "the new game options' page opens")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/debug-options")
  L.check(pick(game, "Natures") and Options.get(save, "natures") ~= was, "Natures cycled (%s)",
    tostring(Options.get(save, "natures")))
  Options.set(save, "natures", was)
  back(game, 6)
  L.check(top(game) == nil, "the menus are closed")

  if fs and path then
    if before then fs.write(path, before) else fs.remove(path) end
    fs.remove(path .. Debug.COPY_SUFFIX)
  end
  return L.pass("the debug menu's world: items, money, badges, the story, the clock, the options")
end
