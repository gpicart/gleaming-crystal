-- A Transform lasts the whole stint on the field (gpicart's playtest,
-- 2026-12-04: "Ditto's Transform wears off after a few turns"), on the real
-- battle screen with real species.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/transform.lua
--
-- The party menu and the summary run the engine's Mon.refreshStats, which
-- rebuilt a transformed Ditto's stats from the copied species' base stats at
-- the Ditto's own level (Identity.refreshTransformed).
-- 1. The player's Ditto (level 20) transforms into a trainer's Machamp
--    (level 60), the PKMN menu is opened and closed every turn, and the copy
--    keeps the Machamp's Attack and Speed, its moves and its species for
--    eight turns, then it is knocked out (its HP set to 0); the trainer's second mon comes in and
--    the copy is still there.
-- 2. After the battle the Ditto is a Ditto with its own stats and moves.
-- 3. A trainer's Ditto transforms into the player's Machamp and stays
--    transformed while the player opens the PKMN menu every turn.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "transform")
local Mon = require("src.battle.gen2.Mon")

return function(game)
  L.open("transform")
  L.U.wait(30)
  local data = game.data
  local function mon(species, level, moves)
    local m = Mon.new(data, species, level)
    m.moves = {}
    for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    m.item = nil
    return m
  end
  game.world:warpToMapId("ROUTE_29", 50, 8, "down"); P.settle(game)
  L.say("stand-in: Route 29, two battles built by hand")
  local savedParty = game.save.party

  -- Plays a trainer battle on the screen.  Each time the battle menu is
  -- up, `onMenu(screen, n)` runs, the PKMN menu is opened and closed with
  -- B, and then FIGHT and move `pick(n)`.
  local function scene(label, trainerParty, onMenu, pick)
    L.check(game.world:startBattle({ trainer = { name = "TEST", party = trainerParty, items = {},
      attributes = { 0, 0, 25, 0, 0, 0, 0 } } }), "%s: the battle starts", label)
    local screen
    L.waitFor("the battle", function()
      local t = game.stack:top()
      if t and t.battle then screen = t return true end
    end, 600)
    local n, peeked = 0, false
    for _ = 1, 8000 do
      local top = game.stack:top()
      if top ~= screen then
        if top == nil or not screen.game then break end
        -- The PKMN menu opened from the battle menu: closed with B.
        if top.screenId == "Gen2PartyMenu" and peeked then L.U.tap(game, "b") else L.U.tap(game, "a") end
      elseif screen.phase == "menu" then
        if not peeked then
          n = n + 1
          onMenu(screen, n)
          peeked = true
          screen.menuIndex = 2
          L.U.tap(game, "a")
        else
          peeked = false
          screen.menuIndex = 1
          L.U.tap(game, "a"); L.U.wait(4)
          if screen.phase == "moves" then screen.moveIndex = pick(n) L.U.tap(game, "a") end
        end
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
      if game.stack:top() == nil and screen.phase == "done" then break end
    end
    P.settle(game); L.U.wait(20)
    return screen.battle and screen.battle.outcome
  end

  -- 1. The player's Ditto.
  local ditto = mon("DITTO", 20, { "TRANSFORM" })
  local own = { attack = ditto.stats.attack, speed = ditto.stats.speed, hp = ditto.stats.hp }
  local machamp = mon("MACHAMP", 60, { "SPLASH" })
  local second = mon("PIDGEY", 5, { "SPLASH" })
  game.save.party = { ditto }
  local copied, lasted, after = nil, 0, nil
  local outcome = scene("1", { machamp, second }, function(screen, n)
    local b = screen.battle
    local v = ditto.volatile or {}
    -- Splash only, both sides, its PP topped up: nothing but the turns moves.
    for _, m in ipairs({ ditto, machamp, second }) do
      for _, move in ipairs(m.moves or {}) do move.pp = math.max(move.pp or 0, 3) end
    end
    if n == 1 then return end
    if n == 2 then
      L.check(v.transformed and ditto.species == "MACHAMP", "1: the Ditto transformed (%s)", ditto.species)
      copied = { attack = ditto.stats.attack, speed = ditto.stats.speed }
      L.check(copied.attack == machamp.stats.attack and copied.speed == machamp.stats.speed,
        "1: with the Machamp's Attack %d and Speed %d (%d, %d)", machamp.stats.attack, machamp.stats.speed,
        copied.attack, copied.speed)
    elseif b.enemy == machamp then
      if v.transformed and ditto.species == "MACHAMP" and ditto.stats.attack == copied.attack
          and ditto.stats.speed == copied.speed and ditto.moves[1].id == "SPLASH" then
        lasted = lasted + 1
      else
        L.check(false, "1: turn %d after the PKMN menu: %s, transformed %s, Attack %s, Speed %s", n,
          ditto.species, tostring(v.transformed), tostring(ditto.stats.attack), tostring(ditto.stats.speed))
      end
      if n == 9 then machamp.hp = 0 end
    elseif b.enemy == second and not after then
      after = { species = ditto.species, transformed = v.transformed, attack = ditto.stats.attack }
      second.hp = 0
    end
  end, function() return 1 end)
  L.say("1: %d turns transformed with the PKMN menu opened each turn", lasted)
  L.check(lasted >= 7, "1: the copy lasted every turn (%d of 7)", lasted)
  L.check(after and after.transformed and after.species == "MACHAMP" and after.attack == copied.attack,
    "1: and after the trainer's second mon came in (%s)", after and after.species or "none")
  L.check(outcome == "win", "1: won (%s)", tostring(outcome))

  -- 2. After the battle.
  Mon.refreshStats(ditto, data)
  L.check(ditto.species == "DITTO" and not (ditto.volatile and ditto.volatile.preTransform),
    "2: a Ditto again (%s)", ditto.species)
  L.check(ditto.moves[1] and ditto.moves[1].id == "TRANSFORM", "2: with Transform")
  L.check(ditto.stats.attack >= own.attack and ditto.stats.attack <= own.attack + 3
    and ditto.stats.speed >= own.speed and ditto.stats.speed <= own.speed + 3,
    "2: with its own Attack %d and Speed %d (was %d, %d before the battle)", ditto.stats.attack,
    ditto.stats.speed, own.attack, own.speed)
  L.check((ditto.name or ""):upper() == "DITTO", "2: named Ditto (%s)", tostring(ditto.name))

  -- 3. A trainer's Ditto.
  local foeDitto = mon("DITTO", 50, { "TRANSFORM" })
  local mine = mon("MACHAMP", 50, { "SPLASH" })
  game.save.party = { mine }
  local held = 0
  scene("3", { foeDitto }, function(_, n)
    local v = foeDitto.volatile or {}
    for _, m in ipairs({ foeDitto, mine }) do
      for _, move in ipairs(m.moves or {}) do move.pp = math.max(move.pp or 0, 3) end
    end
    if n >= 2 and n <= 8 then
      if v.transformed and foeDitto.species == "MACHAMP" and foeDitto.stats.attack == mine.stats.attack then
        held = held + 1
      end
    end
    if n == 8 then foeDitto.hp = 0 end
  end, function() return 1 end)
  L.check(held == 7, "3: the trainer's Ditto stayed a Machamp with its Attack for 7 turns (%d)", held)

  game.save.party = savedParty
  L.pass("Transform lasts while the PKMN menu is opened in battle")
end
