-- Fly inside Kanto after the League (gpicart's playtest, 2026-12-02): the
-- Hall of Fame is read from the game's own record (save.hallOfFame), so the
-- Fly screen opened in Cerulean shows all of Kanto and a visited city is
-- reachable.  Before the fix the map stayed at Indigo Plateau's corner
-- (save.flags.HALL_OF_FAME, which nothing writes) and no Kanto city could
-- be picked.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/flykanto.lua
--
-- Stand-ins, all logged: the Johto flypoints, Indigo Plateau, Cerulean,
-- Vermilion and Saffron (the Kanto ones gpicart's save has), the Hall of
-- Fame record, a Pidgeot with Fly, the Storm Badge, no Super Fly.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end
local function shot(game, label) L.U.still(game, L.out .. "/flykanto-" .. label .. ".png") end

local KANTO = { SPAWN_INDIGO = true, SPAWN_CERULEAN = true, SPAWN_VERMILION = true, SPAWN_SAFFRON = true }

return function(game)
  L.open("flykanto")
  L.U.wait(30)
  local save = game.save
  local world = game.world
  local PG = cartModule(game, "ui.Pokegear")

  local johto = true
  for _, row in ipairs(FieldMoves.FLYPOINTS) do
    if row.spawn == "SPAWN_PALLET" then johto = false end
    if row.spawn == "SPAWN_SHAMOUTI" then johto = nil end
    if johto == nil then break end
    save.engineFlags[row.flag] = (johto or KANTO[row.spawn]) and true or nil
  end
  save[PG.SUPER_FLY] = nil
  save.flags = save.flags or {}
  save.flags.HALL_OF_FAME = nil
  save.hallOfFame = { count = 1, entered = true, teams = {} }
  local mon = Mon.new(game.data, "PIDGEOT", 60)
  mon.moves = { { id = "FLY", pp = 15, maxPp = 15 } }
  save.party = { mon }
  save.player.badges.STORM = true
  L.say("stand-in: Johto + Indigo/Cerulean/Vermilion/Saffron visited, the Hall of Fame record, Pidgeot with Fly, Storm Badge")
  L.check(PG.hofEntered(save), "the Hall of Fame counts from save.hallOfFame alone")

  world:warpToMapId("CERULEAN_CITY", 14, 18, "left")
  L.U.wait(120)

  L.check(world:openFlyMap(mon), "the Fly screen opens")
  L.U.wait(30)
  local gear = game.stack:top()
  L.check((gear.flyRegion or gear:polishedRegion()) == "kanto", "it opens on Kanto (%s)",
    tostring(gear.flyRegion or gear:polishedRegion()))
  local names = {}
  for _, row in ipairs(gear.fly or {}) do names[#names + 1] = row.landmark end
  L.say("offered: %s", table.concat(names, ", "))
  L.check(#names == 4, "Indigo, Cerulean, Vermilion, Saffron offered (%d)", #names)
  shot(game, "1-cerulean")
  for _, key in ipairs({ "VERMILION_CITY", "SAFFRON_CITY" }) do
    L.check(L.cursorTo(gear, key), "the cursor on %s", key)
    L.U.wait(10)
    L.check(gear:flyRow() ~= nil, "a ring under the cursor on %s", key)
  end
  shot(game, "2-saffron")
  game.driverSpeed = 1
  L.U.tap(game, "a")
  L.waitFor("the flight lands on Saffron", function()
    local w = game.world
    return w.map and w.map.id == "SAFFRON_CITY" and not w.flyAnim and not w.mapSetup
  end, 1500)
  game.driverSpeed = nil
  L.U.wait(30)
  shot(game, "3-landed")
  L.pass("Fly inside Kanto after the League: visited cities offered and reachable")
end
