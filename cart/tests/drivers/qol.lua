-- Phase 19's quality of life in the running game (docs/dev/phase19-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/qol.lua
--
-- PR 1, scenes 1-3:
--   1. Cursors with memory: a move picked in one battle is where FIGHT opens
--      in the next; the bag's pocket and row survive a battle's end and a
--      reload.
--   2. The Pokedex's Moves page lists Totodile's level-up moves.
--   3. The stat tags: Swords Dance shows AT up 2 above the player's HUD, a
--      lowered stat on the enemy shows under its HUD.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function shot(game, label) L.U.still(game, L.out .. "/qol-" .. label .. ".png") end

local function battleScreen(game, previous)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle and top ~= previous then screen = top return true end
  end, 600)
  return screen
end

local function toMenu(game, screen)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    if screen.phase == "moves" then L.U.tap(game, "b") return false end
    L.U.tap(game, "a")
    return false
  end, 3000)
  L.U.wait(6)
end

-- Ends a wild battle the player is winning (the enemy at 1 HP).
local function finish(game, screen)
  screen.battle.enemy.hp = 1
  for _ = 1, 3000 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then screen.moveIndex = 4 L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
end

local function wildBattle(game, previous)
  local data = game.data
  local wild = Mon.new(data, "SENTRET", 3, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.hp = wild.maxHp
  L.check(game.world:startBattle({ wild = wild }), "a wild battle starts")
  local screen = battleScreen(game, previous)
  toMenu(game, screen)
  return screen
end

return function(game)
  L.open("qol")
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save
  local Options = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.Options")
  L.check(Options.get(save, "cursorMemory") == true and Options.get(save, "statTags") == true,
    "CURSOR MEMORY and STAT TAGS on by default")

  local lead = Mon.new(data, "TOTODILE", 40)
  lead.moves = {
    { id = "SCRATCH", pp = 35, maxPp = 35 },
    { id = "LEER", pp = 30, maxPp = 30 },
    { id = "SWORDS_DANCE", pp = 30, maxPp = 30 },
    { id = "WATER_GUN", pp = 25, maxPp = 25 },
  }
  lead.item = nil
  lead.hp = lead.maxHp
  save.party = { lead }
  save.inventory = save.inventory or {}
  save.inventory.POTION = 3
  save.inventory.ANTIDOTE = 2
  save.inventory.POKE_BALL = 5

  -- ------------------------------------------------ 1 and 3: FIGHT, the tags
  local screen = wildBattle(game)
  L.U.tap(game, "a")
  L.waitFor("the move list", function() return screen.phase == "moves" end, 120)
  L.check(screen.moveIndex == 1, "the first battle opens FIGHT on the first move")
  L.U.tap(game, "down"); L.U.wait(4)
  L.U.tap(game, "down"); L.U.wait(4)
  L.check(screen.moveIndex == 3, "the cursor on Swords Dance")
  L.U.tap(game, "a")
  toMenu(game, screen)
  local stages = screen.battle.stages
  L.check(stages.player.attack == 2, "Swords Dance: Attack +2 (%s)", tostring(stages.player.attack))
  stages.enemy.defense = -1
  L.U.wait(4)
  shot(game, "3-tags")
  local StatTags = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.ui.StatTags")
  local mine = StatTags.layout("player", stages.player)
  local theirs = StatTags.layout("enemy", stages.enemy)
  L.check(#mine == 1 and mine[1].tag.letters == "AT" and mine[1].tag.stage == 2,
    "the player's tag: AT up 2")
  L.check(#theirs == 1 and theirs[1].tag.letters == "DF" and theirs[1].tag.stage == -1,
    "the enemy's tag: DF down 1")
  L.U.tap(game, "a")
  L.waitFor("the move list again", function() return screen.phase == "moves" end, 120)
  L.check(screen.moveIndex == 3, "FIGHT reopens on Swords Dance in the same battle")
  L.U.tap(game, "b")
  L.U.wait(6)
  -- Off: no tags drawn (the layout is still computed; the draw is skipped).
  Options.set(save, "statTags", false)
  L.U.wait(4)
  shot(game, "3-tags-off")
  Options.set(save, "statTags", true)
  finish(game, screen)

  -- The next battle: FIGHT opens on the remembered move.
  local second = wildBattle(game, screen)
  L.U.tap(game, "a")
  L.waitFor("the move list", function() return second.phase == "moves" end, 120)
  -- The last move used in the first battle was Water Gun (the finish).
  L.check(second.moveIndex == 4, "the next battle opens FIGHT on the last move used, Water Gun (%s)",
    tostring(second.moveIndex))
  shot(game, "1-fight")
  L.U.tap(game, "b"); L.U.wait(6)

  -- The bag: the engine's store is the save's.
  L.check(game.packCursor == nil or game.packCursor == (save.gleamingCursors or {}).pack,
    "the bag's store is the save's (or not made yet)")
  local PackMenu = require("src.ui.gen2.PackMenu")
  local pack = PackMenu.new(game, {})
  L.check(game.packCursor == save.gleamingCursors.pack, "a bag binds the save's store")
  game.packCursor.cursor.ITEM = 2
  game.packCursor.scroll.ITEM = 0
  game.packCursor.pocket = "ITEM"
  pack = nil
  finish(game, second)
  L.check(game.packCursor.pocket == "ITEM" and game.packCursor.cursor.ITEM == 2,
    "the bag's pocket and row survive the battle's end")

  -- Off: the battle clears them as the engine does.
  Options.set(save, "cursorMemory", false)
  local third = wildBattle(game, second)
  L.U.tap(game, "a")
  L.waitFor("the move list", function() return third.phase == "moves" end, 120)
  L.check(third.moveIndex == 1, "off: FIGHT opens on the first move")
  L.U.tap(game, "b"); L.U.wait(6)
  finish(game, third)
  Options.set(save, "cursorMemory", true)

  -- A reload: the save's store comes back.
  pack = PackMenu.new(game, {})
  game.packCursor.cursor.MEDICINE = 2
  game.packCursor.pocket = "MEDICINE"
  local SaveSerializer = require("src.core.SaveSerializer")
  local Save = require("src.core.gen2.Save")
  local snap = SaveSerializer.decode(SaveSerializer.encode(game:snapshotSave()))
  Save.migrate(snap); Save.normalize(snap)
  game.packCursor = nil
  game:continueGame(snap)
  L.U.wait(60)
  L.say("after the reload: store %s, ITEM %s, pocket %s", tostring(game.packCursor),
    tostring(game.packCursor and game.packCursor.cursor.ITEM), tostring(game.packCursor and game.packCursor.pocket))
  pack = PackMenu.new(game, {})
  do
    local inv = {}
    for k, v in pairs(game.save.inventory or {}) do inv[#inv + 1] = k .. "=" .. tostring(v) end
    L.say("the bag's ITEM pocket: %d rows; inventory %s; pocketOf(POTION) %s", #(pack.rows or {}),
      table.concat(inv, " "), tostring(pack:pocketOf("POTION")))
  end
  L.check(pack:pocket().id == "MEDICINE" and pack.index == 2,
    "after a reload the bag opens on the pocket and row it was left on (%s, %s)",
    tostring(pack:pocket().id), tostring(pack.index))
  save = game.save

  -- ------------------------------------------------ 2: the Dex's Moves page
  local dex = require("src.ui.Screens").push(game, "Gen2PokedexMenu", { onClose = function() game.stack:pop() end })
  dex.list.mons[1] = { species = "TOTODILE", form = 1, caught = true }
  dex.cursor = { pos = 0, offset = 0 }
  dex.page, dex.block, dex.dirty = "moves", 0, true
  L.U.wait(10)
  L.check(dex.page == "moves", "the Pokedex's Moves page")
  shot(game, "2-dex-moves")
  local DexMoves = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.ui.DexMoves")
  local rows = DexMoves.rows(data.pokemon.TOTODILE, data.moves)
  local names = {}
  for _, r in ipairs(rows) do names[#names + 1] = r.level .. " " .. r.name end
  L.say("Totodile: %s", table.concat(names, ", "))
  local hasWaterGun = false
  for _, r in ipairs(rows) do if r.name:upper() == "WATER GUN" then hasWaterGun = true end end
  L.check(#rows >= 8 and hasWaterGun, "the Moves page lists Totodile's level-up moves")
  L.U.tap(game, "b"); L.U.wait(6)
  L.check(dex.page == "main", "B: the list")
  L.U.tap(game, "b"); L.U.wait(10)

  L.pass("phase 19's comforts: the cursors, the Dex's moves page, the stat tags")
end
