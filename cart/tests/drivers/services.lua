-- Phase 26, PR 2: the house's services in the running game
-- (docs/dev/phase26-plan.md, cart/runtime/HouseServices.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/services.lua
--
--   1. The agent in Goldenrod's Dept. Store 1F, the house owned: with five
--      badges he says what the catalogue asks; with six his menu offers it,
--      ¥10,000 is paid.  Before the Hall of Fame he says what the trainer
--      asks; after it his menu offers the trainer, ¥25,000.
--   2. The basement: the clerk and the trainer at their places.
--   3. The clerk's mart at six badges and at sixteen: the stock grows (an
--      Ultra Ball only at the later count); something bought at its price.
--   4. The TM counter (bought at five badges, ¥7,500): 33 TMs at six
--      badges, all 75 at sixteen, Swift bought at ¥10,000.
--   5. The trainer: HYPER TRAIN takes a Gold Bottle Cap (phase 30; a
--      Bottle Cap only with CASUAL) and trains every stat;
--      EFFORT opens the EV editor and charges ¥500 for a change; with
--      CASUAL, BUY sells an Ability Patch at ¥1000.
--   5b. MINT TEA (gpicart, 2026-11-23): the Flower Shop's tea, ¥500, the
--      nature picked.
--   6. Phase 27, PR 3: NICKNAME renames the player's own Pokemon through
--      the naming screen and refuses another trainer's.  The trainer's
--      menu has no EGG MOVE row (the Tutor Master's now).
--   7. The Tutor Master (docs/dev/tutor-master-plan.md, PR 1): bought from
--      the agent at five badges (¥7,500), at his place in the basement;
--      TUTOR MOVE teaches a tutor move the badges open and EGG MOVE an Egg
--      move, the money unchanged.
--
-- Stand-ins, all logged: the house owned, the badges, the Hall of Fame
-- entry, the money, the party, the Bottle Cap, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "services")
local Mon = require("src.battle.gen2.Mon")
local NamingScreen = require("src.ui.gen2.NamingScreen")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("services")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local People = module("runtime.GoldenrodPeople", "hyperTrain")
  L.check(House and Services and People, "the cart's modules are loaded")
  -- Phase 27: the dummy and the garden already bought, so the agent's menu
  -- reads as it did in phase 26 (the dummy's and garden's drivers buy them).
  -- The clerk's BOUTIQUE and CANDY too (docs/dev/house-life-plan.md, PR 1;
  -- the houseclerk driver buys them): off again before the clerk's rows.
  -- And PEN LVL 1-3 (garden-pen-plan.md, PR 3; the gardenlevels driver).
  save.gleamingHouse = { owned = true, plots = {}, upgrades = { dummy = true, garden = true, daycare = true,
    record = true, boutique = true, candy = true, gardener = true, pen1 = true, pen2 = true, pen3 = true } }
  L.say("stand-in: the house owned, the dummy, the garden, (phase 29) the Day Care, the record player and the pen's"
    .. " levels bought")
  local quilava = Mon.new(data, "QUILAVA", 30)
  save.party = { quilava }
  L.say("stand-in: a level 30 Quilava")
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  local function badges(n)
    save.player.badges = {}
    for i = 1, math.min(n, 8) do save.player.badges[NAMES[i]] = true end
    save.player.kantoBadges = {}
    local KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }
    for i = 9, n do save.player.kantoBadges[KANTO[i - 8]] = true end
    L.say("stand-in: %d badges", n)
  end
  local function money() return game.world:money(0) end

  local rows, yesno = {}, {}
  local martSeen, buying, bought0 = nil, nil, 0
  local editorShot = false
  local menuShot = false
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    if id == "Gen2ScriptMenu" then
      if menuShot then
        menuShot = false
        L.U.wait(10)
        L.U.still(game, L.out .. "/services-trainer-menu.png")
      end
      local want = rows[1] or 1
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    if top and top.martType ~= nil and top.buildEntries then
      if top.phase == "buy" and not martSeen then
        martSeen = {}
        for _, e in ipairs(top.entries or {}) do martSeen[#martSeen + 1] = tostring(e.item or e.id) end
        L.U.wait(10)
        L.U.still(game, L.out .. "/services-mart-" .. #martSeen .. ".png")
      end
      if buying and (save.inventory[buying] or 0) > bought0 then buying = nil end
      if buying then
        if top.phase == "buy" then
          for i, entry in ipairs(top.entries or {}) do
            if entry.item == buying or entry.id == buying then
              if top.index ~= i then top.index = i; top.scroll = math.max(0, i - 4) end
            end
          end
        end
        return "a"
      end
      if top.phase == "buy" then return "b" end
      if martSeen then return "b" end
      return "a"
    end
    if top and getmetatable(top) == NamingScreen then
      if top.text ~= "SPARKY" then
        top.text = "SPARKY"
        L.say("stand-in: SPARKY typed on the naming screen")
      end
      if not top.cartDriverEnd then
        top.cartDriverEnd = true
        return "start"
      end
      return "a"
    end
    if id == "GleamingEVEditor" then
      if not editorShot then
        editorShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/services-editor.png")
      end
      if (top.evs.hp or 0) < 100 then return "right" end
      return "a"
    end
  end

  -- ------------------------------------------------ 1: the agent
  local a = House.AGENT
  local function agent(label)
    game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
    P.settle(game)
    return P.joined(P.across(game, a.x, a.y, label))
  end
  badges(5)
  game.world:setMoney(0, 200000)
  L.say("stand-in: ¥200,000")
  -- The Tutor Master first: his row is the agent's second (TM COUNTER,
  -- TUTOR MASTER, FURNITURE, CANCEL).
  rows, yesno = { 2 }, { true }
  local said = agent("the agent, five badges, the Tutor Master")
  L.check(Services.has(save, "tutor"), "five badges: the Tutor Master bought")
  L.check(money() == 192500, "¥7,500 paid (%d left)", money())
  L.check(said:find("Tutor Master", 1, true) ~= nil, "the agent named him (%s)", said)
  rows, yesno = { 1 }, { true }
  said = agent("the agent, five badges, the TM counter")
  L.check(Services.has(save, "tms"), "five badges: the TM counter bought")
  L.check(money() == 185000, "¥7,500 paid (%d left)", money())
  -- Nothing open: FURNITURE, CANCEL; on CANCEL she says what comes next.
  rows = { 2 }
  said = agent("the agent, five badges")
  L.check(said:find("six badges", 1, true) ~= nil, "five badges: the catalogue asks six (%s)", said)
  badges(6)
  rows, yesno = { 1 }, { true }
  said = agent("the agent, six badges")
  L.check(Services.has(save, "shop"), "the catalogue bought")
  L.check(money() == 175000, "¥10,000 paid (%d left)", money())
  L.check(said:find("basement", 1, true) ~= nil, "\"Go see the basement!\"")
  rows = { 2 }
  said = agent("the agent, before the Hall of Fame")
  L.check(said:find("HALL OF FAME", 1, true) ~= nil, "the trainer asks the Hall of Fame (%s)", said)
  local HallOfFame = require("src.core.gen2.HallOfFame")
  local hof = HallOfFame.hasEntered
  HallOfFame.hasEntered = function() return true end
  L.say("stand-in: the Hall of Fame entered")
  rows, yesno = { 1 }, { true }
  said = agent("the agent, after the Hall of Fame")
  L.check(Services.has(save, "trainer"), "the trainer bought")
  L.check(money() == 150000, "¥25,000 paid (%d left)", money())
  HallOfFame.hasEntered = hof

  -- ------------------------------------------------ 2: the basement
  game.world:warpToMapId(House.BASEMENT, 1, 4, "up")
  P.settle(game)
  L.say("stand-in: the warp into the basement")
  local SP = House.SERVICE_PLACES
  L.check(P.npcAt(game.world, SP.shop.x, SP.shop.y), "the clerk at (%d,%d)", SP.shop.x, SP.shop.y)
  L.check(P.npcAt(game.world, SP.trainer.x, SP.trainer.y), "the trainer at (%d,%d)", SP.trainer.x, SP.trainer.y)
  L.check(P.npcAt(game.world, SP.tms.x, SP.tms.y), "the TM counter at (%d,%d)", SP.tms.x, SP.tms.y)
  L.check(P.npcAt(game.world, SP.tutor.x, SP.tutor.y), "the Tutor Master at (%d,%d)", SP.tutor.x, SP.tutor.y)
  P.shot(game, "basement")

  -- ------------------------------------------------ 3: the clerk
  save.gleamingHouse.upgrades.boutique, save.gleamingHouse.upgrades.candy = nil, nil
  L.say("stand-in: BOUTIQUE and CANDY not bought, the clerk's rows as before")
  -- The clerk's rows (RECOVERY, POKé BALLS, OTHER, CANCEL): the balls,
  -- then CANCEL when they come back.
  local function clerk(label)
    martSeen = nil
    rows = { 2, 4 }
    P.talkAt(game, SP.shop.x, SP.shop.y, label)
    P.settle(game)
    return martSeen or {}
  end
  local function counter(label)
    martSeen = nil
    game.world:warpToMapId(House.BASEMENT, SP.tms.x - 1, SP.tms.y, "right")
    P.settle(game)
    P.talkAt(game, SP.tms.x, SP.tms.y, label)
    P.settle(game)
    return martSeen or {}
  end
  local tmsEarly = counter("the TM counter, six badges")
  -- 27 of Polished's and the cart's six from four badges (TM77 to TM79,
  -- the fangs; tm-tutor-egg-plan PR 2).
  L.check(#tmsEarly == 33, "six badges: 33 TMs (%d)", #tmsEarly)
  local function hasTm(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end
  L.check(hasTm(tmsEarly, "TM_PROTECT") and hasTm(tmsEarly, "TM_SWIFT") and not hasTm(tmsEarly, "TM_ICE_BEAM"),
    "Protect and Swift, no Ice Beam yet")
  game.world:warpToMapId(House.BASEMENT, 1, 4, "up")
  P.settle(game)
  local early = clerk("the clerk, six badges")
  local function has(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end
  L.check(#early >= 5, "six badges: %d balls", #early)
  L.check(has(early, "POKE_BALL") and not has(early, "ULTRA_BALL"), "Poke Balls, no Ultra Balls yet")
  L.check(not has(early, "POTION"), "the balls' row alone (no Potions)")
  badges(16)
  buying, bought0 = "ULTRA_BALL", save.inventory.ULTRA_BALL or 0
  local m0 = money()
  local late = clerk("the clerk, sixteen badges")
  buying = nil
  L.check(#late > #early, "sixteen badges: more (%d)", #late)
  L.check(has(late, "ULTRA_BALL") and not has(late, "FIRE_STONE"), "Ultra Balls, no stones")
  L.check(late[1] == "ULTRA_BALL", "Ultra Balls first (%s)", tostring(late[1]))
  L.check((save.inventory.ULTRA_BALL or 0) == bought0 + 1, "an Ultra Ball bought")
  L.check(m0 - money() == 800, "at the ROM's ¥800 (%d)", m0 - money())
  buying, bought0 = "TM_SWIFT", save.inventory.TM_SWIFT or 0
  m0 = money()
  local tmsLate = counter("the TM counter, sixteen badges")
  buying = nil
  local newTms = #module("runtime.Teachables", "machines").machines()
  L.check(#tmsLate == 75 + newTms, "sixteen badges: all 75 TMs and the cart's %d new ones (%d)", newTms, #tmsLate)
  L.check(not hasTm(tmsLate, "HM_CUT"), "no HMs")
  L.check((save.inventory.TM_SWIFT or 0) == 1, "Swift bought")
  L.check(m0 - money() == 10000, "at ¥10,000 (%d)", m0 - money())
  game.world:warpToMapId(House.BASEMENT, 1, 4, "up")
  P.settle(game)

  -- ------------------------------------------------ 4: the trainer
  -- Phase 30: without CASUAL only a Gold Bottle Cap trains the six.
  save.inventory.BOTTLE_CAP = 1
  save.inventory.GOLD_BOTTLE_CAP = 1
  L.say("stand-in: a Bottle Cap and a Gold Bottle Cap")
  rows = { 1, 5 }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, HYPER TRAIN"))
  L.check((save.inventory.GOLD_BOTTLE_CAP or 0) == 0, "the gold cap used")
  L.check((save.inventory.BOTTLE_CAP or 0) == 1, "the ordinary cap kept")
  L.check(#People.untrained(quilava) == 0, "every stat reads 15")
  L.check(Services.state.last == "trained", "HYPER TRAIN (%s)", tostring(Services.state.last))
  rows = { 1, 5 }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, no gold cap"))
  L.check(Services.state.last == "nocaps", "a Bottle Cap alone: no (%s)", tostring(Services.state.last))
  L.check(said:find("GOLD CAP", 1, true) ~= nil, "no gold cap: he says what it takes")
  require("mods.gleaming_crystal.runtime.Options").set(save, "casual", true)
  save.inventory.BOTTLE_CAP = nil
  L.say("stand-in: CASUAL on, no cap at all")
  rows, menuShot = { 1, 6 }, true
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, CASUAL, no cap"))
  L.check(said:find("GOLDENROD", 1, true) ~= nil, "CASUAL, no cap: he points at Goldenrod")
  -- With CASUAL his BUY sells the Ability Capsule and Patch (gpicart, 2026-11-18).
  local patch = require("mods.gleaming_crystal.runtime.Items").engineId("ABILITYPATCH")
  buying, bought0, martSeen = patch, save.inventory[patch] or 0, nil
  m0 = money()
  rows = { 5, 6 }
  P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, CASUAL, BUY")
  buying = nil
  L.check(Services.state.last == "buy", "BUY (%s)", tostring(Services.state.last))
  L.check(martSeen and #martSeen == 2, "two rows: the Capsule and the Patch (%s)", table.concat(martSeen or {}, ","))
  L.check((save.inventory[patch] or 0) == bought0 + 1, "an Ability Patch bought")
  L.check(m0 - money() == 1000, "at ¥1000 (%d)", m0 - money())
  require("mods.gleaming_crystal.runtime.Options").set(save, "casual", false)
  m0 = money()
  rows, yesno = { 2, 5 }, { true, true }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, EFFORT"))
  L.check(editorShot, "the EV editor was up")
  L.check(quilava.statExp.hp == 100, "100 HP EVs (%s)", tostring(quilava.statExp.hp))
  L.check(m0 - money() == 500, "¥500 for the edit (%d)", m0 - money())

  -- ------------------------------------------------ 5b: MINT TEA
  -- The Flower Shop's tea (gpicart, 2026-11-23): Speed row, fourth nature,
  -- ¥500.
  local wantNature = People.natureRow(3)[4]
  if (quilava.dvs or {}).nature == wantNature then wantNature = People.natureRow(3)[5] end
  m0 = money()
  rows, yesno = { 4, 3, wantNature == People.natureRow(3)[4] and 4 or 5, 5 }, { true }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, MINT TEA"))
  L.check(Services.state.last == "tea:changed", "MINT TEA (%s)", tostring(Services.state.last))
  L.check((quilava.dvs or {}).nature == wantNature, "the nature is %s (%s)", wantNature, tostring((quilava.dvs or {}).nature))
  L.check(m0 - money() == 500, "¥500 for the tea (%d)", m0 - money())
  L.check(said:find("nature changed", 1, true) ~= nil, "his line: the nature changed")

  -- ------------------------------------------------ 6: NICKNAME
  rows = { 3, 5 }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, NICKNAME"))
  L.check(quilava.nickname == "SPARKY", "renamed SPARKY (%s)", tostring(quilava.nickname))
  L.check(Services.state.last == "nickname:renamed", "NICKNAME (%s)", tostring(Services.state.last))
  quilava.ot = "BILL"
  L.say("stand-in: the Quilava's OT is BILL")
  rows = { 3, 5 }
  said = P.joined(P.talkAt(game, SP.trainer.x, SP.trainer.y, "the trainer, NICKNAME, traded"))
  L.check(Services.state.last == "nickname:traded", "another trainer's: refused (%s)", tostring(Services.state.last))
  L.check(quilava.nickname == "SPARKY", "the name kept")

  -- ------------------------------------------------ 7: the Tutor Master
  local Master = require("mods.gleaming_crystal.runtime.TutorMaster")
  local EggTutor = require("mods.gleaming_crystal.runtime.EggTutor")
  L.check(Master and EggTutor, "the Tutor Master's modules are loaded")
  -- Two moves known, so a new one needs no forgetting.
  local function ids(mon)
    local out = {}
    for _, m in ipairs(mon.moves or {}) do out[#out + 1] = tostring(type(m) == "table" and m.id or m) end
    return out
  end
  while #quilava.moves > 2 do table.remove(quilava.moves) end
  L.say("stand-in: the Quilava knows two moves (%s)", table.concat(ids(quilava), ","))
  local tutorList = Master.movesFor(data, save, quilava)
  L.check(#tutorList > 0, "sixteen badges: tutor moves for a Quilava (%s)", table.concat(tutorList, ","))
  -- The first list of each talk is left with B: back to the party, whose
  -- second A opens the list again.
  local shotMaster = false
  local backed, partyAfterB = false, false
  local menuInput = P.input
  P.input = function(top)
    local id = top and top.screenId
    if id == "Gen2PartyMenu" then
      if backed then partyAfterB = true end
      return "a"
    end
    if id == "GleamingRelearn" then
      if not shotMaster then
        shotMaster = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/services-tutor-list.png")
      end
      if not backed then
        backed = true
        return "b"
      end
      return "a"
    end
    return menuInput(top)
  end
  m0 = money()
  local before = #quilava.moves
  rows = { 1, 3 }
  said = P.joined(P.talkAt(game, SP.tutor.x, SP.tutor.y, "the Tutor Master, TUTOR MOVE"))
  L.check(said:find("Tutor", 1, true) ~= nil, "his greeting (%s)", said)
  L.check(shotMaster, "the reminder's list was up")
  L.check(partyAfterB, "B on the tutor list: back to the party")
  L.check(Services.state.last == "tutor:taught", "TUTOR MOVE (%s)", tostring(Services.state.last))
  L.check(#quilava.moves == before + 1, "a move learned (%s)", table.concat(ids(quilava), ","))
  local newMove = ids(quilava)[#quilava.moves]
  local wasOffered = false
  for _, mv in ipairs(tutorList) do if mv == newMove then wasOffered = true end end
  L.check(wasOffered, "%s is one of the open tutor moves", newMove)
  L.check(money() == m0, "free (%d -> %d)", m0, money())
  local eggList = EggTutor.offer(data, quilava)
  L.check(#eggList > 0, "Egg moves for a Quilava (%s)", table.concat(eggList, ","))
  before = #quilava.moves
  backed, partyAfterB = false, false
  rows, yesno = { 2, 3 }, { true }
  said = P.joined(P.talkAt(game, SP.tutor.x, SP.tutor.y, "the Tutor Master, EGG MOVE"))
  L.check(Services.state.last == "eggmove:taught", "EGG MOVE (%s)", tostring(Services.state.last))
  L.check(partyAfterB, "B on the Egg move list: back to the party")
  L.check(not said:find("3,000", 1, true), "no price named (%s)", said)
  L.check(#quilava.moves == before + 1, "an Egg move learned (%s)", table.concat(ids(quilava), ","))
  L.check(money() == m0, "free (%d -> %d)", m0, money())
  P.input = nil

  L.pass("the house's services: the agent's upgrades, the basement's clerk and TM counter at two badge counts, the " ..
    "trainer's services, the Tutor Master's two")
end
