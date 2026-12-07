-- Phase 17, PR 5: the Battle Arcade's roulette and Dahlia
-- (docs/dev/phase17-plan.md; cart/runtime/ui/ArcadeBoard.lua, the
-- boards in annex/Arcade.lua, Dahlia in annex/Brains.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/arcade2.lua
--
-- An Arcade streak seeded to 14 (the third challenge): before each of the
-- seven battles the board, its cursor stopped with A on a panel the
-- driver likes (a shot of the first board); the panel's line; the seventh
-- opponent is Dahlia, silver, her picture in the battle's opening (a
-- shot); the silver flag set, the PP Max, and the records sign reads it.
--
-- Stand-ins, all logged: the party (a Gengar, a Lapras and a Snorlax at
-- L100), the streak, the warp into the annex, the foes 20 levels down (the
-- flow, not the AI, is driven).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "arcade2")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("arcade2")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local Annex = runtimeModule("Annex")
  local Arcade = runtimeModule("annex.Arcade")
  local Brains = runtimeModule("annex.Brains")
  local ArcadeBoard = runtimeModule("ui.ArcadeBoard")
  local T = runtimeModule("TowerChallenge")
  local Items = runtimeModule("Items")
  L.check(Annex and Arcade and Brains and ArcadeBoard and T, "the cart's annex, Arcade, brains and board")
  if not (Annex and Arcade and Brains and ArcadeBoard and T) then return L.fail("no Battle Arcade") end
  local Mon = require("src.battle.gen2.Mon")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (game.save.inventory or {})[itemId(id)] or 0 end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end

  local classes = game.data.trainers and game.data.trainers.classes or {}
  local class = classes.DAHLIA
  L.check(class and class.name == "Arcade Star" and class.index == 0xEF, "the Arcade Star's class ($EF)")
  L.check(class and classes.KIMONO_GIRL and class.pic == classes.KIMONO_GIRL.pic, "on the Kimono Girl's picture")

  local list = {
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" }, "LIFE_ORB" },
    { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" }, "LEFTOVERS" },
    { "SNORLAX", { "BODY_SLAM", "EARTHQUAKE", "CRUNCH", "REST" }, "CHESTO_BERRY" },
  }
  game.save.party = {}
  for i, m in ipairs(list) do
    local mon = K.mon(game.data, m[1], 100, m[2])
    mon.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
    mon.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
    mon.item = itemId(m[3])
    mon.hp = nil
    Mon.refreshStats(mon, game.data)
    game.save.party[i] = mon
  end
  K.heal(game)
  L.say("stand-in: a Gengar, a Lapras and a Snorlax L100")
  game.save.gleamingBrains = nil
  game.save.gleamingArcade = { streak = 14, record = 14 }
  L.say("stand-in: an Arcade streak of 14 (the third challenge)")
  P.smartMoves = true
  Annex.state.panels = nil
  Annex.state.foeLevel = function(level) return level - 20 end
  L.say("stand-in: the Arcade's foes 20 levels down")

  -- The driver stops the roulette on a panel that does not hurt its side
  -- (not SWAP, not one that is bad for the player).
  local function liked(id)
    local p = Arcade.panel(id)
    return p and p.effect ~= "SWAP" and Arcade.lean(p) ~= "bad"
  end
  local WANT = { 1, 2, 3 }
  local boards, landed, foes, shotBattle = 0, {}, {}, false
  P.input = function(top)
    if top and top.cartLabel then
      if top.submenu then return "a" end
      for n, slot in ipairs(WANT) do
        if top.cartLabel(slot, top.party[slot]) ~= T.LABELS[n] then
          if top.index < slot then return "down" end
          if top.index > slot then return "up" end
          return "a"
        end
      end
      return "a"
    end
    if top and getmetatable(top) == ArcadeBoard then
      if top.stopped then return "select" end
      if not top.seen then
        top.seen = true
        boards = boards + 1
        if boards == 1 then
          L.U.wait(40)
          P.shot(game, "board")
          L.say("the first board: speed %d, %s", top.speed, table.concat(top.board, " "))
        end
      end
      if liked(top.board[top.index]) then
        landed[#landed + 1] = top.board[top.index]
        return "a"
      end
      return "select"
    end
    if top and top.battle then
      local b = top.battle.battle or top.battle
      local t = b.trainer or {}
      if not foes[b] then
        foes[b] = true
        foes[#foes + 1] = t.classId or t.class
        if (t.classId or t.class) == "DAHLIA" and not shotBattle then
          shotBattle = true
          L.U.wait(150)
          P.shot(game, "dahlia")
        end
      end
    end
    if game.world and game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("Save and end", 1, true) then return "b" end
      return "a"
    end
  end

  game.world:warpToMapId(Annex.LOBBY, 18, 10, "up"); P.settle(game)
  L.say("stand-in: warped into the annex's lobby")
  if game.writeSave then game:writeSave() end
  local m = P.mark()
  P.nurse(game, 18, 10)
  for _ = 1, 80 do
    P.settle(game)
    if game.world.map.id == Annex.LOBBY and not P.busy(game.world) then break end
  end
  local said = P.joined(P.since(m))
  L.say("the challenge: %s", short(said, 2500))
  L.say("landed on: %s; foes: %s", table.concat(landed, ", "), table.concat(foes, ", "))
  local s = game.save.gleamingArcade or {}
  L.check(boards == 7, "the board before each of the seven battles (%d)", boards)
  L.check(#landed == 7, "stopped seven times (%d)", #landed)
  L.check(said:find("roulette stops", 1, true) ~= nil, "the panel's line")
  L.check(foes[7] == "DAHLIA", "the seventh foe: the Arcade Star (%s)", tostring(foes[7]))
  L.check(said:find("I'm Dahlia", 1, true) ~= nil, "her silver greeting")
  L.check(said:find("beat the%s+Arcade Star") ~= nil, "the player beat her")
  L.check(Brains.beaten(game.save, "dahlia", "silver"), "the silver flag set")
  L.check(s.streak == 21 and s.active == nil, "the challenge won: a streak of 21 (%s)", tostring(s.streak))
  L.check(count("PP_MAX") >= 1, "the PP Max")

  m = P.mark()
  P.talkAt(game, Annex.AT.records[1], Annex.AT.records[2], "the records")
  P.settle(game)
  local text = P.joined(P.since(m))
  L.say("the records: %s", short(text, 500))
  L.check(text:find("Arcade Star:%s+silver beaten") ~= nil, "the sign reads her flag")
  Annex.state.foeLevel = nil
  L.pass("the Arcade's roulette and Dahlia: seven boards stopped, the Arcade Star silver, the flag on the sign")
end
