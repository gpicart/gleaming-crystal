-- The debug menu's battles, PR 3 (docs/dev/debug-menu-plan.md, decision 7;
-- cart/debug/BattleTest.lua), in the running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debugbattle.lua
--
-- 1. The lists hold every row of the cache's classes, each once.
-- 2. START > Debug > Battle: the three tabs (shots: battle-bosses,
--    battle-trainers, battle-wild) and a boss's rows (shot: battle-class).
-- 3. A boss on Hard, won: Whitney's first battle (shot: battle-whitney);
--    after it the money, Mom's money, every event flag, the counters and
--    the party are as before, NUZLOCKE is back on, the player has not moved.
-- 4. The same boss, lost: no whiteout (same map, same cell), the money as
--    before, the party as before.
-- 5. A wild battle: the species page (shot: battle-species), the level
--    page, shiny on, the battle (shot: battle-wild-fight): the species, the
--    level and the shine are the ones picked.
--
-- Stand-ins, all logged: Route 29, DIFFICULTY Hard, NUZLOCKE on, a Mewtwo
-- Lv 100 to win and a Magikarp Lv 5 to lose.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function debugModule(game, name)
  return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".debug." .. name)
end

local function top(game) return game.stack:top() end
local function isList(screen) return type(screen) == "table" and screen.screenId == "GleamingDebugList" end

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
  L.U.tap(game, "a"); L.U.wait(12)
  return true
end

local function inBattle(game)
  local t = top(game)
  return t and t.battle and t or nil
end

-- Mashes A (the first move) until the battle is over and its screen gone.
local function finish(game)
  L.waitFor("the battle screen", function() return inBattle(game) end, 900)
  local screen = inBattle(game)
  if not screen then return nil end
  for _ = 1, 900 do
    if screen.battle.over then break end
    L.U.tap(game, "a")
    L.U.wait(screen.phase == "menu" and 10 or 3)
    if screen.phase == "menu" then L.U.tap(game, "a"); L.U.wait(4) end
  end
  -- After the battle: whatever it leaves on top (a move to learn, an
  -- evolution) is answered with A until the map is back.
  for _ = 1, 1500 do
    local t = top(game)
    if not t and not game.world.mapSetup and not game.world:busy() then break end
    L.U.tap(game, "a"); L.U.wait(3)
  end
  L.say("after the battle: top %s", tostring(top(game) and top(game).screenId))
  L.U.wait(20)
  return screen
end

local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function flagsText(world) return world.events:serialize() end

local function openBattle(game)
  L.startPick(game, "Debug", 16)
  return pick(game, "Battle")
end

return function(game)
  L.open("debugbattle")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local BattleTest = debugModule(game, "BattleTest")

  -- 1. Every row, once.
  local groups = BattleTest.classes(data.trainers)
  local total = 0
  for _, class in pairs(data.trainers.classes) do total = total + #(class.trainers or {}) end
  L.check(BattleTest.count(groups) == total, "every trainer row in the lists: %d of %d (%d boss classes, %d others)",
    BattleTest.count(groups), total, #groups.bosses, #groups.trainers)

  -- The stand-ins.
  local mewtwo = Mon.new(data, "MEWTWO", 60, {})
  -- finish() mashes the first move: one that hurts.
  local psychic = data.moves.PSYCHIC_M
  mewtwo.moves[1] = { id = "PSYCHIC_M", pp = psychic.pp, maxPp = psychic.pp }
  save.party = { mewtwo }
  save.player.money = 5000
  save.mom = save.mom or {}
  save.mom.savedMoney = 300
  save.gleamingOptions = save.gleamingOptions or {}
  save.gleamingOptions.difficulty = "hard"
  save.gleamingOptions.nuzlocke = true
  world:warpToMapId("ROUTE_29", 50, 8, "down")
  L.U.wait(90)
  L.say("stand-in: Route 29, Hard, NUZLOCKE on, a Mewtwo Lv 60, 5000 and 300 for Mom")

  -- 2. The page.
  L.check(openBattle(game), "Battle on the debug menu's root")
  local list = top(game)
  L.check(isList(list) and list.tab == 1, "the battle page opens on Bosses")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/battle-bosses")
  L.U.tap(game, "r"); L.U.wait(6)
  L.check(list.tab == 2, "R: Trainers")
  for _ = 1, 8 do L.U.tap(game, "down"); L.U.wait(2) end
  L.U.wait(4)
  L.U.shot(game, L.out .. "/battle-trainers")
  L.U.tap(game, "r"); L.U.wait(6)
  L.check(list.tab == 3, "R: Wild")
  L.U.shot(game, L.out .. "/battle-wild")
  L.U.tap(game, "l"); L.U.wait(4)
  L.U.tap(game, "l"); L.U.wait(4)

  -- 3. Whitney, won.
  local x, y, mapId = world.player.cellX, world.player.cellY, world.map.id
  local flags = flagsText(world)
  local counters = BattleTest.deepCopy(save.gleamingCounters)
  local hp, exp = mewtwo.hp, mewtwo.experience
  L.check(pick(game, "Leader Whitney"), "Whitney's class")
  L.check(isList(top(game)) and top(game) ~= list, "her battles open")
  L.U.wait(6)
  L.U.shot(game, L.out .. "/battle-class")
  L.check(pick(game, "1 Whitney"), "her first battle")
  L.waitFor("the battle", function() return inBattle(game) end, 900)
  local screen = inBattle(game)
  L.check(screen ~= nil, "the battle opens")
  if screen then
    L.U.wait(240)
    L.U.shot(game, L.out .. "/battle-whitney")
    local enemy = screen.battle.enemyParty or {}
    local names = {}
    for _, m in ipairs(enemy) do names[#names + 1] = tostring(m.species) .. " L" .. tostring(m.level) end
    L.say("Whitney's team on Hard: %s", table.concat(names, ", "))
  end
  finish(game)
  L.check(BattleTest.lastResult == "win", "won (%s)", tostring(BattleTest.lastResult))
  L.check(world.map.id == mapId and world.player.cellX == x and world.player.cellY == y,
    "the player has not moved (%s %d,%d)", tostring(world.map.id), world.player.cellX, world.player.cellY)
  L.check(save.player.money == 5000, "the money as before (%d)", save.player.money)
  L.check(save.mom.savedMoney == 300, "Mom's money as before (%d)", save.mom.savedMoney)
  L.check(same(flags, flagsText(world)), "every event flag as before")
  L.check(same(counters, save.gleamingCounters), "the counters as before")
  L.check(save.party[1] == mewtwo and mewtwo.hp == hp and mewtwo.experience == exp,
    "the party as before (hp %d, exp %d)", mewtwo.hp, mewtwo.experience)
  L.check(save.gleamingOptions.nuzlocke == true, "NUZLOCKE back on")
  L.check(save.gleamingDebug == true, "the save marked DEBUG")

  -- 4. Whitney, lost.
  local karp = Mon.new(data, "MAGIKARP", 5, {})
  save.party = { karp }
  L.check(openBattle(game), "the battle page again")
  L.check(pick(game, "Leader Whitney") and pick(game, "1 Whitney"), "Whitney again, with a Magikarp")
  finish(game)
  L.check(BattleTest.lastResult == "lose", "lost (%s)", tostring(BattleTest.lastResult))
  L.check(world.map.id == mapId and world.player.cellX == x and world.player.cellY == y,
    "no whiteout: on %s %d,%d", tostring(world.map.id), world.player.cellX, world.player.cellY)
  L.check(save.player.money == 5000, "the money as before after a loss (%d)", save.player.money)
  L.check(save.party[1] == karp and karp.hp == karp.maxHp, "the Magikarp as before (%d/%d)", karp.hp, karp.maxHp)

  -- 5. A wild battle.
  save.party = { mewtwo }
  L.check(openBattle(game), "the battle page for the wild one")
  list = top(game)
  for _ = 1, 3 do if list.tab ~= 3 then L.U.tap(game, "r"); L.U.wait(4) end end
  L.check(pick(game, "Species"), "the species page")
  local species = top(game)
  L.check(isList(species) and #species.rows > 250, "the species list (%d)", isList(species) and #species.rows or 0)
  -- Down to Heracross (#214): page jumps.
  local want
  for i, row in ipairs(species.rows) do if row.label == "Heracross" then want = i end end
  L.U.wait(4)
  if want then
    for _ = 1, 60 do
      if species.index >= want - 9 then break end
      L.U.tap(game, "right"); L.U.wait(3)
    end
  end
  L.U.wait(4)
  L.U.shot(game, L.out .. "/battle-species")
  L.check(pick(game, "Heracross"), "Heracross picked")
  L.check(BattleTest.state.wild.species == "HERACROSS", "the species is Heracross")
  L.check(pick(game, "Level"), "the level page")
  L.U.tap(game, "left"); L.U.wait(3)
  L.U.tap(game, "left"); L.U.wait(3)
  L.U.tap(game, "down"); L.U.wait(3)
  L.U.tap(game, "a"); L.U.wait(8)
  L.check(BattleTest.state.wild.level == 29, "the level: 50 - 20 - 1 = %d", BattleTest.state.wild.level)
  L.check(pick(game, "Shiny") and BattleTest.state.wild.shiny, "shiny on")
  L.U.wait(4)
  L.U.shot(game, L.out .. "/battle-wild-set")
  L.check(pick(game, "Fight"), "Fight")
  L.waitFor("the wild battle", function() return inBattle(game) end, 900)
  screen = inBattle(game)
  if screen then
    local e = screen.battle.enemy
    L.check(e and e.species == "HERACROSS" and e.level == 29 and e.shiny == true,
      "a shiny Heracross Lv 29 (%s Lv %s, shiny %s)", tostring(e and e.species), tostring(e and e.level),
      tostring(e and e.shiny))
    L.U.wait(200)
    L.U.shot(game, L.out .. "/battle-wild-fight")
  end
  finish(game)
  L.check(BattleTest.lastResult == "win", "the wild one won (%s)", tostring(BattleTest.lastResult))
  L.check(save.player.money == 5000, "the money as before after the wild one (%d)", save.player.money)
  L.pass("the debug battles: every trainer row, a boss won and lost, a wild one")
end
