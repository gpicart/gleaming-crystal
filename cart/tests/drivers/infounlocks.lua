-- The information unlocks, PR 1 (docs/dev/info-unlocks-plan.md,
-- cart/runtime/InfoUnlocks.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/infounlocks.lua
--
-- 1. The seven items are registered as key items.
-- 2. The summary's Stats tab without the Stat Scope (no IV and EV columns),
--    and the Moves tab with Hidden Power as "???"; shots.
-- 3. Whitney after her battle: the badge, TM45, then the Stat Scope with
--    the key item jingle.  The Stats tab again, with the columns.
-- 4. A wild battle: Hidden Power "???" and no EFFECTIVENESS mark without
--    the Type Prism; its own type and mark with it; shots of the FIGHT list.
-- 5. The grant: a save with TM59's event and no Move Chip gets one on the
--    next map.
--
-- Stand-ins, all logged: the party, Whitney's events (beaten, done crying,
-- no TM yet), the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "infounlocks")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("infounlocks")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local InfoUnlocks = runtimeModule("runtime.InfoUnlocks")
  local Options = runtimeModule("runtime.Options")
  local Chevrons = runtimeModule("runtime.battle.Chevrons")
  local Screens = require("src.ui.Screens")
  L.check(InfoUnlocks and Options and Chevrons, "the cart's modules are loaded")

  -- 1. The items.
  for _, row in ipairs(InfoUnlocks.ITEMS) do
    local def = data.items and data.items[row.id]
    L.check(def and def.pocket == "KEY_ITEM" and def.index, "%s registered (%s)", row.id, tostring(def and def.name))
    save.inventory[row.id] = nil
  end
  Options.set(save, "info", "story")
  Options.set(save, "effectiveness", true)

  -- 2. The summary without the Stat Scope.
  local lead = Mon.new(data, "QUILAVA", 30)
  lead.moves = {
    { id = "HIDDEN_POWER", pp = 15, maxPp = 15 }, { id = "EMBER", pp = 25, maxPp = 25 },
    { id = "TACKLE", pp = 35, maxPp = 35 }, { id = "SMOKESCREEN", pp = 20, maxPp = 20 },
  }
  save.party = { lead }
  L.say("stand-in: a level 30 Quilava with Hidden Power")
  local function summary(name)
    local screen = Screens.push(game, "Gen2SummaryMenu", {
      party = save.party, index = 1, onClose = function() game.stack:pop() end,
    })
    L.U.wait(12)
    L.U.tap(game, "right") L.U.wait(12)
    L.U.still(game, L.out .. "/infounlocks-stats-" .. name .. ".png")
    local view = screen.cartView or {}
    L.U.tap(game, "right") L.U.wait(12)
    L.U.still(game, L.out .. "/infounlocks-moves-" .. name .. ".png")
    local hp = screen.cartView and screen.cartView.moves and screen.cartView.moves[1]
    for _ = 1, 10 do
      if game.stack:top() ~= screen then break end
      L.U.tap(game, "b") L.U.wait(6)
    end
    P.settle(game)
    return view, hp
  end
  local view, hp = summary("before")
  L.check(view.statsHidden == true, "no Stat Scope: the IV and EV columns hidden")
  L.check(hp and hp.typeName == "UNKNOWN_T", "no Type Prism: Hidden Power is ??? (%s)", tostring(hp and hp.typeName))

  -- 3. Whitney: beaten, done crying, no TM yet.
  local events = world.events
  events:set(742, true)   -- EVENT_BEAT_WHITNEY
  events:set(46, false)   -- EVENT_MADE_WHITNEY_CRY
  events:set(10, false)   -- EVENT_GOT_TM45_ATTRACT
  L.say("stand-in: Whitney beaten and done crying, TM45 not given")
  world:warpToMapId("GOLDENROD_GYM", 8, 4, "up"); P.settle(game)
  P.input = function() if game.world.choicebox then return "a" end end
  local m = P.mark()
  P.talkAt(game, 8, 3, "Whitney")
  P.settle(game)
  P.input = nil
  local said = P.joined(P.since(m))
  L.say("Whitney: %s", said:gsub("\n", " "):sub(1, 600))
  L.check(InfoUnlocks.owned(save, "STAT_SCOPE"), "Whitney gave the Stat Scope")
  L.check(said:find("Stat Scope", 1, true), "the received line names it")
  L.check(events:get(10), "and TM45 first")
  view = summary("after")
  L.check(view.statsHidden == false, "with the Stat Scope: the columns")

  -- 4. Hidden Power in battle.
  local function fight(name)
    L.check(world:startBattle({ wild = Mon.new(data, "VULPIX", 5, { wild = true }) }), "a wild battle starts")
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    for _ = 1, 400 do
      if screen.phase == "menu" then break end
      L.U.tap(game, "a") L.U.wait(2)
    end
    local b = screen.battle
    local mark = Chevrons.forMove(b, b.player, b.enemy, "HIDDEN_POWER")
    local Cards = runtimeModule("runtime.ui.BattleCards")
    local t = Cards and Cards.moveType(b, b.player, "HIDDEN_POWER", "NORMAL")
    L.U.tap(game, "a") L.U.wait(10)
    L.U.still(game, L.out .. "/infounlocks-fight-" .. name .. ".png")
    screen.battle.enemy.hp = 0
    for _ = 1, 600 do
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
      L.U.tap(game, "a") L.U.wait(2)
    end
    P.settle(game)
    return t, mark
  end
  local t, mark = fight("before")
  L.say("before the prism: %s, mark %s", tostring(t), tostring(mark))
  L.check(t == "UNKNOWN_T" and mark == nil, "no Type Prism: ??? and no mark")
  save.inventory.TYPE_PRISM = 1
  L.say("stand-in: the Type Prism in the bag")
  t, mark = fight("after")
  L.say("with the prism: %s, mark %s", tostring(t), tostring(mark))
  L.check(t ~= "UNKNOWN_T" and t ~= "NORMAL", "with the Type Prism: its own type (%s)", tostring(t))

  -- 5. The grant.
  save.inventory.MOVE_CHIP = nil
  events:set(15, true)    -- EVENT_GOT_TM59_DRAGON_PULSE
  L.say("stand-in: TM59's event set, no Move Chip")
  world:warpToMapId("GOLDENROD_CITY", 24, 8, "down"); P.settle(game)
  L.check(InfoUnlocks.owned(save, "MOVE_CHIP"), "the Move Chip granted on the next map")

  -- 6. The Pokedex without the Evo Chip and the Move Chip (PR 2): a caught
  -- Chikorita's Bio has its conditions as ???, its Moves stop at the
  -- party's level; a seen-only Meganium skips Moves.  Then with both.
  local Pokedex = runtimeModule("runtime.ui.Pokedex")
  local DexList = runtimeModule("runtime.ui.pokedex.DexList")
  local ctx = Pokedex.context(Pokedex.cache)
  local function byId(id) return ctx.constants.speciesOrder[id] end
  save.pokedex = { seen = {}, caught = {} }
  for _, id in ipairs({ 152, 153, 154 }) do save.pokedex.seen[byId(id)] = true end
  save.pokedex.caught[byId(152)] = true
  save.gleamingDexMode, game.gleamingDexCursor = nil, nil
  save.inventory.EVO_CHIP, save.inventory.MOVE_CHIP = nil, nil
  lead.level = 10
  L.say("stand-in: Chikorita caught, Bayleef and Meganium seen, a level 10 party, no chips")
  local function tap(key) L.U.tap(game, key) L.U.wait(12) end
  local function dex(name)
    local screen = Screens.push(game, "Gen2PokedexMenu", { onClose = function() game.stack:pop() end })
    screen.cursor = { pos = 0, offset = 0 }
    tap("a") tap("right") tap("right")
    L.check(screen.page == "bio", "%s: Chikorita's Bio", name)
    local stages = screen.view and screen.view.evolution and screen.view.evolution.stages or {}
    local cond = stages[2] and stages[2].condition
    L.U.still(game, L.out .. "/infounlocks-dex-bio-" .. name .. ".png")
    tap("right")
    L.check(screen.page == "moves", "%s: Moves for a caught species", name)
    local movesView = screen.view or {}
    L.U.still(game, L.out .. "/infounlocks-dex-moves-" .. name .. ".png")
    tap("left") tap("down") tap("down")
    L.check(DexList.cursorNumber(screen.cursor) == 3, "%s: Meganium", name)
    tap("right")
    local afterBio = screen.page
    for _ = 1, 4 do
      if game.stack:top() ~= screen then break end
      tap("b")
    end
    P.settle(game)
    return cond, movesView, afterBio
  end
  local cond, mv, after = dex("before")
  L.say("before: condition %s, moves to Lv%s (%s hidden), Meganium RIGHT from Bio -> %s", tostring(cond),
    tostring(mv.moveCap), tostring(mv.movesHidden), tostring(after))
  L.check(cond == "???", "no Evo Chip: the condition is ???")
  L.check(mv.moveCap == 10 and (mv.movesHidden or 0) > 0, "no Move Chip: the moves to the party's level")
  L.check(after == "area", "no Move Chip: a seen-only species skips Moves (%s)", tostring(after))
  save.inventory.EVO_CHIP, save.inventory.MOVE_CHIP = 1, 1
  L.say("stand-in: both chips in the bag")
  cond, mv = dex("after")
  L.say("after: condition %s, cap %s", tostring(cond), tostring(mv.moveCap))
  L.check(cond and cond ~= "???", "with the Evo Chip: the condition (%s)", tostring(cond))
  L.check(mv.moveCap == nil, "with the Move Chip: every move")

  L.pass("the information unlocks: the items, the summary, Whitney's gift, Hidden Power, the grant, the Pokedex")
end
