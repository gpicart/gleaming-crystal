-- Polished's items, bag, marts and map items (docs/dev/phase3-plan.md,
-- PR 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/items.lua
--
-- 1. The engine's items are Polished's: names, pockets, a renamed item, a
--    new one, the TMs with Polished's numbers, Crystal's TMs gone.
-- 2. The bag: Polished's six pockets and the cart's HELD ITEMS second
--    (docs/dev/bag-plan.md): the 88 items with a held effect and the
--    nine hold-only ones in it, no berry and no X item; no pocket is ever
--    full.
-- 3. Cherrygrove's mart: the clerk's own script opens the engine's mart
--    with Polished's list.
-- 4. On Route 29: the item ball (a Potion) and the Oran Berry tree, through
--    the engine's own A-press arms; in Cherrygrove, the hidden Nugget.
-- 5. The pack, open on the MEDICINE pocket; right reaches BERRIES; a held
--    item given by script lands in HELD ITEMS ("Held Pocket"); Give opens
--    the bag on HELD ITEMS.
--
-- Stand-ins: the player is put on each map with World:warpToMapId, and the
-- opening's scenes are put past (as walk.lua does).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local HOUR = 12
local DIRS = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }

local function quietScenes(world)
  for _, id in ipairs({ "PLAYERS_HOUSE_1F", "NEW_BARK_TOWN", "ELMS_LAB", "ROUTE_29", "CHERRYGROVE_CITY" }) do
    world.mapScenes[id] = 99
  end
end

local function count(game, id)
  return (game.save.inventory or {})[id] or 0
end

-- Walks next to the cell (x, y), or across a counter from it, and faces it.
local function faceCell(game, x, y, label, across, turnOnly)
  local world = game.world
  for reach = 1, across and 2 or 1 do
    for _, d in ipairs(DIRS) do
      local sx, sy = x - d[1] * reach, y - d[2] * reach
      local route = world.map:isWalkableCell(sx, sy) and not world:npcAt(sx, sy) and W.route(world, sx, sy)
      if route and #route <= 12 then
        W.goTo(game, sx, sy)
        -- A step toward a walkable cell would walk onto it: turn instead.
        if turnOnly then world.player.facing = d[3] else W.step(game, d[3], true) end
        return true
      end
    end
  end
  -- Far, or not reachable from here (a ledge): put the player next to it.
  for _, d in ipairs(DIRS) do
    local sx, sy = x - d[1], y - d[2]
    if world.map:isWalkableCell(sx, sy) and not world:npcAt(sx, sy) then
      world:warpToMapId(world.map.id, sx, sy, d[3])
      L.U.wait(30)
      W.settle(game.world)
      if turnOnly then game.world.player.facing = d[3] else W.step(game, d[3], true) end
      return true
    end
  end
  L.fail("%s: no cell to stand on next to (%d,%d)", label, x, y)
end

local function pressA(game, label)
  local since = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(2)
  return W.talkThrough(game, label, nil, nil, since)
end

local function warp(game, map, x, y)
  game.world:warpToMapId(map, x, y, "down")
  L.U.wait(30)
  W.settle(game.world)
  quietScenes(game.world)
  W.at(game.world, map, nil, nil, "on " .. map)
end

return function(game)
  L.open("items")
  L.U.wait(5)
  local world = game.world
  local data = game.data
  L.check(world and world.map, "a world is up")
  world.clockHour = HOUR
  quietScenes(world)

  -- 1. The items.
  local items = data.items
  L.check(items.POTION and items.POTION.name == "Potion" and items.POTION.pocket == "MEDICINE",
    "Potion is Polished's, in MEDICINE (%s, %s)", tostring(items.POTION.name), tostring(items.POTION.pocket))
  L.check(items.BERRY and items.BERRY.name == "Oran Berry" and items.BERRY.pocket == "BERRIES",
    "Crystal's BERRY is the Oran Berry, in BERRIES (%s)", tostring(items.BERRY and items.BERRY.name))
  L.check(items.PARLYZ_HEAL and items.PARLYZ_HEAL.name == "ParalyzeHeal",
    "Crystal's PARLYZ_HEAL is Polished's ParalyzeHeal")
  L.check(items.AIR_BALLOON and items.AIR_BALLOON.index and items.AIR_BALLOON.index > 255,
    "a new item has an engine index (Air Balloon %s)", tostring(items.AIR_BALLOON and items.AIR_BALLOON.index))
  local roost = items.TM_ROOST
  L.check(roost and roost.tmNumber == 51 and roost.teaches == "ROOST" and roost.pocket == "TM_HM",
    "TM51 is Roost")
  L.check(items.TM_DYNAMICPUNCH and items.TM_DYNAMICPUNCH.tmNumber == 1, "TM01 is still DynamicPunch")
  L.check(items.TM_DREAM_EATER == nil and items.HM_FLASH == nil, "Crystal's TMs and HMs Polished lacks are gone")
  L.check(items.SHINY_CHARM and items.SHINY_CHARM.pocket == "KEY_ITEM", "a new key item")
  local byIndex, clashes = {}, {}
  for id, def in pairs(items) do
    if type(def) == "table" and def.index then
      if byIndex[def.index] then clashes[#clashes + 1] = def.index .. ":" .. byIndex[def.index] .. "/" .. id end
      byIndex[def.index] = id
    end
  end
  table.sort(clashes)
  L.check(#clashes == 0, "no two items share an index (%s)", table.concat(clashes, " "))
  local tms = 0
  for _, def in pairs(items) do
    if type(def) == "table" and def.pocket == "TM_HM" then tms = tms + 1 end
  end
  local newTms = 0
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Teachables") == "runtime.Teachables" and type(value) == "table" then
      newTms = #value.machines()
    end
  end
  L.check(newTms >= 1, "the cart's new TMs (%d)", newTms)
  L.check(tms == 81 + newTms, "75 TMs, 6 HMs and the cart's new TMs (%d)", tms)

  -- 2. The bag.
  local PackMenu = require("src.ui.gen2.PackMenu")
  local Bag = require("src.inventory.Bag")
  local ids = {}
  for i, p in ipairs(PackMenu.POCKETS) do ids[i] = p.id end
  L.check(table.concat(ids, ",") == "ITEM,HELD,MEDICINE,BALL,TM_HM,BERRIES,KEY_ITEM",
    "seven pockets, HELD ITEMS second (%s)", table.concat(ids, ","))
  local inPocket = {}
  for _, def in pairs(items) do
    if type(def) == "table" and def.pocket then inPocket[def.pocket] = (inPocket[def.pocket] or 0) + 1 end
  end
  local rooms, roomy = {}, true
  for _, p in ipairs(PackMenu.POCKETS) do
    rooms[#rooms + 1] = p.id .. " " .. Bag.capacity(data, p.id) .. "/" .. (inPocket[p.id] or 0)
    if Bag.capacity(data, p.id) < (inPocket[p.id] or 0) then roomy = false end
  end
  L.say("room/items: %s", table.concat(rooms, ", "))
  L.check(roomy, "every pocket has room for every item that lives in it")
  local held, holdOnly, strays = 0, 0, {}
  for id, def in pairs(items) do
    if type(def) == "table" and def.pocket == "HELD" then
      held = held + 1
      if def.heldEffect == "HELD_NONE" then holdOnly = holdOnly + 1 end
      if tostring(id):find("BERRY", 1, true) or tostring(id):match("^X_") then strays[#strays + 1] = id end
    end
  end
  L.check(held == 107 and holdOnly == 2 and #strays == 0,
    "107 held items (105 with an effect, 2 hold-only), no berry or X item (%d, %d; %s)",
    held, holdOnly, table.concat(strays, " "))
  for _, id in ipairs({ "LEFTOVERS", "EVERSTONE", "LUCKY_EGG", "STICK", "ARMOR_SUIT" }) do
    local pocket = items[id] and items[id].pocket
    L.check(pocket == "HELD", "%s is a held item (%s)", id, tostring(pocket))
  end
  for _, id in ipairs({ "FIRE_STONE", "DRAGON_SCALE", "X_ATTACK", "REPEL", "NUGGET" }) do
    local pocket = items[id] and items[id].pocket
    L.check(pocket == "ITEM", "%s stays in ITEM (%s)", id, tostring(pocket))
  end

  game.save.party = { Mon.new(data, "CYNDAQUIL", 5) }
  game.save.money = 3000

  -- 3. Cherrygrove's mart.
  warp(game, "CHERRYGROVE_MART", 3, 6)
  local clerk
  for _, npc in ipairs(game.world.npcs) do
    if npc.def and npc.def.sprite == "SPRITE_CLERK" then clerk = npc end
  end
  L.check(clerk ~= nil, "the clerk is there")
  faceCell(game, clerk.cellX, clerk.cellY, "the clerk", true)
  L.U.tap(game, "a")
  L.waitFor("the mart to open", function()
    local top = game.stack:top()
    return top and top.martType
  end, 300)
  local mart = game.stack:top()
  local stock = {}
  for _, e in ipairs(mart.entries or {}) do stock[#stock + 1] = e.id .. ":" .. e.price end
  L.say("Cherrygrove mart (%s): %s", tostring(mart.martType), table.concat(stock, ", "))
  L.check(table.concat(stock, ",") == "POTION:200,ANTIDOTE:200,PARLYZ_HEAL:300,AWAKENING:100",
    "Polished's Cherrygrove list at Polished's prices")
  L.U.shot(game, L.out .. "/items-mart.png")
  for _ = 1, 40 do
    local top = game.stack:top()
    if not (top and top.martType) then break end
    L.U.tap(game, "b")
    L.U.wait(8)
  end
  W.settle(game.world)
  L.check(not (game.stack:top() and game.stack:top().martType), "the mart closes")

  -- 4. Route 29's ball and tree; New Bark's hidden Potion.
  warp(game, "ROUTE_29", 46, 4)
  local ball, tree
  for _, npc in ipairs(game.world.npcs) do
    if npc.def and npc.def.itemball then ball = npc end
    if npc.def and npc.def.scriptKey and npc.def.command and npc.def.command.op == "fruittree" then tree = npc end
  end
  L.check(ball and ball.def.itemball.item == items.POTION.index, "Route 29's ball holds a Potion")
  local before = count(game, "POTION")
  faceCell(game, ball.cellX, ball.cellY, "the item ball")
  L.say("facing %s from (%d,%d)", tostring(game.world.player.facing), game.world.player.cellX, game.world.player.cellY)
  local ballPages = pressA(game, "the item ball")
  for i, page in ipairs(ballPages) do L.say("ball page %d: %s", i, (page:gsub("\n", " / "))) end
  for id, n in pairs(game.save.inventory or {}) do L.say("bag: %s x%s", tostring(id), tostring(n)) end
  L.check(count(game, "POTION") == before + 1, "the ball's Potion is in the bag (%d)", count(game, "POTION"))
  L.check(not game.world:npcAt(ball.cellX, ball.cellY), "and the ball is gone")
  L.check(tree ~= nil, "Route 29 has a fruit tree")
  local berries = count(game, "BERRY")
  faceCell(game, tree.cellX, tree.cellY, "the fruit tree")
  local pages = pressA(game, "the fruit tree")
  for i, page in ipairs(pages) do L.say("tree page %d: %s", i, (page:gsub("\n", " / "))) end
  -- Polished's trees bear one to three (GetFruitTreeCount).
  local gotBerries = count(game, "BERRY") - berries
  L.check(gotBerries >= 1 and gotBerries <= 3, "the tree gave one to three Oran Berries (%d)", gotBerries)

  warp(game, "CHERRYGROVE_CITY", 33, 6)
  local hidden
  for _, ev in ipairs(game.world.map.def.bgEvents or {}) do
    if ev.hiddenItem then hidden = ev end
  end
  L.check(hidden and hidden.kind == 7 and hidden.hiddenItem.item == items.NUGGET.index,
    "Cherrygrove's hidden item is a Nugget, on Crystal's BGEVENT_ITEM")
  before = count(game, "NUGGET")
  faceCell(game, hidden.x, hidden.y, "the hidden item", false, true)
  L.say("hidden at (%d,%d), flag %s set: %s; player (%d,%d) facing %s", hidden.x, hidden.y,
    tostring(hidden.hiddenItem.event), tostring(game.world.events:get(hidden.hiddenItem.event)),
    game.world.player.cellX, game.world.player.cellY, tostring(game.world.player.facing))
  local hiddenPages = pressA(game, "the hidden item")
  for i, page in ipairs(hiddenPages) do L.say("hidden page %d: %s", i, (page:gsub("\n", " / "))) end
  L.check(count(game, "NUGGET") == before + 1, "the hidden Nugget is found (%d)", count(game, "NUGGET"))

  -- 5. The pack on MEDICINE.
  local pack = PackMenu.new(game, { pocket = "MEDICINE" })
  pack:rebuild()
  L.check(pack:pocket().id == "MEDICINE", "the pack opens on MEDICINE")
  local potionRow
  for _, row in ipairs(pack.rows or {}) do
    if row.id == "POTION" then potionRow = row end
  end
  L.check(potionRow and potionRow.showCount and potionRow.count == count(game, "POTION"),
    "the Potions are there, with their count")
  game.stack:push(pack)
  L.U.wait(20)
  L.U.shot(game, L.out .. "/items-pack-medicine.png")
  for _ = 1, 3 do
    L.U.tap(game, "right")
    L.U.wait(15)
  end
  L.check(pack:pocket().id == "BERRIES", "right goes through Polished's order to BERRIES (%s)", pack:pocket().id)
  L.U.shot(game, L.out .. "/items-pack-berries.png")
  game.stack:pop()
  L.U.wait(5)

  -- A held item from a script: "put the Leftovers in the Held Pocket."
  local leftovers = count(game, "LEFTOVERS")
  local since = game.world.lastText or false
  game.world.vm:start({ { op = "opentext" }, { op = "verbosegiveitem", item = items.LEFTOVERS.index, quantity = 1 },
    { op = "closetext" }, { op = "end" } })
  L.U.wait(2)
  local givePages = W.talkThrough(game, "the Leftovers", nil, nil, since)
  local heldLine = false
  for i, page in ipairs(givePages) do
    L.say("give page %d: %s", i, (page:gsub("\n", " / ")))
    if page:find("Held Pocket", 1, true) then heldLine = true end
  end
  L.check(count(game, "LEFTOVERS") == leftovers + 1 and heldLine, "the Leftovers go in the Held Pocket")
  local heldPack = PackMenu.new(game, { pocket = "ITEM" })
  game.stack:push(heldPack)
  L.U.wait(10)
  L.check(L.packPocket(game, heldPack, "HELD") and heldPack.rows[1] and heldPack.rows[1].id == "LEFTOVERS",
    "right from ITEM: HELD ITEMS, with the Leftovers")
  L.U.shot(game, L.out .. "/items-pack-held.png")
  game.stack:pop()
  L.U.wait(5)
  local give = PackMenu.new(game, { give = true })
  L.check(give:pocket().id == "HELD", "Give opens the bag on HELD ITEMS (%s)", give:pocket().id)
  local garden = PackMenu.new(game, { give = true, pocket = "BERRIES" })
  L.check(garden:pocket().id == "BERRIES", "a chooser that names its pocket keeps it")
  L.pass("Polished's items, bag, marts and map items")
end
