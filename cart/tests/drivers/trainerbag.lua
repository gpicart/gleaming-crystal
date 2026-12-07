-- A raised trainer's items grow with the team, in the running game
-- (cart/runtime/battle/TrainerBag.lua; gpicart, 2026-11-18).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/trainerbag.lua
--
-- Real trainer battles through World:startScriptedBattle, the bag read off
-- the battle screen's core once it is up:
--   1. Normal, LEVEL SCALING Off: Falkner is not raised, and his potions
--      are the tier of his own levels (the ROM's Super Potion at level 9 or
--      so is a Potion: AI and difficulty plan, PR 4).
--   2. Hard, LEVEL SCALING All, a level 50 party: Falkner raised past 40
--      carries Hyper Potions, two of them (Hard's full bag); a Youngster
--      raised the same way carries no Potion below the tier.
--
-- Stand-ins, all logged: the party, the difficulty and LEVEL SCALING.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("trainerbag")
  L.U.wait(30)
  local world = game.world
  local data, save = game.data, game.save
  local Options = cartModule(game, "Options")
  local TrainerBag = cartModule(game, "battle.TrainerBag")
  local saved = { party = save.party, difficulty = Options.get(save, "difficulty"),
    scaling = Options.get(save, "levelScaling") }
  save.party = { Mon.new(data, "TYPHLOSION", 50) }
  L.say("stand-in: a level 50 Typhlosion")

  local function fight(classId, member)
    local class = data.trainers.classes[classId]
    local trainer = world:trainerParty(class.index, member)
    world:startScriptedBattle(trainer, nil, function() end)
    local screen
    L.waitFor("the battle against " .. classId, function()
      local top = game.stack:top()
      if top and top.battle and top.battle.trainer then screen = top return true end
    end, 600)
    -- The opening (battle.started) has run once the menu is up.
    for _ = 1, 1500 do
      if screen.phase == "menu" or game.stack:top() ~= screen then break end
      L.U.tap(game, "a")
      L.U.wait(3)
    end
    L.check(screen.phase == "menu", "the battle menu against %s (%s)", classId, tostring(screen.phase))
    local b = screen.battle
    local levels = {}
    for _, mon in ipairs(b.enemyParty) do
      levels[#levels + 1] = ("%s:%d%s%s"):format(mon.species, mon.level, mon.item and ("@" .. mon.item) or "",
        mon.cartRaisedFrom and ("<" .. mon.cartRaisedFrom) or "")
    end
    local items = table.concat(b.trainer.items or {}, ",")
    L.say("%s: %s, bag {%s}", classId, table.concat(levels, " "), items)
    -- Out of the battle: the foe's team fainted.
    for _, mon in ipairs(b.enemyParty) do mon.hp = 0 end
    b.enemy.hp = 1
    for _ = 1, 4000 do
      if game.stack:top() ~= screen then break end
      if screen.phase == "menu" then
        L.U.tap(game, "a"); L.U.wait(4)
        if screen.phase == "moves" then L.U.tap(game, "a") end
      elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
        L.U.tap(game, "b")
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
    end
    L.check(game.stack:top() ~= screen, "the battle against %s ended", classId)
    save.party[1].hp = save.party[1].maxHp or save.party[1].hp
    return b
  end

  -- 1: Normal, Off.
  Options.set(save, "difficulty", "normal")
  Options.set(save, "levelScaling", "off")
  L.say("stand-in: Normal, LEVEL SCALING Off")
  local rom = fight("FALKNER", 1)
  local romBag = table.concat(rom.trainer.items or {}, ",")
  local romTop = 0
  for _, mon in ipairs(rom.enemyParty) do
    L.check(mon.cartRaisedFrom == nil, "Off: %s not raised", mon.species)
    romTop = math.max(romTop, mon.level)
  end
  for _, id in ipairs(rom.trainer.items or {}) do
    L.check(not TrainerBag.RANK[id] or id == TrainerBag.tierFor(romTop), "Off: %s is the tier at level %d", id, romTop)
  end

  -- 2: Hard, All.
  Options.set(save, "difficulty", "hard")
  Options.set(save, "levelScaling", "all")
  L.say("stand-in: Hard, LEVEL SCALING All")
  local before = TrainerBag.state.stats.potions
  local b = fight("FALKNER", 1)
  local top = 0
  for _, mon in ipairs(b.enemyParty) do top = math.max(top, mon.level) end
  local want = TrainerBag.floorFor(top)
  L.check(want ~= nil, "Falkner raised to %d has a tier", top)
  L.check(#b.trainer.items == 2, "Hard: the full bag, two items (%s; the ROM's {%s})",
    table.concat(b.trainer.items, ","), romBag)
  for _, id in ipairs(b.trainer.items) do
    L.check(not TrainerBag.RANK[id] or TrainerBag.RANK[id] >= TrainerBag.RANK[want],
      "%s at least %s at level %d", id, want, top)
  end
  L.check(TrainerBag.state.stats.potions > before, "potions lifted in the game (%d)",
    TrainerBag.state.stats.potions - before)
  local y = fight("YOUNGSTER", 1)
  for _, id in ipairs(y.trainer.items or {}) do
    local top2 = 0
    for _, mon in ipairs(y.enemyParty) do top2 = math.max(top2, mon.level) end
    local floor = TrainerBag.floorFor(top2)
    L.check(not TrainerBag.RANK[id] or not floor or TrainerBag.RANK[id] >= TrainerBag.RANK[floor],
      "Youngster at %d: %s", top2, id)
  end

  save.party = saved.party
  Options.set(save, "difficulty", saved.difficulty)
  Options.set(save, "levelScaling", saved.scaling)
  L.pass("a trainer's potions follow the team's level; Hard's full bag fills")
end
