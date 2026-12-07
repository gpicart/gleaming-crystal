-- Phase 9, PR 1: the debts (docs/dev/phase9-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts9.lua
--
-- 1. The red Gyarados: the Lake of Rage's `loadwildmon GYARADOS,
--    GYARADOS_RED_FORM, 35` with BATTLETYPE_NEVER_SHINY.  The battle's mon
--    is the red form (its pic, its palette), not shiny, "<MON> appeared!",
--    no running; a Master Ball catches it, the party mon keeps the form, the
--    Red Scale is given and the Gyarados is gone from the lake.
-- 2. The ball at a foe in the middle of Fly: refused, not spent, the turn
--    not taken.
-- 3. A Great Ball from the bag on a party mon: the mon is in it, the ball
--    spent; the same ball again is refused.
-- 4. A wild mon of a slot with a form (Route 34's Alolan Rattata at night)
--    comes out in the form, and a wild Magikarp rolls a pattern.
--
-- Stand-ins, all logged: the party, the badges, the warp onto the lake's
-- water beside the Gyarados and the surf state, the balls in the bag.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts9")
local Mon = require("src.battle.gen2.Mon")
local BattleStateMod = require("src.ui.gen2.BattleState")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function cartModule(suffix)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find(suffix) then return mod end
  end
end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- The battle screen once it is up, and its menu.
local function battleScreen(game)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
    L.U.tap(game, "a")
    return false
  end, 1500)
  local opening = {}
  L.waitFor("the battle menu", function()
    if screen.message and opening[#opening] ~= screen.message then opening[#opening + 1] = screen.message end
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  return screen, opening
end

-- Plays the throw (or the turn) out: "menu" again, or "over".
local NamingScreen = require("src.ui.gen2.NamingScreen")
local function playOut(game, screen)
  for _ = 1, 4000 do
    local top = game.stack:top()
    if top and getmetatable(top) == NamingScreen then
      -- The nickname: START jumps to END, A takes the name as it is.
      L.U.tap(game, "start"); L.U.wait(4); L.U.tap(game, "a")
    elseif not game.world.battleActive and top ~= screen then
      return "over"
    elseif top == screen and screen.phase == "menu" then
      return "menu"
    elseif top ~= screen then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  return "stuck"
end

return function(game)
  L.open("debts9")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local Forms = cartModule("runtime%.Forms$")
  L.check(Forms ~= nil, "the cart's Forms module is loaded")

  local lead = Mon.new(data, "TYPHLOSION", 50)
  lead.moves = { mv("GROWL", 40) }
  save.party = { lead }
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL" }) do save.player.badges[b] = true end
  save.inventory = save.inventory or {}
  save.inventory.MASTER_BALL = 1
  save.inventory.POKE_BALL = 10
  save.inventory.GREAT_BALL = 2
  L.say("stand-in: a Typhlosion L50 with Growl only, six badges, a Master Ball, Poke and Great Balls")

  -- 1. The red Gyarados.
  L.say("stand-in: warped onto the Lake of Rage's water below the Gyarados, surfing")
  world:warpToMapId("LAKE_OF_RAGE", 18, 23, "up"); P.settle(game)
  world = game.world
  world:applyPlayerState("surf")
  world.player.facing = "up"
  local gyarados = P.npcAt(world, 18, 22)
  L.check(gyarados ~= nil, "the red Gyarados is on the lake (18,22)")
  P.shot(game, "lake")
  local since = world.lastText or false
  L.U.tap(game, "a")
  local screen, opening = battleScreen(game)
  local enemy = screen.battle.enemy
  L.say("the opening: %s", table.concat(opening, " / "):gsub("\n", " "))
  L.check(enemy.species == "GYARADOS", "a battle with a Gyarados (%s)", tostring(enemy.species))
  L.check(enemy.form == "GYARADOS_RED_FORM", "in its red form (%s)", tostring(enemy.form))
  L.check(enemy.level == 35, "at level 35 (%s)", tostring(enemy.level))
  L.check(not enemy.shiny, "BATTLETYPE_NEVER_SHINY: not shiny")
  local perfect = 0
  for _, k in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    if (enemy.dvs or {})[k] == 15 then perfect = perfect + 1 end
  end
  L.check(perfect >= 3, "ApplyLegendaryDVs: at least three perfect DVs (%d)", perfect)
  L.check(screen.battle.battleType == 9, "the engine fights it as TRAP, no running (%s)",
    tostring(screen.battle.battleType))
  local first = table.concat(opening, " ")
  L.check(first:find("Gyarados", 1, true) and not first:find("table:", 1, true),
    "the opening names the Gyarados (%s)", first:gsub("\n", " "):sub(1, 80))
  L.check(first:find("appeared", 1, true) and not first:find("wild", 1, true),
    "\"<MON> appeared!\", not \"A wild ...\" (%s)", first:gsub("\n", " "):sub(1, 80))
  local _, _, path = screen:pic(enemy, false)
  L.check(type(path) == "string" and path:find("gyarados_red", 1, true), "its pic is the red form's (%s)",
    tostring(path))
  local colors = screen:cachedMonColors(enemy.species, enemy.shiny)
  screen.cartVaryMon = enemy
  colors = screen:cachedMonColors(enemy.species, enemy.shiny)
  screen.cartVaryMon = nil
  L.say("its colours: light %s, dark %s",
    table.concat(colors and colors[2] or {}, ","), table.concat(colors and colors[3] or {}, ","))
  L.check(colors and colors[2] and colors[2][1] > colors[2][3], "its palette is red, not blue")
  L.U.still(game, L.out .. "/debts9-gyarados.png")
  screen:useItem("MASTER_BALL")
  local finished = playOut(game, screen)
  L.check(finished == "over", "the Master Ball ends the battle (%s)", finished)
  P.settle(game)
  P.through(game, "after the battle", since)
  P.settle(game)
  local caught = save.party[2]
  L.check(caught and caught.species == "GYARADOS", "the Gyarados joined the party")
  L.check(caught and caught.form == "GYARADOS_RED_FORM" and caught.dvs and caught.dvs.form == "GYARADOS_RED_FORM",
    "and kept its form (%s)", tostring(caught and caught.form))
  L.check(P.has(game, "RED_SCALE"), "the Red Scale is given")
  L.check(P.npcAt(game.world, 18, 22) == nil, "the Gyarados is gone from the lake")
  P.shot(game, "after")

  -- The summary of the caught Gyarados.
  if caught then
    local Screens = require("src.ui.Screens")
    local closed = false
    local sm = Screens.push(game, "Gen2SummaryMenu", { party = { caught }, index = 1,
      onClose = function() closed = true; game.stack:pop() end })
    L.U.wait(30)
    local Palettes = require("src.world.gen2.Palettes")
    local fc = Forms.colors(sm.game and sm.game.data, sm.mon, Palettes.monColors(sm.palettes, "GYARADOS", false))
    L.say("summary: mon.form %s, dvs.form %s, form colours %s, same mon %s", tostring(sm.mon and sm.mon.form),
      tostring(sm.mon and sm.mon.dvs and sm.mon.dvs.form), fc and table.concat(fc[2], ",") or "none", tostring(sm.mon == caught))
    L.U.still(game, L.out .. "/debts9-summary.png")
    for _ = 1, 8 do if closed then break end L.U.tap(game, "b"); L.U.wait(8) end
  end

  -- 2. A ball at a foe in Fly.
  heal(game)
  local pidgeot = Mon.new(data, "PIDGEOT", 20, { wild = true })
  pidgeot.moves = { mv("FLY", 15) }
  pidgeot.item = nil
  L.check(game.world:startBattle({ wild = pidgeot }), "a wild battle with a Pidgeot that knows only Fly")
  screen = battleScreen(game)
  local vanished = false
  for turn = 1, 6 do
    screen:chooseMenu("fight"); screen:chooseMove(1)
    local r = playOut(game, screen)
    local v = screen.battle.enemy.volatile or {}
    L.say("turn %d: %s, the Pidgeot's charge %s, vanished %s", turn, r, tostring(v.chargeMove), tostring(v.vanished))
    if r ~= "menu" then break end
    if BattleStateMod.isVanished(screen.battle.enemy) then vanished = true break end
  end
  L.check(vanished, "the Pidgeot flew up high")
  local balls = save.inventory.POKE_BALL or 0
  local turn = screen.battle.turn
  screen:useItem("POKE_BALL")
  L.check(screen.message and screen.message:find("seen", 1, true), "Ball_MonIsHiddenMessage (%s)",
    tostring(screen.message):gsub("\n", " "))
  L.check((save.inventory.POKE_BALL or 0) == balls, "the ball is not spent (%d)", save.inventory.POKE_BALL or 0)
  L.check(screen.battle.turn == turn, "and the turn is not taken")
  L.U.wait(20)
  L.U.still(game, L.out .. "/debts9-hidden.png")
  for _ = 1, 30 do L.U.tap(game, "a"); L.U.wait(3) end
  screen.battle.over = true
  for _ = 1, 300 do
    if game.stack:top() ~= screen then break end
    L.U.tap(game, "b"); L.U.wait(2)
  end
  pcall(function() game.stack:pop() end)
  P.settle(game)

  -- 3. A Great Ball from the bag.
  local target = save.party[1]
  local before = target.caught and target.caught.ball or target.caughtBall
  local Balls = cartModule("battle%.Balls$")
  local ItemEffects = require("src.core.gen2.ItemEffects")
  local res = ItemEffects.useOnMon("GREAT_BALL", target, data)
  L.say("the Great Ball on %s (was in %s): %s", target.species, tostring(before), tostring(res and res.text):gsub("\n",
    " "))
  L.check(res and res.used, "the Great Ball is used on the party mon")
  L.check(Balls.caughtBall(target) == "GREAT_BALL", "and the mon is in it (%s)", tostring(Balls.caughtBall(target)))
  res = ItemEffects.useOnMon("GREAT_BALL", target, data)
  L.check(res and not res.used and tostring(res.text):find("already", 1, true), "the same ball again is refused (%s)",
    tostring(res and res.text):gsub("\n", " "))

  -- 4. A slot's form and a rolled pattern.
  game.world:warpToMapId("ROUTE_34", 10, 10, "down"); P.settle(game)
  local forms = Forms.state.slotForms or {}
  local nite = forms.grass and forms.grass.ROUTE_34 and forms.grass.ROUTE_34.NITE or {}
  local index, form
  for i, f in pairs(nite) do index, form = i, f end
  L.check(index ~= nil, "Route 34 has a slot with a form at night (%s)", tostring(form))
  if index then
    local Runtime = require("src.mods.Runtime")
    local roll = Runtime.call("encounter.roll", function() return { species = "RATTATA", level = 5, slot = index } end,
      game.data.gen2Encounters, { mapId = "ROUTE_34", terrain = "grass", daytime = "NITE", kind = "step" })
    local wild = Mon.new(data, roll.species, roll.level, { wild = true })
    L.check(wild and wild.form == form, "the slot's mon comes out as %s (%s)", tostring(form),
      tostring(wild and wild.form))
    local def = game.world.game and require("src.battle.gen2.Battle").speciesDef({ data = data }, wild)
    L.say("its types: %s", table.concat(def and def.types or {}, "/"))
  end
  local patterns = {}
  for _ = 1, 40 do
    local karp = Mon.new(data, "MAGIKARP", 10, { wild = true })
    patterns[karp.form or "plain"] = true
  end
  local n = 0
  for _ in pairs(patterns) do n = n + 1 end
  L.check(n >= 5, "forty wild Magikarp show %d patterns", n)

  L.pass("phase 9's debts: the red Gyarados, the ball at a hidden foe and from the bag, the forms of the wild slots")
end
