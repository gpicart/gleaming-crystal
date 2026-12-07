-- Phase 11, PR 3: Polished's new game (docs/dev/phase11-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/newgame.lua
--
-- The main menu's rows; NEW GAME: the clock, Elm with Glaceon, the photo
-- menu (Crys, the third photo), "So this is you?", the naming screen (ended
-- empty: the default name), Elm's last lines, the shrink, and the bedroom
-- with Crys on the map.  The clock is one card (last-screens-plan.md, PR 3):
-- A on the hour goes to the minutes, B on the minutes back, no yes/no; Mom's
-- weekday wheel the same card.  Captures of each beat go to SHOT_DIR, to compare
-- with the ROM's.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function shot(game, label) L.U.shot(game, L.out .. "/newgame-" .. label .. ".png") end

local MainMenu = require("src.ui.gen2.MainMenu")
local OakSpeech = require("src.ui.gen2.OakSpeech")
local InitClock = require("src.ui.gen2.InitClock")
local NamingScreen = require("src.ui.gen2.NamingScreen")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("newgame")
  L.game = game
  L.U.wait(30)
  local PhotoMenu = runtimeModule("PhotoMenu")
  -- Phase 12: the play style screen comes first; START takes the defaults.
  local PlayStyle = runtimeModule("ui.PlayStyle")
  L.check(PhotoMenu ~= nil, "the cart's photo menu is loaded")
  -- Playtest bug (2026-11-16): the clock screen crashed on 17:00-20:59,
  -- Polished's EVE, which the engine's period word did not know.
  for hour = 0, 23 do
    local ok, text = pcall(InitClock.oclockString, hour, game.data)
    L.check(ok, "the clock reads hour %d (%s)", hour, tostring(text))
  end
  L.check(InitClock.oclockString(18, game.data):find("^EVE 6"), "18:00 reads EVE 6 (%s)",
    InitClock.oclockString(18, game.data))

  -- 1. The main menu's rows.
  game:showMainMenu()
  L.U.wait(20)
  local menu = game.stack:top()
  L.check(getmetatable(menu) == MainMenu, "the main menu")
  local labels = {}
  for _, item in ipairs(menu.list and menu.list.items or {}) do labels[#labels + 1] = tostring(item.label) end
  L.say("main menu: %s", table.concat(labels, ", "))
  local joined = table.concat(labels, ",")
  L.check(joined:find("New Game", 1, true) and joined:find("Options", 1, true), "Polished's rows (%s)", joined)
  shot(game, "1-main-menu")

  -- 2. NEW GAME, beat by beat.
  game:newGame()
  local seen, beats, lastId, n = {}, {}, nil, 0
  local photoShots, choseCrys, saidYes, named = 0, false, false, false
  for frame = 1, 20000 do
    local top = game.stack:top()
    local mt = top and getmetatable(top)
    local speech
    for i = #game.stack.states, 1, -1 do
      local s = game.stack.states[i]
      if getmetatable(s) == OakSpeech then speech = s break end
    end
    if speech then seen.speech = true seen.answers = speech.answers elseif seen.speech then break end
    local step = speech and speech.steps and speech.steps[speech.step]
    if step and step.id ~= lastId then
      lastId = step.id
      beats[#beats + 1] = step.id
      L.U.wait(50)
      n = n + 1
      shot(game, ("2-%02d-%s"):format(n, step.id))
      local c = speech.picColors
      L.say("beat %s: pic %s, colours %s", step.id, tostring(speech.pic),
        c and c[2] and (c[2][1] .. "," .. c[2][2] .. "," .. c[2][3]) or "none")
    end
    if PlayStyle and mt == PlayStyle then
      if not seen.playStyle then
        seen.playStyle = true
        while top.message do L.U.tap(game, "a") L.U.wait(4) end
        L.U.wait(10)
        shot(game, "2-00-play-style")
      end
      L.U.tap(game, "start")
    elseif mt == InitClock then
      seen.clockPhases = seen.clockPhases or {}
      seen.clockPhases[top.phase] = true
      if top.phase == "hour" and not seen.clockShot then
        seen.clockShot = true
        L.waitFor("the question typed", function() return top.typer and top.typer:done() end, 600)
        L.U.wait(20) shot(game, "1b-clock-hour")
        L.U.tap(game, "up") L.U.wait(4)
        L.check(top.hour == 11, "up: the hour moves (%d)", top.hour)
        L.U.tap(game, "a") L.U.wait(4)
        L.check(top.phase == "minute", "A on the hour: straight to the minutes (%s)", top.phase)
        L.waitFor("the question typed", function() return top.typer and top.typer:done() end, 600)
        L.U.tap(game, "up") L.U.wait(4)
        L.U.wait(20) shot(game, "1c-clock-minute")
        L.U.tap(game, "b") L.U.wait(4)
        L.check(top.phase == "hour", "B on the minutes: back to the hour (%s)", top.phase)
        L.waitFor("the question typed", function() return top.typer and top.typer:done() end, 600)
        L.U.tap(game, "a") L.U.wait(4)
      elseif frame % 6 == 0 then
        L.U.tap(game, "a")
      end
    elseif mt == PhotoMenu then
      if photoShots == 0 then
        L.U.wait(10) shot(game, "3-photo") photoShots = 1
        L.U.tap(game, "right") L.U.wait(8) L.U.tap(game, "right") L.U.wait(8)
        shot(game, "3-photo-crys")
        choseCrys = top.index == 3
      end
      L.U.tap(game, "a")
    elseif mt == NamingScreen then
      L.U.wait(20) shot(game, "4-naming")
      L.U.tap(game, "start") L.U.wait(8) L.U.tap(game, "a")
      named = true
    elseif (function()
      for _, st in ipairs(game.stack.states) do if st.choice then return true end end
    end)() then
      L.U.wait(20)
      if not saidYes then shot(game, "3-so-this-is-you") end
      saidYes = true
      L.U.tap(game, "a")
    else
      if frame % 6 == 0 then L.U.tap(game, "a") end
    end
    L.U.wait(1)
  end
  L.say("beats: %s", table.concat(beats, " > "))
  L.check(choseCrys, "the third photo is Crys's")
  L.check(saidYes, "\"So this is you?\" asked")
  L.check(seen.answers and seen.answers.gender == "enby", "and answered Yes (%s)",
    tostring(seen.answers and seen.answers.gender))
  L.check(named, "the naming screen")
  L.check(seen.playStyle, "the play style screen came first")
  local phases = {}
  for k in pairs(seen.clockPhases or {}) do phases[#phases + 1] = k end
  table.sort(phases)
  L.say("clock phases: %s", table.concat(phases, ","))
  local cp = seen.clockPhases or {}
  L.check(seen.clockShot and not cp["confirm-hour"] and not cp["confirm-minute"],
    "the clock: one card, no yes/no rounds")
  local Clock = require("src.core.gen2.Clock")
  L.check(Clock.hour(game.save) == 11, "the time Elm was given is kept (%s)", tostring(Clock.hour(game.save)))

  -- 3. The bedroom, as Crys.
  for _ = 1, 600 do
    if game.world and game.world.map and not game.world.textbox then break end
    L.U.wait(2)
  end
  L.U.wait(60)
  local save = game.save
  L.say("player: %s, %s", tostring(save.player.name), tostring(save.player.gender))
  L.check(save.player.gender == "enby", "the save's player is the third (%s)", tostring(save.player.gender))
  L.check(save.player.name == "Crys", "the default name Crys (%s)", tostring(save.player.name))
  L.check(game.world.map.id == "PLAYERS_HOUSE_2F", "the bedroom (%s)", tostring(game.world.map.id))
  local sprite = game.world.player and (game.world.player.spriteId or game.world.player.sprite)
  L.say("player sprite: %s", tostring(sprite))
  shot(game, "5-bedroom")

  -- 3b. Mom's weekday wheel on the clock's card (last-screens-plan.md,
  -- decision 4): up a day, A ends it, no yes/no.
  local picked
  L.check(game.world:setDayOfWeek(function(day) picked = day end), "Mom's weekday wheel opens")
  L.U.wait(10)
  local wheel = game.stack:top()
  L.check(getmetatable(wheel) == InitClock and wheel.mode == "day", "the wheel is up")
  L.U.wait(20)
  shot(game, "5b-weekday")
  L.U.tap(game, "up") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(10)
  L.check(picked == 1, "A takes the day at once (%s)", tostring(picked))
  L.check(game.stack:top() ~= wheel, "and the wheel is gone")
  L.U.wait(30)

  -- 4. Crys in a battle: Polished's back pic, in JACKY's colours.
  local Mon = require("src.battle.gen2.Mon")
  local lead = Mon.new(game.data, "CYNDAQUIL", 10)
  game.save.party = { lead }
  L.say("stand-in: a Cyndaquil L10, a wild Pidgey")
  L.check(game.world:startBattle({ wild = Mon.new(game.data, "PIDGEY", 3) }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.U.wait(30)
  shot(game, "6-battle")
  L.say("back pic: %s", tostring(screen.playerBackPath))
  L.check(tostring(screen.playerBackPath):find("crys_back", 1, true) ~= nil, "Crys's back pic (%s)",
    tostring(screen.playerBackPath))
  local Palettes = require("src.world.gen2.Palettes")
  local want = Palettes.trainerColors(game.data.gen2Palettes, "JACKY")
  local got = screen:cachedTrainerColors("PLAYER")
  L.check(want and got and got[2][1] == want[2][1] and got[2][2] == want[2][2], "in Crys's colours")
  for _ = 1, 30 do
    if screen.phase == "menu" then break end
    L.U.tap(game, "a") L.U.wait(10)
  end
  shot(game, "7-battle-menu")

  L.pass("Polished's new game: the menu, Elm, the photo, the name, the bedroom")
end
