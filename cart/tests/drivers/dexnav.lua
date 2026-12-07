-- Phase 12, PR 5: the DexNav (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dexnav.lua
--
-- Every call goes through the species' card (DexNav plan, PR 3): A opens
-- it (a screenshot), A again calls.
--
-- 1. Route 29 at each period (MORN, DAY, EVE, NITE): START -> DEXNAV opens
--    on that period's land line (screenshot of each); SELECT shows another
--    hour, look only, and comes round; left and right move the cursor; B
--    goes back to START.
-- 2. At night: A on the uncaught Hoothoot calls it into a battle (its
--    species, a level of its slots), fought out; the Pokedex has seen it.
-- 3. START calls an uncaught one from the night's grass.
-- 4. Surfing on Route 32 with an Old Rod: the screen opens on SURF; SURF and
--    OLD ROD can be called, the grass cannot, a rod not in the bag has no
--    page; a caught row is called too (DexNav plan, PR 1).
-- 5. On Route 32's bank facing the water: the Old Rod's row is called;
--    facing away, "Face the water!".
-- 6. The land's name: Union Cave says Cave, Sprout Tower Floor, Ilex Forest
--    and Route 29 Grass.
-- 7. WILD SCALING with a level 60 party in Union Cave: a rare slot shows its
--    evolution, and the call gives that species at a level of its row;
--    SELECT on its card calls the base form at the scaled level.
-- 8. Headbutt facing a Route 29 tree: the row is called through the tree.
-- 9. Rock Smash facing a Route 40 rock: the row comes out, the rock breaks.
-- 10. In the contest: no DEXNAV row in START.
--
-- Stand-ins, all logged: the party, the Pokedex, the clock, the warps, the
-- surf state, the rods, WILD SCALING, the moves taught, the contest flag.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "dexnav")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("dexnav")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local DexNav = runtimeModule("runtime.DexNav")
  local DexNavMenu = runtimeModule("runtime.ui.DexNavMenu")
  L.check(DexNav and DexNavMenu, "the cart's DexNav is loaded")
  local StartMenu = require("src.ui.gen2.StartMenu")

  save.party = { Mon.new(data, "QUILAVA", 40) }
  save.pokedexReceived = true
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught.HOOTHOOT = nil
  save.pokedex.caught.PIDGEY = true
  L.say("stand-in: a level 40 Quilava, the Pokedex, Pidgey caught and Hoothoot not")

  local world = game.world
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  P.settle(game)
  L.say("stand-in: the warp to Route 29")

  local function top() return game.stack:top() end
  local function isMenu(t, mt)
    if mt == StartMenu then return L.isStartMenu(t) end
    return t and getmetatable(t) == mt
  end
  local function openStart() return L.startMenu(game, 3) end
  local function openDexNav()
    local menu = openStart()
    if not menu then return nil end
    local at = L.startRow(menu, "DexNav")
    if not at then return nil, menu end
    L.startMoveTo(game, menu, at)
    L.U.tap(game, "a")
    L.U.wait(10)
    return isMenu(top(), DexNavMenu) and top() or nil, menu
  end
  local function closeAll()
    for _ = 1, 4 do
      if not (isMenu(top(), DexNavMenu) or isMenu(top(), StartMenu)) then break end
      L.U.tap(game, "b")
      L.U.wait(8)
    end
  end
  -- A opens the species' card (a screenshot of it), A again calls.
  local function cardCall(name)
    L.U.tap(game, "a") L.U.wait(6)
    local t = top()
    L.check(isMenu(t, DexNavMenu) and t.card, "%s: A opens the card", name)
    L.U.still(game, L.out .. "/dexnav-card-" .. name .. ".png")
    L.U.tap(game, "a")
  end
  local function setHour(h)
    world.clockHour = h
    world:applyPalettes()
  end

  -- 0. Without the Nav Antenna (InfoUnlocks.lua): the list, no call.
  save.inventory = save.inventory or {}
  save.inventory.NAV_ANTENNA, save.inventory.NAV_BOOSTER = nil, nil
  setHour(12)
  do
    local screen = openDexNav()
    L.check(screen ~= nil, "no Nav Antenna: DEXNAV still opens")
    if screen then
      L.U.tap(game, "start") L.U.wait(4)
      L.check(screen.message == DexNavMenu.REFUSALS.antenna and isMenu(top(), DexNavMenu),
        "no Nav Antenna: START refused, \"%s\"", tostring(screen.message))
      L.U.still(game, L.out .. "/dexnav-no-antenna.png")
      L.U.tap(game, "a") L.U.wait(6)
      local v = screen:view()
      L.check(v.card and v.chain == nil, "no Nav Booster: the card has no chain row")
      L.check(v.button and not v.button.ok and v.button.label == DexNavMenu.REFUSALS.antenna,
        "the card's button says so (%s)", tostring(v.button and v.button.label))
      L.U.still(game, L.out .. "/dexnav-card-no-antenna.png")
    end
    closeAll()
  end
  save.inventory.NAV_ANTENNA, save.inventory.NAV_BOOSTER = 1, 1
  L.say("stand-in: the Nav Antenna and the Nav Booster in the bag")

  -- 1. Each period.
  for _, period in ipairs({ { "MORN", 6 }, { "DAY", 12 }, { "EVE", 18 }, { "NITE", 22 } }) do
    setHour(period[2])
    L.say("stand-in: the clock at %d:00", period[2])
    local screen = openDexNav()
    L.check(screen ~= nil, "%s: DEXNAV opens", period[1])
    if screen then
      local page = screen:currentPage()
      L.check(page and page.id == "GRASS_" .. period[1], "%s: on its grass page (%s)", period[1],
        tostring(page and page.id))
      local names = {}
      for _, row in ipairs(page and page.rows or {}) do
        names[#names + 1] = ("%s%s L%d-%d %d%%%s"):format(row.species, row.form and ("/" .. row.form) or "",
          row.min, row.max, DexNavMenu.percent(row.share), row.caught and " (caught)" or "")
      end
      L.say("%s: %s", period[1], table.concat(names, ", "))
      L.U.wait(10)
      L.U.still(game, L.out .. "/dexnav-" .. period[1]:lower() .. ".png")
      if period[1] == "DAY" then
        L.U.tap(game, "select") L.U.wait(6)
        L.check(screen:currentPage().id == "GRASS_EVE" and not screen:view().now,
          "SELECT shows the evening, look only (%s)", tostring(screen:currentPage().id))
        L.U.still(game, L.out .. "/dexnav-select-eve.png")
        cardCall("select-eve") L.U.wait(4)
        L.check(screen.message == DexNavMenu.REFUSALS.hour, "A there: \"%s\"", tostring(screen.message))
        local first = screen:currentRow().species
        L.U.tap(game, "right") L.U.wait(6)
        L.check(screen.card and screen:currentRow().species ~= first, "the card's right: the next species (%s)",
          tostring(screen:currentRow().species))
        L.U.tap(game, "b") L.U.wait(6)
        L.check(not screen.card and isMenu(top(), DexNavMenu) and screen.col == 2,
          "B: back to the area, the cursor on the species shown")
        L.U.tap(game, "left") L.U.wait(4)
        for _ = 1, 3 do L.U.tap(game, "select") L.U.wait(4) end
        L.check(screen.tod == "DAY", "SELECT's ring back to the day")
        local before = screen.col
        L.U.tap(game, "right") L.U.wait(6)
        L.check(screen.col == before + 1, "right moves the cursor (%s)", tostring(screen:currentRow().species))
        L.U.tap(game, "left") L.U.wait(6)
        L.check(screen.col == before, "left moves it back")
      end
      L.U.tap(game, "b") L.U.wait(10)
      L.check(isMenu(top(), StartMenu), "%s: B goes back to START", period[1])
    end
    closeAll()
  end

  -- 2. A on the uncaught Hoothoot at night.
  setHour(22)
  local screen = openDexNav()
  L.check(screen ~= nil, "night: DEXNAV opens")
  local hoothoot
  if screen then
    local page = screen:currentPage()
    for i, row in ipairs(page.rows) do if row.species == "HOOTHOOT" then hoothoot = i end end
    L.check(hoothoot ~= nil, "Hoothoot is on the night's page")
    for _ = 1, (hoothoot or 1) - 1 do L.U.tap(game, "right") L.U.wait(4) end
    L.check(screen:currentRow() and screen:currentRow().species == "HOOTHOOT", "the cursor on Hoothoot")
    local row = screen:currentRow()
    cardCall("hoothoot")
    for _ = 1, 120 do
      if P.inBattle(game) then break end
      L.U.wait(2)
    end
    local state = P.inBattle(game)
    L.check(state ~= nil, "A calls a battle")
    if state then
      local wild = state.battle.enemyParty and state.battle.enemyParty[1] or state.battle.enemy
      L.check(wild and wild.species == "HOOTHOOT", "a wild Hoothoot (%s)", tostring(wild and wild.species))
      L.check(wild and row and wild.level >= row.min and wild.level <= row.max, "at a level of its row (%s, %d-%d)",
        tostring(wild and wild.level), row and row.min or 0, row and row.max or 0)
      L.check(save.pokedex.seen.HOOTHOOT, "the Pokedex has seen it")
      P.fight(game, "dexnav-hoothoot")
    end
    for _ = 1, 300 do
      if not P.inBattle(game) and not isMenu(top(), StartMenu) and not isMenu(top(), DexNavMenu) then break end
      L.U.wait(2)
    end
    L.check(not isMenu(top(), StartMenu) and not isMenu(top(), DexNavMenu), "back on the map after the battle")
    P.settle(game)
  end

  -- 3. START: a random call.
  save.pokedex.caught.HOOTHOOT = nil
  screen = openDexNav()
  if screen then
    L.U.tap(game, "start")
    for _ = 1, 120 do
      if P.inBattle(game) then break end
      L.U.wait(2)
    end
    local state = P.inBattle(game)
    L.check(state ~= nil, "START calls a battle")
    if state then
      local wild = state.battle.enemyParty and state.battle.enemyParty[1] or state.battle.enemy
      L.say("START called %s L%s", tostring(wild and wild.species), tostring(wild and wild.level))
      L.check(wild and not save.pokedex.caught[wild.species], "an uncaught one")
      P.fight(game, "dexnav-start")
    end
    P.settle(game)
  end

  -- Helpers for the rest: a page by id, a row by species, the battle.
  local function goPage(nav, id)
    nav:select(id)
    local page = nav:currentPage()
    return page and page.id == id and page or nil
  end
  local function goRow(nav, test)
    local page = nav:currentPage()
    return page and nav:select(page.id, test)
  end
  local function awaitBattle()
    for _ = 1, 600 do
      if P.inBattle(game) then break end
      if world.textbox or world.choicebox then L.U.tap(game, "a") end
      L.U.wait(2)
    end
    local state = P.inBattle(game)
    return state, state and (state.battle.enemyParty and state.battle.enemyParty[1] or state.battle.enemy)
  end
  local function rowsText(page)
    local out = {}
    for _, row in ipairs(page and page.rows or {}) do
      out[#out + 1] = ("%s%s L%d-%d %d%%"):format(row.species, row.evolvedFrom and ("<" .. row.evolvedFrom) or "",
        row.min, row.max, DexNavMenu.percent(row.share))
    end
    return table.concat(out, ", ")
  end

  -- 4. Surfing on Route 32 with an Old Rod.
  setHour(12)
  world:warpToMapId("ROUTE_32", 4, 24, "up")
  P.settle(game)
  local water
  local map = world.map
  for y = 0, (map.height or 40) * 2 - 1 do
    for x = 0, (map.width or 20) * 2 - 1 do
      if not water and map:isWaterCell(x, y) then water = { x, y } end
    end
  end
  L.check(water ~= nil, "a water cell on Route 32")
  if water then
    world:warpToMapId("ROUTE_32", water[1], water[2], "down")
    P.settle(game)
  end
  world.playerState = "surf"
  save.inventory = save.inventory or {}
  save.inventory.OLD_ROD = 1
  save.inventory.GOOD_ROD = nil
  save.inventory.SUPER_ROD = nil
  L.say("stand-in: the warp onto Route 32's water, surfing, an Old Rod")
  screen = openDexNav()
  L.check(screen ~= nil, "surfing: DEXNAV opens")
  if screen then
    local page = screen:currentPage()
    L.check(page and page.id == "SURF", "on SURF (%s)", tostring(page and page.id))
    L.check(screen.info.callable.SURF and screen.info.callable.OLD_ROD, "SURF and OLD ROD can be called")
    L.check(not screen.info.callable.GRASS_DAY, "the grass cannot")
    local goodRod = false
    for _, pg in ipairs(screen:pages()) do if pg.id == "GOOD_ROD" then goodRod = true end end
    L.check(not goodRod, "a rod not in the bag has no page")
    L.say("SURF: %s", rowsText(page))
    L.U.wait(10)
    L.U.still(game, L.out .. "/dexnav-surf.png")
    -- A caught row calls too (DexNav plan, decision 2).
    local first = page and page.rows[1]
    if first then
      first.caught = true
      screen.dirty = true
      cardCall("caught")
      local state, wild = awaitBattle()
      L.check(state ~= nil and wild and wild.species == first.species, "a caught row calls its species (%s)",
        tostring(wild and wild.species))
      if state then P.fight(game, "dexnav-caught") end
      P.settle(game)
    end
    closeAll()
  end
  world.playerState = "normal"

  -- 5. On foot facing the water with the Old Rod; then facing away.
  local bank
  for y = 0, (map.height or 40) * 2 - 1 do
    for x = 0, (map.width or 20) * 2 - 1 do
      if not bank and map:isWalkableCell(x, y) and not map:isWaterCell(x, y) and not world:npcAt(x, y) then
        for _, d in ipairs({ { 0, 1, "down" }, { 0, -1, "up" }, { -1, 0, "left" }, { 1, 0, "right" } }) do
          if not bank and map:isWaterCell(x + d[1], y + d[2]) then bank = { x, y, d[3] } end
        end
      end
    end
  end
  L.check(bank ~= nil, "a bank cell on Route 32")
  if bank then
    world:warpToMapId("ROUTE_32", bank[1], bank[2], bank[3])
    P.settle(game)
    world.player.facing = bank[3]
    L.say("stand-in: the warp to the bank (%d,%d) facing %s", bank[1], bank[2], bank[3])
    screen = openDexNav()
    if screen then
      L.check(screen.info.callable.OLD_ROD and not screen.info.callable.SURF, "facing water: the Old Rod, not SURF")
      local page = goPage(screen, "OLD_ROD")
      L.say("OLD ROD: %s", rowsText(page))
      L.U.wait(6)
      L.U.still(game, L.out .. "/dexnav-oldrod.png")
      local row = screen:currentRow()
      cardCall("oldrod")
      local state, wild = awaitBattle()
      L.check(state ~= nil and wild and row and wild.species == row.species, "the Old Rod's row is called (%s)",
        tostring(wild and wild.species))
      if state then P.fight(game, "dexnav-oldrod") end
      P.settle(game)
    end
    closeAll()
    local away = ({ down = "up", up = "down", left = "right", right = "left" })[bank[3]]
    world.player.facing = away
    screen = openDexNav()
    if screen then
      L.check(not screen.info.callable.OLD_ROD and screen.info.why.OLD_ROD == "water", "facing away: no rod")
      goPage(screen, "OLD_ROD")
      cardCall("face-water") L.U.wait(4)
      L.check(screen.message == DexNavMenu.REFUSALS.water, "A there: \"%s\"", tostring(screen.message))
      L.U.still(game, L.out .. "/dexnav-face-water.png")
    end
    closeAll()
  end

  -- 6. The place's name: a cave, a tower, Ilex Forest.
  for _, place in ipairs({ { "UNION_CAVE_1F", "Cave" }, { "SPROUT_TOWER_2F", "Floor" }, { "ILEX_FOREST", "Grass" },
      { "ROUTE_29", "Grass" } }) do
    local def = world.maps and world.maps[place[1]]
    local label = DexNav.landLabel(def, place[1])
    L.say("%s: environment %s, %s", place[1], tostring(def and def.environment), label)
    L.check(label == place[2], "%s says %s (%s)", place[1], place[2], label)
  end
  world:warpToMapId("UNION_CAVE_1F", 5, 19, "up")
  P.settle(game)
  L.say("stand-in: the warp into Union Cave 1F")
  screen = openDexNav()
  if screen then
    local page = screen:currentPage()
    L.check(page and page.title == "Cave Day", "Union Cave's land page: %s", tostring(page and page.title))
    L.say("Union Cave by day: %s", rowsText(page))
    L.U.wait(10)
    L.U.still(game, L.out .. "/dexnav-cave.png")
  end
  closeAll()

  -- 7. WILD SCALING with a level 60 party: a rare slot shows its evolution
  -- and the call gives it.
  local Options = runtimeModule("runtime.Options")
  Options.set(save, "wildScaling", true)
  save.party = { Mon.new(data, "TYPHLOSION", 60), Mon.new(data, "FERALIGATR", 60), Mon.new(data, "MEGANIUM", 60) }
  L.say("stand-in: WILD SCALING on, a level 60 party")
  screen = openDexNav()
  if screen then
    local page = screen:currentPage()
    L.say("Union Cave scaled: %s", rowsText(page))
    local evolved = goRow(screen, function(r) return r.evolvedFrom ~= nil end)
    L.check(evolved ~= nil, "a rare slot shows its evolution (%s from %s)", tostring(evolved and evolved.species),
      tostring(evolved and evolved.evolvedFrom))
    L.U.wait(6)
    L.U.still(game, L.out .. "/dexnav-scaled.png")
    if evolved then
      cardCall("scaled")
      local state, wild = awaitBattle()
      L.check(state ~= nil and wild and wild.species == evolved.species, "the call gives %s (%s L%s)",
        evolved.species, tostring(wild and wild.species), tostring(wild and wild.level))
      L.check(wild and wild.level >= evolved.min and wild.level <= evolved.max, "at a level of its row")
      if state then P.fight(game, "dexnav-scaled") end
      P.settle(game)
    end
  end
  closeAll()
  -- 7b. The base form (docs/dev/base-forms-plan.md): the card of the
  -- evolved row offers SELECT, which calls the slot's own species at the
  -- scaled level.
  screen = openDexNav()
  if screen then
    local evolved = goRow(screen, function(r) return r.evolvedFrom ~= nil end)
    local base = evolved and DexNav.baseOf(evolved, data.pokemon)
    L.check(base ~= nil, "the evolved row %s has a base form (%s)", tostring(evolved and evolved.species),
      tostring(base))
    if base then
      L.U.tap(game, "a") L.U.wait(6)
      local v = top().card and top():view()
      L.check(v and v.base and v.base.species == base, "the card's base button: %s",
        tostring(v and v.base and v.base.label))
      L.U.still(game, L.out .. "/dexnav-card-base.png")
      L.U.tap(game, "select")
      local state, wild = awaitBattle()
      L.check(state ~= nil and wild and wild.species == base, "SELECT calls the base form %s (%s L%s)",
        base, tostring(wild and wild.species), tostring(wild and wild.level))
      L.check(wild and wild.level >= evolved.min and wild.level <= evolved.max, "at the row's scaled level")
      if state then P.fight(game, "dexnav-base") end
      P.settle(game)
    end
  end
  closeAll()
  Options.set(save, "wildScaling", false)

  -- 8. Headbutt: facing a Headbutt tree on Route 29 with a mon that knows it.
  local World = require("src.world.gen2.World")
  local function teach(mon, move, at)
    mon.moves = mon.moves or {}
    mon.moves[at] = { id = move, pp = 15, maxPp = 15 }
  end
  save.party = { Mon.new(data, "QUILAVA", 40) }
  teach(save.party[1], "HEADBUTT", 3)
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  P.settle(game)
  map = world.map
  local tree
  for y = 0, (map.height or 20) * 2 - 1 do
    for x = 0, (map.width or 30) * 2 - 1 do
      if not tree and World.isHeadbuttTree(world:cellCollisionAcross(map, x, y)) then
        for _, d in ipairs({ { 0, 1, "up" }, { 0, -1, "down" }, { -1, 0, "right" }, { 1, 0, "left" } }) do
          local sx, sy = x + d[1], y + d[2]
          if not tree and map:isWalkableCell(sx, sy) and not map:isWaterCell(sx, sy) and not world:npcAt(sx, sy) then
            tree = { sx, sy, d[3], x, y }
          end
        end
      end
    end
  end
  L.check(tree ~= nil, "a Headbutt tree on Route 29")
  if tree then
    world:warpToMapId("ROUTE_29", tree[1], tree[2], tree[3])
    P.settle(game)
    world.player.facing = tree[3]
    L.say("stand-in: a Quilava with Headbutt, the warp to (%d,%d) facing the tree at (%d,%d)", tree[1], tree[2],
      tree[4], tree[5])
    screen = openDexNav()
    if screen then
      L.check(screen.info.callable.HEADBUTT, "facing the tree: HEADBUTT can be called")
      local page = goPage(screen, "HEADBUTT")
      local list = screen.info.tree and screen.info.tree.list
      L.say("HEADBUTT (%s tree): %s", tostring(list), rowsText(page))
      local row = goRow(screen, function(r) return DexNav.onTree(r, screen.info.tree) end)
      L.U.wait(6)
      L.U.still(game, L.out .. "/dexnav-headbutt.png")
      cardCall("headbutt")
      local state, wild = awaitBattle()
      L.check(state ~= nil and wild and row and wild.species == row.species, "the tree gives the row's %s (%s)",
        tostring(row and row.species), tostring(wild and wild.species))
      if state then P.fight(game, "dexnav-headbutt") end
      P.settle(game)
    end
    closeAll()
  end

  -- 9. Rock Smash: facing a Route 40 rock with a mon that knows it.
  teach(save.party[1], "ROCK_SMASH", 4)
  world:warpToMapId("ROUTE_40", 14, 10, "down")
  P.settle(game)
  local rockObj
  for _, obj in ipairs(world.map.def.objects or {}) do
    if not rockObj and (obj.polishedMovement == "SPRITEMOVEDATA_SMASHABLE_ROCK" or obj.movement == 0x18) then
      rockObj = obj
    end
  end
  L.check(rockObj ~= nil, "a smashable rock on Route 40")
  if rockObj then
    local spot
    for _, d in ipairs({ { 0, 1, "up" }, { 0, -1, "down" }, { -1, 0, "right" }, { 1, 0, "left" } }) do
      local sx, sy = rockObj.x + d[1], rockObj.y + d[2]
      if not spot and world.map:isWalkableCell(sx, sy) and not world:npcAt(sx, sy) then spot = { sx, sy, d[3] } end
    end
    L.check(spot ~= nil, "a cell next to the rock")
    if spot then
      world:warpToMapId("ROUTE_40", spot[1], spot[2], spot[3])
      P.settle(game)
      world.player.facing = spot[3]
      L.say("stand-in: Rock Smash taught, the warp next to the rock at (%d,%d)", rockObj.x, rockObj.y)
      screen = openDexNav()
      if screen then
        L.check(screen.info.callable.ROCK_SMASH, "facing the rock: ROCK SMASH can be called")
        local page = goPage(screen, "ROCK_SMASH")
        L.say("ROCK SMASH: %s", rowsText(page))
        local row = screen:currentRow()
        cardCall("rock")
        local state, wild = awaitBattle()
        L.check(state ~= nil and wild and row and wild.species == row.species, "the rock gives the row's %s (%s)",
          tostring(row and row.species), tostring(wild and wild.species))
        if state then P.fight(game, "dexnav-rock") end
        P.settle(game)
        L.check(P.npcAt(world, rockObj.x, rockObj.y) == nil, "and the rock is smashed")
      end
      closeAll()
    end
  end

  -- 10. The contest.
  local BugContest = require("src.core.gen2.BugContest")
  local isActive = BugContest.isActive
  BugContest.isActive = function() return true end
  L.say("stand-in: the contest flag")
  local menu = openStart()
  local offered = false
  for _, item in ipairs(menu and menu.items or {}) do if item.label == "DexNav" then offered = true end end
  L.check(menu ~= nil and not offered, "no DEXNAV in the contest")
  BugContest.isActive = isActive
  closeAll()
  L.pass("the DexNav: the pages by period, the call, SELECT, surfing, the rods, the place, WILD SCALING, " ..
    "Headbutt, Rock Smash, the contest")
end
