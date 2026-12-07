-- Polished's battle texts in the running game (docs/dev/phase5-plan.md,
-- PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/texts.lua
--
-- A wild battle from the bedroom's world: the menu reads Fight / <PK><MN> /
-- Bag / Run, the opening line is "A wild ...", the foe is "Foe ...", Swords
-- Dance "rose sharply", Screech "harshly fell", the foe faints as "The foe
-- ...", and the experience line is Polished's.  Polished's third stage
-- ("drastically", "severely") is asked of the engine's stage message
-- directly.  Each line is screenshotted once it has typed out.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Effects = require("src.battle.gen2.Effects")

local function flat(s) return (tostring(s or ""):gsub("[\n\v\f]", " ")) end

return function(game)
  L.open("texts")
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save

  -- The catalog itself.
  -- v0.4.7 prints the menu, the foe's prefix and the stat names from the
  -- ROM's labels (RomTextFixes.CODE).
  local rom = data.text or {}
  local function r(label) return tostring(rom[label]) end
  L.check(r("BattleMenuHeader.Text#1") == "Fight" and r("BattleMenuHeader.Text#3") == "Bag"
    and r("BattleMenuHeader.Text#4") == "Run",
    "the menu's labels are Polished's (%s, %s, %s)", r("BattleMenuHeader.Text#1"), r("BattleMenuHeader.Text#3"),
    r("BattleMenuHeader.Text#4"))
  L.check(r("EnemyText") == "Foe ", "the foe's prefix is Foe (%q)", r("EnemyText"))
  L.check(r("StatNames#4") == "Sp.Atk", "the stat names are Polished's (%s)", r("StatNames#4"))
  local drastic = Effects.stageMessage(data, "CYNDAQUIL", "attack", 3)
  L.say("third stage up: %s", flat(drastic))
  L.check(drastic:find("drastically", 1, true) ~= nil, "three stages up rise drastically")
  local severe = Effects.stageMessage(data, "Foe PIDGEY", "defense", -3)
  L.say("third stage down: %s", flat(severe))
  L.check(severe:find("severely", 1, true) ~= nil, "three stages down fall severely")
  L.check(Effects.stageMessage(data, "CYNDAQUIL", "attack", 2):find("sharply", 1, true) ~= nil,
    "two stages still rise sharply")

  -- Phase 36, PR 1: the learn-move question, the plurals and the lines only
  -- Polished's own callers print, through the engine's functions as the
  -- running game has them (the registry, the cart's wraps).
  do
    local BattleState = require("src.ui.gen2.BattleState")
    local PackMenu = require("src.ui.gen2.PackMenu")
    local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
    local Battle = require("src.battle.gen2.Battle")
    local Strings = require("src.core.Strings")
    local ask = BattleState.rom({ romData = function() return data end }, "_AskForgetMoveText",
      "Cyndaquil", "Ember", "Cyndaquil", "Ember")
    L.say("ask forget: %s", flat(ask))
    L.check(ask:find("wants to learn", 1, true) and select(2, ask:gsub("Ember", "")) == 2
      and not ask:find("for%sCyndaquil"), "the battle's learn question is Polished's (%s)", flat(ask))
    local field = Strings("%s is\ntrying to learn\v%s.\fBut %s\ncan't learn more\vthan four moves.\fDelete an older\nmove to make room\vfor %s?",
      "Cyndaquil", "Ember", "Cyndaquil", "Ember")
    L.say("field ask forget: %s", flat(field))
    L.check(field:find("wants to learn", 1, true) and field:find("for%sEmber%?$") ~= nil,
      "the field's learn question is Polished's (%s)", flat(field))
    local pack = { game = game }
    local toss = PackMenu.romText(pack, "_AskQuantityThrowAwayText", 3, "Potion")
    local threw = PackMenu.romText(pack, "_ThrewAwayText", "Potion")
    local one = PackMenu.romText(pack, "_AskQuantityThrowAwayText", 1, "Potion")
    L.say("toss: %s / %s / %s", flat(toss), flat(threw), flat(one))
    L.check(toss:find("Potions?", 1, true) and threw:find("Potions.", 1, true) and one:find("Potion?", 1, true)
      and not (toss .. threw .. one):find("(s)", 1, true), "the pack's toss counts its plural")
    local pc = { data = data }
    local withdrew = table.concat(ItemPcMenu.romLines(pc, "_PlayersPCWithdrewItemsText", 2, "Berry"), " ")
    local how = table.concat(ItemPcMenu.romLines(pc, "_ItemsTossOutHowManyText", "Berry"), " ")
    L.say("item PC: %s / %s", withdrew, how)
    L.check(withdrew:find("Berries", 1, true) and how:find("Berries", 1, true),
      "the item PC's lines count their plural")
    local hits = { data = data }
    local h1, h3 = Battle.hitTimesText(hits, nil, 1), Battle.hitTimesText(hits, nil, 3)
    L.say("hits: %s / %s", flat(h1), flat(h3))
    L.check(h1:find("Hit 1 time!", 1, true) and h3:find("Hit 3 times!", 1, true), "Hit 1 time, Hit 3 times")
    for _, label in ipairs({ "GymStatue_CityGymText", "ContestResults_ConsolationPrizeText",
        "BattleText_UserRecoveredPPUsing" }) do
      L.check(not tostring(rom[label]):find("POKéMON GYM", 1, true) and not tostring(rom[label]):find("BERRY", 1, true)
        and not tostring(rom[label]):find("recovered PP using", 1, true), "%s is Polished's (%s)", label, flat(rom[label]))
    end
  end

  local lead = Mon.new(data, "CYNDAQUIL", 30)
  lead.moves = { { id = "SWORDS_DANCE", pp = 30, maxPp = 30 } }
  lead.item = nil
  save.party = { lead }
  local wild = Mon.new(data, "PIDGEY", 5, { wild = true })
  wild.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
  wild.item = nil
  L.check(world:startBattle({ wild = wild }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)

  local function settle()
    L.U.wait(3)
    for _ = 1, 400 do
      if screen.typer and screen.typedText == screen.message and screen.typer:done() then break end
      L.U.wait(1)
    end
  end

  -- Taps through the battle until each wanted line has shown, with `move`
  -- as the player's only move while it runs.
  local seen = {}
  local function watch(move, wants, budget)
    if move then screen.battle.player.moves = { { id = move, pp = 30, maxPp = 30 } } end
    local line = ""
    for _ = 1, budget or 2500 do
      if game.stack:top() ~= screen then break end
      line = screen.message and tostring(screen.message) or ""
      for key, pattern in pairs(wants) do
        if not seen[key] and flat(line):find(pattern) then
          seen[key] = line
          settle()
          L.U.still(game, L.out .. "/texts-" .. key .. ".png")
          L.say("%s: %s", key, flat(line))
        end
      end
      local done = true
      for key in pairs(wants) do if not seen[key] then done = false end end
      if done then return end
      if screen.phase == "menu" then
        if not seen.menu then
          seen.menu = true
          L.U.wait(10)
          L.U.still(game, L.out .. "/texts-menu.png")
          local labels = screen:menuLabels()
          L.say("menu: %s", table.concat(labels, " / "))
          L.check(labels[1] == "Fight" and labels[3] == "Bag" and labels[4] == "Run",
            "the battle menu reads Fight / <PK><MN> / Bag / Run")
        end
        L.U.tap(game, "a")
        L.U.wait(3)
        if screen.phase == "moves" then L.U.tap(game, "a") end
      else
        L.U.tap(game, "a")
      end
      L.U.wait(1)
    end
    for key in pairs(wants) do
      if not seen[key] then L.say("watch for %s ran out; last line: %s (phase %s)", key, flat(line), tostring(screen.phase)) end
    end
  end

  watch("SWORDS_DANCE", {
    appeared = "^A wild ", foe_used = "^Foe [%w%p]+ used ", sharply = "rose sharply!",
  })
  -- Screech can miss, and the foe's Sand Attack makes misses likelier, so
  -- this watch gets a longer budget than the default.
  watch("SCREECH", { harshly = "harshly fell!" }, 8000)
  -- Then end it: the foe faints and the experience comes in.
  watch("TACKLE", {}, 1)
  screen.battle.enemy.hp = 1
  watch("TACKLE", { fainted = "^The foe [%w%p]+ fainted!", exp = "gained [%d]+ Exp%.Points!" })
  for key, why in pairs({
    appeared = "the opening line is WildPokemonAppearedText",
    foe_used = "the foe's used-move line opens on Foe",
    sharply = "Swords Dance rose sharply",
    harshly = "Screech harshly fell",
    fainted = "the foe fainted as The foe",
    exp = "the experience line is Polished's",
  }) do
    L.check(seen[key] ~= nil, "%s: %s", why, flat(seen[key]))
  end
  for _ = 1, 900 do
    if game.stack:top() ~= screen then break end
    L.U.tap(game, "a")
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.pass("the battle speaks like Polished")
end
