-- The Fuchsia aquarium and the fossils of Polished 3.3.0.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/aquarium.lua
--
-- The tanks on a weekday and at the weekend, when three of them change
-- (MonIconObjects.lua: the Pokemon keeps its object's own colours); the sign
-- of one shows its Pokemon and puts it in the Pokedex as seen.  Then the
-- museum's scientist, with the three fossils in the bag, brings back the
-- second of the menu and turns to his bench (`memcall`, NewCommands.lua).
--
-- Stand-ins: the warps, the weekday and the hour, the fossils in the bag.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local function go(game, map, x, y, facing)
  game.world:setMap(map, x, y, facing or "up")
  W.settle(game.world)
  L.U.wait(10)
end

local function tank(world)
  local out = {}
  for _, npc in ipairs(world.npcs) do
    local icon = npc.def.monIcon
    if npc.def.polishedSprite == "SPRITE_AQUARIUM_MON" then out[#out + 1] = icon.species .. ":" .. icon.form end
  end
  table.sort(out)
  return table.concat(out, " ")
end

local function aquarium(game)
  local world, seen = game.world, {}
  world.clockHour = 12
  for _, day in ipairs({ { "weekday", 3 }, { "weekend", 6 } }) do
    world.clockDay = day[2]
    for floor = 1, 2 do
      for _, x in ipairs({ 3, 14 }) do
        go(game, ("FUCHSIA_AQUARIUM_%dF"):format(floor), x, 6)
        L.U.shot(game, ("%s/aquarium-%s-%df-%d.png"):format(L.out, day[1], floor, x))
      end
      seen[day[1] .. floor] = tank(world)
      L.say("%s, floor %d: %s", day[1], floor, seen[day[1] .. floor])
    end
  end
  L.check(seen.weekday1 ~= seen.weekend1 and seen.weekday2 ~= seen.weekend2, "the tanks change at the weekend")
end

local function sign(game)
  local dex = game.save.pokedex
  go(game, "FUCHSIA_AQUARIUM_1F", 16, 6)
  dex.seen.CHINCHOU = nil
  local before = game.world.lastText or false
  L.U.tap(game, "a")
  L.waitFor("the Pokemon's picture", function()
    if game.world.pokePic then return true end
    if game.world.textbox then L.U.tap(game, "a") end
  end, 600)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/aquarium-sign.png")
  local pages = W.talkThrough(game, "the sign", nil, nil, before)
  L.check(#pages > 0, "the sign says: %s", (tostring(pages[1]):gsub("\n", " ")))
  L.check(dex.seen.CHINCHOU, "Chinchou is seen")
end

-- A at every page until the menu of fossils is up.
local function fossils(game)
  local world, save = game.world, game.save
  save.inventory = save.inventory or {}
  save.inventory.HELIX_FOSSIL, save.inventory.DOME_FOSSIL, save.inventory.OLD_AMBER = 1, 1, 1
  go(game, "PEWTER_MUSEUM_OF_SCIENCE_1F", 18, 4)
  local party = #save.party
  L.U.tap(game, "a")
  L.waitFor("the menu of fossils", function()
    local top = game.stack:top()
    if top and top.header and top.row then return true end
    if world.textbox then L.U.tap(game, "a") end
    return false
  end, 1200)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/fossils-menu.png")
  L.U.tap(game, "down")
  L.U.wait(5)
  L.say("the menu's row %d", game.stack:top().row)
  L.U.tap(game, "a")
  local turned, faced
  for _ = 1, 3000 do
    for _, npc in ipairs(world.npcs) do
      if npc.cellX == 18 and npc.cellY == 3 then
        faced = faced or npc.facing == "down"
        turned = faced and npc.facing == "right"
      end
    end
    if #save.party > party and turned then break end
    L.U.tap(game, "a")
    L.U.wait(4)
  end
  L.U.shot(game, L.out .. "/fossils-given.png")
  L.check(#save.party == party + 1, "a Pokemon came back")
  L.check(save.party[#save.party].species == "KABUTO", "the Dome Fossil's (%s)", save.party[#save.party].species)
  L.check((save.inventory.DOME_FOSSIL or 0) == 0 and save.inventory.HELIX_FOSSIL == 1, "the fossil was taken")
  L.check(turned, "the scientist turned to his bench")
end

return function(game)
  L.open("aquarium")
  L.U.wait(30)
  L.start(game, "aquarium", { party = 1 })
  love.window.setMode(1280, 720, { resizable = true })
  aquarium(game)
  sign(game)
  fossils(game)
  L.pass("the aquarium and the fossils")
end
