-- The house (phase 24, PR 3; cart/runtime/House.lua): the agent's answer
-- by badges, money and ownership, the purchase, the record, and the maps
-- with the routed data (the town's pastes, the room, the door, the events,
-- the bed's cells).  The house in the running game is the house driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local House = require("cart.runtime.House")
local Bed = require("cart.runtime.Bed")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function saveWith(n)
  local names = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM" }
  local badges = {}
  for i = 1, n do badges[names[i]] = true end
  return { player = { badges = badges } }
end

-- The agent's answer.
eq(House.offer(saveWith(3), 999999), "early", "three badges: come back later")
eq(House.offer(saveWith(4), House.PRICE - 1), "poor", "four badges, short of the price")
eq(House.offer(saveWith(4), House.PRICE), "ask", "four badges and the price")
local kanto = saveWith(0)
kanto.player.kantoBadges = { BOULDER = true, CASCADE = true, THUNDER = true, RAINBOW = true }
eq(House.offer(kanto, House.PRICE), "ask", "Kanto badges count too")

-- The purchase.
local save, wallet = saveWith(4), 150000
local env = { money = function() return wallet end, spend = function(n) wallet = wallet - n end }
check(House.buy(save, env), "bought")
eq(wallet, 150000 - House.PRICE, "the price taken")
check(House.owned(save), "owned")
eq(House.offer(save, wallet), "owned", "the agent knows")
check(not House.buy(save, env), "not twice")
eq(wallet, 150000 - House.PRICE, "nothing more taken")
local poor, little = saveWith(4), 500
check(not House.buy(poor, { money = function() return little end, spend = function(n) little = little - n end }),
  "too poor: no sale")
eq(little, 500, "too poor: nothing taken")
check(not House.owned(poor), "too poor: not owned")

-- Phase 30, PR 3: with CASUAL the house is given, the trainer with it.
local casual = saveWith(4)
casual.gleamingOptions = { casual = true }
eq(House.price(casual), 0, "CASUAL: free")
eq(House.offer(casual, 0), "gift", "CASUAL, no money: a gift")
eq(House.offer(saveWith(3), 0), "early", "three badges: still early")
local paid = 0
check(House.buy(casual, { money = function() return 0 end, spend = function(n) paid = paid + n end }), "given")
eq(paid, 0, "nothing taken")
check(House.owned(casual), "owned")
check(casual.gleamingHouse.upgrades and casual.gleamingHouse.upgrades.trainer, "the trainer with it")
eq(House.price(saveWith(4)), House.PRICE, "without CASUAL: the price")

-- The record.
local r = House.record({})
check(r.owned == false and type(r.plots) == "table", "a fresh record")
local broken = { [House.KEY] = { owned = true } }
check(type(House.record(broken).plots) == "table" and House.owned(broken), "a record without plots is mended")
check(not House.owned(nil) and not House.owned({ [House.KEY] = "x" }), "no save, no house")

-- Phase 25, PR 2: the room's bed and an old save inside the old room.
local s25 = { [House.KEY] = { owned = true, plots = {} } }
eq(House.bed(s25), House.DEFAULT_BED, "a house bought before phase 25 has the feathery bed")
House.decor(s25).pieces = {}
eq(House.bed(s25), nil, "no bed set up")
local inside = { [House.KEY] = { owned = true }, position = { map = House.ROOM, x = 5, y = 3 } }
check(House.moveOut(inside), "a save in the old room")
eq(inside.position.x * 100 + inside.position.y, House.DOOR_IN[1] * 100 + House.DOOR_IN[2], "starts at the door")
check(not House.moveOut(inside), "once")
local outside = { [House.KEY] = { owned = true }, position = { map = "CHERRYGROVE_CITY", x = 5, y = 3 } }
check(not House.moveOut(outside) and outside.position.x == 5, "a save elsewhere is not moved")
eq(#House.ROOM_BLOCKS, House.ROOM_W * House.ROOM_H, "the drawing fills the room")

-- Phase 26, PR 1: the bed heals in the house, not in the bedroom.
local function bedRun(choice, hour, place)
  local shown, ops, setTo = {}, {}, nil
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  local run = function(op, row) ops[#ops + 1] = op == "special" and row.special or op end
  local env2 = { menu = function(_, _, done) done(choice) end, hour = function() return hour end,
    setHour = function(h) setTo = h end }
  local out = Bed.talk(vm, run, env2, place)
  local heals = 0
  for _, o in ipairs(ops) do if o == "HealParty" then heals = heals + 1 end end
  return out, table.concat(shown, "|"), heals, setTo
end
local housePlace = { map = House.ROOM, cells = House.BED, heal = true }
local out, text, heals, setTo = bedRun(1, 14, housePlace)
eq(out, "morning", "the house's bed: slept until morning")
eq(heals, 1, "the house's bed heals")
eq(setTo, 6, "and moves the clock")
check(text:find("fully rested", 1, true) ~= nil, "and says so: " .. text)
out, text, heals, setTo = bedRun(2, 14, housePlace)
eq(out, "rested", "the house's bed, the period already current: a rest")
eq(heals, 1, "it heals too")
eq(setTo, nil, "the clock untouched")
check(text:find("already", 1, true) and text:find("fully rested", 1, true), "its own line: " .. text)
out, text, heals = bedRun(1, 14, { map = Bed.MAP, cells = Bed.CELLS })
eq(out, "morning", "the bedroom's bed: slept until morning")
eq(heals, 0, "the bedroom's bed does not heal")
out, text, heals = bedRun(2, 14, nil)
eq(out, "already", "the bedroom's bed: already day")
eq(heals, 0, "and no heal")
out, _, heals = bedRun(5, 14, housePlace)
eq(out, "cancel", "CANCEL")
eq(heals, 0, "CANCEL heals nothing")

-- Phase 26, PR 1: the staircase and the pieces put away.
eq(House.ROOM_BLOCKS[1], 0x6b, "the staircase block in the north-west corner")
local HD = require("cart.runtime.HouseDecor")
local ROWS = { [2] = { action = "SET_UP_BED" }, [12] = { action = "SET_UP_PLANT" }, [16] = { action = "SET_UP_POSTER" },
  [17] = { action = "SET_UP_POSTER" }, [31] = { action = "SET_UP_DOLL" }, [32] = { action = "SET_UP_DOLL" },
  [27] = { action = "SET_UP_BIG_DOLL" } }
local attrOf = function(id) return ROWS[id] end
local old = { pieces = { { id = 2, x = 0, y = 4 }, { id = 16, x = 0, y = 0 }, { id = 17, x = 8, y = 0 },
  { id = 12, x = 0, y = 2 }, { id = 31, x = 1, y = 1 }, { id = 32, x = 5, y = 2 }, { id = 27, x = 0, y = 1 },
  { id = 99, x = 1, y = 1 } } }
local gone = HD.putAway(old, attrOf)
table.sort(gone)
-- (Since 2026-11-25 a plant is furniture: the block (0, 2) is free floor.)
eq(table.concat(gone, ","), "16,27,31",
  "the poster, the doll and the big doll on the staircase's way put away")
eq(#old.pieces, 5, "the bed, the plant, the other poster, the other doll and an unknown row stay")
eq(#HD.putAway(old, attrOf), 0, "nothing the second time")
check(not HD.isAllowed(1, 1),
  "the cell in front of the staircase is not a floor cell (its way below is kept by the reachability check)")

-- With a cache: the maps.
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache then
  local okM, data = pcall(dofile, cache .. "/data/generated/maps.lua")
  local maps = okM and (data.maps or data) or nil
  if maps then
    local town = maps[House.TOWN]
    local before = {}
    for i, b in ipairs(town.blocks) do before[i] = b end
    local scripts = {}
    local room = House.makeMaps(maps, scripts)
    check(room ~= nil and maps[House.ROOM] == room, "the room made")
    eq(House.makeMaps(maps, scripts), room, "once")
    local f = House.FRONT
    eq(maps[House.TOWN].blocks[f.toY * town.width + f.toX + 1], before[f.y * town.width + f.x + 1], "the front pasted")
    eq(#House.fieldBlocks, 3, "three field blocks kept")
    for _, b in ipairs(House.fieldBlocks) do
      eq(b[3], before[b[2] * town.width + b[1] + 1], ("the field's block (%d,%d) kept"):format(b[1], b[2]))
    end
    local door
    for _, w in ipairs(maps[House.TOWN].warps or {}) do
      if w.x == House.DOOR[1] and w.y == House.DOOR[2] then door = w end
    end
    check(door and door.destMap == House.ROOM or door and door.map == House.ROOM, "the town's door leads to the room")
    local sign, table_
    for _, e in ipairs(maps[House.TOWN].bgEvents or {}) do
      if e.x == House.SIGN[1] and e.y == House.SIGN[2] and e.scriptKey == House.PREFIX .. "sign" then sign = true end
    end
    for _, e in ipairs(room.bgEvents or {}) do
      if e.scriptKey == House.PREFIX .. "table" then table_ = true end
    end
    check(sign, "the sign's event")
    check(table_, "the table's event")
    for _, what in ipairs({ "sign", "door", "table", "agent" }) do
      check(scripts[House.PREFIX .. what] ~= nil, what .. "'s script")
    end
    eq(room.width, 6, "phase 25: the room is six blocks wide")
    eq(room.height, 4, "and four high")
    eq(#room.blocks, 24, "24 blocks")
    eq(room.blocks[1 * 6 + 1 + 1 - 6], 0x69, "the PC on the north wall")
    eq(room.blocks[3 * 6 + 1 + 1], 0x08, "the door's mat on the south wall")
    eq(room.blocks[House.BED_ANCHOR[2] * 6 + House.BED_ANCHOR[1] + 1], 0x01, "the bed's anchor is bare floor")
    local doorCells = 0
    for _, w in ipairs(room.warps or {}) do if w.y == 7 and (w.x == 2 or w.x == 3) then doorCells = doorCells + 1 end end
    eq(doorCells, 2, "the door's two cells on the mat")
    check(maps[House.TEMPLATE].blocks ~= room.blocks, "the template's blocks untouched")
    -- Phase 26, PR 1: the staircase and the basement.
    eq(room.blocks[1], 0x6b, "the staircase block")
    local stairs, back
    for i, w in ipairs(room.warps) do
      if w.x == House.STAIRS[1] and w.y == House.STAIRS[2] then stairs = i end
    end
    local basement = maps[House.BASEMENT]
    check(stairs and room.warps[stairs].destMap == House.BASEMENT, "the room's stairs lead down")
    check(basement and basement.width == 4 and basement.height == 3 and #basement.blocks == 12,
      "the basement: 4 by 3 blocks")
    back = basement and basement.warps[1]
    check(back and back.destMap == House.ROOM and back.destWarp == stairs and back.x == 0 and back.y == 0,
      "the basement's stairs lead back to the room's")
    eq(basement.group * 100 + basement.map, House.GROUP * 100 + House.BASEMENT_NUMBER, "the basement's number")
    eq(#(basement.objects or {}), 0, "the basement starts empty")
    -- 2026-11-18: the Day Care's basement under the first.
    local daycare = maps[House.DAYCARE]
    check(daycare and daycare.width == 4 and daycare.height == 3 and #daycare.blocks == 12,
      "the Day Care's basement: 4 by 3")
    local down = basement.warps[2]
    check(down and down.destMap == House.DAYCARE and down.x == House.BASEMENT_DOWN[1] and down.y == House.BASEMENT_DOWN[2],
      "the first basement's second stairs lead down")
    local up = daycare and daycare.warps[1]
    check(up and up.destMap == House.BASEMENT and up.destWarp == 2 and up.x == 0 and up.y == 0, "and back up")
    eq(daycare.group * 100 + daycare.map, House.GROUP * 100 + House.DAYCARE_NUMBER, "the Day Care's number")
    local b = House.BASEMENT_DOWN_BLOCK
    eq(basement.blocks[b[2] * 4 + b[1] + 1], 0x04, "the way down is a bare wall until the upgrade")
    eq(b[1] * 2 + 1, House.BASEMENT_DOWN[1], "the stairs are the block's right column")
    local bedScripts = {}
    Bed.install(maps, bedScripts, { map = House.ROOM, cells = House.BED })
    local beds = 0
    for _, e in ipairs(room.bgEvents or {}) do if e.cartBed then beds = beds + 1 end end
    eq(beds, 2, "the bed's two cells")
    -- The yard (house-yard-plan.md): the back door in the room's north
    -- wall, the yard's one warp back, the layout rules on its blocks.
    local yard = maps[House.YARD]
    check(yard and yard.width == House.YARD_W and yard.height == House.YARD_H
      and #yard.blocks == House.YARD_W * House.YARD_H, "the yard: 10 by 8 blocks")
    eq(yard.group * 100 + yard.map, House.GROUP * 100 + House.YARD_NUMBER, "the yard's number")
    eq(yard.tileset, town.tileset, "the town's tileset")
    eq(yard.borderBlock, town.borderBlock, "the town's trees past the fence")
    eq(#(yard.objects or {}) + #(yard.bgEvents or {}) + #(yard.coordEvents or {}), 0, "no events of the town's")
    eq(next(yard.connections or {}), nil, "no connections")
    local bd = House.BACK_DOOR
    eq(room.blocks[math.floor(bd[2] / 2) * 6 + math.floor(bd[1] / 2) + 1], 0x9d,
      "the back door's block on the north wall")
    local backWarp
    for i, w in ipairs(room.warps) do if w.x == bd[1] and w.y == bd[2] then backWarp = i end end
    check(backWarp and room.warps[backWarp].destMap == House.YARD and room.warps[backWarp].destWarp == 1,
      "the back door leads to the yard")
    eq(stairs ~= backWarp and basement.warps[1].destWarp, stairs, "the stairs keep their warp")
    eq(#yard.warps, 1, "the yard's one warp")
    local yw = yard.warps[1]
    check(yw.x == House.YARD_DOOR[1] and yw.y == House.YARD_DOOR[2] and yw.destMap == House.ROOM
      and yw.destWarp == backWarp, "the house's door in the yard leads back through the back door")
    -- The layout rules, walked on the cache's tileset.
    local okT, tsData = pcall(dofile, cache .. "/data/generated/tilesets.lua")
    local TS = okT and (tsData.tilesets or tsData) or nil
    -- The cart's own blocks (the yard's tilled field) go in as Convert puts
    -- them in.
    if TS then require("cart.runtime.Tilesets").addBlocks(TS) end
    if TS and TS[yard.tileset] then
      local Map = require("src.world.gen2.Map")
      local map = Map.new(yard, TS[yard.tileset])
      local Garden = require("cart.runtime.Garden")
      local Honey = require("cart.runtime.HoneyTree")
      local Lot = require("cart.runtime.HouseLot")
      local W, H = map.widthCells, map.heightCells
      local function key(x, y) return y * 1024 + x end
      local blocked = {}
      for i = 1, Garden.MAX_PLOTS do local x, y = Garden.cell(i) blocked[key(x, y)] = "plot" end
      blocked[key(Honey.CELL[1], Honey.CELL[2])] = "honey"
      for _, c in ipairs(Lot.CELLS) do blocked[key(c[1], c[2])] = "mon" end
      for k, what in pairs(blocked) do
        local x, y = k % 1024, math.floor(k / 1024)
        check(map:isWalkableCell(x, y), ("the %s's cell (%d,%d) is ground"):format(what, x, y))
      end
      local start = { yw.x, yw.y + 1 }
      check(map:isWalkableCell(start[1], start[2]), "the door's arrival cell is ground")
      local function walk(extra)
        local reach, queue = { [key(start[1], start[2])] = true }, { start }
        while #queue > 0 do
          local c = table.remove(queue, 1)
          for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local x, y = c[1] + d[1], c[2] + d[2]
            if x >= 0 and y >= 0 and x < W and y < H and not reach[key(x, y)] and not blocked[key(x, y)]
                and key(x, y) ~= extra and map:isWalkableCell(x, y) and not (x == yw.x and y == yw.y) then
              reach[key(x, y)] = true
              queue[#queue + 1] = { x, y }
            end
          end
        end
        return reach
      end
      local function nextTo(reach, x, y)
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          if reach[key(x + d[1], y + d[2])] then return true end
        end
        return false
      end
      local reach = walk()
      -- The fence is closed: nothing reached outside the fenced yard (the
      -- town round it is only scenery).
      local IN, outside2 = House.YARD_INSIDE, 0
      for k in pairs(reach) do
        local x, y = k % 1024, math.floor(k / 1024)
        if x < IN.x1 or x > IN.x2 or y < IN.y1 or y > IN.y2 then outside2 = outside2 + 1 end
      end
      eq(outside2, 0, "the fence is closed")
      for i = 1, Garden.MAX_PLOTS do
        local x, y = Garden.cell(i)
        check(nextTo(reach, x, y), ("the plot %d is reached"):format(i))
      end
      local hf = { Honey.CELL[1], Honey.CELL[2] + 1 }
      check(reach[key(hf[1], hf[2])], "the honey tree's front is reached")
      -- The cells no Pokemon's box may hold: the door, the two cells south
      -- of it, the honey tree's front.
      local keep = { [key(yw.x, yw.y)] = "door", [key(yw.x, yw.y + 1)] = "door+1",
        [key(yw.x, yw.y + 2)] = "door+2", [key(hf[1], hf[2])] = "honey front" }
      local R = Lot.RADIUS
      for _, c in ipairs(Lot.CELLS) do
        local bad
        for x = c[1] - R, c[1] + R do
          for y = c[2] - R, c[2] + R do
            if keep[key(x, y)] then bad = keep[key(x, y)] end
          end
        end
        check(not bad, ("the Pokemon at (%d,%d) keeps off the %s"):format(c[1], c[2], tostring(bad)))
        check(nextTo(reach, c[1], c[2]), ("the Pokemon at (%d,%d) can be talked to"):format(c[1], c[2]))
        -- Wherever in its box it stands, every tree and the honey tree
        -- stay reachable.
        local cut
        blocked[key(c[1], c[2])] = nil
        for x = c[1] - R, c[1] + R do
          for y = c[2] - R, c[2] + R do
            if reach[key(x, y)] or (x == c[1] and y == c[2]) then
              local r2 = walk(key(x, y))
              for i = 1, Garden.MAX_PLOTS do
                local px, py = Garden.cell(i)
                if not nextTo(r2, px, py) then cut = ("plot %d from (%d,%d)"):format(i, x, y) end
              end
              if not r2[key(hf[1], hf[2])] then cut = ("the honey front from (%d,%d)"):format(x, y) end
            end
          end
        end
        blocked[key(c[1], c[2])] = "mon"
        check(not cut, ("the Pokemon at (%d,%d) never walls off %s"):format(c[1], c[2], tostring(cut)))
      end
      -- The garden pen (garden-pen-plan.md): fenced all round but its gate,
      -- the lot's Pokemon never in it, its visitors' homes reached.
      local Pen = require("cart.runtime.GardenPen")
      local PI, gate = Pen.INSIDE, Pen.GATE
      check(map:isWalkableCell(gate[1], gate[2]), "the pen's gate is ground")
      check(not map:isWalkableCell(Pen.SIGN[1], Pen.SIGN[2]), "the pen's sign stands in the way")
      check(map:isWalkableCell(Pen.SIGN[1], Pen.SIGN[2] - 1), "the sign read from the gate's path")
      for y = PI.y1, PI.y2 do
        if y ~= gate[2] then
          check(not map:isWalkableCell(PI.x1 - 1, y), ("the pen's west fence at (%d,%d)"):format(PI.x1 - 1, y))
        end
      end
      for x = PI.x1, PI.x2 do
        check(not map:isWalkableCell(x, PI.y2 + 1), ("the pen's south fence at (%d,%d)"):format(x, PI.y2 + 1))
      end
      local penReach = walk(key(gate[1], gate[2]))
      local leak
      for k in pairs(penReach) do
        local x, y = k % 1024, math.floor(k / 1024)
        if x >= PI.x1 and x <= PI.x2 and y >= PI.y1 and y <= PI.y2 then leak = ("(%d,%d)"):format(x, y) end
      end
      check(not leak, "the gate is the only way in (" .. tostring(leak) .. ")")
      for _, c in ipairs(Lot.CELLS) do
        local inPen = false
        for x = c[1] - R, c[1] + R do
          for y = c[2] - R, c[2] + R do
            if x >= PI.x1 - 1 and x <= PI.x2 and y >= PI.y1 and y <= PI.y2 + 1 then inPen = true end
          end
        end
        check(not inPen, ("the lot's Pokemon at (%d,%d) stays out of the pen"):format(c[1], c[2]))
      end
      for _, c in ipairs(Pen.CELLS) do
        check(map:isWalkableCell(c[1], c[2]), ("the pen's home (%d,%d) is ground"):format(c[1], c[2]))
        check(nextTo(reach, c[1], c[2]), ("the pen's visitor at (%d,%d) can be talked to"):format(c[1], c[2]))
      end
    end
  end
else
  print("(no cache: the maps' checks skipped)")
end

-- ---------------------------------------------------------------- the PC's DECORATION (2026-11-18)
do
  local saveOwned = { gleamingHouse = { owned = true, plots = {} } }
  local itemPc = { { id = "withdraw" }, { id = "deposit" }, { id = "toss" }, { id = "mailbox" }, { id = "cart_gift" } }
  local function game(mapId, save2) return { save = save2, world = { map = { id = mapId } } } end
  local rows = House.pcRows(game(House.ROOM, saveOwned), itemPc)
  eq(#rows, 6, "a row added in the house")
  eq(rows[6].id, House.PC_ENTRY.id, "after the Mystery Gift")
  eq(#House.pcRows(game(House.ROOM, saveOwned), rows), 6, "once")
  eq(#House.pcRows(game("PLAYERS_HOUSE_2F", saveOwned), itemPc), 5, "not in the bedroom (it has its own)")
  eq(#House.pcRows(game("CHERRYGROVE_POKECENTER_1F", saveOwned), itemPc), 5, "not in a Pokemon Center")
  eq(#House.pcRows(game(House.ROOM, { gleamingHouse = { owned = false } }), itemPc), 5, "not before it is bought")
  local bills = { { id = "withdraw" }, { id = "deposit" }, { id = "changebox" }, { id = "move" } }
  eq(#House.pcRows(game(House.ROOM, saveOwned), bills), 4, "not in BILL's PC")
  rows = House.pcRows(game(House.ROOM, saveOwned), { { id = "withdraw" }, { id = "toss" }, { id = "mailbox" } })
  eq(rows[4].id, House.PC_ENTRY.id, "without the gift: after MAIL BOX")
end

-- ---------------------------------------------------------------- the music (2026-11-18)
do
  local Audio = require("cart.runtime.Audio")
  local maps = {
    T = { id = "T" }, A = { id = "A", cartTemplate = "T" }, B = { id = "B", cartTemplate = "A" },
    C = { id = "C", cartTemplate = "T" }, N = { id = "N", cartTemplate = "NONE" }, P = { id = "P" },
  }
  local audio = { mapSongs = { T = "Music_CherrygroveCity", C = "Music_Own" } }
  local given = Audio.cartMapSongs(maps, audio, nil)
  eq(table.concat(given, ","), "A,B", "the cart's maps without a song get one")
  eq(audio.mapSongs.A, "Music_CherrygroveCity", "the template's")
  eq(audio.mapSongs.B, "Music_CherrygroveCity", "through a cart template too")
  eq(audio.mapSongs.C, "Music_Own", "a song already set is kept")
  check(audio.mapSongs.N == nil and audio.mapSongs.P == nil, "no template song, or not the cart's: nothing")
end

-- ---------------------------------------------------------------- the people kept by index (phase 26, PR 5)
do
  local doll, visitor = { id = "doll" }, { id = "visitor" }
  local id = House.ROOM
  local world = { maps = { [id] = { objects = { doll, visitor } } }, npcPool = {
    [id .. "_obj_1"] = { def = visitor }, [id .. "_obj_2"] = { def = { id = "old" } },
    ["OTHER_obj_1"] = { def = {} },
  } }
  local kept = { def = doll }
  world.npcPool[id .. "_obj_1"] = { def = visitor }
  eq(House.dropStalePeople(world, id), 2, "the visitor's person at the doll's index and a stale one dropped")
  check(world.npcPool.OTHER_obj_1 ~= nil, "another map's people kept")
  world.npcPool[id .. "_obj_1"] = kept
  eq(House.dropStalePeople(world, id), 0, "a person on its own object kept")
  check(world.npcPool[id .. "_obj_1"] == kept, "the same person")
end

-- Playtest (2026-11-25): the guest book on the table, seen.
do
  local HouseDecor = require("cart.runtime.HouseDecor")
  local sprites = { SPRITE_BOOK_PAPER_POKEDEX = { index = 182, palette = "PAL_OW_BROWN" } }
  local function world(owned)
    return { game = { save = { [House.KEY] = { owned = owned } }, data = { gen2Sprites = sprites } } }
  end
  local b = House.book(world(true), House.ROOM)
  check(b ~= nil, "the book in the owned house's room")
  eq(b and (b.x * 100 + b.y), House.BOOK.x * 100 + House.BOOK.y, "on its cell")
  eq(b and b.spriteId, 182, "Polished's book sprite")
  eq(b and b.scriptKey, House.PREFIX .. "table", "A on it is the table's")
  check(b and b.cartOnTop == true, "in 3D on the table's top")
  check(House.book(world(true), House.BASEMENT) == nil, "only in the room")
  check(House.book(world(false), House.ROOM) == nil, "not before the house is owned")
  local onTable = false
  for _, c in ipairs(House.TABLE) do
    if c[1] == House.BOOK.x and c[2] == House.BOOK.y then onTable = true end
  end
  check(onTable, "the book's cell is one of the table's")
  for _, c in ipairs(HouseDecor.TABLE_TOP) do
    check(not (c[1] == House.BOOK.x and c[2] == House.BOOK.y), "no doll on the book's cell")
  end
end

print(("house: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
