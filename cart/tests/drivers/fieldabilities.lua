-- Polished's abilities out of battle in the running game (docs/dev/
-- phase4-plan.md, PR 5b).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/fieldabilities.lua
--
-- 1. On a Route 29 grass cell, the engine's own World:tryWildEncounter many
--    times over with a lead of each kind: Sentret's Run Away (the map's
--    rate), Diglett's Arena Trap (double), Grimer's Stench (half).
-- 2. The encounter.roll chain on a map with Electric slots: Mareep's Static
--    pulls them about half the time more.
-- 3. battle.ended after a win: Natural Cure, and Pickup on a party of
--    Meowth at about 10%, with the line queued for the overworld.
-- 4. Eggs: Slugma's Magma Armor ticks an egg twice.
-- 5. Poison on the field: a mon at 1 HP recovers with Polished's line,
--    Gliscor's Poison Heal takes nothing.
--
-- Stand-ins: the player is put on the map with World:warpToMapId,
-- World:startBattle is replaced by a counter for part 1, and the battle's
-- end is the event, not a fought battle.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")
local Runtime = require("src.mods.Runtime")
local Encounter = require("src.battle.gen2.Encounter")
local Breeding = require("src.core.gen2.Breeding")
local StepEvents = require("src.world.gen2.StepEvents")

return function(game)
  L.open("fieldabilities")
  L.U.wait(5)
  local world, data = game.world, game.data
  L.check(world, "a world is up")
  world.clockHour = 12

  local function mon(species, level, slot)
    local m = Mon.new(data, species, level or 20, {})
    if slot then m.dvs.abilitySlot = slot end
    return m
  end

  -- 1. The rate.
  world:warpToMapId("ROUTE_29", 10, 10, "down")
  L.U.wait(30)
  local map = world.map
  local cell
  for y = 0, map.def.height * 2 - 1 do
    for x = 0, map.def.width * 2 - 1 do
      if not cell and map:isGrassCell(x, y) then cell = { x, y } end
    end
  end
  L.check(cell ~= nil, "Route 29 has grass")
  world:warpToMapId("ROUTE_29", cell[1], cell[2], "down")
  L.U.wait(30)
  local rate = Encounter.grassRate(world:wildTables(), "ROUTE_29", world.tod)
  L.say("Route 29's grass rate: %d/256 (%s)", rate, tostring(world.tod))
  L.check(rate > 0, "the map has a grass rate")

  local started = 0
  world.startBattle = function() started = started + 1 return true end
  local function measure(lead, n)
    game.save.party = { lead }
    game.save.repelSteps = 0
    started = 0
    for _ = 1, n do
      world.wildCooldown = 0
      world:tryWildEncounter()
    end
    return started / n
  end
  local N = 4000
  local base = measure(mon("SENTRET", 20, 1), N)
  local double = measure(mon("DIGLETT", 20, 2), N)
  local half = measure(mon("GRIMER", 20, 1), N)
  L.say("encounters per step: Run Away %.3f, Arena Trap %.3f, Stench %.3f (rate %.3f)", base, double, half, rate / 256)
  L.check(math.abs(base - rate / 256) < 0.03, "Run Away: the map's own rate")
  L.check(math.abs(double - math.min(rate * 2, 255) / 256) < 0.03 and double > base * 1.5,
    "Diglett's Arena Trap doubles it")
  L.check(math.abs(half - math.floor(rate / 2) / 256) < 0.03 and half < base * 0.7, "Grimer's Stench halves it")
  world.startBattle = nil

  -- 2. Static pulls Electric slots.
  local tables = world.encounters
  local mapId, slots
  for id, entry in pairs((tables and tables.grass) or {}) do
    local day = entry.slots and entry.slots.DAY
    local electric, other = false, false
    for _, s in ipairs(day or {}) do
      local def = data.pokemon[s.species]
      local isE = false
      for _, t in ipairs((def and def.types) or {}) do if t == "ELECTRIC" then isE = true end end
      if isE then electric = true else other = true end
    end
    if electric and other and not mapId then mapId, slots = id, day end
  end
  L.check(mapId ~= nil, "a map has Electric and other slots by day")
  local function electricShare(lead, n)
    game.save.party = { lead }
    local hits = 0
    for _ = 1, n do
      local ctx = { mapId = mapId, terrain = "grass", kind = "wild", daytime = "DAY", tables = tables, data = data }
      local enc = Runtime.call("encounter.roll", function(t, c) return Encounter.grassSlot(t, c.mapId, c.daytime, nil) end,
        tables, ctx)
      local def = enc and data.pokemon[enc.species]
      for _, t in ipairs((def and def.types) or {}) do if t == "ELECTRIC" then hits = hits + 1 break end end
    end
    return hits / n
  end
  local plain = electricShare(mon("SENTRET", 20, 1), 2000)
  local pulled = electricShare(mon("MAREEP", 20, 1), 2000)
  L.say("%s: Electric %.2f with Run Away, %.2f with Static (expected %.2f)", mapId, plain, pulled, 0.5 + plain / 2)
  L.check(math.abs(pulled - (0.5 + plain / 2)) < 0.05, "Mareep's Static: half the rolls are forced Electric")

  -- 3. After a battle.
  local sick = mon("CHANSEY", 30, 1)
  sick.status = "par"
  local meowths = {}
  for i = 1, 5 do meowths[i] = mon("MEOWTH", 30, 1) end
  local finds, battles = 0, 300
  world.queuedScript = nil
  for _ = 1, battles do
    world.queuedScript = nil
    for _, m in ipairs(meowths) do m.item = nil end
    game.save.party = { sick, meowths[1], meowths[2], meowths[3], meowths[4], meowths[5] }
    Runtime.emit("battle.ended", { battle = { battle = { data = data }, save = game.save }, result = "win" })
    for _, m in ipairs(meowths) do if m.item then finds = finds + 1 end end
  end
  L.check(sick.status == nil, "Chansey's Natural Cure: healthy after the battle")
  local share = finds / (battles * 5)
  L.say("Pickup: %d finds in %d Meowth-battles (%.3f)", finds, battles * 5, share)
  L.check(share > 0.06 and share < 0.14, "Meowth's Pickup finds something about 10%% of the time")
  -- One more battle with a find, and its line on the overworld.
  for _ = 1, 200 do
    world.queuedScript = nil
    for _, m in ipairs(meowths) do m.item = nil end
    Runtime.emit("battle.ended", { battle = { battle = { data = data }, save = game.save }, result = "win" })
    if world.queuedScript then break end
  end
  L.check(world.queuedScript ~= nil, "a find queues its line")
  local pages = W.talkThrough(game, "the Pickup line")
  L.say("on the overworld: %s", (table.concat(pages, " | "):gsub("\n", " ")))
  local said = false
  for _, page in ipairs(pages) do said = said or tostring(page):find("picked", 1, true) ~= nil end
  L.check(said, "the find is said on the overworld")
  world.queuedScript = nil
  meowths[1].item = nil
  game.save.party = { meowths[1] }
  for _ = 1, 100 do
    Runtime.emit("battle.ended", { battle = { battle = { data = data }, save = game.save }, result = "run" })
  end
  L.check(meowths[1].item == nil and world.queuedScript == nil, "running away finds nothing")

  -- 4. Eggs.
  local egg = mon("TOGEPI", 5, 1)
  egg.isEgg, egg.eggSteps = true, 10
  game.save.party = { mon("SLUGMA", 20, 1), egg }
  Breeding.doEggStep(game.save)
  L.check(egg.eggSteps == 8, "Slugma's Magma Armor: two cycles off the egg (%d left)", egg.eggSteps)
  game.save.party = { mon("SENTRET", 20, 1), egg }
  Breeding.doEggStep(game.save)
  L.check(egg.eggSteps == 7, "without it, one (%d left)", egg.eggSteps)

  -- 5. Poison on the field.
  local weak = mon("SENTRET", 20, 1)
  weak.status, weak.hp = "psn", 1
  local gliscor = mon("GLISCOR", 30, 3)
  gliscor.status, gliscor.hp = "psn", 10
  game.save.party = { weak, gliscor }
  local event = StepEvents.poisonStep(game.save.party)
  L.check(event and event.kind == "poisonFaint" and #event.fainted == 1 and weak.hp == 1 and weak.status == nil,
    "a poisoned mon at 1 HP recovers instead of fainting")
  L.check(gliscor.hp == 10 and gliscor.status == "psn", "Gliscor's Poison Heal: no field damage")
  local shown = {}
  world.showText = function(self, body, onDone)
    shown[#shown + 1] = tostring(body)
    if onDone then onDone() end
  end
  world:poisonFaintScript(event)
  world.showText = nil
  L.say("poison: %s", (table.concat(shown, " | "):gsub("\n", " ")))
  L.check(shown[1] and shown[1]:find("recovered", 1, true), "with Polished's \"recovered from its poisoning\"")

  L.pass("Polished's abilities out of battle")
end
