-- From Route 32 to Route 34 (docs/dev/phase6-plan.md, PR 4): Union
-- Cave and Route 33 to Azalea Town, Kurt and Slowpoke Well, the Apricorn
-- Box and Kurt's Poke Balls, Bugsy, the rival at the Ilex gate, Ilex
-- Forest's Farfetch'd and HM01 Cut, the Exp. Share at the gate.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/azalea.lua
--
-- 1. violet.lua's run, which ends on Route 32 after the whiteout.  Its end
--    is written to $CHECKPOINT_DIR/azalea-start.save (default SHOT_DIR), and the state after Bugsy
--    to azalea-gym.save; AZALEA_FROM=1 or 2 loads one of them instead of
--    walking from New Bark again (a shortcut while writing the driver; the
--    batch runs the whole chain).
-- 2. Union Cave and Route 33 to Azalea Town, and its Pokemon Center.
-- 3. Kurt's house: Kurt runs off to the well.
-- 4. Slowpoke Well: the Rockets and Proton; Kurt back home gives the
--    Apricorn Box.
-- 5. The town's White Apricorn tree: one to three into the box; Kurt's
--    menu and "how many", and as many Fast Balls right after his fade
--    (Polished's Kurt has no next-day wait for Apricorns).
-- 6. Azalea Gym: Bugsy, the Hive Badge and TM U-turn.
-- 7. The rival at the gate, Ilex Forest: the apprentice's scene, the
--    Farfetch'd herded from the side Polished's script wants, the charcoal
--    master's HM01 Cut, the cut tree, out to the Route 34 gate; the Azalea
--    gate's aide and the Exp. Share (CountCaught, and the count in his line).
-- 8. Cap and Laser's scene in Azalea (phase 29, PR 2): nobody there with
--    EXTRAS Off; with it On both wait west of the well's path, the step
--    in from Route 33 plays it, they leave and are not there again.  The
--    player goes back to the gate after it, so goldenrod.lua's save is the
--    same as before.
--
-- Stand-ins as violet.lua's (a repel, a warp where the walk finds no path),
-- plus a level 30 Bayleef for the rival, and 15 dex entries for the aide;
-- all logged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "azalea")

-- The saves: L.saveCheckpoint / L.loadCheckpoint (lib.lua), by name.
local function saveCheckpoint(game, name) L.saveCheckpoint(game, name or "azalea-start") end
local function loadCheckpoint(game, name) return L.loadCheckpoint(game, name or "azalea-start", W.settle) end

return function(game)
  -- AZALEA_FROM=2: from the save written after Bugsy (step 7 on).
  local GYM = "azalea-gym"
  local fromGym = os.getenv("AZALEA_FROM") == "2" and loadCheckpoint(game, GYM)
  if fromGym then
    L.open("azalea")
    L.say("from the checkpoint after the gym")
  elseif L.resume(game, "azalea", W.settle, "AZALEA_FROM") then
    L.open("azalea")
    L.say("from the checkpoint")
  else
    AZALEA_CHAIN = true
    dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/violet.lua")(game)
    saveCheckpoint(game)
    L.open("azalea")
  end
  game.save.repelSteps = 99999
  local m, x, y = W.where(game.world)
  L.say("start: %s (%d,%d)", m, x, y)

  local function heal()
    P.goTo(game, "AZALEA_POKECENTER_1F")
    P.nurse(game)
    P.goTo(game, "AZALEA_TOWN")
  end
  local before
  if not fromGym then
  -- 2. To Azalea Town.
  if game.world.map.id ~= "ROUTE_32" then P.goTo(game, "ROUTE_32") end
  -- Route 32's Pokemon Center first: the save may carry a hurt party, and
  -- Route 33's Hiker Anthony (Geodude's Rollout) beats a hurt Quilava.
  P.goTo(game, "ROUTE_32_POKECENTER_1F")
  P.nurse(game)
  P.goTo(game, "ROUTE_32")
  P.goTo(game, "UNION_CAVE_1F")
  P.goTo(game, "ROUTE_33")
  if not P.leave(game, "left", "AZALEA_TOWN") then
    P.standIn("ROUTE_33 to AZALEA_TOWN by warp")
    game.world:warpToMapId("AZALEA_TOWN", 37, 11, "left"); P.settle(game)
  end
  W.at(game.world, "AZALEA_TOWN", nil, nil, "into Azalea")
  P.shot(game, "town")
  heal()

  -- 3. Kurt's house: Kurt hears of the Rockets and runs to the well.
  P.goTo(game, "KURTS_HOUSE")
  local kurtSays = P.joined(P.talkAt(game, 3, 2, "Kurt"))
  L.check(kurtSays:find("Slowpoke", 1, true) ~= nil, "Kurt is off to the well")
  P.goTo(game, "AZALEA_TOWN")

  -- 4. Slowpoke Well.
  P.goTo(game, "SLOWPOKE_WELL_ENTRANCE")
  P.talkAt(game, 8, 9, "Kurt in the well")
  P.goTo(game, "SLOWPOKE_WELL_B1F")
  P.shot(game, "well")
  before = #P.log
  for _, grunt in ipairs({ { 15, 7 }, { 10, 4 }, { 5, 6 } }) do
    if game.world.map.id == "SLOWPOKE_WELL_B1F" and P.npcAt(game.world, grunt[1], grunt[2]) then
      P.talkAt(game, grunt[1], grunt[2], "a grunt")
    end
  end
  -- Back to the Pokemon Center before Proton, as a player would: the three
  -- grunts in a row leave the party hurt, and Proton's Qwilfish and Koffing
  -- beat a hurt Quilava on some rolls (the chain's runs are not
  -- frame-exact: PR 1's and PR 2's batches of phase 13 fought Sprout
  -- Tower's sages in another order, and PR 2's lost Proton twice).
  if game.world.map.id == "SLOWPOKE_WELL_B1F" and P.npcAt(game.world, 5, 2) then
    P.goTo(game, "SLOWPOKE_WELL_ENTRANCE")
    P.goTo(game, "AZALEA_TOWN")
    heal()
    P.goTo(game, "SLOWPOKE_WELL_ENTRANCE")
    P.goTo(game, "SLOWPOKE_WELL_B1F")
  end
  if game.world.map.id == "SLOWPOKE_WELL_B1F" then P.talkAt(game, 5, 2, "Proton") end
  P.through(game, "after Proton")
  local proton
  for i = before + 1, #P.log do
    if P.log[i].trainer and P.log[i].trainer:find("PROTON") then proton = P.log[i] end
  end
  L.check(proton ~= nil and proton.outcome == "win", "Proton battled and lost (%s)",
    tostring(proton and proton.outcome))
  W.at(game.world, "KURTS_HOUSE", nil, nil, "back at Kurt's after the well")
  P.talkAt(game, 3, 2, "Kurt and the box")
  L.check(P.has(game, "APRICORN_BOX"), "Kurt gave the Apricorn Box")
  P.shot(game, "kurt")

  -- 5. The town's White Apricorn tree, then Kurt.
  P.goTo(game, "AZALEA_TOWN")
  local box = function() return game.save.polishedApricorns or {} end
  P.talkAt(game, 8, 2, "the Apricorn tree")
  local picked = box()[5] or 0
  L.check(picked >= 1 and picked <= 3, "the tree gave %d White Apricorn(s) to the box", picked)
  local fastBefore = (game.save.inventory or {}).FAST_BALL or 0
  P.goTo(game, "KURTS_HOUSE")
  -- The menu: the first row (the only Apricorn), then all of them.
  local Kurt = { menus = 0, boxes = 0 }
  P.input = function(top)
    if top and top.qty and top.max then
      Kurt.boxes = Kurt.boxes + 1
      if top.qty < top.max then return "up" end
      return "a"
    end
  end
  P.talkAt(game, 3, 2, "Kurt and the Apricorn")
  P.input = nil
  local fast = ((game.save.inventory or {}).FAST_BALL or 0) - fastBefore
  L.check(Kurt.boxes > 0, "Kurt asked how many")
  L.check((box()[5] or 0) == 0, "the Apricorns left the box")
  L.check(fast == picked, "Kurt made %d Fast Ball(s) from %d White Apricorn(s)", fast, picked)
  P.shot(game, "fastball")
  -- The menu with every kind: three rows in view, the list scrolls to Cancel
  -- (ui/ApricornMenu.lua); B leaves the box as it was.
  game.save.polishedApricorns = { 1, 2, 3, 4, 5, 6, 7 }
  local menu = { downs = 0, seen = 0, scrolled = 0 }
  P.input = function(top)
    if not (top and top.screenId == "GleamingApricornMenu") then return nil end
    if menu.downs == 0 and menu.seen == 0 then
      menu.seen = 1
      P.shot(game, "apricorn-menu")
    end
    if menu.downs < 7 then
      menu.downs = menu.downs + 1
      menu.scrolled = math.max(menu.scrolled, top.scroll or 0)
      if menu.downs == 5 then P.shot(game, "apricorn-menu-scrolled") end
      return "down"
    end
    menu.scrolled = math.max(menu.scrolled, top.scroll or 0)
    if not menu.cancelShot then
      menu.cancelShot = true
      P.shot(game, "apricorn-menu-cancel")
    end
    return "b"
  end
  P.talkAt(game, 3, 2, "Kurt and seven Apricorns")
  P.input = nil
  L.check(menu.seen == 1, "Kurt's Apricorn menu opened")
  L.check(menu.scrolled == 5, "the menu scrolled to Cancel (scroll %d)", menu.scrolled)
  L.check(table.concat(box(), ",") == "1,2,3,4,5,6,7", "B left the box as it was")
  game.save.polishedApricorns = { 0, 0, 0, 0, 0, 0, 0 }

  -- 6. Azalea Gym.
  P.goTo(game, "AZALEA_TOWN")
  heal()
  P.goTo(game, "AZALEA_GYM")
  -- The move against the foe in front, and a loss tried again, healed
  -- (phase 32's close: Bugsy won once, on the rolls; the driver does not
  -- switch).  As cerulean.lua does for Misty.
  local bugsy
  P.boss(game, "Bugsy", {
    fight = function()
      local rides = P.rideCarts(game, 7, 4)
      L.check(rides, "over the carts to Bugsy (%s rides and switches)", tostring(rides))
      before = #P.log
      P.talkAt(game, 7, 3, "Bugsy")
      P.settle(game)
      for i = before + 1, #P.log do
        if P.log[i].trainer and P.log[i].trainer:find("BUGSY") then bugsy = P.log[i] end
      end
    end,
    won = function() return bugsy ~= nil and bugsy.outcome == "win" end,
  })
  L.check(bugsy ~= nil and bugsy.outcome == "win", "Bugsy battled and lost (%s)", tostring(bugsy and bugsy.outcome))
  local badges = game.save.player.badges or {}
  L.check(badges.HIVE or badges[2], "the Hive Badge")
  L.check(P.has(game, "TM_U_TURN"), "TM69 U-turn is in the bag")
  P.shot(game, "bugsy")
  saveCheckpoint(game, GYM)
  end

  -- The rain (PR 4b): with the well clear, Azalea Town and Route 33 are
  -- overcast on Sunday, Tuesday, Thursday and Saturday.
  do
    local world = game.world
    local World = require("src.world.gen2.World")
    local function blocksNow() return table.concat(world.map.def.blocks, ",") end
    P.standIn("Azalea's rain: Monday and Tuesday by hand at noon, warps in Azalea")
    world.clockDay = 1 -- Monday
    -- Noon pinned: the colour check below wants the period's own set, not
    -- a step of the slow dusk (Dusk.lua) the run's clock may be in.
    world.clockHour = 12
    game.world:warpToMapId("AZALEA_TOWN", 15, 10, "down"); P.settle(game)
    local clear = blocksNow()
    local sim = World.cartWeatherState
    L.check(sim and sim.weather == 0, "Monday: no rain in Azalea")
    P.shot(game, "clear")
    world.clockDay = 2 -- Tuesday
    game.world:warpToMapId("AZALEA_POKECENTER_1F", 3, 7, "up"); P.settle(game)
    P.goTo(game, "AZALEA_TOWN")
    local rainy = blocksNow()
    L.check(rainy ~= clear, "Tuesday: Azalea's Raining blocks")
    L.check(sim and (sim.weather == 1 or sim.weather == 3), "Tuesday: rain in Azalea (%s)",
      tostring(sim and sim.weather))
    L.U.wait(40)
    L.check(next(sim.slots) ~= nil, "raindrops on screen")
    local Palettes = require("src.world.gen2.Palettes")
    local set = Palettes.bgSet(game.data.gen2Palettes, world.map.def, world.daytime)
    local pal = game.data.gen2Palettes.polished
    local rule = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.MapPalettes")
      .specialRule(pal, world.map.def, world.daytime)
    local source = rule and pal.specialSources[rule.source]
    source = source and source.overcast or source
    local want = source and (source[world.daytime] or source.DAY)
    L.check(want and set and set[1][1][1] == want[1][1][1] and set[2][2][2] == want[2][2][2],
      "Tuesday: the overcast colours (%02d:%02d, %s)", world:hour(), world:minute(), tostring(world.daytime))
    local Palettes2 = require("src.world.gen2.Palettes")
    local playerColors = Palettes2.spritePalette(world.palettes, world.daytime, world.player.spriteDef, world:playerObjectDef())
    local oc = pal.overcastObjects and pal.overcastObjects[world.daytime or "DAY"]
    local spr = world.player.sprite
    L.check(spr and spr.objGroup and playerColors and spr.objGroup:find(table.concat(playerColors[2], "."), 1, true)
      and oc and playerColors[2][1] == (oc[(Palettes2.objectPaletteId(world:playerObjectDef()) or world.player.spriteDef.paletteId or 0) + 1] or {})[2][1],
      "Tuesday: the player wears OvercastOBPalette (%s)", tostring(spr and spr.objGroup))
    P.shot(game, "rain")
    -- A wild battle on Route 33 starts with rain.
    P.goTo(game, "ROUTE_33")
    L.check(sim.weather ~= 0, "and on Route 33")
    P.shot(game, "route33-rain")
    local saved = game.save.repelSteps
    game.save.repelSteps = 0
    local Battle = require("src.battle.gen2.Battle")
    local emit, opening = Battle.emit, {}
    Battle.emit = function(self, ev, ...)
      if type(ev) == "table" and type(ev.text) == "string" then opening[#opening + 1] = ev.text end
      return emit(self, ev, ...)
    end
    local map = world.map
    local battle
    local dirs = { "left", "right", "up", "down" }
    local best
    for y2 = 0, map.height * 2 - 1 do
      for x2 = 0, map.width * 2 - 1 do
        -- The nearest grass by the walk (the route hops ledges, so the
        -- nearest by distance can be a long way round through other grass).
        local path = map:isGrassCell(x2, y2) and W.route(world, x2, y2)
        if path and (not best or #path < best[3]) then best = { x2, y2, #path } end
      end
    end
    if best then P.walkTo(game, best[1], best[2]) end
    for i = 1, 400 do
      local top = game.stack:top()
      if top and top.battle then battle = top break end
      local dir = dirs[(i % 4) + 1]
      local x3, y3 = world.player.cellX, world.player.cellY
      local dx = dir == "left" and -1 or dir == "right" and 1 or 0
      local dy = dir == "up" and -1 or dir == "down" and 1 or 0
      if map:isGrassCell(x3 + dx, y3 + dy) then W.step(game, dir, true) else L.U.wait(1) end
      for _ = 1, 60 do
        top = game.stack:top()
        if top and top.battle then battle = top break end
        if not world:busy() then break end
        L.U.wait(1)
      end
      if battle then break end
    end
    L.check(battle ~= nil, "a wild battle in Route 33's grass")
    if battle then
      L.U.wait(30)
      local b = battle.battle
      L.check(b and b.weather == "rain" and b.weatherTurns and b.weatherTurns > 200,
        "the battle starts in the rain (%s, %s)", tostring(b and b.weather), tostring(b and b.weatherTurns))
      local said = table.concat(opening, " / ")
      L.check(said:find("It started\nto rain!", 1, true) ~= nil, "DownpourText: %s", said:sub(1, 160))
      P.shot(game, "rain-battle")
      P.fight(game, "the rainy wild battle")
    end
    Battle.emit = emit
    game.save.repelSteps = saved
    world.clockDay, world.clockHour = nil, nil
  end

  -- 7. The rival by the Ilex gate, Ilex Forest.
  -- Stand-in: a level 30 Bayleef leads for the rival, whose Croconaw beats a
  -- lone Quilava (the driver catches nothing on the way and only ever picks
  -- one move).
  local Mon = require("src.battle.gen2.Mon")
  table.insert(game.save.party, 1, Mon.new(game.data, "BAYLEEF", 30))
  L.say("assist: a level 30 Bayleef leads the party from the rival on")
  P.goTo(game, "AZALEA_TOWN")
  heal()
  before = #P.log
  local mark = P.mark()
  P.walkTo(game, 6, 10)
  P.walkTo(game, 5, 10)
  P.through(game, "the rival")
  local rival
  for i = before + 1, #P.log do
    if P.log[i].trainer and P.log[i].trainer:find("RIVAL") then rival = P.log[i] end
  end
  L.check(rival ~= nil, "the rival's battle by the gate (%s)", tostring(rival and rival.outcome))
  P.goTo(game, "ILEX_FOREST_AZALEA_GATE")
  P.goTo(game, "ILEX_FOREST")
  P.shot(game, "ilex")
  -- The apprentice's scene, then the Farfetch'd chase.
  -- The apprentice's scene (coord_event 9, 31, scene 2): the path up from
  -- the south gate crosses it.
  local scene = P.mark()
  P.walkTo(game, 9, 31)
  P.through(game, "the apprentice")
  L.check(P.joined(P.since(scene)):find("Farfetch", 1, true) ~= nil, "the apprentice's scene by the forest's path")
  local chased = 0
  for _ = 1, 16 do
    local bird
    for _, npc in ipairs(game.world.npcs or {}) do
      -- object_event 1 of the map is the Farfetch'd.
      if not npc.hidden and npc.id == "ILEX_FOREST_obj_1" then bird = npc end
    end
    if not bird or game.world.map.id ~= "ILEX_FOREST" then break end
    local bx, by = bird.cellX, bird.cellY
    -- IlexForestFarfetchdScript reads the player's facing: down at
    -- positions 2 and 8, up or left at 9 send it on towards the apprentice.
    local at = game.world.vm and game.world.vm.mem and game.world.vm.mem[0xd9e3] or 0
    local face = ({ [2] = "down", [8] = "down", [9] = "left" })[at]
    if not (face and P.talkFacing(game, bx, by, face, "the Farfetch'd")) then
      P.talkAt(game, bx, by, "the Farfetch'd")
    end
    chased = chased + 1
    L.say("  the Farfetch'd at position %d, (%d,%d), now (%d,%d)", at, bx, by, bird.cellX, bird.cellY)
    if at == 10 then break end
  end
  L.say("talked to the Farfetch'd %d times", chased)
  P.talkAt(game, 7, 30, "the charcoal master")
  L.check(P.has(game, "HM_CUT"), "HM01 Cut from the charcoal master")
  P.shot(game, "cut")
  -- Polished's Cut needs the HM in the bag and a Pokemon that can learn it
  -- (HasCutAvailable), plus the Hive Badge: the starter can.
  local tree = P.talkAt(game, 10, 27, "the cut tree")
  L.say("cut tree: %s", P.joined(tree))
  L.check(not P.npcAt(game.world, 10, 27), "the tree is cut")
  P.goTo(game, "ROUTE_34_ILEX_FOREST_GATE")
  W.at(game.world, "ROUTE_34_ILEX_FOREST_GATE", nil, nil, "out of Ilex Forest")

  -- The Exp. Share aide at the Azalea gate: 15 caught (CountCaught).
  local caught = 0
  for _, c in pairs(game.save.pokedex and game.save.pokedex.caught or {}) do if c then caught = caught + 1 end end
  game.world:warpToMapId("ILEX_FOREST_AZALEA_GATE", 7, 4, "up"); P.settle(game)
  P.standIn("ROUTE_34_ILEX_FOREST_GATE to ILEX_FOREST_AZALEA_GATE (back for the aide)")
  local aide = P.joined(P.talkAt(game, 8, 3, "the aide"))
  L.check(aide:find("caught " .. caught .. " kinds", 1, true) ~= nil, "the aide says the count (%d)", caught)
  L.check(P.has(game, "EXP_SHARE") == (caught >= 15),
    "the aide's Exp. Share follows the dex (%d caught, Exp. Share %s)", caught, tostring(P.has(game, "EXP_SHARE")))
  for _, id in ipairs({ "BULBASAUR", "IVYSAUR", "VENUSAUR", "CHARMANDER", "CHARMELEON", "CHARIZARD", "SQUIRTLE",
      "WARTORTLE", "BLASTOISE", "CATERPIE", "METAPOD", "BUTTERFREE", "WEEDLE", "KAKUNA", "BEEDRILL" }) do
    game.save.pokedex.caught[id] = true
  end
  P.standIn("15 Pokedex entries marked caught for the aide")
  P.talkAt(game, 8, 3, "the aide again")
  L.check(P.has(game, "EXP_SHARE"), "15 caught: the Exp. Share")

  -- 8. Cap and Laser.
  do
    local function loaded(suffix, field)
      for key, value in pairs(package.loaded) do
        if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
          return value
        end
      end
    end
    local Rivals = loaded("runtime.Rivals", "sceneByKey")
    local Options = loaded("runtime.Options", "extrasOn")
    L.check(Rivals and Options, "the cart's Rivals and Options are loaded")
    local scene2 = Rivals.sceneByKey("azalea")
    local backMap, backX, backY = W.where(game.world)
    local save = game.save
    local wasOff, wasExtras = Rivals.state.off, Options.extrasOn(save)
    local whitney = game.world.events:get(742)
    Rivals.state.off = false
    save.gleamingRivals = save.gleamingRivals or {}
    if save.gleamingRivals.scenes then save.gleamingRivals.scenes.azalea = nil end
    game.world.events:set(742, false)
    L.check(game.world.events:get(740), "Falkner's flag is the story's own")
    P.standIn("the extra rivals on, the Azalea scene's flag cleared, warps in and out of Azalea")
    local function standing()
      local n = 0
      for _, a in ipairs(scene2.actors) do
        if P.npcAt(game.world, a.at[1], a.at[2]) then n = n + 1 end
      end
      return n
    end
    Options.set(save, "extras", false)
    game.world:warpToMapId("AZALEA_TOWN", 31, 13, "up"); P.settle(game)
    L.check(standing() == 0, "EXTRAS Off: nobody by the well's path (%d)", standing())
    Options.set(save, "extras", true)
    game.world:warpToMapId("AZALEA_POKECENTER_1F", 3, 7, "up"); P.settle(game)
    game.world:warpToMapId("AZALEA_TOWN", 31, 13, "up"); P.settle(game)
    L.check(standing() == 2, "EXTRAS On: Cap and Laser by the well's path (%d)", standing())
    P.shot(game, "scene-before")
    local m2 = P.mark()
    P.walkTo(game, 31, 11)
    P.through(game, "the Azalea scene")
    P.settle(game)
    local said = P.joined(P.since(m2))
    L.say("the scene: %s", said:sub(1, 400))
    for _, w in ipairs({ "Bug Gym", "Or burn it", "See? You need", "think first", "Ilex", "shortcut" }) do
      L.check(said:find(w, 1, true), "the scene has %q", w)
    end
    L.check(Rivals.sceneSeen(save, scene2), "the scene is seen")
    L.check(standing() == 0 and game.world.map.id == "AZALEA_TOWN", "both have gone (%d), still in Azalea", standing())
    P.shot(game, "scene-after")
    game.world:warpToMapId("AZALEA_POKECENTER_1F", 3, 7, "up"); P.settle(game)
    game.world:warpToMapId("AZALEA_TOWN", 31, 13, "up"); P.settle(game)
    L.check(standing() == 0, "and they are not there again")
    game.world.events:set(742, whitney)
    Options.set(save, "extras", wasExtras)
    Rivals.state.off = wasOff
    game.world:warpToMapId(backMap, backX, backY, "down"); P.settle(game)
  end

  for _, entry in ipairs(P.log) do
    L.say("fought: %s: %s (%s) -> %s", entry.label, tostring(entry.trainer), entry.party, entry.outcome)
  end
  L.say("stand-ins: %d%s", #P.standIns, #P.standIns > 0 and (": " .. table.concat(P.standIns, "; ")) or "")
  -- goldenrod.lua goes on from here (GOLDENROD_FROM=1 loads this save).
  saveCheckpoint(game, "goldenrod-start")
  if GOLDENROD_CHAIN then L.say("OK Route 32 to Route 34, on to Goldenrod") return end
  L.pass("Route 32 to Route 34: Kurt, Slowpoke Well, the Apricorn Box and Kurt's balls, Bugsy, Azalea's rain, the rival, Ilex Forest and Cut, the Exp. Share, Cap and Laser's scene")
end
