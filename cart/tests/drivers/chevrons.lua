-- Phase 12, PR 3: EFFECTIVENESS, the chevrons on the FIGHT list
-- (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/chevrons.lua
--
-- A wild battle against a Pidgey (Normal/Flying) with Earthquake, Thunder
-- Shock, Rock Throw and Growl: × on Earthquake (Ground on a Flying type),
-- ▲ on Thunder Shock and Rock Throw, nothing on Growl; the FIGHT list drawn
-- with EFFECTIVENESS on, and nothing with it off.  Then the SWITCH
-- screens: a benched Bulbasaur's moves on the party's side card and on the
-- summary's Moves tab.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("chevrons")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Options = runtimeModule("runtime.Options")
  local Chevrons = runtimeModule("runtime.battle.Chevrons")
  L.check(Options and Chevrons, "the cart's chevrons are loaded")
  Options.set(save, "effectiveness", true)
  local a = Mon.new(data, "CYNDAQUIL", 30)
  a.moves = {}
  for _, id in ipairs({ "EARTHQUAKE", "THUNDERSHOCK", "ROCK_THROW", "GROWL" }) do
    local def = data.moves[id]
    L.check(def ~= nil, "%s is a move", id)
    a.moves[#a.moves + 1] = { id = id, pp = def and def.pp or 10, maxPp = def and def.pp or 10 }
  end
  -- A second Pokémon to look at on the SWITCH screens
  -- (docs/dev/switch-effectiveness-plan.md): × on Lick (Ghost on a Normal
  -- type), ▼ on Vine Whip, ▲ on Ice Beam, nothing on Growl.
  local c = Mon.new(data, "BULBASAUR", 30)
  c.moves = {}
  for _, id in ipairs({ "VINE_WHIP", "ICE_BEAM", "LICK", "GROWL" }) do
    local def = data.moves[id]
    L.check(def ~= nil, "%s is a move", id)
    c.moves[#c.moves + 1] = { id = id, pp = def and def.pp or 10, maxPp = def and def.pp or 10 }
  end
  save.party = { a, c }
  -- A species met for the first time gets no mark (info unlocks, decision 13).
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.seen.PIDGEY = nil
  L.check(world:startBattle({ wild = Mon.new(data, "PIDGEY", 5, { wild = true }) }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  for _ = 1, 400 do
    if screen.phase == "menu" then break end
    L.U.tap(game, "a") L.U.wait(2)
  end
  L.check(screen.phase == "menu", "the battle menu")
  local b = screen.battle
  L.check(b.cartFirstMeet and b.cartFirstMeet.PIDGEY, "a Pidgey never seen: a first meeting")
  local first = {}
  for _, m in ipairs(a.moves) do first[#first + 1] = Chevrons.forMove(b, b.player, b.enemy, m.id) or "-" end
  L.check(table.concat(first, ",") == "-,-,-,-", "the first meeting: no mark (%s)", table.concat(first, ","))
  L.U.tap(game, "a") L.U.wait(10)
  L.U.still(game, L.out .. "/chevrons-first-meeting.png")
  L.U.tap(game, "b") L.U.wait(10)
  b.cartFirstMeet = nil
  L.say("stand-in: the next meeting (the Pidgey is seen now)")
  local marks = {}
  for _, m in ipairs(a.moves) do
    marks[m.id] = Chevrons.forMove(b, b.player, b.enemy, m.id) or "-"
    L.say("%s: %s", m.id, marks[m.id])
  end
  L.check(marks.EARTHQUAKE == "×", "Earthquake on a Pidgey: ×")
  L.check(marks.THUNDERSHOCK == "▲", "Thunder Shock on a Pidgey: ▲")
  L.check(marks.ROCK_THROW == "▲", "Rock Throw on a Pidgey: ▲")
  L.check(marks.GROWL == "-", "Growl: nothing")
  L.U.tap(game, "a") L.U.wait(10)
  L.check(screen.phase == "moves", "the FIGHT list is open")
  L.U.still(game, L.out .. "/chevrons-on.png")
  Options.set(save, "effectiveness", false)
  L.U.wait(4)
  L.U.still(game, L.out .. "/chevrons-off.png")
  -- The SWITCH screens: the party's side card (the colour alone) and the
  -- summary's Moves tab (the colour and the arrows), with the option on.
  Options.set(save, "effectiveness", true)
  L.U.tap(game, "b") L.U.wait(10)
  L.check(screen.phase == "menu", "back on the battle menu")
  local benched = {}
  for _, m in ipairs(c.moves) do benched[#benched + 1] = Chevrons.forParty(game, c, m.id) or "-" end
  L.check(table.concat(benched, ",") == "▼,▲,×,-", "the benched Bulbasaur's marks (%s)", table.concat(benched, ","))
  L.U.tap(game, "right") L.U.wait(4)
  L.U.tap(game, "a") L.U.wait(20)
  local party = game.stack:top()
  L.check(party ~= screen and party.party ~= nil, "the party menu over the battle")
  L.U.still(game, L.out .. "/chevrons-switch-card-active.png")
  L.U.tap(game, "down") L.U.wait(10)
  L.U.still(game, L.out .. "/chevrons-switch-card.png")
  Options.set(save, "effectiveness", false)
  L.U.wait(4)
  L.U.still(game, L.out .. "/chevrons-switch-card-off.png")
  Options.set(save, "effectiveness", true)
  L.U.tap(game, "a") L.U.wait(10)
  L.check(party.submenu ~= nil, "the Pokémon's submenu")
  for i, item in ipairs(party.submenu and party.submenu.items or {}) do
    if item.id == "STATS" then
      for _ = 2, i do L.U.tap(game, "down") L.U.wait(4) end
    end
  end
  L.U.tap(game, "a") L.U.wait(20)
  local summary = game.stack:top()
  L.check(summary ~= party, "the summary over the party menu")
  L.U.tap(game, "right") L.U.wait(8)
  L.U.tap(game, "right") L.U.wait(8)
  L.U.still(game, L.out .. "/chevrons-switch-moves.png")
  L.U.tap(game, "a") L.U.wait(8)
  L.U.tap(game, "down") L.U.wait(8)
  L.U.still(game, L.out .. "/chevrons-switch-moves-cursor.png")
  for _ = 1, 20 do
    if game.stack:top() == screen then break end
    L.U.tap(game, "b") L.U.wait(8)
  end
  L.check(game.stack:top() == screen and screen.phase == "menu", "back on the battle menu")
  -- Out of the battle: B to the menu, then run.
  screen.battle.enemy.hp = 0
  for _ = 1, 600 do
    if game.stack:top() ~= screen then
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
    end
    L.U.tap(game, "a") L.U.wait(2)
  end
  L.pass("the chevrons: ×, ▲ and nothing on a Pidgey, drawn on the FIGHT list")
end
