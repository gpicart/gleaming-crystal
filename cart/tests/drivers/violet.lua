-- From Cherrygrove to Route 33 (docs/dev/phase6-plan.md, PR 3): Violet
-- City, Sprout Tower, Falkner in Dark Cave and in his gym, Route 32's Old
-- Rod, Union Cave, and a lost battle's whiteout.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/violet.lua
--
-- 1. cherrygrove.lua's run (the lab, Route 29, Mr. Pokemon, the rival).
-- 2. North on Route 30 and east on Route 31 to Violet City.
-- 3. Sprout Tower to the Elder: the sages, the rival's scene, Elder Li's
--    battle and TM70 Flash.
-- 4. Dark Cave's Violet entrance: Falkner and his Pidgeotto (Polished's
--    Falkner is away from his gym until then; without Flash he sends the
--    player to Sprout Tower).
-- 5. Violet Gym: Falkner's battle, the Zephyr Badge and TM31 Roost.
-- 6. South to Route 32: the Pokemon Center's fishing guru and the Old Rod,
--    the nurse's heal (the map's song comes back after the machine).
-- 7. Union Cave to Route 33.
-- 8. A wild battle lost on Route 33: Polished's line and money loss, the
--    party healed at the spawn.
--
-- Every step is walked with the engine's input and every script on the way
-- is read through with A, as cherrygrove.lua does.  Stand-ins: the starter
-- is cherrygrove.lua's level 20; a repel keeps wild battles out of the
-- walk; a map the walk cannot cross is crossed with a warp, logged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "violet")
local mark, since, busy, inBattle, shot, fight, through, joined, warpCells, walkTo, settle, leave, warpsTo, takeWarp, reachable, climb, goTo, talkAt, npcAt, has
  = P.mark, P.since, P.busy, P.inBattle, P.shot, P.fight, P.through, P.joined, P.warpCells, P.walkTo, P.settle, P.leave, P.warpsTo, P.takeWarp, P.reachable, P.climb, P.goTo, P.talkAt, P.npcAt, P.has
local log, standIns, battleText = P.log, P.standIns, P.battleText

return function(game)
  local resumed = L.resume(game, "violet", W.settle)
  if not resumed then
    VIOLET_CHAIN = true
    dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/cherrygrove.lua")(game)
  end
  L.open("violet")
  if resumed then L.say("from the checkpoint") end
  game.save.repelSteps = 99999

  -- 1b. The Mystery Egg back to Elm (phase 34, PR 4), as a player takes it
  -- after the rival: east by the walk to New Bark, and into the lab, where
  -- the officer's scene runs on the way to Elm and Elm takes the egg.  That scene sets the
  -- event behind Joey and Mikey's battle on Route 30 (1772), which opens
  -- the route's west lane (phase33.md, PR 1).
  if (game.save.inventory or {}).MYSTERY_EGG then
    local bag = {}
    for id, n in pairs(game.save.inventory or {}) do bag[id] = n end
    P.journey(game, "NEW_BARK_TOWN")
    local m = mark()
    goTo(game, "ELMS_LAB")
    -- The officer's scene starts on the first steps in (a coord event), on
    -- the way to Elm.
    talkAt(game, 5, 2, "Elm")
    settle(game)
    local said = joined(since(m))
    L.say("the lab: %s", (said:gsub("\n", " ")):sub(1, 700))
    L.check(said:find("handed", 1, true) ~= nil, "the Mystery Egg handed to Elm")
    L.check(not (game.save.inventory or {}).MYSTERY_EGG, "the egg is out of the bag")
    L.check(game.world.events:get(1772), "the event behind Joey and Mikey's battle is set (1772)")
    m = mark()
    goTo(game, "NEW_BARK_TOWN")
    settle(game)
    local got = {}
    for id, n in pairs(game.save.inventory or {}) do
      if n > (bag[id] or 0) and id ~= "MYSTERY_EGG" then got[#got + 1] = id .. " x" .. (n - (bag[id] or 0)) end
    end
    table.sort(got)
    L.say("on the way out: %s; given: %s", (joined(since(m)):gsub("\n", " ")):sub(1, 300),
      #got > 0 and table.concat(got, ", ") or "nothing")
    P.journey(game, "CHERRYGROVE_CITY")
  end

  -- 2. To Violet City, by Route 30's west lane.
  leave(game, "up", "ROUTE_30")
  L.check(leave(game, "up", "ROUTE_31"), "Route 30 to Route 31 (%s)", game.world.map.id)
  goTo(game, "ROUTE_31_VIOLET_GATE")
  goTo(game, "VIOLET_CITY")
  shot(game, "city")

  -- 3. Sprout Tower.
  goTo(game, "SPROUT_TOWER_1F")
  local TOWER = { SPROUT_TOWER_1F = true, SPROUT_TOWER_2F = true, SPROUT_TOWER_3F = true }
  if not climb(game, "SPROUT_TOWER_3F", TOWER) then goTo(game, "SPROUT_TOWER_3F") end
  -- The rival's scene is the coord event at (9,9) on the way up.
  walkTo(game, 9, 9)
  through(game, "the rival in Sprout Tower")
  local before = #log
  local pages = talkAt(game, 8, 2, "Elder Li")
  shot(game, "elder")
  local li = log[before + 1]
  L.check(li and li.trainer and li.trainer:find("ELDER") ~= nil, "Elder Li battled as ELDER (%s)",
    tostring(li and li.trainer))
  L.check(li and li.outcome == "win", "and lost (%s)", tostring(li and li.outcome))
  L.check(has(game, "TM_FLASH") or has(game, "TM70"), "TM70 Flash is in the bag")

  -- 4. Dark Cave and Falkner.
  TOWER.VIOLET_CITY = true
  if not climb(game, "VIOLET_CITY", TOWER) then goTo(game, "VIOLET_CITY") end
  local gymDoor = (warpsTo(game.world.map.def, "VIOLET_GYM"))[1]
  local _, away = takeWarp(game, gymDoor, "VIOLET_GYM")
  L.check(joined(away):find("Dark Cave", 1, true) ~= nil, "Falkner is away: %s", joined(away):sub(1, 120))
  W.at(game.world, "VIOLET_CITY", nil, nil, "and the gym guy sends the player out")
  goTo(game, "ROUTE_31_VIOLET_GATE")
  goTo(game, "ROUTE_31")
  local m0 = mark()
  goTo(game, "DARK_CAVE_VIOLET_ENTRANCE")
  walkTo(game, 6, 2)
  through(game, "Falkner in Dark Cave")
  local cave = since(m0)
  shot(game, "darkcave")
  L.check(#cave >= 3, "Falkner's scene in Dark Cave ran (%d pages): %s", #cave, joined(cave):sub(1, 160))
  L.check(not joined(cave):find("Sprout Tower"), "with Flash in the bag he does not send the player back")
  local Music = require("src.core.Music")
  L.say("song after the scene: %s (the map's: %s)", tostring(Music.current()), tostring(Music.mapSong()))
  L.check(Music.current() == Music.mapSong(), "RestoreMusic: the cave's song is back after Falkner's scene (%s)",
    tostring(Music.current()))
  goTo(game, "ROUTE_31")
  goTo(game, "ROUTE_31_VIOLET_GATE")
  goTo(game, "VIOLET_CITY")

  -- 5. Falkner's gym.
  goTo(game, "VIOLET_GYM")
  W.at(game.world, "VIOLET_GYM", nil, nil, "the gym lets the player in")
  before = #log
  talkAt(game, 5, 1, "Falkner")
  shot(game, "falkner")
  local falkner
  for i = before + 1, #log do
    if log[i].trainer and log[i].trainer:find("FALKNER") then falkner = log[i] end
  end
  L.check(falkner ~= nil and falkner.outcome == "win", "Falkner battled and lost (%s)",
    tostring(falkner and falkner.outcome))
  local badges = game.save.player.badges or {}
  L.check(badges.ZEPHYR or badges[1], "the Zephyr Badge")
  L.check(has(game, "TM_ROOST") or has(game, "TM31"), "TM31 Roost is in the bag")

  -- 6. Route 32 and its Pokemon Center.
  local exit = game.world.map.def.warps[1]
  walkTo(game, exit.x, exit.y - 1)
  W.through(game, "down", 3)
  settle(game)
  -- Elm's call on the way out of the gym sends the player to his aide in
  -- Violet's Pokemon Center (phase 31: without the egg, Route 32's coord
  -- event turned the player back some 30 times before the walk gave up).
  goTo(game, "VIOLET_POKECENTER_1F")
  local partyBefore = #game.save.party
  local aide = talkAt(game, 10, 2, "Elm's aide")
  settle(game)
  local egg = game.save.party[#game.save.party]
  L.check(#game.save.party == partyBefore + 1 and egg and (egg.egg or egg.isEgg),
    "Elm's aide hands over the Mystery Egg's news and an egg (%s)", joined(aide):sub(1, 160))
  goTo(game, "VIOLET_CITY")
  if not leave(game, "down", "ROUTE_32") then
    P.standIn("VIOLET_CITY to ROUTE_32 by warp")
    game.world:warpToMapId("ROUTE_32", 6, 4, "down"); settle(game)
  end
  goTo(game, "ROUTE_32_POKECENTER_1F")
  local guru = talkAt(game, 3, 4, "the fishing guru")
  L.check(has(game, "OLD_ROD"), "the Old Rod from the fishing guru")
  -- The nurse's heal: SaveMusic, MUSIC_NONE, the machine, RestoreMusic.
  game.save.party[1].hp = 1
  -- pc_nurse_event 5, 1: across the counter, from (5,3) facing up.
  walkTo(game, 5, 3)
  game.world.player.facing = "up"
  W.step(game, "up", true)
  L.U.tap(game, "a")
  L.U.wait(10)
  through(game, "the nurse")
  L.U.wait(30)
  local party = game.save.party[1]
  L.check(party.hp == (party.stats and party.stats.hp or party.maxHp or party.hp), "the nurse healed the party (%s HP)",
    tostring(party.hp))
  local song = Music.current and Music.current()
  L.check(song ~= nil and song ~= 0 and song ~= "MUSIC_NONE", "the Pokemon Center's song is back after the heal (%s)",
    tostring(song))
  goTo(game, "ROUTE_32")

  -- 7. Union Cave to Route 33.
  goTo(game, "UNION_CAVE_1F")
  shot(game, "unioncave")
  goTo(game, "ROUTE_33")
  shot(game, "route33")

  -- 8. A lost wild battle.
  local money = 3000
  game.save.player.money = money
  P.standIn("¥3000 and a lone Pidgey L2 at 1 HP for a lost battle (the party given back after)")
  local weak = Mon.new(game.data, "PIDGEY", 2)
  weak.hp = 1
  local keep = game.save.party
  game.save.party = { weak }
  for k in pairs(battleText) do battleText[k] = nil end
  -- The battle: a wild Rattata, through the engine's startBattle (the walk
  -- through the grass is items2.lua's and route29.lua's).
  game.world:startBattle({ wild = Mon.new(game.data, "RATTATA", 8, { wild = true }) })
  L.waitFor("the wild battle", function() return inBattle(game) ~= nil end, 600)
  L.say("OK a wild battle on Route 33")
  local lost = through(game, "the lost battle")
  local said = table.concat(battleText, " / ")
  L.say("battle lines: %s", (said:gsub("\n", " ")))
  local want = 16 * 2
  L.check(said:find("panicked", 1, true) and said:find("¥" .. want, 1, true),
    "Polished's line: panicked and dropped ¥%d", want)
  L.check(game.save.player.money == money - want, "the money lost is Polished's (%d left, want %d)",
    game.save.player.money, money - want)
  L.check(game.save.party[1].hp > 1, "the party is healed (%d HP)", game.save.party[1].hp)
  L.say("after the whiteout: %s", game.world.map.id)
  shot(game, "whiteout")
  game.save.party = keep

  -- 9. Lyra's catching lesson, as Route 29's catchtutorial starts it.
  local name, mom = game.save.player.name, game.save.mom and game.save.mom.name
  for k in pairs(battleText) do battleText[k] = nil end
  local pidgey = game.data.pokemon.PIDGEY
  -- What the VM's `catchtutorial` does around the battle: the auto input
  -- armed, then the battle.
  if game.autoInput then game.autoInput:start("CATCH_TUTORIAL", game.input) end
  game.world:startCatchTutorial({ species = pidgey.index or pidgey.dexNumber or pidgey.id, level = 5 })
  L.waitFor("the lesson's battle", function() return inBattle(game) ~= nil end, 600)
  -- The lesson plays itself (auto input): no presses from the driver.
  local lb = inBattle(game).battle
  local emit = lb.emit
  lb.emit = function(self, ev, ...)
    if type(ev) == "table" and type(ev.text) == "string" then battleText[#battleText + 1] = ev.text end
    return emit(self, ev, ...)
  end
  local asLyra = false
  -- The lesson's screens over the battle (its bag, its text) carry
  -- `battle = true`, which P.inBattle does not count: the lesson is on
  -- while the top screen has any battle at all.
  local function lessonOn()
    local top = game.stack:top()
    return top and top.battle and true or false
  end
  -- Her pack: the one RIGHT press of the lesson's input must land on the
  -- balls (an empty HELD ITEMS held the lesson there for good).
  local pockets = {}
  for i = 1, 6000 do
    if not lessonOn() then break end
    if game.save.player.name == "Lyra" then asLyra = true end
    local top = game.stack:top()
    local pocket = top and top.tutorial and top.pocket and top:pocket()
    if pocket and pockets[#pockets] ~= pocket.id then pockets[#pockets + 1] = pocket.id end
    -- The press and the pick come within a frame or two: the pocket the
    -- pack closes on is read when it closes.
    if pocket and not top.driverWatched then
      top.driverWatched = true
      for _, key in ipairs({ "onChoose", "onClose" }) do
        local fn = top[key]
        if fn then
          top[key] = function(...)
            local at = top:pocket().id
            if pockets[#pockets] ~= at then pockets[#pockets + 1] = at end
            return fn(...)
          end
        end
      end
    end
    if i == 200 or i == 900 then shot(game, "lesson" .. i) end
    L.U.wait(1)
  end
  L.check(not lessonOn(), "the lesson plays itself to the end")
  L.check(pockets[#pockets] == "BALL", "Lyra's pack crosses to the balls (%s)", table.concat(pockets, " > "))
  if game.autoInput then game.autoInput:stop(game.input) end
  through(game, "after Lyra's lesson")
  local lesson = table.concat(battleText, " / ")
  L.say("lesson lines: %s", (lesson:gsub("\n", " ")))
  L.check(asLyra and not lesson:find("DUDE", 1, true), "the lesson is Lyra's (the trainer's name during it)")
  L.check(game.save.player.name == name, "the player's name is back (%s)", tostring(game.save.player.name))
  L.check((game.save.mom and game.save.mom.name) == mom, "Mom keeps her name (%s)",
    tostring(game.save.mom and game.save.mom.name))

  for _, entry in ipairs(log) do
    L.say("fought: %s: %s (%s) -> %s", entry.label, tostring(entry.trainer), entry.party, entry.outcome)
  end
  L.say("stand-ins: %d%s", #standIns, #standIns > 0 and (": " .. table.concat(standIns, "; ")) or "")
  L.saveCheckpoint(game, "azalea-start")
  if AZALEA_CHAIN then L.say("OK Violet to Route 33, on to Azalea") return end
  L.pass("Violet to Route 33: Sprout Tower, Falkner, the Old Rod, Union Cave and Polished's whiteout")
end
