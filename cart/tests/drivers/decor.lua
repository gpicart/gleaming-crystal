-- Phase 25, PR 4: the house's decorating mode in the running game
-- (docs/dev/phase25-plan.md, cart/runtime/ui/HouseDecorMode.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/decor.lua
--
--   1. The table: its note, then DECORATE (phase 26's menu) opens the mode.
--   2. In the mode, with the pad: a doll on a cell, a big doll on two by
--      two, a move, a refusal in front of the PC and (phase 26) in front of
--      the stairs, a poster and a plant on their
--      anchors, the bed put away and set up again; a piece that would wall
--      the door in refused (record player plan, PR 2: no limit but the
--      cells, the way kept by the reachability check).
--   3. B: the room loads again and shows it; the bed is slept in.
--   4. SELECT puts everything away.
--   5. EXTRAS Off keeps the layout.
--
-- DECOR_VOXEL=1, with Gmarc's mod installed (tools/voxel_mod.sh), runs it
-- all in the 3D mode.
--
-- Stand-ins, all logged: the house owned, Prof. Elm visiting, the decorations given, the warps,
-- two pieces put by the door for the way's refusal.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "decor")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("decor")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local Mode
  for k, v in pairs(package.loaded) do
    if v == HD and type(k) == "string" then Mode = require((k:gsub("HouseDecor$", "ui.HouseDecorMode"))) end
  end
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and HD and Mode and Options, "the cart's modules are loaded")
  local Engine = require("src.core.gen2.Decorations")
  local attrOf = HD.attrOf

  local byAction = {}
  for id = 1, 62 do
    local a = attrOf(id)
    if a and a.action then
      byAction[a.action] = byAction[a.action] or {}
      table.insert(byAction[a.action], id)
    end
  end
  local BED = byAction.SET_UP_BED[1]
  local PLANT = byAction.SET_UP_PLANT[1]
  local POSTER = byAction.SET_UP_POSTER[1]
  local BIG = byAction.SET_UP_BIG_DOLL[1]
  local DOLL = byAction.SET_UP_DOLL[1]
  for _, id in ipairs({ BED, PLANT, POSTER, BIG, DOLL }) do Engine.give(game.world.events, id) end
  save[House.KEY] = { owned = true, plots = {} }
  -- Phase 26: a visitor by the table from the room's first load, so the
  -- pieces set up later come before the visitor's object in the room's list.
  do
    local DO = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.DailyObjects")
    DO.daily(save).visitor = { key = "elm", day = DO.today() }
    save[House.KEY].lastVisitor = { key = "elm", day = DO.today() }
    L.say("stand-in: Prof. Elm visiting today")
  end
  local layout = House.decor(save)
  L.say("stand-in: the house owned; given: %s, %s, %s, %s, %s", Engine.name(BED), Engine.name(PLANT),
    Engine.name(POSTER), Engine.name(BIG), Engine.name(DOLL))
  L.check(HD.bed(layout, attrOf) == BED, "a new house has the feathery bed")

  local function mode()
    local t = game.stack:top()
    return t and t.screenId == "GleamingHouseDecor" and t or nil
  end
  local function key(k, n)
    for _ = 1, n or 1 do
      L.U.tap(game, k)
      L.U.wait(3)
    end
  end
  -- The cursor to (x, y), a cell at a time.
  local function to(x, y)
    local m = mode()
    for _ = 1, 40 do
      if m.x == x and m.y == y then return true end
      if m.x < x then key("right") elseif m.x > x then key("left")
      elseif m.y < y then key("down") else key("up") end
    end
    return m.x == x and m.y == y
  end
  -- The open menu's row named `label` chosen.
  local function pick(label)
    local m = mode()
    if not (m and m.menu) then return false end
    local want
    for i, l in ipairs(m.menu.labels) do if l == label then want = i end end
    if not want then
      L.say("no %q in %s", label, table.concat(m.menu.labels, ", "))
      return false
    end
    for _ = 1, 30 do
      if m.menu.index == want then break end
      key("down")
    end
    key("a")
    return true
  end
  -- A category: chosen when the list shows the categories; with one group
  -- the list is its rows already.
  local function group(label)
    local m = mode()
    if not (m and m.menu) then return false end
    for _, l in ipairs(m.menu.labels) do if l == label then return pick(label) end end
    return true
  end
  local function dismiss() if mode() and mode().message then key("a") end end

  -- DECOR_VOXEL=1 (with tools/voxel_mod.sh): the same run in the 3D mode.
  if os.getenv("DECOR_VOXEL") == "1" then
    local Pipelines = require("src.render.Pipelines")
    Pipelines.setLevel("voxel", 1)
    L.check(Pipelines.level("voxel") == 1, "DECOR_VOXEL: the 3D mode is on")
  end

  -- ------------------------------------------------ 1: the table
  local T = House.TABLE[1]
  local function openMode()
    game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
    P.settle(game)
    local input, stop = P.input, P.stop
    -- Phase 26: the table's menu, DECORATE on its first row.
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    local text = P.joined(P.talkAt(game, T[1], T[2], "the table"))
    P.input, P.stop = input, stop
    L.U.wait(15)
    return text
  end
  local text = openMode()
  L.check(text:find("Welcome", 1, true) ~= nil, "the table's note: %s", text)
  L.check(mode(), "YES: the decorating mode")
  local m = mode()
  local px, py = game.world.player.cellX, game.world.player.cellY
  L.check(m.x == T[1] and m.y == T[2], "the cursor on the table (%d,%d)", m.x, m.y)
  -- (Left by the mode's drawing: a few drawn frames, DRIVER_SPEED steps each.)
  L.U.wait(40)
  -- The cursor's footprint left for the 3D frame; in 3D the frame draws it
  -- in perspective, on the table's top (compat/VoxelDecorCursor.lua).
  local c = game.world.cartDecorCursor
  L.check(c and c.x == T[1] and c.y == T[2] and not c.top, "the cursor's footprint on the guest book's cell (%s)",
    c and (c.x .. "," .. c.y) or "none")
  if os.getenv("DECOR_VOXEL") == "1" then
    L.check(m.perspective, "3D: the frame drew the cursor in perspective")
  else
    L.check(not m.perspective, "2D: the flat cursor, the frame did not draw it")
  end
  -- On the table's free top: the square lies on the top in 3D.
  to(8, 6)
  L.U.wait(40)
  c = game.world.cartDecorCursor
  L.check(c and c.x == 8 and c.y == 6 and c.top, "the cursor on the table's top (%s)",
    c and (c.x .. "," .. c.y) or "none")
  P.shot(game, "cursor-top")
  P.shot(game, "mode")

  -- ------------------------------------------------ 2: in the mode
  -- A doll on a cell.
  to(9, 3)
  key("a")
  L.check(group("Ornament") and pick(Engine.name(DOLL)), "the ornaments, the doll")
  P.shot(game, "doll")
  dismiss()
  L.check(HD.at(layout, attrOf, 9, 3), "the doll at (9, 3)")
  local name = m:status()
  L.check(name == Engine.name(DOLL), "the line: %s", name)
  -- A big doll on two by two.
  to(4, 1)
  key("a")
  L.check(group("Big Doll") and pick(Engine.name(BIG)), "the big dolls, %s", Engine.name(BIG))
  dismiss()
  L.check(HD.at(layout, attrOf, 5, 2) and HD.at(layout, attrOf, 5, 2) == HD.at(layout, attrOf, 4, 1),
    "the big doll takes (4..5, 1..2)")
  -- A move.
  to(9, 3)
  key("a")
  pick("Move")
  L.check(m.moving, "the doll picked up")
  to(9, 2)
  key("a")
  local i = HD.at(layout, attrOf, 9, 2)
  L.check(i and layout.pieces[i].id == DOLL and not HD.at(layout, attrOf, 9, 3), "moved to (9, 2)")
  -- The old walkway takes pieces now; in front of the PC nothing goes.
  to(3, 3)
  L.check(m:tint() == "free", "the old walkway is green")
  to(2, 2)
  L.check(m:tint() == "no", "in front of the PC is red")
  key("a")
  L.check(m.message == Mode.TEXT.nothing, "nothing goes there (%s)", tostring(m.message))
  dismiss()
  -- Phase 26: nothing on the staircase's way either.
  to(1, 1)
  L.check(m:tint() == "no", "the cell in front of the stairs is red")
  key("a")
  L.check(m.message == Mode.TEXT.nothing, "nothing goes in front of the stairs (%s)", tostring(m.message))
  dismiss()
  -- Playtest (2026-12-03): on the floor cell under the wall the poster is
  -- listed grey ("Goes on the wall"); it is hung with the cursor on the wall.
  to(9, 1)
  key("a")
  local listed = mode().menu and group("Poster") and mode().menu
  P.shot(game, "poster-floor")
  if listed then
    local idx
    for i2, l in ipairs(listed.labels) do if l == Engine.name(POSTER) then idx = i2 end end
    L.check(idx and listed.notes and listed.notes[idx] == "wall", "under the wall: the poster grey (%s)",
      tostring(idx and listed.notes and listed.notes[idx]))
  else
    L.check(not HD.fitsAt(layout, attrOf, POSTER, 9, 1), "under the wall: no poster")
  end
  for _ = 1, 4 do if mode().menu or mode().message then key("b") end end
  L.check(not HD.standing(layout, POSTER), "the poster not set up from the floor")
  -- A poster on the wall, a plant in a corner.
  to(9, 0)
  P.shot(game, "poster-wall-cursor")
  key("a")
  L.check(group("Poster") and pick(Engine.name(POSTER)), "the wall: the poster")
  dismiss()
  P.shot(game, "poster-hung")
  to(1, 6)
  key("a")
  L.check(group("Plant") and pick(Engine.name(PLANT)), "a corner: the plant")
  dismiss()
  local poster, plant
  for _, p in ipairs(layout.pieces) do
    if p.id == POSTER then poster = p end
    if p.id == PLANT then plant = p end
  end
  L.check(poster and poster.x == 8 and poster.y == 0, "the poster on its anchor (8, 0)")
  L.check(plant and plant.x == 0 and plant.y == 6 and not plant.swap, "the plant on (1, 6): its block (0, 6)")
  -- The bed put away and set up again.  Playtest (2026-11-25): its place
  -- is then a floor block like any other (nothing named there), and the
  -- bed goes on the column chosen.
  to(0, 4)
  key("a")
  pick("Put Away")
  dismiss()
  L.check(HD.bed(layout, attrOf) == nil, "the bed put away")
  L.check(m:status() == "" and m:tint() == "free", "its place: a free cell, nothing named (%q)", m:status())
  to(1, 4)
  key("a")
  L.say("A there: %s (what is owned and fits, as on any block)", m.menu and table.concat(m.menu.labels, ",") or "-")
  L.check(group("Bed") and pick(Engine.name(BED)), "the bed from (1, 4)")
  dismiss()
  L.check(HD.bed(layout, attrOf) == BED, "and set up again")
  local bed
  for _, p in ipairs(layout.pieces) do if p.id == BED then bed = p end end
  L.check(bed and bed.x == 0 and bed.y == 4 and bed.swap == "h", "drawn on (1, 4..5): the swapped copy")
  L.check(m:status() == Engine.name(BED), "named on (1, 4)")
  -- Shown as soon as set up, the camera on the cursor.
  local shown = 0
  for _, npc in ipairs(game.world.npcs or {}) do
    if not npc.hidden and npc.def and npc.def.cartDaily == "housedecor" then shown = shown + 1 end
  end
  L.check(shown == 2, "the doll and the big doll stand already (%d)", shown)
  L.check(game.world.map.blocks[5] == HD.blockOf(attrOf(POSTER)), "the poster is up already")
  L.U.wait(4)
  P.shot(game, "placed")
  -- The way: three pieces by the door (by hand), then one more that would
  -- wall it in (the plant's cell and the bed close the west side).
  local kept = {}
  for k, p in ipairs(layout.pieces) do kept[k] = { id = p.id, x = p.x, y = p.y, swap = p.swap } end
  layout.pieces[#layout.pieces + 1] = { id = byAction.SET_UP_DOLL[3], x = 3, y = 6 }
  layout.pieces[#layout.pieces + 1] = { id = byAction.SET_UP_DOLL[4], x = 2, y = 5 }
  -- (The bed now stands on its block's right column: a third one closes
  -- the left one.)
  layout.pieces[#layout.pieces + 1] = { id = byAction.SET_UP_DOLL[5], x = 0, y = 5 }
  L.say("stand-in: three pieces put by the door by hand")
  Engine.give(game.world.events, byAction.SET_UP_DOLL[2])
  to(4, 7)
  L.check(m:tint() == "free", "the cell itself is free")
  key("a")
  L.check(m.message == Mode.TEXT.blocked, "the piece that walls the door in: %s", tostring(m.message))
  dismiss()
  layout.pieces = kept

  -- ------------------------------------------------ 3: B, the room again
  key("b")
  P.settle(game)
  L.U.wait(30)
  L.check(not mode(), "B leaves")
  L.check(House.state.last == "decorated", "the room changed (%s)", tostring(House.state.last))
  local p = game.world.player
  L.check(game.world.map.id == House.ROOM and p.cellX == px and p.cellY == py,
    "the room again, the player where they stood")
  local deco = 0
  for _, npc in ipairs(game.world.npcs or {}) do
    if not npc.hidden and npc.def and npc.def.cartDaily == "housedecor" then deco = deco + 1 end
  end
  L.check(deco == 2, "two objects: the doll and the big doll (%d)", deco)
  local room = game.world.map
  local function blockAt(bx, by) return room.blocks[by * room.width + bx + 1] end
  local HB = module("runtime.HouseBlocks", "VARIANTS")
  L.check(blockAt(4, 0) == HD.blockOf(attrOf(POSTER)), "the poster on the wall")
  L.check(blockAt(0, 3) == attrOf(PLANT).sprite, "the plant")
  L.check(blockAt(0, 2) == HB.VARIANTS[attrOf(BED).sprite].h, "the bed, its swapped copy (0x%02x)", blockAt(0, 2) or -1)
  P.shot(game, "room")
  -- The bed: A from its left (it is drawn on the block's right column).
  local Bed = module("runtime.Bed", "install")
  Bed.state.last = nil
  game.world:warpToMapId(House.ROOM, 0, 4, "right")
  P.settle(game)
  local asked = false
  L.U.tap(game, "a")
  for _ = 1, 600 do
    local top = game.stack:top()
    if top and top.header and top.header.items then
      asked = true
      L.U.wait(6)
      for _ = 1, 4 do L.U.tap(game, "down"); L.U.wait(4) end
      L.U.tap(game, "a")
      break
    end
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  P.settle(game)
  L.check(asked, "the bed set up again is slept in (\"Sleep until…\")")

  -- ------------------------------------------------ 4: SELECT
  openMode()
  m = mode()
  L.check(m, "the mode again")
  key("select")
  L.check(m.ask, "SELECT asks")
  key("up")
  key("a")
  dismiss()
  L.check(#layout.pieces == 0, "everything put away")
  key("b")
  P.settle(game)
  L.U.wait(30)
  deco = 0
  for _, npc in ipairs(game.world.npcs or {}) do
    if not npc.hidden and npc.def and npc.def.cartDaily == "housedecor" then deco = deco + 1 end
  end
  room = game.world.map
  L.check(deco == 0 and room.blocks[2 * room.width + 1] == 0x01, "a bare room, no bed")

  -- ------------------------------------------------ 5: EXTRAS Off
  layout.pieces = { { id = BED, x = 0, y = 4 }, { id = DOLL, x = 9, y = 3 } }
  Options.set(save, "extras", false)
  game.world:warpToMapId(House.TOWN, House.DOOR[1], House.DOOR[2] + 2, "up")
  P.settle(game)
  L.check(#House.decor(save).pieces == 2, "EXTRAS Off: the layout is kept")
  Options.set(save, "extras", true)

  L.pass("the decorating mode: a doll, a big doll, a move, a refusal, a poster, a plant, the bed, the way, B, SELECT")
end
