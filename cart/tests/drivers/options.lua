-- Phase 12, PR 1: the options (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/options.lua
--
-- NEW GAME opens on Polished's play style screen: the intro text, the rows
-- (Natures, EV gain, Experience gain, Perfect stats, then the cart's),
-- SELECT's description from the ROM, every row changed, START out to Elm's
-- speech, and on to the bedroom.  The save carries save.gleamingOptions;
-- the stat formula reads them (perfect stats); OPTIONS has a GLEAMING row
-- whose menu (phase 27: GUIDE, RULES, EXP, MODES, COMFORT, each row with a
-- description) changes EXP SHARE and SHINY ODDS (Always: the next wild mon is
-- shiny); a save written and read back keeps them.  Since the options plan
-- (docs/dev/options-plan.md) the GLEAMING level is gone: Guide and the
-- four pages are the first rows of OPTIONS, under "Gleaming".
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local function shot(game, label) L.U.shot(game, L.out .. "/options-" .. label .. ".png") end

local OakSpeech = require("src.ui.gen2.OakSpeech")
local NamingScreen = require("src.ui.gen2.NamingScreen")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("options")
  L.game = game
  L.U.wait(30)
  local PlayStyle = runtimeModule("ui.PlayStyle")
  local Options = runtimeModule("runtime.Options")
  local PhotoMenu = runtimeModule("PhotoMenu")
  L.check(PlayStyle and Options and PhotoMenu, "the cart's play style screen and options are loaded")

  -- 1. NEW GAME: the play style screen comes first.
  game:showMainMenu()
  L.U.wait(20)
  game:newGame()
  local screen
  L.waitFor("the play style screen", function()
    local top = game.stack:top()
    if getmetatable(top) == PlayStyle then screen = top return true end
  end, 600)
  L.U.wait(20)
  shot(game, "1-intro")
  L.check(screen.message ~= nil, "it opens on the intro text")
  L.say("intro: %s / %s", tostring(screen.message[1][1]), tostring(screen.message[1][2]))
  L.check(tostring(screen.message[1][1]):find("Please choose how", 1, true) ~= nil, "Please choose how...")
  while screen.message do L.U.tap(game, "a") L.U.wait(4) end
  L.U.wait(10)
  shot(game, "2-rows")
  local page = screen.pages[1]
  local labels = {}
  for _, slot in ipairs(page) do labels[#labels + 1] = slot.row and slot.row.label or "-" end
  L.say("rows: %s", table.concat(labels, ", "))
  L.check(labels[1] == "Natures" and labels[2] == "EV gain" and labels[3] == "Experience gain"
    and labels[4] == "Perfect stats", "Polished's four rows first")
  L.check(labels[5] == "Difficulty" and labels[6] == "Exp. Share" and labels[7] == "Exp. rate",
    "then the cart's, in one list (options plan, PR 2)")
  local OptionsView = runtimeModule("ui.OptionsView")
  local first = OptionsView.model(screen)
  L.check(first.title == "Play style" and first.footer.default == "SELECT: more",
    "drawn as OPTIONS: the bar, SELECT: more")
  local save = game.save
  L.check(Options.get(save, "natures") == true and Options.get(save, "evs") == "modern"
    and Options.get(save, "exp") == "old" and Options.get(save, "perfectStats") == false,
    "Polished's defaults")

  -- SELECT on Experience gain: the ROM's description.
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4)
  L.check(screen.index == 3, "the cursor on Experience gain")
  L.U.tap(game, "select") L.U.wait(10)
  shot(game, "3-description")
  L.check(screen.message ~= nil, "SELECT prints a description")
  L.say("description: %s / %s", tostring(screen.message[1][1]), tostring(screen.message[1][2]))
  while screen.message do L.U.tap(game, "a") L.U.wait(4) end

  -- Every row changed: Natures No, EV gain All, Experience New, Perfect
  -- stats Yes, Difficulty Hard, Exp. Share Gen 6, then further down the
  -- list Exp. rate 75% and Level scaling Bosses.
  L.U.tap(game, "up") L.U.wait(4) L.U.tap(game, "up") L.U.wait(4)
  L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "a") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "left") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "right") L.U.wait(4)
  L.U.wait(10)
  shot(game, "4-changed")
  L.check(Options.get(save, "levelScaling") == (Options.get(save, "difficulty") == "normal" and "off" or "all"),
    "Level scaling follows Difficulty: %s on %s", tostring(Options.get(save, "levelScaling")),
    tostring(Options.get(save, "difficulty")))
  L.check(Options.get(save, "natures") == false, "Natures: No")
  L.check(Options.get(save, "evs") == "classic", "EV gain: All (%s)", tostring(Options.get(save, "evs")))
  L.check(Options.get(save, "exp") == "new", "Experience gain: New (A steps)")
  L.check(Options.get(save, "perfectStats") == true, "Perfect stats: Yes (left wraps)")
  -- One step right from the run's difficulty (DRIVER_DIFFICULTY, Normal by
  -- default; phase 34, PR 3: the Hard report run starts on Hard).
  do
    local values = Options.BY_KEY.difficulty.values
    local start = os.getenv("DRIVER_DIFFICULTY")
    if not start or start == "" then start = "normal" end
    local at = 1
    for i, v in ipairs(values) do if v == start then at = i end end
    local want = values[at % #values + 1]
    L.check(Options.get(save, "difficulty") == want, "Difficulty: one step right from %s, %s (%s)", start, want,
      tostring(Options.get(save, "difficulty")))
  end
  L.check(Options.get(save, "expShare") == "gen6", "Exp. Share: Gen 6")
  -- The list scrolls on: Exp. rate and Level scaling under Exp. Share;
  -- up from the top wraps to the last row.
  L.U.tap(game, "down") L.U.wait(4)
  L.check(screen.index == 7, "the cursor on Exp. rate")
  L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "right") L.U.wait(10)
  shot(game, "4b-scrolled")
  L.check((screen.cartScroll or 0) > 0, "the list scrolled (%s px)", tostring(screen.cartScroll))
  for _ = 1, 7 do L.U.tap(game, "up") L.U.wait(4) end
  L.check(screen.index == 1, "back on Natures")
  L.U.tap(game, "up") L.U.wait(4)
  L.check(screen.index == #screen.pages[1], "up from the top wraps to the last row (%d)", screen.index)
  L.check(Options.get(save, "expRate") == 75, "Exp. rate: 75%%")
  -- Level scaling follows Difficulty until set by hand (ai-trainers-
  -- difficulty plan, PR 5): All on Hard and Ultra, so one step right is
  -- Off; from Normal's Off it is Bosses.
  do
    local want = Options.get(save, "difficulty") == "normal" and "bosses" or "off"
    L.check(Options.get(save, "levelScaling") == want,
      "Level scaling: one step right from Difficulty's default, %s (%s)",
      want, tostring(Options.get(save, "levelScaling")))
  end
  L.U.tap(game, "start") L.U.wait(10)
  L.check(game.stack:top() ~= screen, "START leaves")

  -- 2. Elm's speech, to the bedroom.
  local seen = false
  for frame = 1, 20000 do
    local top = game.stack:top()
    local mt = top and getmetatable(top)
    local speech
    for i = #game.stack.states, 1, -1 do
      if getmetatable(game.stack.states[i]) == OakSpeech then speech = game.stack.states[i] break end
    end
    if speech then seen = true elseif seen then break end
    if mt == PhotoMenu then
      L.U.tap(game, "a")
    elseif mt == NamingScreen then
      L.U.tap(game, "start") L.U.wait(8) L.U.tap(game, "a")
    elseif frame % 6 == 0 then
      L.U.tap(game, "a")
    end
    L.U.wait(1)
  end
  for _ = 1, 600 do
    if game.world and game.world.map and not game.world.textbox then break end
    L.U.wait(2)
  end
  L.U.wait(30)
  save = game.save
  L.check(game.world.map.id == "PLAYERS_HOUSE_2F", "the bedroom (%s)", tostring(game.world.map.id))
  L.check(type(save.gleamingOptions) == "table", "the save carries gleamingOptions")
  L.check(Options.get(save, "exp") == "new" and Options.get(save, "expShare") == "gen6",
    "and the choices (exp %s, share %s)", tostring(Options.get(save, "exp")), tostring(Options.get(save, "expShare")))

  -- 3. The stat formula reads them: perfect stats and no natures.
  local Mon = require("src.battle.gen2.Mon")
  local m = Mon.new(game.data, "PIDGEY", 50, { wild = true })
  m.dvs.attack, m.dvs.hp = 0, 0
  local Stats = runtimeModule("runtime.battle.Stats")
  local perfect = Stats.calc(game.data.pokemon.PIDGEY.baseStats, m.dvs, 50, m.statExp)
  Options.set(save, "perfectStats", false)
  local plain = Stats.calc(game.data.pokemon.PIDGEY.baseStats, m.dvs, 50, m.statExp)
  L.say("Pidgey L50 attack: %d with perfect stats, %d with DV 0", perfect.attack, plain.attack)
  L.check(perfect.attack > plain.attack, "perfect stats read DV 15")
  Options.set(save, "perfectStats", true)

  -- 4. OPTIONS (docs/dev/options-plan.md): one list in sections, the
  -- Gleaming rows first (Guide and the four pages), then the engine's, Back
  -- last; every screen drawn by the cart's view.
  game:showOptions()
  L.U.wait(10)
  local menu = game.stack:top()
  L.check(OptionsView ~= nil, "the cart's OPTIONS view is loaded")
  local ids = {}
  for _, r in ipairs(menu:visible()) do ids[#ids + 1] = tostring(r.id) end
  L.say("top level: %s", table.concat(ids, ", "))
  local cartFirst = "^gleaming%.guide,gleaming%.rules,gleaming%.exp,gleaming%.modes,gleaming%.comfort,"
  L.check(table.concat(ids, ","):find(cartFirst) ~= nil,
    "the Gleaming section first: Guide, Rules, Exp., Modes, Comfort")
  L.check(ids[#ids] == "cancel", "Back last")
  local heads = {}
  for _, p in ipairs(OptionsView.places(menu)) do if p.header then heads[#heads + 1] = p.header end end
  L.say("sections: %s", table.concat(heads, ", "))
  L.check(heads[1] == "Gleaming" and heads[2] == "System", "the Gleaming and System headers")
  L.check(not table.concat(ids, ","):find("gleaming,", 1, true), "no GLEAMING level")
  L.check(menu.index == 1, "the cursor on Guide")
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4)
  L.U.wait(6)
  shot(game, "5-options")
  local model = OptionsView.model(menu)
  L.check(model.title == "Options" and model.footer.lines[1] ~= nil, "the bar and the Exp. page's description")
  -- Down to the System rows: the scroll follows, the picked row whole.
  for _ = 1, 3 do L.U.tap(game, "down") L.U.wait(4) end
  L.U.wait(6)
  shot(game, "5b-system")
  L.check(menu:row().id == "group.speed", "down onto Speed (%s)", tostring(menu:row().id))
  L.U.tap(game, "down") L.U.wait(4)
  L.check(menu:row().id == "controls" and (menu.cartScroll or 0) > 0, "on Controls the list scrolls (%s px)",
    tostring(menu.cartScroll))
  for _ = 1, 4 do L.U.tap(game, "up") L.U.wait(4) end
  L.check(menu.index == 3 and menu:row().id == "gleaming.exp", "back up on Exp.")
  -- The engine's page: Speed, with the cart's bar and rows.
  for _ = 1, 3 do L.U.tap(game, "down") L.U.wait(4) end
  L.U.tap(game, "a") L.U.wait(10)
  local speed = game.stack:top()
  L.check(speed ~= menu and speed.sub and speed.cartTitle == "Speed", "A on Speed opens its page (%s)",
    tostring(speed.cartTitle))
  shot(game, "5c-speed")
  L.U.tap(game, "b") L.U.wait(6)
  L.check(game.stack:top() == menu, "B back to OPTIONS")
  for _ = 1, 5 do L.U.tap(game, "up") L.U.wait(4) end
  L.check(menu.index == 1, "back on Guide (%d)", menu.index)
  local function rowLabels(shown)
    local out = {}
    for _, r in ipairs(shown:visible()) do out[#out + 1] = tostring(r.label) end
    return table.concat(out, ", ")
  end
  L.check(menu:row().desc and menu:row().desc:find("Gleaming", 1, true), "the GUIDE row's description")
  -- The GUIDE from the options, and back.
  L.U.tap(game, "a") L.U.wait(10)
  L.check(game.stack:top().screenId == "GleamingGuide", "A on GUIDE opens the guide")
  L.U.tap(game, "b") L.U.wait(10)
  L.check(game.stack:top() == menu, "B back to OPTIONS")
  -- EXP: EXP SHARE Gen 6 -> Reduced.
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(10)
  local exp = game.stack:top()
  L.say("EXP: %s", rowLabels(exp))
  L.check(rowLabels(exp) == "Exp. Share, Exp. rate, Back", "EXP: EXP SHARE and EXP RATE (MOVESETS is on RULES)")
  L.check(exp.cartTitle == "Exp.", "the page's title on the bar")
  L.check(exp:row().desc ~= nil, "EXP SHARE's description")
  L.U.tap(game, "right") L.U.wait(4)
  shot(game, "7-exp")
  L.check(Options.get(save, "expShare") == "gen6reduced", "EXP SHARE now REDUCED")
  L.U.tap(game, "b") L.U.wait(6)
  -- MODES: the run's rows, locked.
  L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(10)
  local modes = game.stack:top()
  L.say("MODES: %s", rowLabels(modes))
  L.check(rowLabels(modes):find("^Casual, Rematch, Day length, Nuzlocke, Randomizer, Starter, Challenge") ~= nil,
    "MODES: CASUAL, REMATCH, DAY LENGTH, then the run's rows")
  -- Phase 30: CASUAL comes first and is not locked; REMATCH next; DAY
  -- LENGTH (the game clock, PR 4) changes mid-game; NUZLOCKE is three down.
  L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "right") L.U.wait(4)
  L.check(Options.get(save, "dayLength") == 180, "DAY LENGTH: right from 72 MIN is 3 H (%s)",
    tostring(Options.get(save, "dayLength")))
  shot(game, "8a-day-length")
  L.U.tap(game, "left") L.U.wait(4)
  L.check(Options.get(save, "dayLength") == 72, "and left is 72 MIN again")
  L.U.tap(game, "down") L.U.wait(4)
  local nuz = Options.get(save, "nuzlocke")
  L.U.tap(game, "right") L.U.wait(4)
  L.check(Options.get(save, "nuzlocke") == nuz, "NUZLOCKE does not move on MODES")
  local lockModel = OptionsView.model(modes)
  L.check(lockModel.items[4].kind == "locked", "NUZLOCKE drawn locked")
  shot(game, "8-modes")
  L.U.tap(game, "b") L.U.wait(6)
  -- COMFORT: SHINY ODDS Default <- Always.
  L.U.tap(game, "down") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(10)
  local comfort = game.stack:top()
  L.say("COMFORT: %s", rowLabels(comfort))
  L.check(comfort:row().label == "Shiny odds", "COMFORT starts with SHINY ODDS")
  L.U.tap(game, "left") L.U.wait(4)
  L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4) L.U.tap(game, "down") L.U.wait(4)
  L.U.wait(6)
  shot(game, "9-comfort")
  -- CHEAP IMPROVEMENTS (docs/dev/tutor-master-plan.md, PR 2): the row and
  -- its description, Off.
  -- (Down to it, whatever rows a later PR added above it: the row's place
  -- is not what this checks.)
  for _ = 1, 20 do
    if comfort:row().label == "Cheap improvements" then break end
    L.U.tap(game, "down") L.U.wait(4)
  end
  L.U.wait(6)
  L.check(comfort:row().label == "Cheap improvements", "COMFORT has CHEAP IMPROVEMENTS (%s)",
    tostring(comfort:row().label))
  L.check(Options.get(save, "cheapImprovements") == false, "Off by default")
  shot(game, "9b-cheap-improvements")
  L.check(Options.get(save, "shinyOdds") == "always", "SHINY ODDS now ALWAYS")
  L.U.tap(game, "b") L.U.wait(6)
  L.U.tap(game, "b") L.U.wait(10)
  L.check(game.stack:top() ~= menu and game.stack:top() ~= comfort, "out of OPTIONS")

  -- 5. SHINY ODDS Always: every rolled mon is shiny.
  local all = true
  for _ = 1, 5 do
    local w = Mon.new(game.data, "SENTRET", 3, { wild = true })
    if not (w.dvs and w.dvs.shiny) then all = false end
  end
  L.check(all, "SHINY ODDS Always: five wild Sentret, all shiny")
  Options.set(save, "shinyOdds", "default")

  -- 6. The Pokedex: SELECT on an entry swaps the picture to shiny with the
  -- Shiny Charm, and does nothing without it.
  -- Polished's own Pokedex (ui/Pokedex.lua) reads the Charm when it opens.
  local Screens = require("src.ui.Screens")
  local function openDex()
    local dex = Screens.push(game, "Gen2PokedexMenu", { onClose = function() game.stack:pop() end })
    dex.list.mons[1] = { species = "PIDGEY", form = 1, caught = true }
    dex.cursor = { pos = 0, offset = 0 }
    dex.page, dex.dirty = "info", true
    L.U.wait(10)
    return dex
  end
  local function closeDex(dex)
    L.U.tap(game, "b") L.U.wait(4) L.U.tap(game, "b") L.U.wait(10)
    if game.stack:top() == dex then game.stack:pop() end
  end
  local charm = save.inventory and save.inventory.SHINY_CHARM
  if save.inventory then save.inventory.SHINY_CHARM = nil end
  local dex = openDex()
  L.U.tap(game, "select") L.U.wait(6)
  L.check(not dex.shiny and dex.page == "info", "Pokedex: SELECT without the Charm does nothing")
  closeDex(dex)
  save.inventory = save.inventory or {}
  save.inventory.SHINY_CHARM = 1
  dex = openDex()
  shot(game, "10-dex-normal")
  L.U.tap(game, "select") L.U.wait(6)
  shot(game, "11-dex-shiny")
  L.check(dex.shiny == true and dex.page == "info", "Pokedex: SELECT with the Charm shows the shiny colours")
  L.U.tap(game, "select") L.U.wait(6)
  L.check(not dex.shiny, "and SELECT again the normal ones")
  save.inventory.SHINY_CHARM = charm
  closeDex(dex)

  -- 7. The options survive a save and a load.
  L.saveCheckpoint(game, "options-test")
  save.gleamingOptions = nil
  L.loadCheckpoint(game, "options-test")
  local loaded = game.save
  L.check(Options.get(loaded, "exp") == "new" and Options.get(loaded, "expShare") == "gen6reduced"
    and Options.get(loaded, "natures") == false, "a reloaded save keeps its options")

  -- 8. Phase 22, PR 1: RIDE MUSIC.  On, the bike plays its song and the
  -- surf asks for its own; Off, neither, and the map's song stays.
  local Music = require("src.core.Music")
  local world = game.world
  L.check(Options.get(loaded, "rideMusic") == true, "RIDE MUSIC is On by default")
  local before = Music.current()
  L.check(world:playBikeMusic() == true and Music.current() == "Music_Bicycle",
    "RIDE MUSIC On: the bike's song (%s)", tostring(Music.current()))
  L.check(Music.special(game.data, "surf") ~= nil, "RIDE MUSIC On: the surf has its song")
  if world.playMapMusic then world:playMapMusic() end
  L.U.wait(4)
  Options.set(loaded, "rideMusic", false)
  local mapSong = Music.current()
  L.check(world:playBikeMusic() == false and Music.current() == mapSong,
    "RIDE MUSIC Off: the bike keeps the map's song (%s, was %s)", tostring(Music.current()), tostring(before))
  L.check(Music.special(game.data, "surf") == nil, "RIDE MUSIC Off: no surf song")
  Options.set(loaded, "rideMusic", true)

  -- 9. Phase 24, PR 1: CATCH RATE, Off by default, right after RIDE MUSIC on
  -- the GLEAMING page; its three values (the bag's marks: balls.lua).
  L.check(Options.get(loaded, "catchRate") == "off", "CATCH RATE is Off by default")
  local after
  for i, row in ipairs(Options.ROWS) do
    if row.key == "rideMusic" then after = Options.ROWS[i + 1] and Options.ROWS[i + 1].key end
  end
  L.check(after == "catchRate" and Options.BY_KEY.catchRate.page, "CATCH RATE follows RIDE MUSIC on the page (%s)",
    tostring(after))
  for _, v in ipairs({ "marks", "percent", "off" }) do
    Options.set(loaded, "catchRate", v)
    L.check(Options.get(loaded, "catchRate") == v, "CATCH RATE %s", v)
  end

  L.pass("the options: the play style screen, the save, the stat settings, the Gleaming section and its pages, the " ..
    "GUIDE, RIDE MUSIC, CATCH RATE")
end
