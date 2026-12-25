-- Phase 21, PR 6: the INVERSE challenge in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/challenge/Runs.lua,
-- cart/runtime/Inver.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/inverse.lua
--
-- 1. CHALLENGE off: a wild Charmander; Water Gun ▲, Ember ▼, Tackle nothing.
-- 2. CHALLENGE INVERSE: the same battle on the inverse chart: Water Gun ▼,
--    Ember ▲; a wild Gastly: Tackle ▲ (an immunity turns super effective);
--    the FIGHT list drawn.
-- 3. The Hall of Fame with the row on: RECORDS 2's INVERSE.
--
-- Stand-ins, all logged: the party, the wild battles, the Hall of Fame's
-- check called by hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("inverse")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Options = cartModule(game, "Options")
  local Chevrons = cartModule(game, "battle.Chevrons")
  local Runs = cartModule(game, "challenge.Runs")
  local Records = cartModule(game, "Records")
  Options.set(save, "effectiveness", true)
  local a = Mon.new(data, "TOTODILE", 30)
  a.moves = {}
  for _, id in ipairs({ "WATER_GUN", "EMBER", "TACKLE", "GROWL" }) do
    local def = data.moves[id]
    a.moves[#a.moves + 1] = { id = id, pp = def and def.pp or 10, maxPp = def and def.pp or 10 }
  end
  a.item = nil
  save.party = { a }
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.seen = save.pokedex.seen or {}
  L.say("stand-in: a Totodile at 30 with Water Gun, Ember, Tackle and Growl")

  -- A wild battle against `species`: answers the marks, and leaves.
  local function marks(species, label, shot)
    -- A species never met shows no marks (Chevrons.firstMeet).
    save.pokedex.seen[species] = true
    local wild = Mon.new(data, species, 5, { wild = true })
    L.check(world:startBattle({ wild = wild }), "a wild %s (%s)", species, label)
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
    local out = {}
    for _, m in ipairs(a.moves) do
      out[m.id] = Chevrons.forMove(b, b.player, b.enemy, m.id) or "-"
    end
    L.say("%s, %s: Water Gun %s, Ember %s, Tackle %s", species, label, out.WATER_GUN, out.EMBER, out.TACKLE)
    if shot then
      L.U.tap(game, "a") L.U.wait(10)
      L.U.still(game, L.out .. "/inverse-" .. shot .. ".png")
    end
    screen.battle.enemy.hp = 0
    for _ = 1, 600 do
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
      L.U.tap(game, "a") L.U.wait(2)
    end
    L.U.wait(30)
    return out
  end

  -- 1. Off.
  local m = marks("CHARMANDER", "off")
  L.check(m.WATER_GUN == "▲" and m.EMBER == "▼" and m.TACKLE == "-", "the usual chart")

  -- 2. INVERSE.
  Options.set(save, "challenge", "inverse")
  L.check(Runs.kind(save) == "inverse", "CHALLENGE INVERSE")
  m = marks("CHARMANDER", "inverse", "fight")
  L.check(m.WATER_GUN == "▼" and m.EMBER == "▲" and m.TACKLE == "-", "the inverse chart: Water Gun ▼, Ember ▲")
  m = marks("GASTLY", "inverse")
  L.check(m.TACKLE == "▲", "Tackle on a Gastly: ▲ (%s)", tostring(m.TACKLE))

  -- 3. The Hall of Fame.
  L.check(Runs.checkCompleted(save, true) == "inverse", "the Hall of Fame completes INVERSE")
  local done = (Records.compute2(save) or {}).inverse
  L.check(done == true, "RECORDS 2's INVERSE is marked (%s)", tostring(done))
  Options.set(save, "challenge", "off")
  L.pass("INVERSE: the inverse chart in every battle, the chevrons, RECORDS 2")
end
