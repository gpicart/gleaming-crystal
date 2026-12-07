-- Phase 17, PR 2: the Battle Hall (docs/dev/phase17-plan.md;
-- cart/runtime/annex/Hall.lua, the Hall's scenes in Annex.lua,
-- ui/HallTypes.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/hall.lua
--
-- 1. The Hall's desk: one Pokemon entered (a banned Mewtwo shown), the quick
--    save, the room, ten battles on Dragon, Steel and Ghost in turn (the
--    thin types), the ranks climbing, the points by rank, the Bottle Cap.
-- 2. A second challenge: one win, then B on the type list, the session
--    saved and ended; CONTINUE from the file, "We've been waiting for you",
--    resumed, and lost: the points so far, the streak back to 0.
-- 3. Another Pokemon entered: asked first, the ranks back to 1 on the list.
--
-- Stand-ins, all logged: the party (a Gengar, a Mewtwo, a Lapras at L100),
-- the warp into the annex, the foes 20 levels down for the wins and at L100
-- for the loss (the flow, not the AI, is driven).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "hall")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local function runtimeModule(name)
  local ok, m = pcall(require, "mods.gleaming_crystal.runtime." .. name)
  return ok and m or nil
end

return function(game)
  L.open("hall")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local Annex = runtimeModule("Annex")
  local Hall = runtimeModule("annex.Hall")
  local HallTypes = runtimeModule("ui.HallTypes")
  local T = runtimeModule("TowerChallenge")
  local Items = runtimeModule("Items")
  L.check(Annex and Hall and HallTypes and T and T.data, "the cart's annex, Hall and Tower data")
  if not (Annex and Hall and T and T.data) then return L.fail("no Battle Hall") end
  local Save = require("src.core.gen2.Save")
  local Mon = require("src.battle.gen2.Mon")
  local function itemId(id) return Items and Items.engineId and Items.engineId(id) or id end
  local function count(id) return (game.save.inventory or {})[itemId(id)] or 0 end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function hall() return game.save.gleamingHall or {} end

  local function party()
    local list = {
      { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" }, "LIFE_ORB" },
      { "MEWTWO", { "PSYCHIC_M", "AURA_SPHERE", "ICE_BEAM", "THUNDERBOLT" }, "QUICK_CLAW" },
      { "LAPRAS", { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" }, "SHELL_BELL" },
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
  end
  -- Chain mode (phase 32, the long run's extras): the run's save, the
  -- ferry to Trial Isle; the party is lent (a banned Mewtwo) and the run's
  -- points come back after.
  local chained = L.start(game, "hall", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle, set = function() end,
  })
  L.lendParty(game, "a Gengar, a Mewtwo and a Lapras L100", party)
  local pointsBefore = chained and (game.save.cartBattlePoints or 0) or 0
  game.save.gleamingHall = nil
  game.save.cartBattlePoints = 0
  P.smartMoves = true
  Annex.state.foeLevel = function(level) return level - 20 end
  L.say("stand-in: the Hall's foes 20 levels down")

  -- The answers: the party menu enters WANT; the type list walks to the
  -- next of PICKS (or B when `cancel`); yes to every question unless `no`.
  local want, picks, pickAt, cancel, banned = 1, {}, 0, false, nil
  local listRanks
  local shots = 0
  local function input(top)
    if top and top.cartLabel then
      banned = banned or top.cartLabel(2, top.party[2])
      if top.submenu then return "a" end
      if top.index < want then return "down" end
      if top.index > want then return "up" end
      return "a"
    end
    if top and getmetatable(top) == HallTypes then
      listRanks = top.ranks
      shots = shots + 1
      if shots == 12 then P.shot(game, "types") end
      if cancel then return "b" end
      local target
      for i, id in ipairs(Hall.TYPES) do if id == picks[pickAt % #picks + 1] then target = i end end
      local tc, tr = HallTypes.place(target)
      local c, r = HallTypes.place(top.index)
      if c ~= tc then return "right" end
      if r ~= tr then return "down" end
      pickAt = pickAt + 1
      return "a"
    end
    if game.world and game.world.choicebox then return "a" end
  end
  P.input = input

  local function lobby()
    game.world:warpToMapId(Annex.LOBBY, 14, 10, "up"); P.settle(game)
  end
  local function desk(label)
    local m = P.mark()
    P.nurse(game, 14, 10)
    for _ = 1, 60 do
      P.settle(game)
      if game.world.map.id == Annex.LOBBY and not P.busy(game.world) then break end
    end
    local said = P.joined(P.since(m))
    L.say("%s: %s", label, short(said, 1500))
    return said
  end

  -- 1. Ten wins.
  P.toTrialIsle(game, Annex.LOBBY, 14, 10)
  if game.writeSave then game:writeSave() end
  picks = { "DRAGON", "STEEL", "GHOST" }
  local said = desk("the first challenge")
  local s = hall()
  L.check(banned == "Banned", "the Mewtwo is Banned (%s)", tostring(banned))
  L.check(said:find("progress will", 1, true) ~= nil, "the quick save")
  L.check((s.ranks or {}).DRAGON == 5 and s.ranks.STEEL == 4 and s.ranks.GHOST == 4,
    "the ranks climbed: Dragon 5, Steel 4, Ghost 4 (%s, %s, %s)", tostring((s.ranks or {}).DRAGON),
    tostring((s.ranks or {}).STEEL), tostring((s.ranks or {}).GHOST))
  L.check(s.streak == 10 and s.record == 10, "a streak of 10 (%s)", tostring(s.streak))
  L.check((game.save.cartBattlePoints or 0) == 14, "the points by rank: 14 (%d)", game.save.cartBattlePoints or 0)
  L.check(count("BOTTLE_CAP") >= 1, "the Bottle Cap")
  L.check(s.active == nil, "no challenge left")
  L.check(said:find("DRAGON is now", 1, true) or said:find("Dragon is now", 1, true), "the rank's line")
  local level = game.save.party[1].level
  L.check(level == 100, "the Gengar back at L100 (%d)", level)
  P.shot(game, "lobby")

  -- 2. Saved and ended, resumed, lost.
  picks, pickAt = { "FIRE" }, 0
  local bp = game.save.cartBattlePoints or 0
  local wins = 0
  local finish = Hall.win
  Hall.win = function(...)
    wins = wins + 1
    if wins == 1 then cancel = true end
    return finish(...)
  end
  said = desk("the second challenge")
  Hall.win = finish
  s = hall()
  L.check(s.active and s.active.where == "saved" and s.active.battle == 1, "saved and ended after one win")
  local disk = Save.load(game.save.version)
  L.check(disk and disk.gleamingHall and disk.gleamingHall.active and disk.gleamingHall.active.where == "saved",
    "the saved challenge on disk")
  L.check((game.save.cartBattlePoints or 0) == bp, "no points paid yet")
  cancel = false
  Annex.state.foeLevel = function() return 100 end
  L.say("stand-in: the Hall's foes at L100 (a loss)")
  game:continueGame(Save.load(game.save.version))
  L.U.wait(60)
  L.say("CONTINUE: on %s", game.world and game.world.map.id or "?")
  P.settle(game)
  lobby()
  do
    local o, m = hall().owner or {}, Hall.ownerOf(game.save.party[1]) or {}
    L.say("the owner on file %s %s %s, the Gengar read back %s %s %s", tostring(o.species), tostring(o.dvs),
      tostring(o.otId), tostring(m.species), tostring(m.dvs), tostring(m.otId))
  end
  said = desk("the resumed challenge")
  s = hall()
  L.check(said:find("waiting", 1, true) ~= nil, "\"We've been waiting for you.\"")
  L.check(s.active == nil and s.streak == 0, "lost: the streak back to 0 (%s)", tostring(s.streak))
  L.check((s.record or 0) >= 11, "the record kept (%s)", tostring(s.record))
  L.check((s.lastPoints or 0) >= 1 and (game.save.cartBattlePoints or 0) == bp + s.lastPoints,
    "the challenge's points paid at the loss (%s, %d)", tostring(s.lastPoints), game.save.cartBattlePoints or 0)
  L.check(said:find("can't", 1, true) ~= nil, "the loss's line")

  -- 3. Another Pokemon: the ranks start over.
  want, cancel, listRanks = 3, true, nil
  Annex.state.foeLevel = function(lv) return lv - 20 end
  said = desk("another Pokemon")
  s = hall()
  L.check(said:find("start them over", 1, true) ~= nil, "asked before the ranks start over")
  local all1 = listRanks ~= nil
  for _, id in ipairs(Hall.TYPES) do if Hall.rank({ ranks = listRanks or {} }, id) ~= 1 then all1 = false end end
  L.check(all1, "every rank 1 on the list")
  L.check(Hall.isOwner(s, game.save.party[3]), "the Lapras owns the ranks now")
  Annex.state.foeLevel = nil
  if chained then
    game.save.cartBattlePoints = pointsBefore + (game.save.cartBattlePoints or 0)
    L.say("chain: the run's %d points and this run's: %d", pointsBefore, game.save.cartBattlePoints)
  end
  L.pass((chained and "chain: " or "") .. "the Battle Hall: ten wins on the thin types, saved and resumed, a loss, the ranks reset")
end
