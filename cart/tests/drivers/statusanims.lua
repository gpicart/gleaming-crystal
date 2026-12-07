-- Polished's status animations in the running game (gpicart's playtest,
-- 2026-11-18: confused by a faster foe, the mon seemed to attack as if it
-- were not, since the check had a line and no animation).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/statusanims.lua
--
-- A wild Zubat that knows only Confuse Ray and outspeeds the player: on the
-- first turn the screen plays Confuse Ray, ANIM_CONFUSED on the player's
-- mon, "became confused!", then that same turn's check, "is confused!",
-- with ANIM_CONFUSED again, all from Polished's scripts.  Then the player's
-- mon is paralyzed and put to sleep by hand and the screen plays ANIM_SLP
-- before "fast asleep" (pictures kept).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function onlyMove(mon, id)
  mon.moves = { { id = id, pp = 30, maxPp = 30 } }
  return mon
end

-- One turn through the screen: the animations it started and the lines it
-- showed, in order, until the menu is back.
local function turn(game, screen, action, shots)
  local order = {}
  local showPages = screen.showPages
  screen.showPages = function(self, text, ...)
    order[#order + 1] = "line:" .. tostring(text):gsub("[\n\v\f]", " ")
    return showPages(self, text, ...)
  end
  screen:submit(action)
  local lastAnim, pictured = nil, {}
  for frame = 1, 4000 do
    local anim = screen.anim
    if anim and anim ~= lastAnim then
      lastAnim = anim
      order[#order + 1] = "anim:" .. tostring(anim.animId) .. (anim.cartPolished and "(polished)" or "")
      if shots and shots[anim.animId] and not pictured[anim.animId] then pictured[anim.animId] = frame + 20 end
    end
    for id, at in pairs(pictured) do
      if at == frame then L.U.still(game, ("%s/statusanims-%s.png"):format(L.out, id:lower():gsub("^anim_", ""))) end
    end
    if screen.phase == "menu" or (screen.battle and screen.battle.over) then break end
    if not screen.anim and frame % 6 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  screen.showPages = showPages
  return order
end

local function index(order, pattern, from)
  for i = from or 1, #order do
    if order[i]:find(pattern, 1, true) then return i end
  end
end

return function(game)
  L.open("statusanims")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  save.party = { onlyMove(Mon.new(data, "CYNDAQUIL", 30), "TACKLE") }
  local foe = onlyMove(Mon.new(data, "ZUBAT", 30, { wild = true }), "CONFUSE_RAY")
  L.check(world:startBattle({ wild = foe }), "a wild battle with a Zubat that knows only Confuse Ray starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.waitFor("the battle menu", function()
    if screen.phase ~= "menu" then L.U.tap(game, "a") end
    return screen.phase == "menu"
  end, 3000)
  screen.battle.enemy.stats.speed = 999

  local order = turn(game, screen, { kind = "move", move = "TACKLE", index = 1 }, { ANIM_CONFUSED = true })
  L.say("the Confuse Ray turn: %s", table.concat(order, " | "))
  local ray = index(order, "anim:CONFUSE_RAY")
  local stars = index(order, "anim:ANIM_CONFUSED(polished)", ray)
  local became = index(order, "became confused", stars)
  local check = index(order, "is confused", became)
  local again = index(order, "anim:ANIM_CONFUSED(polished)", check)
  L.check(ray and stars and became, "Confuse Ray, Polished's ANIM_CONFUSED, then \"became confused!\"")
  L.check(check and again, "and the same turn's check: \"is confused!\" with ANIM_CONFUSED again")

  local mon = screen.battle.player
  screen.battle:volatile(mon).confuseCount = nil
  mon.status, mon.statusTurns = "sleep", 3
  order = turn(game, screen, { kind = "move", move = "TACKLE", index = 1 }, { ANIM_SLP = true })
  L.say("the sleep turn: %s", table.concat(order, " | "))
  local slp = index(order, "anim:ANIM_SLP(polished)")
  local asleep = index(order, "fast asleep")
  L.check(slp and asleep and slp < asleep, "asleep: ANIM_SLP, then \"fast asleep\"")
  L.pass("statusanims")
end
