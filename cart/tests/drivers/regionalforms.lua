-- The regional forms of the rods, the Headbutt trees and the DexNav's call.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/regionalforms.lua
--
-- 1. Rugged Road South, Good Rod: every Qwilfish hooked is Hisuian (Polished's
--    FISHGROUP_HISUIAN_QWILFISH), never Johto's.
-- 2. The same with WILD SCALING and a level 70 party: the rare Qwilfish
--    comes as Overqwil (the Hisuian line), and the DexNav's Good Rod line
--    shows Overqwil.
-- 3. Route 42's Apricorn trees: a Voltorb from Headbutt is Hisuian; with
--    WILD SCALING, Hisuian Electrode.
-- 4. Snowtop Mountain with WILD SCALING: the DexNav's Sneasler row (from
--    Hisuian Sneasel) calls a Sneasler, not a Weavile.
--
-- Stand-ins, all logged: the party, the options, the warps, every cast
-- bites, the tree rolls, the Good Rod.  The battles are not fought: each
-- wild mon is made and checked, and the DexNav's call is left at its start.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "regionalforms")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("regionalforms")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Forms = runtimeModule("runtime.Forms")
  local Fishing = runtimeModule("runtime.Fishing")
  local DexNav = runtimeModule("runtime.DexNav")
  local Options = runtimeModule("runtime.Options")
  L.check(Forms and Fishing and DexNav and Options, "the cart's Forms, Fishing, DexNav and Options are loaded")
  local Encounter = require("src.battle.gen2.Encounter")
  local world = game.world

  save.party = { Mon.new(data, "QUILAVA", 20) }
  save.inventory = save.inventory or {}
  save.inventory.GOOD_ROD = 1
  Options.set(save, "wildScaling", false)
  L.say("stand-in: a level 20 Quilava, the Good Rod, WILD SCALING off")

  local function warp(map, dir)
    local def = world.maps and world.maps[map]
    local w = def and def.warps and def.warps[1]
    local x, y = (w and (w.x or w[1])) or 4, (w and (w.y or w[2])) or 4
    world:warpToMapId(map, x, y, dir or "down")
    P.settle(game)
    L.say("stand-in: the warp into %s at (%s,%s)", map, tostring(x), tostring(y))
  end
  local function formOf(mon) return mon and Forms.of(mon) or "plain" end

  local triggers = Encounter.triggers
  Encounter.triggers = function() return true end
  L.say("stand-in: every cast bites")
  local function fish(n)
    local got = {}
    for _ = 1, n do
      local outcome, wild = world:rollFishing("GOOD_ROD")
      Fishing.state.hooked = nil
      if outcome == "battle" and wild then
        local k = wild.species .. "/" .. tostring(formOf(wild))
        got[k] = (got[k] or 0) + 1
      end
      Forms.state.pending = nil
    end
    local keys = {}
    for k, c in pairs(got) do keys[#keys + 1] = k .. " x" .. c end
    table.sort(keys)
    return got, table.concat(keys, ", ")
  end

  -- 1. Rugged Road South, no scaling: a bank facing water (fishchain.lua's
  -- search).
  warp("RUGGED_ROAD_SOUTH")
  local Permissions = require("src.world.gen2.Permissions")
  local spot
  for y = 4, world.map.height * 2 - 5 do
    for x = 4, world.map.width * 2 - 5 do
      if not spot and world.map:isWalkableCell(x, y) and not world:npcAt(x, y) then
        for _, d in ipairs({ { 0, 1, "down" }, { 1, 0, "right" }, { -1, 0, "left" }, { 0, -1, "up" } }) do
          if not spot and Permissions.isWater(world:cellCollisionAcross(world.map, x + d[1], y + d[2])) then
            spot = { x, y, d[3] }
          end
        end
      end
    end
  end
  L.check(spot ~= nil, "Rugged Road South has a bank")
  if not spot then return end
  world:warpToMapId("RUGGED_ROAD_SOUTH", spot[1], spot[2], spot[3])
  P.settle(game)
  world.player.facing = spot[3]
  L.say("stand-in: on the bank at (%d,%d) facing %s", spot[1], spot[2], spot[3])
  local got, text = fish(400)
  L.say("Good Rod, Rugged Road South: %s", text)
  L.check((got["QWILFISH/HISUIAN_FORM"] or 0) > 0, "a Hisuian Qwilfish bites")
  L.check((got["QWILFISH/plain"] or 0) == 0, "never a Johto Qwilfish")

  -- 2. With WILD SCALING.
  Options.set(save, "wildScaling", true)
  save.party = { Mon.new(data, "TYPHLOSION", 70), Mon.new(data, "FERALIGATR", 70), Mon.new(data, "MEGANIUM", 70) }
  L.say("stand-in: WILD SCALING on, a level 70 party")
  got, text = fish(400)
  L.say("Good Rod, scaled: %s", text)
  L.check((got["OVERQWIL/plain"] or 0) > 0, "the rare Qwilfish comes as Overqwil")
  L.check((got["QWILFISH/plain"] or 0) == 0, "never a Johto Qwilfish")
  local info = DexNav.read(game)
  local good
  for _, page in ipairs(info.pages or {}) do
    if page.id == "GOOD_ROD" then good = page end
  end
  local names = {}
  for _, row in ipairs(good and good.rows or {}) do names[#names + 1] = row.species .. "/" .. tostring(row.form) end
  L.say("the DexNav's Good Rod line: %s", table.concat(names, ", "))
  local overqwil = false
  for _, row in ipairs(good and good.rows or {}) do
    if row.species == "OVERQWIL" and row.evolvedFrom then overqwil = true end
  end
  L.check(overqwil, "the DexNav shows Overqwil on the Good Rod")
  Encounter.triggers = triggers

  -- 3. Route 42's trees.
  local function shake(n)
    local out = {}
    local i = 0
    for _ = 1, n do
      i = i + 1
      local roll = Encounter.treeSlot(world.encounters, "ROUTE_42", i % 40, (i * 7) % 30,
        function(m) return math.random(m) - 1 end, { otId = save.player and save.player.id or 0, engine = "crystal" })
      if roll and roll.species then
        local wild = Mon.new(data, roll.species, roll.level, { wild = true })
        local k = roll.species .. "/" .. tostring(formOf(wild))
        out[k] = (out[k] or 0) + 1
      end
      Forms.state.pending = nil
    end
    local keys = {}
    for k, c in pairs(out) do keys[#keys + 1] = k .. " x" .. c end
    table.sort(keys)
    return out, table.concat(keys, ", ")
  end
  Options.set(save, "wildScaling", false)
  save.party = { Mon.new(data, "QUILAVA", 20) }
  warp("ROUTE_42")
  got, text = shake(1500)
  L.say("Route 42's trees: %s", text)
  L.check((got["VOLTORB/HISUIAN_FORM"] or 0) > 0, "a Hisuian Voltorb")
  L.check((got["VOLTORB/plain"] or 0) == 0, "never a plain Voltorb")
  Options.set(save, "wildScaling", true)
  save.party = { Mon.new(data, "TYPHLOSION", 70), Mon.new(data, "FERALIGATR", 70), Mon.new(data, "MEGANIUM", 70) }
  got, text = shake(1500)
  L.say("Route 42's trees, scaled: %s", text)
  L.check((got["ELECTRODE/HISUIAN_FORM"] or 0) > 0, "the scaled Voltorb is a Hisuian Electrode")
  L.check((got["ELECTRODE/plain"] or 0) == 0 and (got["VOLTORB/plain"] or 0) == 0, "never a plain one")

  -- 4. Snowtop Mountain's Sneasler.
  warp("SNOWTOP_MOUNTAIN_INSIDE")
  info = DexNav.read(game)
  local row
  for _, page in ipairs(info.pages or {}) do
    for _, r in ipairs(page.rows) do
      if r.species == "SNEASLER" then row = row or r end
    end
  end
  L.check(row ~= nil, "the DexNav has a Sneasler row")
  if not row then return end
  save.inventory.NAV_ANTENNA = 1
  local started, why = DexNav.call(game, info, row, function() end)
  L.check(started, "the call starts a battle (%s)", tostring(why))
  local enemy
  L.waitFor("the battle", function()
    local t = game.stack:top()
    if t and t.battle and t.battle.enemy then enemy = t.battle.enemy return true end
    return false
  end, 600)
  L.check(enemy and enemy.species == "SNEASLER", "the call gives a Sneasler (%s)", tostring(enemy and enemy.species))
  if enemy then L.U.still(game, L.out .. "/regionalforms-sneasler.png") end
  L.pass("regional forms: the rods, the trees and the DexNav's call keep the list's form")
end
