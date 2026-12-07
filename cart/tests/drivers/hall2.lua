-- Phase 17, PR 3: Argenta, the Hall Matron (docs/dev/phase17-plan.md;
-- cart/runtime/annex/Brains.lua, Hall.brainFor, Annex.hallBattle).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/hall2.lua
--
-- A Hall streak seeded to 49 on the entered Gengar: the challenge's first
-- battle is the 50th win, Argenta's silver; her picture in the battle's
-- opening (a shot), her line, the silver flag set, the session saved and
-- ended after her; the records sign reads "silver beaten".
--
-- Stand-ins, all logged: the party (a Gengar at L100), the streak, the warp
-- into the annex, the foes 20 levels down (the flow, not the AI, is driven).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "hall2")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("hall2")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local Annex = runtimeModule("Annex")
  local Hall = runtimeModule("annex.Hall")
  local Brains = runtimeModule("annex.Brains")
  local HallTypes = runtimeModule("ui.HallTypes")
  local Items = runtimeModule("Items")
  L.check(Annex and Hall and Brains and HallTypes, "the cart's annex, Hall and brains")
  if not (Annex and Hall and Brains and HallTypes) then return L.fail("no Battle Hall") end
  local Mon = require("src.battle.gen2.Mon")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end

  local classes = game.data.trainers and game.data.trainers.classes or {}
  local class = classes.ARGENTA
  L.check(class and class.name == "Hall Matron" and class.index == 0xEE, "the Hall Matron's class ($EE)")
  L.check(class and classes.AGATHA and class.pic == classes.AGATHA.pic, "on Agatha's picture")

  local mon = K.mon(game.data, "GENGAR", 100, { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" })
  mon.dvs = { attack = 15, defense = 15, speed = 15, special = 15 }
  mon.statExp = { hp = 65535, attack = 65535, defense = 65535, speed = 65535, special = 65535 }
  mon.item = itemId("LIFE_ORB")
  mon.hp = nil
  Mon.refreshStats(mon, game.data)
  game.save.party = { mon }
  K.heal(game)
  L.say("stand-in: a Gengar L100")
  game.save.gleamingBrains = nil
  game.save.gleamingHall = nil
  local s = Hall.state(game.save)
  s.owner = Hall.ownerOf(mon)
  s.streak, s.record = 49, 49
  s.ranks.FIRE = 3
  L.say("stand-in: a Hall streak of 49 on the Gengar, Fire at rank 3")
  P.smartMoves = true
  Annex.state.foeLevel = function(level) return level - 20 end
  L.say("stand-in: the Hall's foes 20 levels down")

  -- The answers: the party menu enters the Gengar, the list picks Fire
  -- before her and B after her; yes to every question.
  local foe, shot = nil, false
  P.input = function(top)
    if top and top.battle and not shot then
      shot = true
      local t = top.battle.trainer or {}
      foe = t.classId or t.class
      L.U.wait(150)
      P.shot(game, "argenta")
    end
    if top and top.cartLabel then
      if top.submenu then return "a" end
      if top.index > 1 then return "up" end
      return "a"
    end
    if top and getmetatable(top) == HallTypes then
      if shot then return "b" end
      local target
      for i, id in ipairs(Hall.TYPES) do if id == "FIRE" then target = i end end
      local tc, tr = HallTypes.place(target)
      local c, r = HallTypes.place(top.index)
      if c ~= tc then return "right" end
      if r ~= tr then return "down" end
      return "a"
    end
    if game.world and game.world.choicebox then return "a" end
  end

  game.world:warpToMapId(Annex.LOBBY, 14, 10, "up"); P.settle(game)
  L.say("stand-in: warped into the annex's lobby")
  local m = P.mark()
  P.nurse(game, 14, 10)
  for _ = 1, 60 do
    P.settle(game)
    if game.world.map.id == Annex.LOBBY and not P.busy(game.world) then break end
  end
  local said = P.joined(P.since(m))
  L.say("the challenge: %s", short(said, 1500))
  s = game.save.gleamingHall or {}
  L.check(foe == "ARGENTA", "the first battle's foe: the Hall Matron (%s)", tostring(foe))
  L.check(said:find("the Hall Matron!", 1, true) ~= nil, "her battle announced")
  L.check(said:find("I am Argenta", 1, true) ~= nil, "her silver greeting")
  L.check(said:find("beat the%s+Hall Matron") and not said:find("{PLAYER}", 1, true),
    "the player's name in the brain's line")
  L.check(Brains.beaten(game.save, "argenta", "silver"), "the silver flag set")
  L.check(not Brains.beaten(game.save, "argenta", "gold"), "not the gold")
  L.check(s.streak == 50 and s.active and s.active.where == "saved", "the 50th win, then saved and ended (%s)",
    tostring(s.streak))
  L.check((s.ranks or {}).FIRE == 4, "her win raised Fire's rank (%s)", tostring((s.ranks or {}).FIRE))

  m = P.mark()
  P.talkAt(game, Annex.AT.records[1], Annex.AT.records[2], "the records")
  P.settle(game)
  local text = P.joined(P.since(m))
  L.say("the records: %s", short(text, 400))
  L.check(text:find("silver beaten", 1, true) ~= nil, "the sign reads the flag")
  Annex.state.foeLevel = nil
  L.pass("Argenta: the Hall Matron at the 50th win, silver, the flag on the sign")
end
