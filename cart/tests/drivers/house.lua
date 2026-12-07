-- Phase 24, PR 3: the house in the running game
-- (docs/dev/phase24-plan.md, cart/runtime/House.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/house.lua
--
--   1. Cherrygrove: the house on the flower field, the sign "FOR SALE", the
--      door shut.
--   2. Goldenrod's Dept. Store 1F: no agent with three badges; with four the
--      agent; short of ¥10,000 "Come back with"; with it, the purchase.
--   3. Cherrygrove again: the sign names the player, the door opens into
--      the room.
--   4. The room: the bed's "Sleep until…" (CANCEL), the PC opens, the
--      table's line, and the door back out to Cherrygrove.  Phase 25, PR 2:
--      the room is 12 by 8 cells with the feathery bed on its anchor, and
--      with no bed set up the anchor is bare floor and nothing to sleep in.
--   5. EXTRAS Off: the field's own blocks, and no agent.
--   Phase 26, PR 1: the bed heals the party (a period chosen, and the
--   period already current); the staircase in the north-west corner leads
--   down to the empty basement and back up; the PC's <PLAYER>'s PC has the
--   MYSTERY GIFT row; a piece standing on the staircase's way is put away.
--
-- Stand-ins, all logged: the badges, the money, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "house")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

-- Chain mode (phase 32, the long run): the house bought where a player
-- buys it.  From jasmine.lua's save (six badges, the money of the Johto
-- gyms): the walk to Goldenrod's Dept. Store, the agent, ¥10,000, the walk
-- to Cherrygrove, the sign, the door, the bed, the basement's stairs, the
-- PC and out again.  The stand-in mode's other checks (three badges, short
-- of money, EXTRAS Off) need a state the run does not have.
local function chain(game, House)
  local save = game.save
  local D, a = House.DOOR, House.AGENT
  P.input = function() if game.world.choicebox then return "a" end end
  L.check(not House.owned(save), "the house is not bought yet")
  local before = game.world:money(0)
  L.check(before >= 10000, "the run has the price (¥%d)", before)
  P.reach(game, a.map, a.x - 2, a.y, "right", "across the agent's desk")
  L.check(P.npcAt(game.world, a.x, a.y), "four badges or more: the agent at (%d,%d)", a.x, a.y)
  before = game.world:money(0) -- the trainers on the way paid too
  -- Across her desk (HouseAgentDesk.lua), as the receptionist's.
  local text = P.joined(P.across(game, a.x, a.y, "the agent"))
  P.settle(game)
  L.say("the agent: %s", text:sub(1, 300))
  L.check(House.owned(save), "the house bought")
  L.check(game.world:money(0) == before - 10000, "¥10,000 paid (%d -> %d)", before, game.world:money(0))
  P.shot(game, "chain-agent")
  P.reach(game, House.TOWN, D[1], D[2] + 1, "up", "below the house's door")
  text = P.joined(P.talkAt(game, House.SIGN[1], House.SIGN[2], "the sign, owned"))
  P.settle(game)
  L.check(text:find("HOUSE", 1, true) ~= nil, "the sign names the house: %s", text)
  P.walkTo(game, D[1], D[2] + 1)
  game.world.player.facing = "up"
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.ROOM, "through the door into the room (%s)", game.world.map.id)
  P.shot(game, "chain-room")
  -- The bed: A from its right, the first choice; it heals the party.
  local Bed = module("runtime.Bed", "install")
  P.walkTo(game, House.BED[1][1] + 1, House.BED[1][2])
  game.world.player.facing = "left"
  Bed.state.last = nil
  L.U.tap(game, "a")
  for _ = 1, 600 do
    local top = game.stack:top()
    if top and top.header and top.header.items then L.U.wait(6); L.U.tap(game, "a"); break end
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  for _ = 1, 400 do
    if Bed.state.last and not game.world:busy() then break end
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  P.settle(game)
  local full = true
  for _, m in ipairs(save.party or {}) do
    if not m.isEgg and m.hp ~= (m.maxHp or (m.stats and m.stats.hp) or m.hp) then full = false end
  end
  L.check(Bed.state.last ~= nil and full, "the bed: %s, the party healed", tostring(Bed.state.last))
  -- The basement's stairs, down and back up.
  local ST = House.STAIRS
  P.walkTo(game, ST[1], ST[2] + 1)
  game.world.player.facing = "up"
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.BASEMENT, "the stairs lead down to the basement (%s)", game.world.map.id)
  W.step(game, "down", true)
  P.settle(game)
  for _ = 1, 3 do
    if game.world.map.id ~= House.BASEMENT then break end
    W.step(game, "up", true)
    P.settle(game)
  end
  L.check(game.world.map.id == House.ROOM, "and back up (%s)", game.world.map.id)
  -- Out by the door.
  local mat = game.world.map.def.warps[1]
  P.walkTo(game, mat.x, mat.y - 1)
  for _ = 1, 3 do
    if game.world.map.id ~= House.ROOM then break end
    W.step(game, "down", true)
    P.settle(game)
  end
  L.check(game.world.map.id == House.TOWN, "the door leads back to Cherrygrove (%s)", game.world.map.id)
  L.pass("chain: the house bought at the agent, the walk to Cherrygrove, the door, the bed, the basement")
end

return function(game)
  L.open("house")
  L.game = game
  L.U.wait(30)
  local House = module("runtime.House", "makeMaps")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and Options, "the cart's modules are loaded")
  local chained = L.start(game, "house", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG" },
    settle = W.settle,
    set = function() end,
  })
  if chained then return chain(game, House) end
  local save, world = game.save, game.world
  local Bed
  P.input = function() if game.world.choicebox then return "a" end end
  save.gleamingHouse = nil
  local D = House.DOOR

  local function blockAt(bx, by)
    local map = game.world.map
    return map.def.blocks and map.blocks and map.blocks[by * map.width + bx + 1]
  end

  -- ------------------------------------------------ 1: the house for sale
  world:warpToMapId(House.TOWN, D[1], D[2] + 1, "up")
  P.settle(game)
  L.check(game.world.map.id == House.TOWN, "in Cherrygrove")
  L.say("stand-in: warped below the house's door")
  local town = game.world.maps[House.TOWN]
  local f = House.FRONT
  L.check(town.blocks[f.toY * town.width + f.toX + 1] == town.blocks[f.y * town.width + f.x + 1],
    "the house's front on the field")
  P.shot(game, "for-sale")
  local text = P.joined(P.talkAt(game, House.SIGN[1], House.SIGN[2], "the sign"))
  P.settle(game)
  L.check(text:find("FOR SALE", 1, true) ~= nil, "the sign: %s", text)
  game.world:warpToMapId(House.TOWN, D[1], D[2] + 1, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.TOWN, "the door is shut (%s)", game.world.map.id)

  -- ------------------------------------------------ 2: the agent
  local a = House.AGENT
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true }
  L.say("stand-in: three badges")
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  L.check(not P.npcAt(game.world, a.x, a.y), "three badges: no agent")
  local function deskBlock() local m = game.world.map return m.blocks[2 * m.width + 7 + 1] end
  L.check(deskBlock() == 0x04, "three badges: no desk, the store's floor ($%02x)", deskBlock())
  save.player.badges.FOG = true
  L.say("stand-in: four badges")
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  L.check(P.npcAt(game.world, a.x, a.y), "four badges: the agent at (%d,%d)", a.x, a.y)
  L.check(deskBlock() == 0x63, "four badges: her desk ($%02x)", deskBlock())
  game.world:setMoney(0, 5000)
  L.say("stand-in: ¥5,000")
  text = P.joined(P.across(game, a.x, a.y, "the agent, poor"))
  P.settle(game)
  L.check(text:find("Come back with", 1, true) ~= nil, "short of the price: %s", text:sub(-40))
  L.check(not House.owned(save) and game.world:money(0) == 5000, "nothing taken")
  game.world:setMoney(0, 60000)
  L.say("stand-in: ¥60,000")
  text = P.joined(P.across(game, a.x, a.y, "the agent"))
  P.settle(game)
  L.check(House.owned(save), "the house bought")
  L.check(game.world:money(0) == 50000, "¥10,000 paid (%d left)", game.world:money(0))
  P.shot(game, "agent")

  -- ------------------------------------------------ 3: the door opens
  game.world:warpToMapId(House.TOWN, D[1], D[2] + 1, "up")
  P.settle(game)
  text = P.joined(P.talkAt(game, House.SIGN[1], House.SIGN[2], "the sign, owned"))
  P.settle(game)
  L.check(text:find("HOUSE", 1, true) ~= nil, "the sign names the house: %s", text)
  game.world:warpToMapId(House.TOWN, D[1], D[2] + 1, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.ROOM, "through the door into the room (%s)", game.world.map.id)
  P.shot(game, "room")

  -- ------------------------------------------------ 4: the room
  local room = game.world.map
  local hasPc = false
  -- Playtest (2026-11-25): no fixed bed cells; the bed is found where it
  -- stands (HouseFurniture.bedAt through World:bgEventAt).
  local bedEv = game.world:bgEventAt(House.BED[1][1], House.BED[1][2])
  hasPc = game.world:cellCollisionAcross(room, House.PC[1], House.PC[2]) == 0x93
  L.check(bedEv and bedEv.cartFurnitureBed, "the bed answers on its cells")
  L.check(hasPc, "the PC's tile is COLL_PC")
  -- Phase 25, PR 2: the room drawn at 12 by 8 cells, the feathery bed on
  -- its anchor.
  L.check(room.width == 6 and room.height == 4, "the room: 6 by 4 blocks (%dx%d)", room.width, room.height)
  local Deco = require("src.core.gen2.Decorations")
  local bedBlock = room.blocks[House.BED_ANCHOR[2] * room.width + House.BED_ANCHOR[1] + 1]
  L.check(bedBlock == Deco.attributes(House.DEFAULT_BED).sprite, "the feathery bed on its anchor (%s)",
    tostring(bedBlock))
  -- The bed: A from its right, the menu, CANCEL.
  game.world:warpToMapId(House.ROOM, House.BED[1][1] + 1, House.BED[1][2], "left")
  P.settle(game)
  local menu = false
  L.U.tap(game, "a")
  for _ = 1, 600 do
    local top = game.stack:top()
    if top and top.header and top.header.items then
      menu = true
      L.U.wait(6)
      P.shot(game, "bed")
      for _ = 1, 4 do L.U.tap(game, "down"); L.U.wait(4) end
      L.U.tap(game, "a")
      break
    end
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  P.settle(game)
  L.check(menu, "the bed asks \"Sleep until…\"")
  -- No bed set up: bare floor, and nothing to sleep in.
  local kept = House.decor(save).pieces
  House.decor(save).pieces = {}
  L.say("stand-in: the bed put away by hand")
  game.world:warpToMapId(House.ROOM, House.BED[1][1] + 1, House.BED[1][2], "left")
  P.settle(game)
  room = game.world.map
  L.check(room.blocks[House.BED_ANCHOR[2] * room.width + House.BED_ANCHOR[1] + 1] == 0x01, "no bed: bare floor")
  Bed = module("runtime.Bed", "install")
  Bed.state.last = nil
  L.U.tap(game, "a")
  for _ = 1, 120 do
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  P.settle(game)
  L.check(Bed.state.last == "none" or Bed.state.last == nil, "no bed: no \"Sleep until…\" (%s)",
    tostring(Bed.state.last))
  House.decor(save).pieces = kept
  -- Phase 26, PR 1: the bed heals.  The first Pokemon hurt, the first
  -- choice (MORNING, or a rest when it is already morning).
  local function bedChoose(downs)
    game.world:warpToMapId(House.ROOM, House.BED[1][1] + 1, House.BED[1][2], "left")
    P.settle(game)
    Bed.state.last = nil
    L.U.tap(game, "a")
    for _ = 1, 600 do
      local top = game.stack:top()
      if top and top.header and top.header.items then
        L.U.wait(6)
        for _ = 1, downs do L.U.tap(game, "down"); L.U.wait(4) end
        L.U.tap(game, "a")
        break
      end
      if W.waiting(game.world) then L.U.tap(game, "a") end
      L.U.wait(2)
    end
    for _ = 1, 400 do
      if Bed.state.last and not game.world:busy() then break end
      if W.waiting(game.world) then
        if Bed.state.last and not P.healShot then P.shot(game, "bed-healed"); P.healShot = true end
        L.U.tap(game, "a")
      end
      L.U.wait(2)
    end
    P.settle(game)
    return Bed.state.last
  end
  if not (save.party and save.party[1]) then
    save.party = { require("src.battle.gen2.Mon").new(game.data, "CHIKORITA", 10) }
    L.say("stand-in: a Chikorita in the party")
  end
  local mon = save.party[1]
  local function maxHp(m) return m.maxHp or (m.stats and m.stats.hp) or m.hp end
  mon.hp = 1
  L.say("stand-in: the first Pokemon at 1 HP")
  local slept = bedChoose(0)
  L.check(slept == "morning" or slept == "rested", "the house's bed: %s", tostring(slept))
  L.check(mon.hp == maxHp(mon), "the house's bed heals (%d/%d)", mon.hp, maxHp(mon))
  mon.hp = 1
  local Clock = require("src.core.gen2.Clock")
  local period = Bed.periodOf(Clock.hour(save))
  local idx = 0
  for i, c in ipairs(Bed.CHOICES) do if c.period == period then idx = i - 1 end end
  slept = bedChoose(idx)
  L.check(slept == "rested", "the period already current: a rest (%s)", tostring(slept))
  L.check(mon.hp == maxHp(mon), "and it heals too (%d/%d)", mon.hp, maxHp(mon))
  -- The staircase: down to the basement and back up.
  local ST = House.STAIRS
  L.check(room.blocks[1] == 0x6b, "the staircase block in the north-west corner")
  game.world:warpToMapId(House.ROOM, ST[1], ST[2] + 1, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.BASEMENT, "the stairs lead down to the basement (%s)", game.world.map.id)
  local bm = game.world.map
  L.check(bm.width == House.BASEMENT_W and bm.height == House.BASEMENT_H, "the basement: %dx%d blocks", bm.width,
    bm.height)
  local people = 0
  for _, o in ipairs(game.world.npcs or game.world.people or {}) do people = people + 1 end
  -- The decoration's dolls (HouseBasementDecor.lua, PR #674) are people
  -- to the engine: only they stand there.
  local Decor = module("runtime.HouseBasementDecor", "DOLLS")
  local dolls = Decor and #(Decor.DOLLS[House.BASEMENT] or {}) or 0
  L.check(people == dolls, "the basement is empty before any service is bought (%d, %d dolls)", people, dolls)
  L.say("in the basement at (%d,%d) facing %s", game.world.player.cellX, game.world.player.cellY,
    tostring(game.world.player.facing))
  W.step(game, "down", true)
  P.settle(game)
  L.say("then at (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  P.shot(game, "basement")
  for _ = 1, 3 do
    if game.world.map.id ~= House.BASEMENT then break end
    W.step(game, "up", true)
    P.settle(game)
  end
  L.check(game.world.map.id == House.ROOM, "the stairs lead back up (%s)", game.world.map.id)
  local pl = game.world.player
  L.check(pl.cellX == ST[1] and pl.cellY <= ST[2] + 1, "at the room's stairs (%d,%d)", pl.cellX, pl.cellY)
  -- The yard (house-yard-plan.md): out through the back door, the
  -- house's door in the yard, and back in.
  local BD = House.BACK_DOOR
  L.check(room.blocks[math.floor(BD[2] / 2) * room.width + math.floor(BD[1] / 2) + 1] == 0x9d,
    "the back door's block on the north wall")
  game.world:warpToMapId(House.ROOM, BD[1], BD[2] + 1, "up")
  P.settle(game)
  P.shot(game, "backdoor")
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.YARD, "the back door leads to the yard (%s)", game.world.map.id)
  local YD = House.YARD_DOOR
  pl = game.world.player
  L.check(pl.cellX == YD[1] and (pl.cellY == YD[2] or pl.cellY == YD[2] + 1), "at the house's door in the yard (%d,%d)",
    pl.cellX, pl.cellY)
  local songs0 = game.data.audio and game.data.audio.mapSongs or {}
  L.check(songs0[House.YARD] ~= nil and songs0[House.YARD] == songs0[House.TOWN], "the yard plays the town's song (%s)",
    tostring(songs0[House.YARD]))
  L.check(#(game.world.map.def.warps or {}) == 1, "the house's door is the yard's only warp")
  P.shot(game, "yard")
  if pl.cellY == YD[2] then W.step(game, "down", true) P.settle(game) end
  game.world.player.facing = "up"
  for _ = 1, 3 do
    if game.world.map.id ~= House.YARD then break end
    W.step(game, "up", true)
    P.settle(game)
  end
  L.check(game.world.map.id == House.ROOM, "the yard's door leads back into the room (%s)", game.world.map.id)
  pl = game.world.player
  L.check(pl.cellX == BD[1] and pl.cellY <= BD[2] + 1, "at the back door (%d,%d)", pl.cellX, pl.cellY)
  -- A doll on the staircase's way is put away.
  local HouseDecor = module("runtime.HouseDecor", "putAway")
  -- (Since the record player plan's PR 2 only the stairs' own cell, (1,1),
  -- is kept free; the way below it is the reachability check's.)
  table.insert(House.decor(save).pieces, { id = 31, x = 1, y = 1 })
  L.say("stand-in: a doll set down on (1,1) by hand, as a phase 25 layout could")
  local gone = House.clearStairs(save)
  L.check(#gone == 1 and gone[1] == 31, "the doll put away (%d)", #gone)
  L.check(HouseDecor and not HouseDecor.standing(House.decor(save), 31), "and no longer stands")
  -- The PC: A from below.
  game.world:warpToMapId(House.ROOM, House.PC[1], House.PC[2] + 1, "up")
  P.settle(game)
  local CenterPcMenu = require("src.ui.gen2.CenterPcMenu")
  local function isCenterPc(t) return t and getmetatable(t) == CenterPcMenu end
  L.U.tap(game, "a")
  for _ = 1, 600 do
    if isCenterPc(game.stack:top()) then break end
    if W.waiting(game.world) then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  L.U.wait(10)
  P.shot(game, "pc")
  L.check(isCenterPc(game.stack:top()), "the PC: the Pokemon Center's whose-PC menu")
  -- Phase 26, PR 1: <PLAYER>'s PC has the MYSTERY GIFT row.
  local cpc = game.stack:top()
  for i, e in ipairs(cpc.entries or {}) do if e.id == "players" then cpc.index = i end end
  L.say("PC rows: %s", (function() local t = {} for _,
    e in ipairs(cpc.entries or {}) do t[#t + 1] = tostring(e.id) end return table.concat(t, ",") end)())
  cpc:choose()
  local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
  local ipc
  for _ = 1, 400 do
    local top = game.stack:top()
    if top and getmetatable(top) == ItemPcMenu then ipc = top break end
    if top and top.message then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  local hasGift = false
  for _, e in ipairs(ipc and ipc.entries or {}) do if e.id == "cart_gift" then hasGift = true end end
  L.U.wait(20)
  P.shot(game, "pc-gift")
  L.check(hasGift, "the house's PC: <PLAYER>'s PC has the MYSTERY GIFT row")
  -- 2026-11-18: <PLAYER>'s PC has DECORATION, after the gift; it turns
  -- the PC off and opens the decorating mode over the room.
  local deco
  for i, e in ipairs(ipc and ipc.entries or {}) do if e.id == House.PC_ENTRY.id then deco = i end end
  L.say("<PLAYER>'s PC rows: %s", (function() local t = {} for _,
    e in ipairs(ipc and ipc.entries or {}) do t[#t + 1] = tostring(e.id) end return table.concat(t, ",") end)())
  L.check(deco and ipc.entries[deco - 1] and ipc.entries[deco - 1].id == "cart_gift",
    "the house's PC: DECORATION after the MYSTERY GIFT")
  if deco then
    ipc.index = deco
    L.U.wait(10)
    P.shot(game, "pc-decoration")
    ipc:choose()
    L.U.wait(10)
    local mode = House.state.mode
    L.check(mode and game.stack:top() == mode, "DECORATION: the decorating mode is up")
    local under = {}
    for _, sc in ipairs(game.stack.states or {}) do
      if getmetatable(sc) == ItemPcMenu or isCenterPc(sc) then under[#under + 1] = sc end
    end
    L.check(#under == 0, "the PC is off under it (%d of its screens left)", #under)
    P.shot(game, "pc-decorate-mode")
    for _ = 1, 10 do
      if game.stack:top() ~= mode then break end
      L.U.tap(game, "b"); L.U.wait(10)
    end
    P.settle(game)
    L.check(game.stack:top() ~= mode, "B leaves the mode")
    L.check(House.state.pcDecorated == false, "nothing changed: no reload")
    L.check(not game.world:busy(), "the PC's script has ended")
    L.check(game.world.map.id == House.ROOM, "still in the room")
    -- And the PC opens again afterwards.
    game.world:warpToMapId(House.ROOM, House.PC[1], House.PC[2] + 1, "up")
    P.settle(game)
    L.U.tap(game, "a")
    for _ = 1, 600 do
      if isCenterPc(game.stack:top()) then break end
      if W.waiting(game.world) then L.U.tap(game, "a") end
      L.U.wait(2)
    end
    L.check(isCenterPc(game.stack:top()), "the PC opens again")
  end
  -- 2026-11-18: the room and the basements have the template's music.
  local songs = game.data.audio and game.data.audio.mapSongs or {}
  local want = songs[House.TEMPLATE]
  L.say("music: template %s, room %s, basement %s, day care %s", tostring(want), tostring(songs[House.ROOM]),
    tostring(songs[House.BASEMENT]), tostring(songs[House.DAYCARE]))
  local okM, Music = pcall(require, "src.core.Music")
  -- What a load inside the room plays (CONTINUE, or after a visitor's
  -- battle): the map's own song, not what the town left playing.
  if okM and Music.stop then Music.stop() end
  if game.world.playMapMusic then game.world:playMapMusic() end
  local playing = okM and Music.current and Music.current()
  L.say("playing in the room after a stop: %s", tostring(playing))
  L.check(want and songs[House.ROOM] == want and songs[House.BASEMENT] == want and songs[House.DAYCARE] == want,
    "the house's three maps play the template's song")
  L.check(playing == want, "and the room plays it (%s)", tostring(playing))
  for _ = 1, 30 do
    local top = game.stack:top()
    if not (top and (getmetatable(top) == ItemPcMenu or isCenterPc(top))) then break end
    L.U.tap(game, "b"); L.U.wait(10)
  end
  for _ = 1, 30 do
    if game.stack:top() == game.world or not game.world:busy() and not isCenterPc(game.stack:top()) then break end
    L.U.tap(game, "b"); L.U.wait(10)
  end
  P.settle(game)
  -- The table: its note, then the menu (DECORATE / GUEST BOOK / TROPHIES /
  -- CANCEL), left with B here (the decor and visitors drivers choose).
  local input = P.input
  P.input = function(top)
    if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "b" end
  end
  text = P.joined(P.talkAt(game, House.TABLE[1][1], House.TABLE[1][2], "the table"))
  P.settle(game)
  P.input = input
  L.check(text:find("Welcome", 1, true) ~= nil, "the table's line: %s", text)
  L.check(House.state.last == "table", "B: nothing opens (%s)", tostring(House.state.last))
  -- Out again.
  local mat = room.def.warps[1]
  game.world:warpToMapId(House.ROOM, mat.x, mat.y - 1, "down")
  P.settle(game)
  for _ = 1, 3 do
    if game.world.map.id ~= House.ROOM then break end
    W.step(game, "down", true)
    P.settle(game)
  end
  L.check(game.world.map.id == House.TOWN, "the door leads back to Cherrygrove (%s)", game.world.map.id)
  local p = game.world.player
  L.check(p.cellX == D[1] and (p.cellY == D[2] or p.cellY == D[2] + 1), "at the house's door (%d,%d)", p.cellX, p.cellY)

  -- ------------------------------------------------ 5: EXTRAS
  Options.set(save, "extras", false)
  game.world:warpToMapId(House.TOWN, D[1], D[2] + 2, "up")
  P.settle(game)
  local map = game.world.map
  local back = true
  for _, b in ipairs(House.fieldBlocks or {}) do
    if map.blocks and map.blocks[b[2] * map.width + b[1] + 1] ~= b[3] then back = false end
  end
  L.check(back, "EXTRAS Off: the field's own blocks")
  P.shot(game, "extras-off")
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  L.check(not P.npcAt(game.world, a.x, a.y), "EXTRAS Off: no agent")
  Options.set(save, "extras", true)

  L.pass("the house: for sale, the agent at four badges, ¥10,000, the door, the bed (it heals), the stairs and the " ..
    "basement, the back door and the yard, the PC (Mystery Gift, Decoration), the music, the table")
end
