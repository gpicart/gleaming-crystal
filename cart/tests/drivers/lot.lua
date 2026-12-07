-- Phase 27, PR 1: the house's lot in the running game
-- (docs/dev/phase27-plan.md, cart/runtime/HouseLot.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/lot.lua
--
--   1. The house owned, six Pokemon and an egg in the boxes: four stand on
--      the lot, with their icons, none of them the egg.
--   2. Talking: the cry's line by happiness, a small gain once a day.
--   3. The finder: something found once, in the bag.
--   4. The next day: another four (or the same, by the hash), the find
--      again; one withdrawn is gone at the next load.
--   5. EXTRAS Off: nobody.
--
-- Stand-ins, all logged: the house owned, the boxes, the warps, the day.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "lot")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("lot")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local Lot = module("runtime.HouseLot", "pick")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local GameClock = module("runtime.GameClock", "setTime")
  local Options = module("runtime.Options", "extrasOn")
  local Items = module("runtime.Items", "engineId")
  L.check(House and Lot and DailyObjects and Options and Items, "the cart's modules are loaded")
  P.input = function() end

  save.gleamingHouse = { owned = true, plots = {} }
  local box = {}
  for i, sp in ipairs({ "PIKACHU", "MAREEP", "TOGEPI", "EEVEE", "WOOPER", "SNUBBULL" }) do
    local m = Mon.new(data, sp, 10 + i)
    m.happiness = 70
    m.otId = (save.player or {}).id or 0
    box[#box + 1] = m
  end
  local egg = Mon.new(data, "CLEFFA", 1)
  egg.isEgg = true
  box[#box + 1] = egg
  save.boxes = save.boxes or {}
  save.boxes[1] = box
  L.say("stand-in: the house owned, six Pokemon and an egg in box 1")

  local real = DailyObjects.today
  local day = real()
  DailyObjects.today = function() return day end
  local tid = DailyObjects.trainerId(save)

  -- house-yard-plan.md: the lot's Pokemon are the yard's.
  local function goTown()
    game.world:warpToMapId(House.YARD, House.YARD_DOOR[1], House.YARD_DOOR[2] + 1, "down")
    P.settle(game)
  end
  -- PR 2: they walk, so each is found by its cell's script, wherever it is.
  local function npcs()
    local out = {}
    for _, npc in ipairs(game.world.npcs or {}) do
      local key = not npc.hidden and npc.def and npc.def.scriptKey
      local i = type(key) == "string" and tonumber(key:match("^" .. Lot.SCRIPT:gsub("%p", "%%%0") .. "(%d+)$"))
      if i then out[i] = npc end
    end
    return out
  end
  -- A free ground cell beside (x, y) and the facing toward it.
  local function beside(x, y)
    local map = game.world.map
    for _, d in ipairs({ { -1, 0, "right" }, { 1, 0, "left" }, { 0, -1, "down" }, { 0, 1, "up" } }) do
      local bx, by = x + d[1], y + d[2]
      if map:isWalkableCell(bx, by) and not P.npcAt(game.world, bx, by) then return bx, by, d[3] end
    end
    return x - 1, y, "right"
  end
  local function talk(i, label)
    -- Held still for the walk up to it (stand-in: its wander timer).
    local npc = npcs()[i]
    if npc then npc.timer = 100000 end
    L.say("stand-in: lot Pokemon %d held still for the talk", i)
    local c = npc and { npc.cellX, npc.cellY } or Lot.CELLS[i]
    local x, y, face = beside(c[1], c[2])
    game.world:warpToMapId(House.YARD, x, y, face)
    P.settle(game)
    -- The warp builds the yard's objects again: hold the new one too.
    npc = npcs()[i]
    if npc then
      npc.timer = 100000
      if npc.cellX ~= c[1] or npc.cellY ~= c[2] then npc:placeAt(c[1], c[2]) end
    end
    P.settle(game)
    game.world.player.facing = face
    local since = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(10)
    local pages = P.through(game, label, since)
    P.settle(game)
    return P.joined(pages)
  end

  -- ------------------------------------------------ 1: four on the lot
  goTown()
  L.check(game.world.map.id == House.YARD, "in the yard (%s)", tostring(game.world.map.id))
  L.say("stand-in: warped into the yard")
  local picks = Lot.pick(save, day, tid)
  local shown = npcs()
  local n = 0
  for i = 1, Lot.COUNT do
    if shown[i] then n = n + 1 end
    L.check(shown[i] and shown[i].def and shown[i].def.cartLotId == picks[i].id,
      "cell %d: %s", i, picks[i] and picks[i].mon.species or "?")
    L.check(not picks[i].mon.isEgg, "cell %d: not the egg", i)
  end
  L.check(n == 4, "four Pokemon on the lot (%d)", n)
  P.shot(game, "four")

  -- ------------------------------------------------ 2 and 3: talking
  local finder = Lot.finder(#picks, day, tid)
  local other = finder == 1 and 2 or 1
  local before = picks[other].mon.happiness
  -- The middle band's line follows the game's clock: the sun at noon, the
  -- night air at night (playtest 2026-11-27: "enjoying the sun" at night).
  GameClock.setTime(save, 12, 0)
  local text = talk(other, "a lot Pokemon")
  L.check(text:find("enjoying the sun", 1, true), "the middle band's line at noon: %s", text)
  L.check(picks[other].mon.happiness > before, "happiness %d -> %d", before, picks[other].mon.happiness)
  local after = picks[other].mon.happiness
  GameClock.setTime(save, 23, 0)
  text = talk(other, "again")
  L.check(text:find("night air", 1, true) and not text:find("sun", 1, true), "the line at night: %s", text)
  GameClock.setTime(save, 12, 0)
  L.check(picks[other].mon.happiness == after, "once a day (%d)", picks[other].mon.happiness)
  local id = Items.engineId(Lot.find(day, tid))
  local had = (save.inventory or {})[id] or 0
  text = talk(finder, "the finder")
  L.check(text:find("found something", 1, true), "the find: %s", text)
  L.check((save.inventory[id] or 0) == had + 1, "%s in the bag", tostring(id))
  P.shot(game, "find")
  text = talk(finder, "the finder again")
  L.check(not text:find("found something", 1, true), "the find once a day")
  L.check((save.inventory[id] or 0) == had + 1, "nothing more")

  -- ------------------------------------------------ 4: the next day, a withdrawal
  day = day + 1
  save.gleamingDaily = nil
  L.say("stand-in: the clock moved a day")
  goTown()
  local next = Lot.pick(save, day, tid)
  shown = npcs()
  for i = 1, Lot.COUNT do
    L.check(shown[i] and shown[i].def.cartLotId == next[i].id, "the next day's cell %d", i)
  end
  local gone = next[1]
  table.remove(save.boxes[gone.box], gone.slot)
  L.say("stand-in: %s withdrawn", gone.mon.species)
  goTown()
  shown = npcs()
  local still = false
  for i = 1, Lot.COUNT do
    if shown[i] and shown[i].def.cartLotId == gone.id then still = true end
  end
  L.check(not still, "the withdrawn one is gone")
  L.check(shown[4] ~= nil, "the fifth stands in")

  -- ------------------------------------------------ PR 2: walking
  -- Over 1,500 frames each walks within two cells of its home, never onto
  -- the cells the layout keeps free, and draws its two icon frames (no
  -- facings: the facing it started with is kept).
  goTown()
  game.world:warpToMapId(House.YARD, House.YARD_DOOR[1], House.YARD_DOOR[2] + 2, "down")
  P.settle(game)
  local keep = { [House.YARD_DOOR[1] .. "," .. House.YARD_DOOR[2]] = true }
  for dy = 1, 2 do keep[House.YARD_DOOR[1] .. "," .. (House.YARD_DOOR[2] + dy)] = true end
  shown = npcs()
  local start, moved, outside, onKept, facings, frames = {}, {}, {}, {}, {}, {}
  for i, npc in pairs(shown) do
    start[i] = { npc.cellX, npc.cellY }
    facings[i] = npc.facing
    frames[i] = {}
  end
  for _ = 1, 1500 do
    L.U.wait(1)
    for i, npc in pairs(shown) do
      local home = Lot.CELLS[i]
      if npc.cellX ~= start[i][1] or npc.cellY ~= start[i][2] then moved[i] = true end
      local dx, dy = math.abs(npc.cellX - home[1]), math.abs(npc.cellY - home[2])
      if dx > Lot.RADIUS or dy > Lot.RADIUS then outside[i] = true end
      if keep[npc.cellX .. "," .. npc.cellY] then onKept[i] = true end
      if npc.facing ~= facings[i] then facings[i] = "changed" end
      local f = npc.bounceFrame and npc:bounceFrame()
      if f then frames[i][f] = true end
    end
  end
  local walkers = 0
  for i in pairs(shown) do
    if moved[i] then walkers = walkers + 1 end
    L.check(not outside[i], "Pokemon %d stays within %d cells of (%d,%d)", i, Lot.RADIUS,
      Lot.CELLS[i][1], Lot.CELLS[i][2])
    L.check(not onKept[i], "Pokemon %d keeps off the door and its way", i)
    L.check(facings[i] ~= "changed", "Pokemon %d keeps its facing", i)
    L.check(frames[i][0] and frames[i][1], "Pokemon %d bounces between its icon's two frames", i)
  end
  L.check(walkers >= 3, "they walk (%d of %d moved)", walkers, Lot.COUNT)
  P.shot(game, "walking")
  -- Still while talked to: the one talked to and the others.
  local spots = {}
  local target = shown[1]
  local tx, ty, tface = beside(target.cellX, target.cellY)
  game.world:warpToMapId(House.YARD, tx, ty, tface)
  P.settle(game)
  game.world.player.facing = tface
  for i, npc in pairs(npcs()) do spots[i] = { npc.cellX, npc.cellY } end
  L.U.tap(game, "a")
  local calm = true
  for _ = 1, 240 do
    L.U.wait(1)
    for i, npc in pairs(npcs()) do
      if not npc.moving and (npc.cellX ~= spots[i][1] or npc.cellY ~= spots[i][2]) then calm = false end
    end
    if not game.world.textbox and not W.waiting(game.world) then break end
  end
  L.check(calm, "nobody walks while the text is up")
  P.through(game, "after the walk", false)
  P.settle(game)

  -- ------------------------------------------------ 5: EXTRAS
  Options.set(save, "extras", false)
  goTown()
  shown = npcs()
  L.check(not shown[1] and not shown[2], "EXTRAS Off: nobody")
  Options.set(save, "extras", true)
  DailyObjects.today = real

  L.pass("the lot: four boxed Pokemon, a talk, a find, the next day's four, a withdrawal, walking in the yard")
end
