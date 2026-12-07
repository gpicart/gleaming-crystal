-- Phase 25, PR 1: the bedroom with Polished's whole decorations table
-- (docs/dev/phase25-plan.md, cart/runtime/Decorations.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bedroom.lua
--
--   1. Loading the bedroom sets Polished's object and poster flags, not
--      Crystal's (716 and 1857-1860 are other events in Polished).
--   2. The PC's DECORATION menu lists Polished's categories and names, and a
--      decoration from row 17 on set up from it shows in the room: the
--      diploma on the wall, the Wii, a big Snorlax, a species doll as its
--      icon on each side.  A on a doll names it.
--   3. A save from before the phase: Crystal's numbers in its slots are
--      translated once; the gift's wrong flags and Koji's are repaired once.
--   4. Mom's ladder is Polished's.
--
-- Stand-ins, all logged: the warps, the flags given by hand, the menu
-- driven by its own calls, the old save's fields written by hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function decoObjects(world)
  local out = {}
  for _, npc in ipairs(world.npcs or {}) do
    if not npc.hidden and npc.def then
      local s = npc.def.sprite
      local resolved = world:resolveSprite(s)
      out[#out + 1] = { x = npc.cellX, y = npc.cellY, sprite = s, resolved = resolved }
    end
  end
  return out
end

local function describe(objs)
  local parts = {}
  for _, o in ipairs(objs) do
    local r = o.resolved
    if type(r) == "table" then r = "icon:" .. tostring(r.species) end
    parts[#parts + 1] = ("%s(%d,%d)=%s"):format(tostring(o.sprite), o.x or -1, o.y or -1, tostring(r))
  end
  return table.concat(parts, " ")
end

return function(game)
  L.open("bedroom")
  L.game = game
  L.U.wait(30)
  local world, save = game.world, game.save
  local ev = world.events
  local Engine = require("src.core.gen2.Decorations")
  local D = cartModule(game, "Decorations")

  -- ------------------------------------------------ 1: the flags
  for _, f in ipairs({ 716, 1857, 1858, 1859, 1860 }) do ev:set(f, false) end
  save.decorations = { bed = 2, poster = 16 }
  L.say("stand-in: the slots of a new game (feathery bed, town map)")
  world:warpToMapId("PLAYERS_HOUSE_2F", 2, 2, "up")
  L.U.wait(90)
  for _, f in ipairs({ 716, 1857, 1858, 1859, 1860 }) do
    L.check(not ev:get(f), "Crystal's flag %d left alone", f)
  end
  L.check(ev:get(599), "the poster's flag (599) set: the town map is up")
  for _, f in ipairs({ 1817, 1818, 1819, 1820 }) do
    L.check(ev:get(f), "the empty slot's object flag %d set (hidden)", f)
  end

  -- ------------------------------------------------ 2: the menu
  local give = { 17, 25, 27, 34, 42, 61 }
  for _, id in ipairs(give) do Engine.give(ev, id) end
  L.say("stand-in: owned by hand: %s", (function()
    local n = {}
    for _, id in ipairs(give) do n[#n + 1] = Engine.name(id) end
    return table.concat(n, ", ")
  end)())
  L.check(Engine.name(17) == "Diploma" and Engine.name(34) == "Clefairy Doll" and Engine.name(27) == "Big Snorlax",
    "Polished's names (%s, %s, %s)", Engine.name(17), Engine.name(34), Engine.name(27))
  local Screens = require("src.ui.Screens")
  local changed = false
  Screens.push(game, "Gen2DecorationMenu", { save = save, events = ev,
    onDone = function(c) changed = c; game.stack:pop() end })
  L.U.wait(10)
  local menu = game.stack:top()
  local labels = {}
  for _, c in ipairs(menu.categories) do labels[#labels + 1] = c.label end
  L.say("categories: %s", table.concat(labels, " "))
  L.check(table.concat(labels, ",") == "Bed,Poster,Game Console,Ornament,Big Doll",
    "the categories the player owns something in, in Polished's words")
  L.U.shot(game, L.out .. "/bedroom-1-categories.png")
  local function pick(label, decoId, side)
    for i, c in ipairs(menu.categories) do if c.label == label then menu.index = i end end
    menu:openCategory(menu.categories[menu.index])
    local names = {}
    for _, id in ipairs(menu.rows) do names[#names + 1] = menu:rowName(id) end
    L.say("%s: %s", label, table.concat(names, " / "))
    menu:applyRow(decoId, side)
    while menu.pages do menu:advanceMessage() end
    menu.mode = "category"
    return table.concat(names, " / ")
  end
  local posters = pick("Poster", 17)
  L.check(posters:find("Diploma", 1, true) and posters:find("Town Map", 1, true), "the posters list the diploma")
  pick("Game Console", 25)
  pick("Big Doll", 27)
  local orn = pick("Ornament", 34, "left")
  L.check(orn:find("Clefairy Doll", 1, true) and orn:find("Gold Trophy", 1, true), "the ornaments by name")
  pick("Ornament", 42, "right")
  menu:finish()
  L.U.wait(10)
  L.check(changed, "the room changed")
  local st = Engine.state(save)
  L.say("slots: bed %s poster %s console %s bigDoll %s left %s right %s", st.bed, st.poster, st.console, st.bigDoll,
    st.leftOrnament, st.rightOrnament)
  L.check(st.poster == 17 and st.console == 25 and st.bigDoll == 27 and st.leftOrnament == 34 and st.rightOrnament == 42,
    "set up from the menu")
  world:warpToMapId("PLAYERS_HOUSE_2F", 3, 3, "up")
  L.U.wait(90)
  local objs = decoObjects(world)
  local text = describe(objs)
  L.say("objects: %s", text)
  L.check(text:find("SPRITE_WII", 1, true), "the Wii stands in the room")
  L.check(text:find("SPRITE_BIG_SNORLAX", 1, true), "the big Snorlax")
  L.check(text:find("icon:CLEFAIRY", 1, true) and text:find("icon:POLIWAG", 1, true), "both dolls as their icons")
  L.check(not ev:get(1817) and not ev:get(1818) and not ev:get(1820), "their object flags cleared")
  L.U.shot(game, L.out .. "/bedroom-2-room.png")
  local tiles = Engine.tiles(st)
  local poster
  for _, t in ipairs(tiles) do if t.x == 3 and t.y == 0 then poster = t.block end end
  L.check(poster == Engine.attributes(17).sprite, "the diploma's block on the wall (%s)", tostring(poster))

  -- ------------------------------------------------ 3: an old save
  save.decorations = { bed = 2, poster = 17, bigDoll = 26, console = 21, leftOrnament = 37, rightOrnament = 32 }
  save[D.MIGRATED] = nil
  save[D.REPAIRED] = nil
  local Gift = cartModule(game, "MysteryGift")
  save[Gift.KEY] = { day = 1 }
  save[Gift.REPAIRED] = nil
  ev:set(716, true); ev:set(1153, false)
  ev:set(702, true); ev:set(590, false)
  ev:set(703, true); ev:set(73, true)
  ev:set(580, false)
  L.say("stand-in: an old save: Crystal's rows 17, 26, 21, 37, 32 in the slots; 716, 702, 703 set; the gift used")
  world:warpToMapId("PLAYERS_HOUSE_2F", 2, 2, "up")
  L.U.wait(90)
  st = Engine.state(save)
  L.say("slots: poster %s bigDoll %s console %s left %s right %s", st.poster, st.bigDoll, st.console,
    st.leftOrnament, st.rightOrnament)
  L.check(Engine.name(st.poster) == "Pikachu Poster", "Crystal's 17 is the Pikachu poster")
  L.check(Engine.name(st.bigDoll) == "Big Snorlax", "26 the big Snorlax")
  L.check(st.console == 0, "the NES has no counterpart: put away")
  L.check(Engine.name(st.leftOrnament) == "Poliwag Doll", "37 the Poliwag doll")
  L.check(Engine.name(st.rightOrnament) == "Clefairy Doll", "32 the Clefairy doll")
  L.check(not ev:get(716), "Koji's flag cleared")
  L.check(not ev:get(702), "the Ruins' door closed again")
  L.check(ev:get(703), "the Battle Tower stays open (Hall of Fame)")
  L.check(ev:get(580), "the Poliwag doll the gift announced (Crystal's 702) is home")
  ev:set(702, true)
  world:warpToMapId("PLAYERS_HOUSE_2F", 2, 2, "up")
  L.U.wait(60)
  L.check(ev:get(702), "the repair runs once")

  -- ------------------------------------------------ 4: Mom
  local MomShopping = require("src.core.gen2.MomShopping")
  local dolls = {}
  for _, r in ipairs(MomShopping.ITEMS_2) do if r.kind == 2 then dolls[#dolls + 1] = Engine.name(r.item) end end
  L.say("Mom's dolls: %s", table.concat(dolls, ", "))
  L.check(table.concat(dolls, ",") == "Poliwag Doll,Clefairy Doll,Pikachu Doll,Togepi Doll",
    "Mom buys Polished's dolls")
  L.check(MomShopping.ITEMS_2[2].item ~= nil and MomShopping.ITEMS_2[2].cost == 450, "and Polished's items (%s)",
    tostring(MomShopping.ITEMS_2[2].item))

  L.pass("the bedroom with Polished's decorations: the flags, the menu, the room, an old save, Mom")
end
