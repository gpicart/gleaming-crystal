-- Phase 29, PR 5: the house's Day Care in the running game
-- (docs/dev/phase29-plan.md, cart/runtime/HouseDayCare.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housedaycare.lua
--
--   1. The upgrade bought, two Pokemon already at Route 34: the person
--      stands in the house's second basement (2026-11-18, down the stairs
--      the upgrade draws in the first basement's north-east corner, a bare
--      wall without it); two Pidgey are left at home, one in each place,
--      through the engine's own Day Care talk.  Route 34's pair is
--      untouched.
--   2. The two stand on that floor and say they are staying; the lot is
--      the boxes' alone.
--   3. Steps: both pairs grow; the house's pair makes an egg of its own;
--      the AGENDA says so.
--   4. The person gives the egg; the man's place gives its Pidgey back,
--      for the ROM's fee.  Route 34 still holds its own.
--   5. From the boxes (2026-12-03): with a Pidgey in Box 1, "What should I
--      raise?" opens Bill's PC in its pick mode; the boxed Pidgey goes to
--      the man's place, its cell empties; the two walk round their places
--      and say how they get along; with a full party the man's Pidgey comes
--      back into a box ("was sent to").
--   6. EXTRAS Off: nobody down there.
--
-- Stand-ins, all logged: the house and the upgrade owned, the party, Route
-- 34's pair, the money, the warps, the steps run without walking.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "housedaycare")
local Mon = require("src.battle.gen2.Mon")
local Breeding = require("src.core.gen2.Breeding")
local ScriptMenu = require("src.ui.gen2.ScriptMenu")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("housedaycare")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local HDC = module("runtime.HouseDayCare", "stand")
  local Lot = module("runtime.HouseLot", "pick")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and HDC and Lot and DailyObjects and Options, "the cart's modules are loaded")

  local function mon(species, level, female)
    local m = Mon.new(data, species, level, {
      dvs = { hp = 10, attack = 10, defense = 10, speed = 10, specialAttack = 10, specialDefense = 10,
        special = 10, nature = "HARDY", abilitySlot = 1, shiny = false, female = female },
    })
    m.otId = save.player and save.player.id
    return m
  end

  save.gleamingHouse = { owned = true, plots = {}, upgrades = { daycare = true } }
  save[HDC.KEY] = nil
  save.boxes = {}
  save.party = { mon("PIDGEY", 12, false), mon("PIDGEY", 12, true), mon("SENTRET", 10, false), mon("HOOTHOOT", 10,
    false) }
  save.dayCare = nil
  Breeding.side(save, "man").mon = mon("CATERPIE", 8, false)
  Breeding.side(save, "lady").mon = mon("WEEDLE", 8, true)
  save.player.money = 50000
  Options.set(save, "extras", true)
  L.say("stand-in: the house and its Day Care owned, two Pidgey, a Sentret and a Hoothoot in the party")
  L.say("stand-in: a Caterpie and a Weedle at Route 34, ¥50,000")

  -- The place picked in the person's menu, the party slot picked in the
  -- engine's party list, the cell picked on the PC; yes to every question.
  local PLACE, SLOT, PICK = 1, 1, 0x10
  local pcShots = {}
  -- The engine's Day-Care talk is its own screen: its pages, as they come.
  local menuPages, seenPage = {}, setmetatable({}, { __mode = "k" })
  P.input = function(top)
    local page = top and top.message and top.message.pages and top.message.pages[top.message.page]
    if type(page) == "table" and not seenPage[page] then
      seenPage[page] = true
      menuPages[#menuPages + 1] = table.concat(page, " ")
      if table.concat(page, " "):find("sent to", 1, true) and not pcShots.sent then
        pcShots.sent = true
        L.U.wait(120)
        P.shot(game, "sent-to-box")
      end
    end
    local said = game.world and game.world.lastText
    if type(said) == "string" and not pcShots.bond
        and said:find("The two", 1, true) then
      pcShots.bond = true
      L.U.wait(120)
      P.shot(game, "bond-line")
    end
    if top and top.pick then
      if top.text then return "a" end
      if not pcShots[top] then
        pcShots[top] = true
        P.shot(game, "pc-pick")
      end
      if top.pos == PICK then
        P.shot(game, "pc-pick-cell")
        return "a"
      end
      local py, wy = math.floor(top.pos / 16), math.floor(PICK / 16)
      if py ~= wy then return py < wy and "down" or "up" end
      return top.pos % 16 < PICK % 16 and "right" or "left"
    end
    if top and getmetatable(top) == ScriptMenu then
      if (top.row or 1) < PLACE then return "down" end
      if (top.row or 1) > PLACE then return "up" end
      return "a"
    end
    if top and top.party and top.onChoose and top.index then
      if top.index < SLOT then return "down" end
      if top.index > SLOT then return "up" end
      return "a"
    end
    if game.world and game.world.choicebox then return "a" end
  end

  -- The two left there, by their scripts.
  local function monNpcs()
    local out = {}
    for _, npc in ipairs(game.world.npcs or {}) do
      local key = not npc.hidden and npc.def and npc.def.scriptKey
      local i = type(key) == "string" and tonumber(key:match("^" .. HDC.MON_SCRIPT:gsub("%p", "%%%0") .. "(%d+)$"))
      if i then out[i] = npc end
    end
    return out
  end
  -- Held still on their places for a talk (stand-in: their wander timers).
  local function hold()
    for i, npc in pairs(monNpcs()) do
      npc.timer = 100000
      local c = HDC.MON_CELLS[i]
      if npc.cellX ~= c[1] or npc.cellY ~= c[2] then npc:placeAt(c[1], c[2]) end
    end
  end
  local function goTown()
    game.world:warpToMapId(House.DAYCARE, HDC.CELL[1], HDC.CELL[2] - 1, "down")
    P.settle(game)
  end
  local function talk(x, y, label)
    game.world:warpToMapId(House.DAYCARE, x, y - 1, "down")
    hold()
    L.say("stand-in: the two held still on their places for the talk")
    P.settle(game)
    hold()
    game.world.player.facing = "down"
    local m = P.mark()
    P.talkAt(game, x, y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local function person(label) return talk(HDC.CELL[1], HDC.CELL[2], label) end

  -- ------------------------------------------------ 0: the way down
  local DB, DN = House.BASEMENT_DOWN_BLOCK, House.BASEMENT_DOWN
  local function downBlock() local m = game.world.map return m.blocks[DB[2] * m.width + DB[1] + 1] end
  save.gleamingHouse.upgrades.daycare = nil
  game.world:warpToMapId(House.BASEMENT, DN[1], DN[2] + 1, "up")
  P.settle(game)
  L.check(downBlock() == 0x04, "no upgrade: the first basement's corner is a bare wall (%s)", tostring(downBlock()))
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.BASEMENT, "and no way down (%s)", game.world.map.id)
  save.gleamingHouse.upgrades.daycare = true
  game.world:warpToMapId(House.BASEMENT, DN[1], DN[2] + 1, "up")
  P.settle(game)
  L.check(downBlock() == DB[3], "the upgrade: the staircase in the corner (%s)", tostring(downBlock()))
  P.shot(game, "basement-stairs")
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.DAYCARE, "the stairs lead down to the Day Care (%s)", game.world.map.id)
  for _ = 1, 3 do
    local pl = game.world.player
    if pl.cellY >= 1 then break end
    W.step(game, "down", true)
    P.settle(game)
  end
  L.say("in the Day Care at (%d,%d)", game.world.player.cellX, game.world.player.cellY)
  -- Across row 1 and down beside her, on foot.
  for _ = 1, HDC.CELL[1] - 1 - game.world.player.cellX do W.step(game, "right", true) end
  P.settle(game)
  W.step(game, "down", true)
  P.settle(game)
  local pl = game.world.player
  L.check(pl.cellX == HDC.CELL[1] - 1 and pl.cellY == HDC.CELL[2], "walked to beside her (%d,%d)", pl.cellX, pl.cellY)
  game.world:warpToMapId(House.DAYCARE, 0, 1, "up")
  P.settle(game)
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == House.BASEMENT, "the stairs lead back up (%s)", game.world.map.id)
  L.check(data.audio.mapSongs[House.DAYCARE] ~= nil, "the Day Care has a song (%s)",
    tostring(data.audio.mapSongs[House.DAYCARE]))

  -- ------------------------------------------------ 1: two left at home
  goTown()
  local npc = P.npcAt(game.world, HDC.CELL[1], HDC.CELL[2])
  L.check(npc ~= nil, "the person stands in the Day Care's basement")
  P.shot(game, "person")
  PLACE, SLOT = 1, 1
  local said = person("the man's place")
  L.say("man's place: %s", said:sub(1, 300))
  local dc = save[HDC.KEY]
  L.check(dc and dc.man and dc.man.mon and dc.man.mon.species == "PIDGEY" and not dc.man.mon.dvs.female,
    "the male Pidgey left in the man's place")
  PLACE, SLOT = 2, 1
  said = person("the lady's place")
  L.check(dc.lady and dc.lady.mon and dc.lady.mon.species == "PIDGEY" and dc.lady.mon.dvs.female,
    "the female Pidgey left in the lady's place")
  L.check(#save.party == 2, "two left in the party (%d)", #save.party)
  L.check(save.dayCare.man.mon.species == "CATERPIE" and save.dayCare.lady.mon.species == "WEEDLE",
    "Route 34's pair untouched")
  L.check(dc.compatible, "the house's pair is compatible")

  -- ------------------------------------------------ 2: down there with her
  goTown()
  local c = HDC.MON_CELLS[1]
  local c2 = HDC.MON_CELLS[2]
  -- They walk round their places (2026-12-03).
  for _ = 1, 600 do L.U.wait(1) end
  local walked = false
  for i, npc in pairs(monNpcs()) do
    local h = HDC.MON_CELLS[i]
    L.check(npc.kind == "walk" and math.abs(npc.cellX - h[1]) <= HDC.WANDER[1]
      and math.abs(npc.cellY - h[2]) <= HDC.WANDER[2], "place %d's Pidgey walks near (%d,%d): at (%d,%d), %s",
      i, h[1], h[2], npc.cellX, npc.cellY, tostring(npc.kind))
    if npc.cellX ~= h[1] or npc.cellY ~= h[2] then walked = true end
  end
  L.check(monNpcs()[1] and monNpcs()[2], "both stand down there")
  L.say("after 10 s: %s", walked and "moved off their places" or "still on their places (the roll)")
  P.shot(game, "daycare-basement")
  said = talk(c[1], c[2], "the man's Pidgey")
  L.check(said:find("staying at the", 1, true), "it says where it stays: %s", said:sub(1, 120))
  -- How the two get along (2026-12-03): two Pidgey of the same OT, one step
  -- under "very well": "fine".
  local bond = said:match("staying at the.-Day Care%.? / (.*)$") or ""
  L.check(bond:find("The two get along", 1, true), "and how it gets along with the other: %s", bond)
  L.check(HDC.state.last == "staying", "its scene (%s)", tostring(HDC.state.last))
  local picks = Lot.pick(save, DailyObjects.today(), DailyObjects.trainerId(save))
  for _, p in ipairs(picks) do L.check(p.mon ~= dc.man.mon and p.mon ~= dc.lady.mon, "the lot is the boxes'") end

  -- ------------------------------------------------ 3: steps
  local exp0, route0 = dc.man.mon.experience or 0, save.dayCare.man.mon.experience or 0
  local steps = 0
  while not dc.hasEgg and steps < 20000 do
    Breeding.step(data, save)
    steps = steps + 1
  end
  L.say("stand-in: %d steps run without walking", steps)
  L.check(dc.hasEgg, "the house's own egg after %d steps", steps)
  L.check((dc.man.mon.experience or 0) > exp0, "the house's Pidgey grew (%d -> %d)", exp0, dc.man.mon.experience or 0)
  L.check((save.dayCare.man.mon.experience or 0) > route0, "Route 34's Caterpie grew too")
  L.check(not save.dayCare.hasEgg, "no egg at Route 34 (a Caterpie and a Weedle)")
  local rows = L.agendaTexts(HDC.agendaRows(save, data))
  L.say("AGENDA: %s", rows)
  L.check(rows:find("Home: " .. HDC.TEXT.agendaEgg, 1, true) and rows:find("Home: Pidgey", 1, true),
    "the AGENDA's rows")

  -- ------------------------------------------------ 4: the egg, a Pidgey back
  local before = #save.party
  said = person("the egg")
  L.say("egg: %s", said:sub(1, 200))
  local egg = save.party[before + 1]
  L.check(egg and egg.isEgg and egg.species == "PIDGEY", "a Pidgey egg in the party")
  L.check(not dc.hasEgg, "the egg given")
  local money = save.player.money
  PLACE = 1
  said = person("the man's place, back")
  L.say("back: %s", said:sub(1, 300))
  L.check(not dc.man.mon, "the man's place empty")
  L.check(save.party[#save.party].species == "PIDGEY" and not save.party[#save.party].isEgg, "the Pidgey back")
  L.check(save.player.money < money, "the fee paid (¥%d)", money - save.player.money)
  L.check(save.dayCare.man.mon.species == "CATERPIE", "Route 34's Caterpie still there")

  -- ------------------------------------------------ 5: from the boxes
  local function boxMon(species, level, female)
    local m = mon(species, level, female)
    m.boxSlot = 1
    return m
  end
  save.boxes = { [1] = { boxMon("PIDGEY", 15, false) } }
  save.currentBox = 1
  local boxed = save.boxes[1][1]
  L.say("stand-in: a male Pidgey Lv15 in Box 1")
  PLACE, PICK = 1, 0x10
  said = person("the man's place, from the box")
  L.say("from the box: %s", said:sub(1, 300))
  L.check(dc.man.mon == boxed, "the boxed Pidgey left in the man's place")
  L.check(#save.boxes[1] == 0, "its cell empty")
  local pcSeen = false
  for k in pairs(pcShots) do if type(k) == "table" then pcSeen = true end end
  L.check(pcSeen, "through Bill's PC in its pick mode")
  goTown()
  P.shot(game, "daycare-basement-2")
  said = talk(c2[1], c2[2], "the lady's Pidgey")
  L.say("the lady's Pidgey: %s", said:sub(1, 200))
  -- A full party: back into a box.
  while #save.party < 6 do save.party[#save.party + 1] = mon("SENTRET", 5, false) end
  L.say("stand-in: the party filled to six with Sentret")
  PLACE = 1
  menuPages = {}
  said = person("the man's place, back to the box")
  said = table.concat(menuPages, " / ")
  L.say("back to the box: %s", said:sub(1, 400))
  L.check(not dc.man.mon, "the man's place empty again")
  L.check(#save.party == 6, "the party still six")
  L.check(save.boxes[1][1] and save.boxes[1][1].species == "PIDGEY", "the Pidgey in Box 1")
  L.check(said:find("sent to", 1, true), "it says where it went")

  -- ------------------------------------------------ 6: EXTRAS
  Options.set(save, "extras", false)
  goTown()
  L.check(P.npcAt(game.world, HDC.CELL[1], HDC.CELL[2]) == nil, "EXTRAS Off: nobody down there")
  Options.set(save, "extras", true)
  P.input = nil
  L.pass("the house's Day Care: two left at home, Route 34's pair untouched, an egg of its own, one back")
end
