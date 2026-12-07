-- Phase 19, PR 2: the snapshots (Snapshot.lua), the autosave (Autosave.lua)
-- and the boss retry (Retry.lua), without LOVE: synthetic worlds, an
-- injected storage, a game whose writeSave fails the test.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Snapshot = require("cart.runtime.Snapshot")
local Autosave = require("cart.runtime.Autosave")
local Retry = require("cart.runtime.Retry")
local Options = require("cart.runtime.Options")
local Scaling = require("cart.runtime.battle.Scaling")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the source
-- The save file is only written by SAVE: neither module reaches writeSave
-- or Save.save.
for _, path in ipairs({ "cart/runtime/Snapshot.lua", "cart/runtime/Autosave.lua", "cart/runtime/Retry.lua" }) do
  local f = assert(io.open(path))
  local src = f:read("*a"); f:close()
  local code = src:gsub("%-%-[^\n]*", "")
  check(not code:find("writeSave", 1, true), path .. " never calls writeSave")
  check(not code:find("Save.save", 1, true), path .. " never calls Save.save")
end

-- ------------------------------------------------------------ settled
local function world(over)
  local w = { map = { id = "ROUTE_29" }, player = { cellX = 5, cellY = 6 } }
  w.busy = function(self) return self.isBusy end
  for k, v in pairs(over or {}) do w[k] = v end
  return w
end
local function game(over, worldOver)
  local stack = { items = {} }
  function stack:top() return self.items[#self.items] end
  function stack:push(x) self.items[#self.items + 1] = x end
  function stack:pop() self.items[#self.items] = nil end
  function stack:clear() self.items = {} end
  local g = { phase = "play", world = world(worldOver), stack = stack,
    save = { player = { name = "GOLD", id = 1234 }, playTime = { hours = 3, minutes = 7 }, meta = { savedAt = 100 } } }
  g.writeSave = function() error("writeSave reached") end
  g.snapshotSave = function(self)
    self.save.position = { map = self.world.map.id, x = self.world.player.cellX, y = self.world.player.cellY }
    return self.save
  end
  for k, v in pairs(over or {}) do g[k] = v end
  return g
end

check(Snapshot.settled(game()), "an idle world is settled")
check(not Snapshot.settled(game({ phase = "boot" })), "not in play")
check(not Snapshot.settled(game(nil, { isBusy = true })), "a script holds the world")
check(not Snapshot.settled(game(nil, { battleActive = true })), "a battle")
check(not Snapshot.settled(game(nil, { pendingWarp = {} })), "a warp")
check(not Snapshot.settled(game(nil, { player = { moving = true } })), "a step under way")
check(not Snapshot.settled(game(nil, { player = { targetX = 3 } })), "a step's target")
local g = game()
g.stack:push({})
check(not Snapshot.settled(g), "a screen over the world")
check(not Snapshot.busy(game(nil, { player = { moving = true } })), "a step alone is not busy")

check(Snapshot.excludedMap("BATTLE_TOWER_1F"), "the Battle Tower excluded")
check(Snapshot.excludedMap("BATTLE_FACTORY_1F"), "the Factory excluded")
check(Snapshot.excludedMap("CART_TRIAL_ISLE_LOBBY"), "Trial Isle excluded")
check(Snapshot.excludedMap("CART_HALL_ROOM"), "the Hall excluded")
check(not Snapshot.excludedMap("ROUTE_29"), "a route is not")

-- ------------------------------------------------------------ stamps
g = game()
local stamp = Snapshot.stamp(g, g.save)
eq(stamp.map, "ROUTE_29", "the stamp's map")
eq(stamp.hours .. ":" .. stamp.minutes, "3:7", "the stamp's play time")
check(type(stamp.time) == "number", "the stamp's time")
check(Snapshot.sameGame(stamp, { player = { name = "GOLD", id = 1234 } }), "the same game")
check(not Snapshot.sameGame(stamp, { player = { name = "GOLD", id = 999 } }), "another trainer ID")
check(not Snapshot.sameGame(stamp, { player = { name = "KRIS", id = 1234 } }), "another name")

-- ------------------------------------------------------------ the autosave
Autosave.state.options = Options
local writes = {}
local storage = {
  write = function(_, gm, key, value)
    writes[#writes + 1] = { key = key, value = value, game = gm }
    return true
  end,
  read = function(_, _gm, key)
    for i = #writes, 1, -1 do
      if writes[i].key == key then return writes[i].value end
    end
    return nil
  end,
}
Autosave.state.mod = { storage = storage }
Autosave.state.next = 1
local GAP = Autosave.GAP
Autosave.GAP = 0  -- the throttle is checked on its own below
g = game()
-- Not settled: nothing written; settled: one write.
Autosave.arm("map")
g.world.isBusy = true
Autosave.step(g)
eq(#writes, 0, "armed, but a script runs: nothing yet")
g.world.isBusy = false
Autosave.step(g)
eq(#writes, 1, "the first settled frame writes")
eq(writes[1].key, "autosave-a", "the first copy")
eq(Autosave.state.armed, nil, "disarmed after the write")
Autosave.step(g)
eq(#writes, 1, "not armed: nothing more")
g.save.money = 1
Autosave.arm("battle")
Autosave.step(g)
eq(writes[2].key, "autosave-b", "the second copy rotates")
g.save.money = 2
Autosave.arm("map")
Autosave.step(g)
eq(writes[3].key, "autosave-a", "and back to the first")
eq(writes[3].value.save.position.x, 5, "the snapshot is the save with the world folded in")
-- The wait gives up.
Autosave.arm("map")
g.world.isBusy = true
for _ = 1, Autosave.WAIT + 1 do Autosave.step(g) end
eq(Autosave.state.armed, nil, "gives up after the wait")
eq(#writes, 3, "and wrote nothing")
g.world.isBusy = false
-- Off, an excluded map: armed, settled, nothing written.
g.save.gleamingOptions = { autosave = false }
Autosave.arm("map")
Autosave.step(g)
eq(#writes, 3, "AUTOSAVE off: nothing written")
g.save.gleamingOptions = nil
g.world.map.id = "BATTLE_TOWER_1F"
Autosave.arm("map")
Autosave.step(g)
eq(#writes, 3, "the Battle Tower: nothing written")
g.world.map.id = "ROUTE_29"

-- A screen closed back to the overworld (the START menu) arms nothing
-- (gpicart, 2026-11-24): only maps and battles autosave.
g.stack:push({})
Autosave.step(g)
eq(#writes, 3, "a menu open: nothing")
g.stack:pop()
g.save.money = 3
Autosave.step(g)
eq(#writes, 3, "the menu closed: nothing either")
eq(Autosave.state.armed, nil, "and nothing armed")
for _ = 1, 10 do Autosave.step(g) end
eq(#writes, 3, "nor later")

-- The audit's M8: nothing written for an unchanged game, and a gap.
Autosave.arm("map")
Autosave.step(g)
eq(#writes, 4, "a map change with the menu's change: a write")
g.save.playTime = { hours = 3, minutes = 9 }
Autosave.arm("battle")
Autosave.step(g)
eq(#writes, 4, "an unchanged game: no write (the play time aside)")
check(Autosave.state.skipped >= 1, "counted as skipped")
Autosave.GAP = GAP
g.save.money = 4
Autosave.arm("map")
Autosave.step(g)
eq(#writes, 4, "a map change within the gap waits")
check(Autosave.state.armed ~= nil, "and stays armed")
for _ = 1, GAP do Autosave.step(g) end
eq(#writes, 5, "written once the gap has passed")
g.save.money = 5
Autosave.arm("battle")
Autosave.step(g)
eq(#writes, 6, "a battle's end does not wait")
g.save.money = 6
Autosave.arm("battle")
Autosave.arm("map")
eq(Autosave.state.armed.reason, "battle", "a battle's moment is not replaced by a map's")
Autosave.step(g)
eq(#writes, 7, "and is written at once")
Autosave.GAP = 0

-- Which copy the title offers.
local older = { stamp = { time = 200, player = "GOLD", id = 1234 }, save = {} }
local newer = { stamp = { time = 300, player = "GOLD", id = 1234 }, save = {} }
eq(Autosave.newest(older, newer), newer, "the newer of two")
eq(Autosave.newest(newer, nil), newer, "one of one")
eq(Autosave.newest(nil, nil), nil, "none")
local slot = { player = { name = "GOLD", id = 1234 }, meta = { savedAt = 250 } }
check(Autosave.offer(newer, slot), "an autosave newer than the save is offered")
check(not Autosave.offer(older, slot), "an older one is not")
-- The Hall of Fame's write stamps only save.savedAt (Save.save).
check(not Autosave.offer(newer, { player = slot.player, meta = { savedAt = 250 }, savedAt = 350 }),
  "a save written later by the Hall of Fame (save.savedAt) wins")
check(not Autosave.offer({ stamp = { time = 300, player = "KRIS", id = 1 }, save = {} }, slot),
  "another game's is not")
local q = Autosave.question({ place = "ROUTE 29", hours = 1, minutes = 5 })
check(q:find("newer", 1, true) and q:find("ROUTE 29\nTime 1:05", 1, true), "the question says where and when")
local Ask = require("cart.runtime.ui.Ask")
eq(#Ask.lines(q), 4, "the question fits the text box's four lines")

-- Reading at the title: addressed by the save's playthrough.
writes = {}
storage.write(nil, nil, "autosave-a", older)
storage.write(nil, nil, "autosave-b", newer)
eq(Autosave.stored({ version = "crystal", meta = { playthroughId = "abc" } }), newer, "the title reads the newer copy")

-- The question screen's input: A on YES, B is NO, UP/DOWN move.
local function press(k) return function(x) return x == k end end
local st = { index = 1 }
eq(Ask.step(st, press("a")), true, "A on YES")
eq(Ask.step(st, press("down")), nil, "DOWN moves")
eq(st.index, 2, "to NO")
eq(Ask.step(st, press("a")), false, "A on NO")
eq(Ask.step({ index = 1 }, press("b")), false, "B is NO")

-- ------------------------------------------------------------ the retry
Retry.state.options = Options
Retry.state.isBoss = Scaling.isBoss
local leader = { trainer = { classId = 4 } }
local battle = { trainer = { classId = 4 } }
local saveOn = { gleamingOptions = { retryBosses = true } }
check(not Retry.eligible(battle, {}, "VIOLET_GYM"), "RETRY BOSSES off by default")
check(Retry.eligible(battle, saveOn, "VIOLET_GYM"), "Falkner (class 4) offers a retry")
check(not Retry.eligible({ trainer = { classId = 27 } }, saveOn, "ROUTE_29"), "RIVAL0 does not")
check(not Retry.eligible({ trainer = { classId = 60 } }, saveOn, "ROUTE_29"), "a plain trainer does not")
check(Retry.eligible({ trainer = { class = "CAP" } }, saveOn, "ROUTE_29", { CAP = { index = 200, boss = true } }),
  "a cart rival that says it is a boss does")
-- In the running game the engine's record has no `boss` (Trainers.record):
-- class 233 by number, classId "LASER"; the cache's class says so.
do
  local engineClasses = { LASER = { id = "LASER", index = 233 } }
  local laserBattle = { trainer = { class = 233, classId = "LASER" } }
  Retry.state.cacheClass = nil
  check(not Retry.eligible(laserBattle, saveOn, "ROUTE_38", engineClasses), "without the cache's class: not a boss")
  Retry.state.cacheClass = function(id) if id == "LASER" then return { index = 233, boss = true } end end
  check(Retry.eligible(laserBattle, saveOn, "ROUTE_38", engineClasses),
    "Laser on Route 38: the cache's class makes him a boss (playtest 2026-11-18)")
  check(not Retry.eligible({ trainer = { class = 60, classId = "YOUNGSTER" } }, saveOn, "ROUTE_38",
    { YOUNGSTER = { index = 60 } }), "a plain trainer by name still does not")
  Retry.state.cacheClass = nil
end
check(not Retry.eligible({ trainer = { classId = 4 }, inBattleTowerBattle = true }, saveOn, "VIOLET_GYM"),
  "never in the Battle Tower")
check(not Retry.eligible({ trainer = { classId = 4 } }, saveOn, "CART_TRIAL_ISLE_ROOM"), "never on Trial Isle")
check(not Retry.eligible({ wild = true }, saveOn, "ROUTE_29"), "never a wild battle")
local _ = leader
check(Retry.eligible({ trainer = { classId = 111 } }, saveOn, "ELMS_LAB"),
  "Prof. Elm (class 111) offers a retry (playtest 2026-11-27)")
check(Retry.eligible({ trainer = { classId = 62 } }, saveOn, "ECRUTEAK_DANCE_THEATER"), "a Kimono Girl does")

-- A can-lose boss battle (Elm's) asks too; "Give up" ends it as the
-- engine's can-lose loss does, a whiteout battle as before.
do
  local RetryCard = require("cart.runtime.ui.RetryCard")
  local push = RetryCard.push
  local answered
  RetryCard.push = function(_, opts) answered = opts.onAnswer end
  local calls = {}
  local Battle = { BATTLETYPE_CANLOSE = 1 }
  function Battle:lostBattle() calls[#calls + 1] = "engine" return true end
  function Battle:printWinLossText() calls[#calls + 1] = "line" end
  function Battle:endBattle(o) calls[#calls + 1] = "end:" .. o end
  local completed = 0
  local BattleState = { completeBattle = function() completed = completed + 1 end }
  local world2 = { map = { id = "ELMS_LAB" } }
  local fake = { save = saveOn, world = world2, data = {} }
  Retry.patch(Battle, BattleState, function() return fake end)
  Retry.state.point, Retry.state.pointMap = "SNAP", "ELMS_LAB"
  local elm = setmetatable({ battleType = 1, save = saveOn, trainer = { classId = 111, lossText = "Elm wins" } },
    { __index = Battle })
  eq(Battle.lostBattle(elm), true, "a can-lose loss to Elm")
  eq(table.concat(calls, ","), "engine", "the engine's own can-lose end, no whiteout")
  check(Retry.state.pending ~= nil, "the retry is on offer")
  elm.outcome = "lose"
  BattleState.completeBattle({ battle = elm, game = fake })
  check(answered ~= nil, "the card asks")
  answered(false)
  eq(completed, 1, "Give up: the battle completes as before")
  calls = {}
  local plain = setmetatable({ battleType = 1, save = saveOn, trainer = { classId = 60 } }, { __index = Battle })
  Battle.lostBattle(plain)
  eq(Retry.state.pending, nil, "a plain can-lose trainer: no retry")
  calls = {}
  local falkner = setmetatable({ battleType = 0, save = saveOn, trainer = { classId = 4, lossText = "x" } },
    { __index = Battle })
  world2.map.id, Retry.state.pointMap = "VIOLET_GYM", "VIOLET_GYM"
  Battle.lostBattle(falkner)
  eq(table.concat(calls, ","), "line,end:lose", "a whiteout boss loss: the line and the end, no whiteout yet")
  check(Retry.state.pending ~= nil, "and the retry on offer")
  local function details(card)
    local out = {}
    for _, d in ipairs(RetryCard.list(card, 1)) do if d.small then out[d.small] = true end end
    return out
  end
  check(details({ canLose = true })["Keep the loss"], "a can-lose card: Give up keeps the loss")
  check(details({})["Black out as usual"], "a whiteout card: Give up blacks out")
  check(not details({ canLose = true })["Black out as usual"], "no blackout promised after a can-lose loss")
  RetryCard.push = push
  Retry.state.point, Retry.state.pointMap, Retry.state.pending = nil, nil, nil
end

-- The point: taken when the world stops being idle, the player on a tile.
local encodes = 0
local encode = Snapshot.encode
Snapshot.encode = function() encodes = encodes + 1 return "SNAP" .. encodes end
g = game()
g.save.gleamingOptions = { retryBosses = true }
Retry.state.wasIdle, Retry.state.point = false, nil
Retry.step(g)
eq(Retry.state.point, nil, "idle: no point yet")
g.world.player.moving = true
Retry.step(g)
eq(encodes, 0, "a step is not a scene")
g.world.player.moving = nil
Retry.step(g)
g.world.isBusy = true
Retry.step(g)
eq(Retry.state.point, "SNAP1", "a script starting takes the point")
eq(Retry.state.pointMap, "ROUTE_29", "on its map")
Retry.step(g)
eq(encodes, 1, "only once while it runs")
g.save.gleamingOptions = nil
Retry.step(g)
eq(Retry.state.point, nil, "off: no point kept")
Snapshot.encode = encode

-- Try again on a step's scene (a coord event: Silver in the Goldenrod
-- Underground, playtest 2026-11-25): back on the trigger cell, the first
-- idle frame asks the cell again, once, so the scene is not walked past.
do
  local coordRuns = 0
  local function coordWorld(over)
    local w = { tryCoordScript = function(self)
      coordRuns = coordRuns + 1
      self.isBusy = true
      return true
    end }
    for k, v in pairs(over or {}) do w[k] = v end
    return w
  end
  g = game(nil, coordWorld({ isBusy = true }))
  g.save.gleamingOptions = { retryBosses = true }
  Retry.state.point, Retry.state.wasIdle = "SNAP", false
  Retry.state.recheck = { map = "ROUTE_29", x = 5, y = 6 }
  Retry.step(g)
  eq(coordRuns, 0, "the fade back in still holds the world: not yet")
  g.world.isBusy = nil
  Retry.step(g)
  eq(coordRuns, 1, "the first idle frame on the trigger cell starts the scene again")
  eq(Retry.state.recheck, nil, "asked once")
  eq(Retry.state.point, "SNAP", "the point before the boss is kept")
  g.world.isBusy = nil
  Retry.step(g)
  eq(coordRuns, 1, "not again")
  -- Somewhere else by then (another map or cell): nothing runs.
  g = game(nil, coordWorld({ player = { cellX = 9, cellY = 6 } }))
  g.save.gleamingOptions = { retryBosses = true }
  Retry.state.recheck = { map = "ROUTE_29", x = 5, y = 6 }
  Retry.step(g)
  eq(coordRuns, 1, "another cell: no scene")
  eq(Retry.state.recheck, nil, "and the ask dropped")
  -- A step under way waits for it to land.
  g = game(nil, coordWorld({ player = { cellX = 5, cellY = 6, moving = true } }))
  g.save.gleamingOptions = { retryBosses = true }
  Retry.state.recheck = { map = "ROUTE_29", x = 5, y = 6 }
  Retry.step(g)
  check(Retry.state.recheck ~= nil and coordRuns == 1, "mid-step: still waiting")
  Retry.state.recheck = nil
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
