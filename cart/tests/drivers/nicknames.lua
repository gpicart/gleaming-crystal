-- The rivals' nicknames (docs/dev/rival-nicknames-plan.md): Cap's Route 31
-- gate battle, with shots of the opening (the "sent out" line and the enemy
-- HUD) and the enemy party's names read off the battle.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/nicknames.lua
--
-- Stand-ins, logged: a strong party, the warp to the gate.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "nicknames")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

return function(game)
  L.open("nicknames")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  save.gleamingRivals = {}
  local lead = Mon.new(data, "TYPHLOSION", 30)
  lead.moves = { mv("FLAMETHROWER"), mv("QUICK_ATTACK"), mv("SMOKESCREEN"), mv("EMBER") }
  save.party = { lead }
  L.say("stand-in: a lone L30 Typhlosion")

  local texts, names, seen = {}, nil, false
  P.input = function(top)
    if seen or not (top and type(top.battle) == "table") then return nil end
    seen = true
    local battle = top.battle
    local emit = battle.emit
    battle.emit = function(self, ev, ...)
      if type(ev) == "table" and type(ev.text) == "string" then texts[#texts + 1] = ev.text end
      return emit(self, ev, ...)
    end
    names = {}
    for i, mon in ipairs(battle.enemyParty or {}) do
      names[i] = ("%s=%s"):format(tostring(mon.species), tostring(mon.nickname))
    end
    -- The opening, a shot every 30 frames, A every 90 to page the intro.
    for k = 1, 16 do
      L.U.wait(30)
      P.shot(game, ("open-%02d"):format(k))
      if k % 3 == 0 then L.U.tap(game, "a") end
    end
    return nil
  end

  local Rivals
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Rivals") == "runtime.Rivals" and type(value) == "table"
        and value.byKey then
      Rivals = value
    end
  end
  L.check(Rivals and not Rivals.state.off, "the cart's Rivals is loaded and on")
  local cap = Rivals.byKey("cap")
  -- Battle 1 lapses once Falkner is beaten (EVENT_BEAT_FALKNER, 740).
  game.world.events:set(740, false)
  L.say("EXTRAS %s, badges %s", tostring(save.options and save.options.extras),
    tostring(save.player and save.player.badges and #save.player.badges))
  world:warpToMapId("ROUTE_31_VIOLET_GATE", 8, 4, "left"); P.settle(game)
  L.check(P.npcAt(game.world, cap.battles[1].at[1], cap.battles[1].at[2]) ~= nil, "Cap waits in Route 31's gate")
  P.walkTo(game, 4, 4)
  local pages = P.through(game, "Cap at the gate")
  P.settle(game)
  L.say("gate pages: %s", P.joined(pages):sub(1, 400))

  L.say("enemy party: %s", table.concat(names or {}, ", "))
  L.check(names and names[1] == "MAREEP=Beacon", "Cap's Mareep is Beacon (%s)", tostring(names and names[1]))
  L.check(names and names[2] == "SQUIRTLE=Cannon", "Cap's Squirtle is Cannon (%s)", tostring(names and names[2]))
  local sent = {}
  for _, t in ipairs(texts) do
    if t:find("sent out", 1, true) or t:find("Beacon", 1, true) or t:find("Cannon", 1, true) then
      sent[#sent + 1] = (t:gsub("\n", " / "))
    end
  end
  for i, t in ipairs(sent) do L.say("line %d: %s", i, t) end
  L.check(#sent > 0 and table.concat(sent, " "):find("Beacon", 1, true) ~= nil, "a battle line names Beacon")
  L.pass("Cap's gate battle: Beacon and Cannon in the party and the lines")
end
