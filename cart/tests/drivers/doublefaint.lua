-- Phase 34, PR 2: the double faint (docs/dev/phase34.md, "The double
-- faint").
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/doublefaint.lua
--
-- Two trainer battles on the real battle screen, a lead at 1 HP that knows
-- only Growl and a healthy Totodile behind it, a foe that knows only Tackle
-- and a sandstorm up:
-- 1. The foe at 1 HP: its Tackle knocks out the lead and the sandstorm
--    knocks out the foe, the trainer's last.  The battle is won and no
--    "Which PKMN?" list opens (the ROM opens none:
--    tools/rom/double_faint.py); the engine had queued one, which the cart
--    dropped (DoubleFaint.state.dropped).
-- 2. The foe at full HP: the lead faints and the list opens, as before.
-- 3. Phase 36, PR 2 (Navel's stall on Hard): two foes at 1 HP and a healthy
--    lead.  The lead's Tackle knocks out the first; in SHIFT style the
--    second is offered before the end of the turn, and the sandstorm then
--    knocks it out and wins (as on the ROM: HandleBetweenTurnEffects
--    replaces the fainted foe, OfferSwitch included, before HandleWeather).
--    The drivers' fight answers YES, the party list opens over the won
--    battle, and it is left with B: the battle ends and the world is back.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "doublefaint")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("doublefaint")
  L.U.wait(30)
  local data = game.data
  local DoubleFaint = require("mods.gleaming_crystal.runtime.battle.DoubleFaint")
  local function mon(species, level, moves, hp)
    local m = Mon.new(data, species, level)
    m.moves = {}
    for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    m.item = nil
    m.hp = hp or m.maxHp
    return m
  end
  game.world:warpToMapId("ROUTE_29", 50, 8, "down"); P.settle(game)
  L.say("stand-in: Route 29, two battles built by hand")
  local savedParty = game.save.party

  -- Arms the sandstorm on the battle the screen makes.
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then b.weather, b.weatherTurns = "sandstorm", 5 end
    return b
  end

  local function scene(label, foeHp)
    game.save.party = { mon("PIDGEY", 20, { "GROWL" }, 1), mon("TOTODILE", 30, { "TACKLE" }) }
    local foe = mon("RATTATA", 40, { "TACKLE" }, foeHp)
    local trainer = { name = "TEST", party = { foe }, items = {}, attributes = { 0, 0, 25, 0, 0, 0, 0 } }
    L.check(game.world:startBattle({ trainer = trainer }), "%s: the battle starts", label)
    local screen
    L.waitFor("the battle", function()
      local t = game.stack:top()
      if t and t.battle then screen = t return true end
    end, 600)
    local list = false
    for _ = 1, 3000 do
      local top = game.stack:top()
      if top ~= screen then
        if top == nil or not screen.game then break end
        if top.screenId == "Gen2PartyMenu" and top.promptKey == "which" then
          list = true
          if screen.battle.over then L.say("%s: the list is open over a battle that is over", label) end
          local m = (game.save.party or {})[top.index or 1]
          if m and (m.hp or 0) > 0 then L.U.tap(game, "a") else L.U.tap(game, "down") end
        else
          L.U.tap(game, "a")
        end
      elseif screen.phase == "menu" then
        if not screen.battle.player or screen.battle.player.species ~= "PIDGEY" then
          screen.battle.enemy.hp = 1
        end
        L.U.tap(game, "a"); L.U.wait(4)
        if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
      else
        L.U.tap(game, "a")
      end
      L.U.wait(2)
      if game.stack:top() == nil and screen.phase == "done" then break end
    end
    P.settle(game); L.U.wait(20)
    return screen.battle and screen.battle.outcome, list
  end

  local before = DoubleFaint.state.dropped
  local outcome, list = scene("the foe at 1 HP", 1)
  L.check(outcome == "win", "1: the battle is won (%s)", tostring(outcome))
  L.check(not list, "1: no Which PKMN? list opened")
  L.check(DoubleFaint.state.dropped > before, "1: the engine's queued list was dropped (%d)",
    DoubleFaint.state.dropped - before)

  before = DoubleFaint.state.dropped
  outcome, list = scene("the foe at full HP", nil)
  L.check(list, "2: the lead's faint opens the list")
  L.check(outcome == "win", "2: and the Totodile wins (%s)", tostring(outcome))
  L.check(DoubleFaint.state.dropped == before, "2: nothing dropped")

  -- 3. The offer over a won battle, through the drivers' own fight.
  game.save.party = { mon("TOTODILE", 40, { "TACKLE" }), mon("PIDGEY", 20, { "GROWL" }) }
  local foes = { mon("RATTATA", 10, { "TACKLE" }, 1), mon("RATTATA", 10, { "TACKLE" }, 1) }
  local offered = false
  local BattleState = require("src.ui.gen2.BattleState")
  local offer = BattleState.offerShiftSwitch
  BattleState.offerShiftSwitch = function(self, ...)
    offered = offered or (self.battle and self.battle.over and "over") or "live"
    return offer(self, ...)
  end
  L.check(game.world:startBattle({ trainer = { name = "TEST", party = foes, items = {},
    attributes = { 0, 0, 25, 0, 0, 0, 0 } } }), "3: the battle starts")
  L.waitFor("the battle", function()
    local t = game.stack:top()
    return t and type(t.battle) == "table"
  end, 600)
  local entry = P.fight(game, "the offer over a won battle")
  BattleState.offerShiftSwitch = offer
  P.settle(game)
  L.check(offered == "over", "3: the next foe is offered over a battle the sandstorm then wins (%s)", tostring(offered))
  L.check(entry and entry.outcome == "win", "3: won (%s)", tostring(entry and entry.outcome))
  L.check(not (game.world and game.world.battleActive), "3: the battle is closed and the world is back")

  Battle.new = newBattle
  game.save.party = savedParty
  L.pass("the double faint: no forced list over a won battle; the list after a plain faint; the shift offer over a won battle left with B")
end
