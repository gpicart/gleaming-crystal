-- The house's furniture in the running game (docs/dev/furniture-plan.md,
-- PR 1; HouseFurniture.lua, ui/FurnitureShop.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/furniture.lua
--   FURNITURE_VOXEL=1 (with tools/voxel_mod.sh): the same in the 3D mode.
--
--   1. The agent's FURNITURE row opens the catalogue: a bed, the big table,
--      a palm and a rug bought, the money taken; a piece twice is refused.
--   2. The decorating mode lists them (Beds first); the bed set up there.
--   3. The room again: each piece's block painted, its solid cells solid in
--      the game and the others walkable (the masks match the tiles).
--   4. A on the new bed: the bed's own "Sleep until…" menu.
--   5. A doll stands on the rug.
--   6. PR 2, the wall: the TV set up on a wall slot in the mode, the bed
--      put away there (its block gone at once), then a stove and a picture
--      by hand: their blocks (the cart's own) and the floor row under
--      them.
--   7. PR 3, on top: a doll set up on the room's table in the mode, a
--      second one set on the big table by hand; both stand there, A on
--      one says its line, the way stays open (in 3D: on the tops).
--
-- Stand-ins, all logged: the house owned with every upgrade, the money,
-- the warps, pieces owned and set down by hand.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "furniture")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("furniture")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local F = module("runtime.HouseFurniture", "bedAt")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Options = module("runtime.Options", "extrasOn")
  local Bed = module("runtime.Bed", "install")
  L.check(House and HD and F and Services and Options and Bed, "the cart's modules are loaded")

  if os.getenv("FURNITURE_VOXEL") == "1" then
    local Pipelines = require("src.render.Pipelines")
    Pipelines.setLevel("voxel", 1)
    L.check(Pipelines.level("voxel") == 1, "FURNITURE_VOXEL: the 3D mode is on")
  end

  local upgrades = {}
  for key in pairs(Services.UPGRADES) do upgrades[key] = true end
  save.gleamingHouse = { owned = true, plots = {}, upgrades = upgrades }
  Options.set(save, "extras", true)
  Options.set(save, "casual", false)
  game.world:setMoney(0, 9000)
  L.say("stand-in: the house owned with every upgrade, ¥9,000, CASUAL off")

  -- ------------------------------------------------ 1: the catalogue
  local BED, TABLE, PALM, RUG = "cart_bed_blue", "cart_table", "cart_palm", "cart_rug_green"
  local function rowOf(id) for i, p in ipairs(F.PIECES) do if p.id == id then return i end end end
  local want = { BED, TABLE, PALM, BED }
  local seenShop, lines = false, {}
  local paged = 0
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then return "a" end
    if id == "Gen2ScriptMenu" then
      local labels = top.labels or top.items or {}
      -- FURNITURE: the row before CANCEL.
      local n = top.count or #labels
      local target = (n > 0) and (n - 1) or 1
      if (top.row or 1) < target then return "down" end
      if (top.row or 1) > target then return "up" end
      return "a"
    end
    if id == "GleamingFurnitureShop" then
      if not seenShop then
        seenShop = true
        L.U.wait(6)
        P.shot(game, "shop")
      end
      -- Left and right turn a page of eight (ui/PageJump.lua).
      if paged == 0 then paged = 1 return "right" end
      if paged == 1 then
        paged = 2
        local n = #top:rows()
        L.check(top.index == math.min(9, n) and top.offset == math.max(0, math.min(8, n - 8)),
          "right: a page down (%d, offset %d, %d rows)", top.index, top.offset, n)
        return "left"
      end
      if paged == 2 then
        paged = 3
        L.check(top.index == 1 and top.offset == 0, "left: back to the top (%d, offset %d)", top.index, top.offset)
      end
      local goal = want[1]
      if not goal then return "b" end
      local r = rowOf(goal)
      if top.index < r then return "down" end
      if top.index > r then return "up" end
      table.remove(want, 1)
      top:press("a")
      lines[#lines + 1] = top.line
      return nil
    end
  end
  local a = House.AGENT
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  P.joined(P.across(game, a.x, a.y, "the agent, furniture"))
  P.settle(game)
  L.check(seenShop, "FURNITURE opens the catalogue")
  L.say("the catalogue: %s", table.concat(lines, " / "))
  L.check(F.owned(save, BED) and F.owned(save, TABLE) and F.owned(save, PALM), "a bed, the big table and a palm bought")
  L.check(game.world:money(0) == 1000, "¥8,000 paid (%d left)", game.world:money(0))
  L.check(lines[4] and lines[4]:find("already", 1, true), "the bed twice: refused (%s)", tostring(lines[4]))
  save.gleamingHouse.furniture[RUG] = true
  L.say("stand-in: a green rug owned")

  -- ------------------------------------------------ 2: the mode
  local function mode()
    local t = game.stack:top()
    return t and t.screenId == "GleamingHouseDecor" and t or nil
  end
  local function key(k)
    L.U.tap(game, k)
    L.U.wait(3)
  end
  local T = House.TABLE[1]
  game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  do
    local input, stop = P.input, P.stop
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    P.talkAt(game, T[1], T[2], "the table")
    P.input, P.stop = input, stop
  end
  L.U.wait(15)
  local m = mode()
  L.check(m, "the decorating mode")
  local SPOT = { 4, 2 }
  for _ = 1, 30 do
    if m.x == SPOT[1] and m.y == SPOT[2] then break end
    if m.x < SPOT[1] then key("right") elseif m.x > SPOT[1] then key("left")
    elseif m.y < SPOT[2] then key("down") else key("up") end
  end
  key("a")
  local labels = m.menu and table.concat(m.menu.labels, ",") or ""
  -- (Since 2026-11-27 the list holds everything owned, what won't go on
  -- the cursor grey: the engine's own categories, a poster's among them,
  -- come before the furniture's.)
  local beds
  for i, l in ipairs(m.menu and m.menu.labels or {}) do
    if l == "Beds" then beds = i break end
  end
  L.check(beds and not (m.menu.notes and m.menu.notes[beds]), "the categories hold Beds, not grey (%s)", labels)
  for _ = 2, beds do key("down") end
  key("a")
  L.check(m.menu and m.menu.labels[1] == "Blue Bed", "the beds owned (%s)",
    m.menu and table.concat(m.menu.labels, ",") or "")
  key("a")
  if m.message then key("a") end
  local layout = House.decor(save)
  L.check(HD.standing(layout, BED), "the bed set up on (%d,%d)", SPOT[1], SPOT[2])
  P.shot(game, "mode")
  key("b")
  P.settle(game)
  L.U.wait(30)
  local pieces = { { TABLE, 10, 4 }, { PALM, 0, 6 }, { RUG, 4, 6 } }
  for _, p in ipairs(pieces) do
    local ok, why = HD.place(layout, HD.attrOf, p[1], p[2], p[3])
    L.check(ok, "%s set down on (%d,%d) %s", p[1], p[2], p[3], why or "")
  end
  L.say("stand-in: the table, the palm and the rug set down by hand")
  game.world:reloadMapBadWarp("furniture")
  P.settle(game)

  -- ------------------------------------------------ 3: the room
  local room = game.world.map
  local function blockAt(bx, by) return room.blocks[by * room.width + bx + 1] end
  for _, p in ipairs(layout.pieces) do
    local attr = HD.attrOf(p.id)
    if attr and attr.block then
      local bx, by = p.x / 2, p.y / 2
      L.check(blockAt(bx, by) == attr.block, "%s's block at (%d,%d): 0x%02x (%s)", p.id, bx, by, attr.block,
        tostring(blockAt(bx, by)))
      local solid = {}
      for _, c in ipairs(attr.solid or {}) do solid[(p.x + c[1]) .. "," .. (p.y + c[2])] = true end
      for dy = 0, 1 do
        for dx = 0, 1 do
          local x, y = p.x + dx, p.y + dy
          local walk = room:isWalkableCell(x, y)
          L.check(walk == not solid[x .. "," .. y], "%s: (%d,%d) %s", p.id, x, y, walk and "walkable" or "solid")
        end
      end
    end
  end
  P.shot(game, "room")

  -- ------------------------------------------------ 4: the new bed
  Bed.state.last = nil
  P.input = function(top)
    if top and top.screenId == "Gen2ScriptMenu" then return "b" end
    if game.world.choicebox then return "b" end
  end
  P.talkAt(game, SPOT[1], SPOT[2] + 1, "the blue bed")
  P.settle(game)
  L.check(Bed.state.last == "cancel", "A on the blue bed: \"Sleep until…\" (%s)", tostring(Bed.state.last))

  -- ------------------------------------------------ 5: a doll on the rug
  local Engine = require("src.core.gen2.Decorations")
  local doll
  for id = 1, 62 do
    local a2 = HD.attrOf(id)
    if a2 and a2.action == "SET_UP_DOLL" then doll = id break end
  end
  Engine.give(game.world.events, doll)
  local ok, why = HD.place(layout, HD.attrOf, doll, 5, 7)
  L.check(ok, "a doll on the rug's cell (5,7) %s", why or "")
  game.world:reloadMapBadWarp("furniture")
  P.settle(game)
  L.check(P.npcAt(game.world, 5, 7) ~= nil, "it stands there")
  L.check(blockAt(2, 3) == HD.attrOf(RUG).block, "on the rug")
  P.shot(game, "doll-on-rug")

  -- ------------------------------------------------ 6: the wall
  local TV, STOVE, PIC = "cart_tv", "cart_stove", "cart_picture_pikachu"
  for _, id in ipairs({ TV, STOVE, PIC }) do save.gleamingHouse.furniture[id] = true end
  L.say("stand-in: the TV, the stove and the Pikachu picture owned")
  game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  do
    local input, stop = P.input, P.stop
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    P.talkAt(game, T[1], T[2], "the table, again")
    P.input, P.stop = input, stop
  end
  L.U.wait(15)
  m = mode()
  L.check(m, "the decorating mode again")
  local function goTo(x, y)
    for _ = 1, 40 do
      if m.x == x and m.y == y then return end
      if m.x < x then key("right") elseif m.x > x then key("left")
      elseif m.y < y then key("down") else key("up") end
    end
  end
  local function pick(label)
    for _ = 1, 12 do
      if not m.menu then return false end
      if m.menu.labels[m.menu.index] == label then key("a") return true end
      key("down")
    end
    return false
  end
  -- The bed away: its block back to the floor at once.
  goTo(SPOT[1], SPOT[2])
  key("a")
  L.check(pick("Put Away"), "the bed's Put Away")
  if m.message then key("a") end
  L.check(not HD.standing(layout, BED), "the bed put away")
  L.check(blockAt(SPOT[1] / 2, SPOT[2] / 2) == 0x01, "its block is floor again at once (0x%02x)",
    blockAt(SPOT[1] / 2, SPOT[2] / 2) or -1)
  -- The TV on the slot (4, 0), from its floor row.
  goTo(9, 1)
  key("a")
  local cats = m.menu and table.concat(m.menu.labels, ",") or ""
  L.check(cats:find("Furniture", 1, true), "the wall's categories (%s)", cats)
  if m.menu and m.menu.labels[1] ~= "TV" then pick("Furniture") end
  L.check(m.menu and m.menu.labels[1] == "TV", "the TV offered (%s)", m.menu and table.concat(m.menu.labels, ",") or "")
  key("a")
  if m.message then key("a") end
  L.check(HD.standing(layout, TV), "the TV set up")
  L.check(blockAt(4, 0) == 0x9e, "on the wall at once (0x%02x)", blockAt(4, 0) or -1)
  P.shot(game, "wall-mode")
  key("b")
  P.settle(game)
  L.U.wait(30)
  -- (The slot (3, 0) is left alone: the yard's back door takes it.)
  local wallPieces = { { STOVE, 10, 0 }, { PIC, 4, 0 } }
  for _, p in ipairs(wallPieces) do
    local ok2, why2 = HD.place(layout, HD.attrOf, p[1], p[2], p[3])
    L.check(ok2, "%s on the wall at (%d,%d) %s", p[1], p[2], p[3], why2 or "")
  end
  L.say("stand-in: the stove, the picture and the bookcases set down by hand")
  game.world:reloadMapBadWarp("furniture")
  P.settle(game)
  room = game.world.map
  for _, p in ipairs(layout.pieces) do
    local attr = HD.attrOf(p.id)
    if HD.kind(attr) == "wall" then
      local bx = p.x / 2
      L.check(blockAt(bx, 0) == attr.block, "%s's block at (%d,0): 0x%02x (%s)", p.id, bx, attr.block,
        tostring(blockAt(bx, 0)))
      local solid = {}
      for _, c in ipairs(attr.solid or {}) do solid[(p.x + c[1]) .. ",1"] = true end
      for dx = 0, 1 do
        local x = p.x + dx
        local walk = room:isWalkableCell(x, 1)
        L.check(walk == not solid[x .. ",1"], "%s: (%d,1) %s", p.id, x, walk and "walkable" or "solid")
      end
    end
  end
  game.world:warpToMapId(House.ROOM, 7, 2, "up")
  P.settle(game)
  P.shot(game, "wall")

  -- ------------------------------------------------ 7: on top
  local dolls = {}
  for id = 1, 62 do
    local a3 = HD.attrOf(id)
    if a3 and a3.action == "SET_UP_DOLL" and id ~= doll then dolls[#dolls + 1] = id end
  end
  local D1, D2 = dolls[1], dolls[2]
  Engine.give(game.world.events, D1)
  Engine.give(game.world.events, D2)
  L.say("stand-in: two more dolls owned (%d, %d)", D1, D2)
  game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  do
    local input, stop = P.input, P.stop
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    P.talkAt(game, T[1], T[2], "the table, a third time")
    P.input, P.stop = input, stop
  end
  L.U.wait(15)
  m = mode()
  L.check(m, "the decorating mode, a third time")
  -- (The guest book has the table's (7, 5): a doll goes on its other cells.)
  local TT = HD.TABLE_TOP[1]
  goTo(TT[1], TT[2])
  L.check(m:tint() == "free", "the room's table: green (%s)", tostring(m:tint()))
  key("a")
  for _ = 1, 6 do
    if HD.standing(layout, D1) then break end
    if m.message then key("a") else
      if m.menu and m.menu.labels[1] and not HD.standing(layout, D1) then
        local want2 = HD.name(D1)
        local found = false
        for i, lab in ipairs(m.menu.labels) do if lab == want2 then found = i end end
        -- Not in this list (the categories): the first one not grey
        -- (everything owned is listed since 2026-11-27, the rest grey).
        if not found then
          for i = 1, #m.menu.labels - 1 do
            if not (m.menu.notes and m.menu.notes[i]) then found = i break end
          end
        end
        if found then
          while m.menu.index ~= found do key("down") end
        end
      end
      key("a")
    end
  end
  if m.message then key("a") end
  L.check(HD.standing(layout, D1), "a doll set up on the room's table")
  P.shot(game, "top-mode")
  key("b")
  P.settle(game)
  L.U.wait(30)
  local ok3, why3 = HD.place(layout, HD.attrOf, D2, 11, 4)
  L.check(ok3, "a second doll on the big table %s", why3 or "")
  L.say("stand-in: the second doll set on the big table by hand")
  game.world:reloadMapBadWarp("furniture")
  P.settle(game)
  L.check(P.npcAt(game.world, TT[1], TT[2]) ~= nil, "the doll stands on the room's table")
  L.check(P.npcAt(game.world, 11, 4) ~= nil, "and on the big table")
  L.check(HD.reachable(HD.solid(layout, HD.attrOf)), "the way still open")
  game.world:warpToMapId(House.ROOM, 11, 3, "down")
  P.settle(game)
  HD.state.last = nil
  P.input = function(top)
    if top and top.screenId == "Gen2ScriptMenu" then return "b" end
  end
  P.talkAt(game, 11, 4, "the doll on the big table")
  P.settle(game)
  L.check(type(HD.state.last) == "string" and HD.state.last:find(HD.name(D2), 1, true),
    "A on it: its line (%s)", tostring(HD.state.last))
  if os.getenv("FURNITURE_VOXEL") == "1" then
    local Seats = module("compat.VoxelSeats", "heightAt")
    local h1 = Seats and Seats.heightAt(game.world.map, TT[1], TT[2])
    local h2 = Seats and Seats.heightAt(game.world.map, 11, 4)
    L.check(h1 and h1 > 0 and h2 and h2 > 0, "in 3D on the tops (%s, %s)", tostring(h1), tostring(h2))
  end
  game.world:warpToMapId(House.ROOM, 9, 3, "down")
  P.settle(game)
  P.shot(game, "on-top")

  P.input = nil
  L.pass("the house's furniture: the catalogue, the mode, the blocks and their walls, a bed to sleep in,"
    .. " a doll on a rug,"
    .. " the wall's pieces, dolls on the tables")
end
