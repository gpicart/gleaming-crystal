-- A weather ability in the running game plays its weather move's animation
-- (WeatherAbility's PlayBattleAnimDE): a wild Politoed with Drizzle (its
-- third slot) opens the battle with its banner, Rain Dance's animation from
-- Polished's data, then "It started to rain!".
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/weatheranims.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

return function(game)
  L.open("weatheranims")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  save.party = { Mon.new(data, "CYNDAQUIL", 30) }
  local foe = Mon.new(data, "POLITOED", 30, { wild = true })
  foe.dvs.abilitySlot = 3
  L.check(world:startBattle({ wild = foe }), "a wild battle with a Drizzle Politoed starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)

  -- What the screen did, in order: the animations it started and the lines
  -- it showed.
  local order = {}
  local showPages = screen.showPages
  screen.showPages = function(self, text, ...)
    order[#order + 1] = "line:" .. tostring(text):gsub("[\n\v\f]", " ")
    return showPages(self, text, ...)
  end
  local lastAnim, picture
  for _ = 1, 3000 do
    if screen.phase == "menu" then break end
    local anim = screen.anim
    if anim and anim ~= lastAnim then
      lastAnim = anim
      order[#order + 1] = "anim:" .. tostring(anim.animId) .. (anim.cartPolished and "(polished)" or "")
      if anim.animId == "RAIN_DANCE" then picture = 0 end
    end
    if picture then
      picture = picture + 1
      if picture == 30 then L.U.still(game, ("%s/weatheranims-drizzle.png"):format(L.out)) end
    end
    if not screen.anim then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  screen.showPages = showPages
  L.say("the battle opened with: %s", table.concat(order, " | "))
  L.check(screen.phase == "menu", "the battle menu")
  L.check(screen.battle.weather == "rain", "it rains")

  local banner, anim, line
  for i, step in ipairs(order) do
    if not banner and step:find("Drizzle", 1, true) then banner = i end
    if not anim and step:find("anim:RAIN_DANCE(polished)", 1, true) then anim = i end
    if not line and step:find("It started to rain!", 1, true) then line = i end
  end
  L.check(anim ~= nil, "Drizzle plays Rain Dance's animation, Polished's script")
  L.check(line ~= nil, "and says \"It started to rain!\"")
  L.check(anim and line and anim < line and (not banner or banner < anim),
    "in Polished's order: banner, animation, line (%s/%s/%s)", tostring(banner), tostring(anim), tostring(line))
  L.pass("weatheranims")
end
