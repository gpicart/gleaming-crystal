-- Route 29: Polished's wild Pokemon and its battles (docs/dev/
-- phase3-plan.md, PR 3).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/route29.lua
--
-- 1. The engine's encounter tables are Polished's (the `encounters`
--    registry): Route 29's grass, and a badge-relative row releveled when
--    the badges change.
-- 2. The physical/special split: on the `battle.damage` hook, Polished's
--    category per move reaches the damage formula.
-- 3. With a level 5 Cyndaquil (starter.lua picks it through the lab's
--    script), out of New Bark to Route 29 and through its grass until the
--    engine's own step roll starts a wild battle: the species is one of
--    Polished's for that time of day, and the battle is fought with FIGHT
--    until it ends; a win gives experience.
--
-- Stand-ins: the opening's scenes are put past (as walk.lua does), and the
-- party is set by hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")

local HOUR = 12

local function quietScenes(world)
  for _, id in ipairs({ "PLAYERS_HOUSE_1F", "NEW_BARK_TOWN", "ELMS_LAB" }) do
    world.mapScenes[id] = 99
  end
end

return function(game)
  L.open("route29")
  L.U.wait(5)
  local world = game.world
  local data = game.data
  L.check(world and world.map, "a world is up")
  world.clockHour = HOUR

  -- 1. The tables.
  local grass = data.gen2Encounters.grass.ROUTE_29
  L.check(grass and grass.slots and grass.slots.DAY and #grass.slots.DAY == 7,
    "Route 29 has seven grass slots by day")
  local daySpecies = {}
  for _, slot in ipairs(grass.slots.DAY) do daySpecies[slot.species] = true end
  local names = {}
  for name in pairs(daySpecies) do names[#names + 1] = name end
  table.sort(names)
  L.say("Route 29 by day: %s", table.concat(names, ", "))
  local bay = data.gen2Encounters.grass.CHERRYGROVE_BAY or data.gen2Encounters.water.CHERRYGROVE_BAY
  L.check(bay ~= nil, "a Polished-only map has encounters (Cherrygrove Bay)")
  local relSlot = bay and (bay.slots.DAY and bay.slots.DAY[1] or bay.slots[1])
  local before = relSlot and relSlot.level
  game.save.player = game.save.player or {}
  game.save.player.badges = { true, true, true, true, true, true, true, true }
  quietScenes(world)
  W.goTo(game, 4, 3)
  W.goTo(game, 7, 1)
  W.through(game, "up", 2)
  L.U.wait(20)
  local after = relSlot and relSlot.level
  L.say("Cherrygrove Bay's first slot: level %s with no badges, %s with eight", tostring(before),
    tostring(after))
  L.check(before and after and after > before, "a badge-relative slot is releveled on the next map")
  game.save.player.badges = {}

  -- 2. The split, asked of the hook chain the way the battle asks it.
  local Runtime = require("src.mods.Runtime")
  L.check(Runtime.wantsHook("battle.damage"), "the battle.damage hook is installed")
  -- Bite is Dark: special by type in Crystal, physical in Polished.
  -- Thunderbolt is Electric, special either way; Thunder Punch is physical in Polished.
  local function categoryFor(move, moveType)
    local ctx = { move = { id = move }, moveId = move,
      opts = { moveType = moveType, types = { [moveType] = { category = "special" } } } }
    return Runtime.call("battle.damage", function(c)
      return c.opts.types[c.opts.moveType].category
    end, ctx)
  end
  L.check(categoryFor("BITE", "DARK") == "physical", "Bite reaches the formula as physical")
  L.check(categoryFor("THUNDERBOLT", "ELECTRIC") == "special", "Thunderbolt stays special")
  L.check(categoryFor("THUNDERPUNCH", "ELECTRIC") == "physical", "and Thunder Punch is physical")

  -- 3. Out to Route 29 with a starter.
  local starter = Mon.new(data, "CYNDAQUIL", 5)
  L.check(starter and #starter.moves > 0, "a level 5 Cyndaquil with moves (%s)",
    starter and starter.moves[1] and starter.moves[1].id or "-")
  game.save.party = { starter }
  quietScenes(world)
  W.goTo(game, 9, 6)
  W.through(game, "down", 3)
  quietScenes(world)
  L.U.wait(20)
  W.goTo(game, 1, 9)
  W.through(game, "left", 2)
  W.at(world, "ROUTE_29", nil, nil, "out to Route 29")
  L.U.wait(20)

  -- The nearest grass cell.
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local px, py = world.player.cellX, world.player.cellY
  local best
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if map:isGrassCell(x, y) and W.route(world, x, y) then
        local d = math.abs(x - px) + math.abs(y - py)
        if not best or d < best[3] then best = { x, y, d } end
      end
    end
  end
  L.check(best ~= nil, "Route 29 has reachable grass")
  W.goTo(game, best[1], best[2])
  L.say("in the grass at (%d,%d)", best[1], best[2])

  -- Back and forth in the grass until the engine's step roll starts a battle.
  local battle
  local dirs = { "left", "right", "up", "down" }
  for i = 1, 400 do
    local top = game.stack:top()
    if top and top.battle then battle = top break end
    local dir = dirs[(i % 4) + 1]
    local x, y = world.player.cellX, world.player.cellY
    local dx = dir == "left" and -1 or dir == "right" and 1 or 0
    local dy = dir == "up" and -1 or dir == "down" and 1 or 0
    if map:isGrassCell(x + dx, y + dy) then W.step(game, dir, true) else L.U.wait(1) end
    for _ = 1, 60 do
      top = game.stack:top()
      if top and top.battle then battle = top break end
      if not world:busy() then break end
      L.U.wait(1)
    end
    if battle then break end
  end
  L.check(battle ~= nil, "a wild battle starts in Route 29's grass")
  if not battle then return end
  L.U.wait(30)
  local enemy = battle.battle and battle.battle.enemy
  local enemyMon = enemy and (enemy.mon or enemy.active or enemy[1]) or nil
  local species = enemyMon and enemyMon.species
  if not species and battle.battle and battle.battle.enemyParty then
    species = battle.battle.enemyParty[1] and battle.battle.enemyParty[1].species
  end
  L.say("wild %s", tostring(species))
  L.check(species and daySpecies[species], "it is one of Polished's Route 29 Pokemon by day (%s)",
    tostring(species))
  L.U.shot(game, L.out .. "/route29-battle.png")

  local function tap(button, frames)
    L.U.tap(game, button)
    L.U.wait(frames or 6)
  end
  for _ = 1, 400 do
    if battle.battle.over then break end
    if battle.phase == "menu" then
      tap("a")
      L.U.wait(4)
      tap("a")
    else
      tap("a", 3)
    end
  end
  L.check(battle.battle.over, "the battle ends (phase %s)", tostring(battle.phase))
  L.say("outcome %s; Cyndaquil %d/%d HP, level %d, %d exp", tostring(battle.battle.outcome),
    starter.hp, starter.maxHp, starter.level, starter.experience or 0)
  if battle.battle.outcome == "win" then
    L.check((starter.experience or 0) > 0, "a win gives experience")
  end
  for _ = 1, 600 do
    local top = game.stack:top()
    if not (top and top.battle) then break end
    tap("a", 3)
  end
  L.U.wait(30)
  W.at(game.world, "ROUTE_29", nil, nil, "back on Route 29 after the battle")

  -- 4. The cut tree (gpicart's PC test): an object that draws the tree frame
  -- in the trees' colours, and asks for Cut and the Hive Badge.
  world = game.world
  local tree
  for _, npc in ipairs(world.npcs) do
    if npc.def and npc.def.polishedMovement == "SPRITEMOVEDATA_CUTTABLE_TREE" then tree = tree or npc end
  end
  L.check(tree ~= nil, "Route 29 has a cut tree object")
  L.check(tree.facing == "up", "it draws the tree frame, not the ball (facing %s)", tostring(tree.facing))
  local Palettes = require("src.world.gen2.Palettes")
  local bg = Palettes.bgSet(world.palettes, world.map.def, world.daytime)
  local objs = Palettes.objectSet(world.palettes, world.daytime)
  local function same(a, b)
    if not (a and b) then return false end
    for i = 1, 4 do
      for j = 1, 3 do if (a[i] or {})[j] ~= (b[i] or {})[j] then return false end end
    end
    return true
  end
  L.check(bg and objs and #objs == 64 and same(objs[0x38 + 1], bg[3]),
    "in the map's green (PAL_OW_COPY_BG_GREEN, %d OBJ palettes)",
    objs and #objs or 0)
  local tx, ty = tree.cellX, tree.cellY
  game.world:warpToMapId("ROUTE_29", tx, ty + 1, "up")
  L.U.wait(30)
  W.settle(game.world)
  local function treeThere()
    for _, npc in ipairs(game.world.npcs) do if npc == tree or (npc.cellX == tx and npc.cellY == ty) then return true end end
    return false
  end
  L.U.shot(game, L.out .. "/route29-cut-tree.png")
  local pages = W.talkTo(game, "up", "the cut tree")
  L.say("cut tree, no Cut: %s", (table.concat(pages, " | "):gsub("\n", " / ")))
  L.check(#pages >= 1 and treeThere(), "without Cut or the badge the tree only talks (%d pages)", #pages)
  local asked = false
  for _, p in ipairs(pages) do asked = asked or p:find("[Uu]se Cut") ~= nil end
  L.check(not asked, "and does not offer to cut")
  game.save.player.badges = game.save.player.badges or {}
  game.save.player.badges.HIVE = true
  local mon = game.save.party[1]
  mon.moves[#mon.moves > 3 and 4 or #mon.moves + 1] = { id = "CUT", pp = 30, maxPp = 30 }
  pages = W.talkTo(game, "up", "the cut tree with Cut")
  L.say("cut tree, with Cut: %s", (table.concat(pages, " | "):gsub("\n", " / ")))
  L.U.wait(30)
  L.check(not treeThere(), "with Cut and the badge, YES cuts it")

  -- 5. The berry tree (gpicart's PC test): the fruit on the tree, then bare.
  local fruit
  for _, npc in ipairs(game.world.npcs) do
    if npc.def and npc.def.cartFruitTree then fruit = npc end
  end
  L.check(fruit ~= nil, "Route 29 has a fruit tree object")
  local fdef = fruit.sprite and fruit.sprite.def
  L.check(fdef and fdef.id == "SPRITE_CART_FRUIT_BERRY", "it wears the berry sheet (%s)", tostring(fdef and fdef.id))
  local fx, fy = fruit.cellX, fruit.cellY
  game.world:warpToMapId("ROUTE_29", fx, fy + 1, "up")
  L.U.wait(30)
  W.settle(game.world)
  L.U.shot(game, L.out .. "/route29-fruit-tree.png")
  local fpages = W.talkTo(game, "up", "the fruit tree")
  L.say("fruit tree: %s", (table.concat(fpages, " | "):gsub("\n", " / ")))
  fruit = nil
  for _, npc in ipairs(game.world.npcs) do
    if npc.def and npc.def.cartFruitTree then fruit = npc end
  end
  fdef = fruit and fruit.sprite and fruit.sprite.def
  L.check(fdef and fdef.id == "SPRITE_CART_FRUIT_PICKED", "picked, the tree is bare (%s)", tostring(fdef and fdef.id))
  L.U.wait(10)
  L.U.shot(game, L.out .. "/route29-fruit-tree-picked.png")
  game.world:warpToMapId("ROUTE_29", fx, fy + 1, "up")
  L.U.wait(30)
  W.settle(game.world)
  fruit = nil
  for _, npc in ipairs(game.world.npcs) do
    if npc.def and npc.def.cartFruitTree then fruit = npc end
  end
  fdef = fruit and fruit.sprite and fruit.sprite.def
  L.check(fdef and fdef.id == "SPRITE_CART_FRUIT_PICKED", "and stays bare after the map reloads (%s)",
    tostring(fdef and fdef.id))
  L.pass("Polished's Route 29: its Pokemon, its split, a wild battle, a cut tree, a berry tree")
end
