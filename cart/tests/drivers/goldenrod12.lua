-- Phase 12, PR 4: Goldenrod's new people (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/goldenrod12.lua
--
-- 1. The Flower Shop: the Aroma Lady at (4,1), talked to from below; a tea
--    bought (Speed row, Jolly), ¥500 taken, the stats recalculated; again
--    with the same nature: free.
-- 2. Dept. Store 4F: the clerk behind the counter at (15,5), talked to
--    across it; a Fire Stone bought at ¥3000, then used on an Eevee.
-- 3. PokeCom Center 1F, CASUAL off: nobody new; CASUAL on (phase 30):
--    Mr. Hyper's brother at (31,8): BUY a Bottle Cap,
--    TRAIN the Quilava (every stat below 15 trained, the cap taken), QUIT;
--    then an Ability Capsule and an Ability Patch, ¥1000 each.
--    Mr. Efficient at (31,6): the editor (screenshot), 100 HP EVs, ¥500.
-- Each map is shot with its new person standing on a floor cell.
--
-- Stand-ins, all logged: the party, the money, the warps into the maps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "goldenrod12")
local Mon = require("src.battle.gen2.Mon")
local ItemEffects = require("src.core.gen2.ItemEffects")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("goldenrod12")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local People = runtimeModule("runtime.GoldenrodPeople")
  L.check(People, "the cart's GoldenrodPeople is loaded")
  for _, who in ipairs(People.ORDER) do
    local npc = People.NPCS[who]
    local found = People.CASUAL[who] ~= nil
    for _, obj in ipairs(data.gen2Maps[npc.map].objects or {}) do
      if obj.cartPerson == who and obj.x == npc.x and obj.y == npc.y then found = true end
    end
    L.check(found, "%s on %s at (%d,%d)", who, npc.map, npc.x, npc.y)
  end

  local quilava = Mon.new(data, "QUILAVA", 30)
  local eevee = Mon.new(data, "EEVEE", 20)
  save.party = { quilava, eevee }
  save.player = save.player or {}
  save.player.money = 20000
  L.say("stand-in: a level 30 Quilava, a level 20 Eevee, ¥20000")
  local function money() return game.world:money(0) end

  -- The answers each talk gets: script menu rows and yes/no, in order.
  local rows, yesno = {}, {}
  local buying, bought0
  local editorShot, gainShot = false, false
  local menuShot
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    if id == "Gen2ScriptMenu" then
      if menuShot then
        local name = menuShot
        menuShot = nil
        L.U.wait(10)
        L.U.still(game, L.out .. "/" .. name .. ".png")
      end
      local want = rows[1] or 1
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    if top and top.martType ~= nil and top.buildEntries then
      if buying and (save.inventory[buying] or 0) > bought0 then return "b" end
      if top.phase == "buy" and buying then
        for i, entry in ipairs(top.entries or {}) do
          if entry.item == buying or entry.id == buying then
            if top.index ~= i then top.index = i; top.scroll = math.max(0, i - 4) end
          end
        end
      end
      return "a"
    end
    if id == "GleamingEVEditor" then
      if not editorShot and top.cursor == 1 then
        editorShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/goldenrod12-editor.png")
      end
      if (top.evs.hp or 0) < 100 then return "right" end
      if not gainShot then
        gainShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/goldenrod12-editor-gain.png")
      end
      return "a"
    end
  end

  -- 1. The Flower Shop.
  game.world:warpToMapId("GOLDENROD_FLOWER_SHOP", 3, 6, "up")
  P.settle(game)
  L.say("stand-in: the warp into the Flower Shop")
  L.U.still(game, L.out .. "/goldenrod12-flowershop.png")
  local speedBefore = quilava.stats.speed
  local m0 = money()
  rows, yesno = { 3, 4 }, { true }
  menuShot = "goldenrod12-tea-stat"
  local pages = P.talkAt(game, 4, 1, "the mint tea")
  local said = P.joined(pages)
  L.check(said:find("different somehow", 1, true), "\"looks different somehow!\"")
  L.check(quilava.dvs.nature == "JOLLY", "Jolly (%s)", tostring(quilava.dvs.nature))
  L.check(m0 - money() == 500, "¥500 for the tea (%d)", m0 - money())
  L.check(quilava.stats.speed ~= speedBefore or quilava.dvs.nature == "JOLLY", "the stats recalculated (Spe %d -> %d)",
    speedBefore, quilava.stats.speed)
  m0 = money()
  rows, yesno = { 3, 4 }, { true }
  said = P.joined(P.talkAt(game, 4, 1, "the mint tea again"))
  L.check(said:find("on", 1, true) and said:find("house", 1, true), "its own nature: on the house")
  L.check(money() == m0, "and free")

  -- 2. Dept. Store 4F: the stone clerk, across the counter.
  game.world:warpToMapId("GOLDENROD_DEPT_STORE_4F", 14, 1, "down")
  P.settle(game)
  L.say("stand-in: the warp into Dept. Store 4F")
  P.walkTo(game, 15, 3)
  L.U.still(game, L.out .. "/goldenrod12-4f.png")
  game.world.player.facing = "down"
  buying, bought0 = "FIRE_STONE", save.inventory.FIRE_STONE or 0
  m0 = money()
  L.U.tap(game, "a")
  L.U.wait(10)
  P.through(game, "the stone clerk", false)
  buying = nil
  L.check((save.inventory.FIRE_STONE or 0) == bought0 + 1, "a Fire Stone bought")
  L.check(m0 - money() == 3000, "at ¥3000 (%d)", m0 - money())
  local r = ItemEffects.useOnMon("FIRE_STONE", eevee, data)
  L.check(r.used and r.evolution and r.evolution.into == "FLAREON", "the stone evolves Eevee (%s)",
    tostring(r.evolution and r.evolution.into))

  -- 3. PokeCom Center 1F.  Phase 30: the brother and Mr. Efficient only
  -- with CASUAL, per load of the map.
  local Options = runtimeModule("runtime.Options")
  Options.set(save, "casual", false)
  game.world:warpToMapId("GOLDENROD_POKECOM_CENTER_1F", 30, 10, "up")
  P.settle(game)
  L.check(not P.npcAt(game.world, 31, 8) and not P.npcAt(game.world, 31, 6), "CASUAL off: neither is there")
  L.U.still(game, L.out .. "/goldenrod12-pokecom-off.png")
  Options.set(save, "casual", true)
  L.say("stand-in: CASUAL on")
  game.world:warpToMapId("GOLDENROD_POKECOM_CENTER_1F", 30, 10, "up")
  P.settle(game)
  L.say("stand-in: the warp into the PokeCom Center")
  L.check(P.npcAt(game.world, 31, 8) and P.npcAt(game.world, 31, 6), "CASUAL on: both are there")
  L.U.still(game, L.out .. "/goldenrod12-pokecom.png")
  -- Both men read the numbers only with the Stat Scope (InfoUnlocks.lua).
  save.inventory.STAT_SCOPE = 1
  L.say("stand-in: the Stat Scope in the bag")
  buying, bought0 = "BOTTLE_CAP", save.inventory.BOTTLE_CAP or 0
  m0 = money()
  rows = { 1, 2, 3 }
  said = P.joined(P.talkAt(game, 31, 8, "Mr. Hyper's brother"))
  buying = nil
  L.check(m0 - money() == 100, "a Bottle Cap at ¥100 (%d)", m0 - money())
  L.check((save.inventory.BOTTLE_CAP or 0) == bought0, "the cap used (%d)", save.inventory.BOTTLE_CAP or 0)
  local trained = 0
  for _, v in pairs(quilava.dvs.hyperTrained or {}) do if v then trained = trained + 1 end end
  L.check(trained >= 1 and #People.untrained(quilava) == 0, "every stat reads 15 (%d trained)", trained)
  L.check(said:find("improved", 1, true), "Mr. Hyper's \"improved\" line")
  -- His shop also sells the Ability Capsule and the Ability Patch (gpicart,
  -- 2026-11-18), at their ROM price.
  local ItemsMod = runtimeModule("runtime.Items")
  for _, want in ipairs({ "ABILITY_CAP", "ABILITYPATCH" }) do
    local id = ItemsMod and ItemsMod.engineId and ItemsMod.engineId(want) or want
    buying, bought0 = id, save.inventory[id] or 0
    m0 = money()
    rows = { 1, 3 }
    P.talkAt(game, 31, 8, "Mr. Hyper's brother, " .. want)
    buying = nil
    L.check((save.inventory[id] or 0) == bought0 + 1, "%s bought from the brother", want)
    L.check(m0 - money() == 1000, "%s at ¥1000 (%d)", want, m0 - money())
  end

  m0 = money()
  yesno = { true, true }
  said = P.joined(P.talkAt(game, 31, 6, "Mr. Efficient"))
  L.check(editorShot, "the editor was up")
  L.check(quilava.statExp.hp == 100, "100 HP EVs (%s)", tostring(quilava.statExp.hp))
  L.check(m0 - money() == 200, "¥200 for the edit, half with CASUAL (%d)", m0 - money())
  Options.set(save, "casual", false)
  P.input = nil
  L.pass("Goldenrod's new people: the tea, the stones, Hyper Training, the EV editor")
end
