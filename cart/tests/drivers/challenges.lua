-- Phase 20, PR 7: the challenges in the running game
-- (docs/dev/phase20-plan.md, cart/runtime/challenge/Runs.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/challenges.lua
--
--   1. Monotype Flying: a ball at a wild Sentret is refused and kept; a
--      Pidgey is caught; a Sentret given to the party goes to the PC with
--      its line; the PC does not take it back to the party.
--   2. Solo: the switch list refuses the second Pokemon; the battle is lost
--      when the solo faints with the second one healthy.
--   3. No Items: a Potion is refused against a trainer and used against a
--      wild Pokemon.
--   4. Hardcore: NUZLOCKE and LEVEL CAP read On and do not move on the
--      GLEAMING page; BATTLE STYLE is SET and does not move.
--
-- Stand-ins, all logged: the rows (set as NEW GAME would), the parties,
-- the trainer (a one-Pokemon test trainer), the gift (added as givepoke
-- adds it), Route 29.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "challenges")
local Mon = require("src.battle.gen2.Mon")

local function shot(game, label) L.U.still(game, L.out .. "/challenges-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("challenges")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = cartModule(game, "Options")
  local Runs = cartModule(game, "challenge.Runs")
  local Storage = cartModule(game, "Storage")
  local function mv(id, pp) return { id = id, pp = pp, maxPp = pp } end
  local function mon(species, level, moves)
    local m = Mon.new(data, species, level)
    m.moves = moves or { mv("TACKLE", 35) }
    m.item = nil
    m.hp = m.maxHp
    return m
  end
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)
  save.inventory.POKE_BALL = 10
  save.inventory.MASTER_BALL = 5
  save.inventory.POTION = 5
  L.say("stand-in: Route 29, ten Poke Balls, five Master Balls, five Potions")

  -- Runs a battle: `act(screen)` once at the first menu, then the foe at
  -- 1 HP and the first move until it ends (or `lose`: the lead at 1 HP).
  local function fight(opts, act, lose)
    L.check(game.world:startBattle(opts), "a battle starts")
    local screen
    L.waitFor("the battle", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    local acted = false
    for _ = 1, 6000 do
      local top = game.stack:top()
      if top ~= screen then
        if top == nil or not screen.game then break end
        if top.onDone and tostring(top.screenId or ""):find("Nam") then top.onDone("") else L.U.tap(game, "b") end
      elseif screen.phase == "menu" then
        if act and not acted then
          acted = true
          act(screen)
          L.U.wait(4)
        else
          if lose then
            screen.battle.player.hp = 1
          elseif screen.battle.enemy then
            screen.battle.enemy.hp = 1
          end
          L.U.tap(game, "a"); L.U.wait(4)
          if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
        end
      elseif screen.phase == "ask-nickname" or screen.phase == "learn" or screen.phase == "ask-forget"
          or screen.phase == "choose-forget" then
        L.U.tap(game, "b")
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
      if game.stack:top() == nil and screen.phase == "done" then break end
    end
    L.check(game.stack:top() ~= screen, "the battle ended")
    P.settle(game)
    L.U.wait(20)
    return screen
  end

  -- ------------------------------------------------ 1: Monotype Flying
  Options.set(save, "challenge", "monotype")
  Options.set(save, "challengeType", "FLYING")
  save.gleamingChallenge = nil
  local starter = mon("CYNDAQUIL", 30)
  save.party = { starter }
  L.say("stand-in: CHALLENGE Monotype, TYPE Flying, a Cyndaquil starter")
  L.U.wait(10)
  L.check(starter.gleamingStarter, "the starter marked")
  local refusal, kept
  fight({ wild = Mon.new(data, "SENTRET", 3, { wild = true }) }, function(screen)
    local before = save.inventory.POKE_BALL
    screen:useItem("POKE_BALL")
    refusal = screen.message
    kept = save.inventory.POKE_BALL == before
  end)
  L.check(refusal == Runs.REFUSED_TYPE:format("Flying"), "a ball at Sentret refused (%s)", tostring(refusal))
  L.check(kept, "the ball kept")
  local caught = false
  local screen = fight({ wild = Mon.new(data, "PIDGEY", 3, { wild = true }) }, function(s)
    s:useItem("MASTER_BALL")
    caught = s.message ~= Runs.REFUSED_TYPE:format("Flying")
  end)
  L.check(caught and screen.battle.outcome == "caught", "Pidgey caught (%s)", tostring(screen.battle.outcome))
  local gift = mon("SENTRET", 5)
  table.insert(save.party, gift)
  L.say("stand-in: a Sentret given to the party")
  for _ = 1, 60 do L.U.wait(2) L.U.tap(game, "a") end
  P.settle(game)
  local inParty = false
  for _, m in ipairs(save.party) do if m == gift then inParty = true end end
  L.check(not inParty, "the gift went to the PC")
  local box, slot
  for b = 1, Storage.NUM_BOXES do
    for s = 1, Storage.MONS_PER_BOX do
      if Storage.get(save, { box = b, slot = s }) == gift then box, slot = b, s end
    end
  end
  L.check(box, "it is in box %s", tostring(box))
  local status = Storage.swap(save, { box = box, slot = slot }, { box = 0, slot = 0 }, data)
  L.check(status == Runs.PC_REFUSED:format("Flying"), "the PC keeps it (%s)", tostring(status))
  local pidgeyAt
  for i, m in ipairs(save.party) do if m.species == "PIDGEY" then pidgeyAt = i end end
  L.check(pidgeyAt, "Pidgey in the party")

  -- ------------------------------------------------ 2: Solo
  Options.set(save, "challenge", "solo")
  local solo, second = mon("TOTODILE", 20, { mv("SPLASH", 40) }), mon("PIDGEY", 20)
  save.party = { solo, second }
  L.say("stand-in: CHALLENGE Solo, Totodile and Pidgey")
  local switchRefused
  screen = fight({ wild = Mon.new(data, "RATTATA", 3, { wild = true }) }, function(s)
    s:openParty(false)
    L.U.wait(10)
    local list = game.stack:top()
    list.onChoose(2, second)
    L.U.wait(10)
    switchRefused = list.itemResult and list.itemResult.text or nil
    shot(game, "2-solo-refused")
    for _ = 1, 10 do
      if game.stack:top() == s then break end
      L.U.tap(game, "b"); L.U.wait(6)
    end
  end)
  L.check(switchRefused and switchRefused:find("Solo!", 1, true), "the switch refused (%s)", tostring(switchRefused))
  L.check(solo.gleamingSolo and not second.gleamingSolo, "Totodile is the solo")
  local foe = Mon.new(data, "RATTATA", 30, { wild = true })
  foe.moves = { mv("HYPER_BEAM", 5) }
  screen = fight({ wild = foe }, nil, true)
  L.check(screen.battle.outcome == "lose", "lost when the solo fainted (%s), Pidgey at %d HP",
    tostring(screen.battle.outcome), second.hp or 0)
  for _ = 1, 200 do
    if game.stack:top() == nil and game.world and P.settled and P.settled(game) then break end
    L.U.tap(game, "a"); L.U.wait(4)
  end
  P.settle(game)
  game.world:warpToMapId("ROUTE_29", 50, 8, "down")
  P.settle(game)

  -- ------------------------------------------------ 3: No Items
  Options.set(save, "challenge", "noItems")
  local hurt = mon("TOTODILE", 20, { mv("SPLASH", 40) })
  hurt.hp = math.floor(hurt.maxHp / 2)
  save.party = { hurt }
  L.say("stand-in: CHALLENGE No Items, a hurt Totodile")
  local trainerRefusal
  fight({ trainer = { name = "TEST", class = 33, party = { mon("RATTATA", 3) }, items = {} } }, function(s)
    s:useItem("POTION")
    trainerRefusal = s.message
  end)
  L.check(trainerRefusal == Runs.NO_ITEMS, "a Potion refused against a trainer (%s)", tostring(trainerRefusal))
  hurt.hp = math.floor(hurt.maxHp / 2)
  local wildRefusal, wentOn
  fight({ wild = Mon.new(data, "RATTATA", 3, { wild = true }) }, function(s)
    s:useItem("POTION")
    wildRefusal = s.message == Runs.NO_ITEMS
    wentOn = game.stack:top() ~= s or s.phase ~= "menu"
  end)
  L.check(not wildRefusal, "not against a wild one")
  L.check(wentOn, "the engine's item flow goes on (the target list)")

  -- ------------------------------------------------ 4: Hardcore
  Options.set(save, "challenge", "hardcore")
  save.options = save.options or {}
  save.options.battleStyle = "SHIFT"
  require("src.mods.Runtime").emit("save.loaded", { save = save })
  L.say("stand-in: CHALLENGE Hardcore, BATTLE STYLE SHIFT before")
  L.check(Options.get(save, "nuzlocke") == true and Options.get(save, "levelCap") == true, "NUZLOCKE and LEVEL CAP On")
  L.check(save.options.battleStyle == "SET", "BATTLE STYLE SET (%s)", tostring(save.options.battleStyle))
  local page = Options.pageRows(game)
  for _, r in ipairs(page) do
    if r.id == "gleaming.levelCap" or r.id == "gleaming.challenge" then r.step(game, 1) end
  end
  L.check(Options.get(save, "levelCap") == true and Options.get(save, "challenge") == "hardcore", "the page does not move them")
  local rows = require("src.mods.Runtime").call("ui.options.rows", function(_, r) return r end, game, {
    { key = "battleStyle", values = { "SHIFT", "SET" } } })
  local styleRow = rows and rows[1]
  L.check(styleRow and styleRow.step and styleRow.step(game, 1) and save.options.battleStyle == "SET",
    "the OPTIONS row does not move BATTLE STYLE")

  Options.set(save, "challenge", "off")
  L.pass("the challenges: Monotype's refusals and the PC, Solo's switch and loss, No Items, Hardcore's locks")
end
