-- Who learns what by TM and tutor, and PR 1's pilots
-- (docs/dev/tm-tutor-egg-plan.md, PR 1; cart/runtime/Teachables.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/teachables.lua
--
--   1. TM76 Liquidation is an item: the TM pocket's, used on the party,
--      after TM75 and before the HMs.
--   2. The lists: Azumarill learns it and Signal Beam is on Pikachu's tutor
--      list, under MOVESETS GLEAMING and POLISHED; a ROM TM's list only
--      gains under GLEAMING (PR 3: Murkrow's Acrobatics).  The ROM's
--      tutor moves: teachtutors.lua (PR 4).
--   3. The TM Radar lists TM76 while it is missing, with the house's
--      counter as its place.
--   4. The house's TM counter at sixteen badges sells it; one bought.
--   5. The TM pocket: TM76 between TM75 and HM01.  Taught from the pocket:
--      the party reads ABLE for Azumarill and NOT ABLE for Quilava;
--      Azumarill learns it and the TM stays.
--   6. The Tutor Master with Bugsy's badge alone: Signal Beam is what he
--      offers a Pikachu that knows Headbutt; taught, free.
--   PR 2: TM77 to TM87 are items numbered on from TM76 and sort between
--   TM76 and HM01; a few of their learners (Azumarill's Play Rough,
--   Electabuzz's Discharge, Dragonite's Draco Meteor, Charizard's Lava
--   Plume); Clair's badge offers Dragonite Draco Meteor, Blaine's offers
--   Charizard Lava Plume.
--
-- Stand-ins, all logged: the house owned with the TM counter and the Tutor
-- Master, the badges, the money, the party, two machines in the bag, the
-- warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "teachables")
local Mon = require("src.battle.gen2.Mon")
local PackMenu = require("src.ui.gen2.PackMenu")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function has(list, id)
  for _, x in ipairs(list or {}) do if x == id then return true end end
  return false
end
local function knows(mon, id)
  for _, m in ipairs(mon.moves or {}) do if (type(m) == "table" and m.id or m) == id then return true end end
  return false
end
local function ids(mon)
  local out = {}
  for _, m in ipairs(mon.moves or {}) do out[#out + 1] = tostring(type(m) == "table" and m.id or m) end
  return table.concat(out, ",")
end

return function(game)
  L.open("teachables")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Teachables = module("runtime.Teachables", "machines")
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local TmRadar = module("runtime.TmRadar", "rows")
  local TmSources = require("mods.gleaming_crystal.runtime.TmSources")
  local Options = module("runtime.Options", "CHANGED")
  local Master = require("mods.gleaming_crystal.runtime.TutorMaster")
  local Party = module("runtime.ui.Party", "tmhmLabel")
  L.check(Teachables and House and Services and TmRadar and TmSources and Options and Master and Party,
    "the cart's modules are loaded (%s %s %s %s %s %s %s %s)", tostring(Teachables ~= nil), tostring(House ~= nil),
    tostring(Services ~= nil), tostring(TmRadar ~= nil), tostring(TmSources ~= nil), tostring(Options ~= nil),
    tostring(Master ~= nil), tostring(Party ~= nil))

  -- ------------------------------------------------ 1: the item
  local tm = data.items.TM_LIQUIDATION
  L.check(tm ~= nil, "TM_LIQUIDATION is an item")
  tm = tm or {}
  L.check(tm.pocket == "TM_HM" and tm.tmNumber == 76 and tm.tmLabel == "TM76" and tm.teaches == "LIQUIDATION",
    "TM76 Liquidation in the TM pocket (%s %s %s %s)", tostring(tm.pocket), tostring(tm.tmNumber),
    tostring(tm.tmLabel), tostring(tm.teaches))
  L.check(tm.fieldMenu == "ITEMMENU_PARTY" and tm.canToss == false, "used on the party, never tossed")
  local newTms = Teachables.machines()
  L.check(#newTms == 12, "twelve new TMs (%d)", #newTms)
  for i, m in ipairs(newTms) do
    local item = data.items[m.id] or {}
    L.check(item.tmNumber == 75 + i and item.tmLabel == "TM" .. (75 + i) and item.teaches == m.move
      and item.pocket == "TM_HM", "%s is TM%d (%s %s %s)", m.id, 75 + i, tostring(item.tmNumber),
      tostring(item.tmLabel), tostring(item.teaches))
  end
  L.check((data.items.HM_CUT or {}).tmNumber == 176, "HM01 sorts after the new TMs (%s)",
    tostring((data.items.HM_CUT or {}).tmNumber))

  -- ------------------------------------------------ 2: the lists
  local function lists(label)
    local azu, pika, quil = data.pokemon.AZUMARILL, data.pokemon.PIKACHU, data.pokemon.QUILAVA
    L.check(has(azu.tmhm, "LIQUIDATION"), "%s: Azumarill learns TM76", label)
    L.check(not has(quil.tmhm, "LIQUIDATION"), "%s: Quilava does not", label)
    L.check(has(pika.tutorMoves, "SIGNAL_BEAM"), "%s: Signal Beam is on Pikachu's tutor list", label)
    L.check(has(pika.tmhm, "SURF") and has(pika.tmhm, "FLY"), "%s: Pikachu keeps Surf and Fly (PikachuForms)", label)
    L.check(has(azu.tmhm, "PLAY_ROUGH"), "%s: Azumarill learns TM82 Play Rough", label)
    L.check(has(data.pokemon.ELECTABUZZ.tmhm, "DISCHARGE"), "%s: Electabuzz learns TM87 Discharge", label)
    L.check(has(data.pokemon.DRAGONITE.tutorMoves, "DRACO_METEOR"),
      "%s: Dragonite's tutor list has Draco Meteor", label)
    L.check(not has(data.pokemon.MEW.tutorMoves, "DRACO_METEOR"), "%s: Mew's has not (Dragons only)", label)
    L.check(has(data.pokemon.CHARIZARD.tutorMoves, "LAVA_PLUME"), "%s: Charizard's has Lava Plume", label)
    return #azu.tmhm, #pika.tutorMoves
  end
  -- PR 3: the 75 TMs' and 6 HMs' lists only gain, under GLEAMING only
  -- (Murkrow gains TM62 Acrobatics; Azumarill keeps TM03 Curse).  Marowak's
  -- Will-O-Wisp was the Alolan form's, which has it in the ROM already.
  local function machines(label, gleaming)
    local azu, murkrow = data.pokemon.AZUMARILL, data.pokemon.MURKROW
    L.check(has(azu.tmhm, "CURSE"), "%s: Azumarill keeps TM03 Curse", label)
    L.check(has(murkrow.tmhm, "ACROBATICS") == gleaming, "%s: Murkrow %s Acrobatics", label,
      gleaming and "learns" or "does not learn")
  end
  lists("GLEAMING")
  machines("GLEAMING", true)
  Options.set(save, "movesets", "polished")
  L.say("stand-in: MOVESETS POLISHED")
  lists("POLISHED")
  machines("POLISHED", false)
  Options.set(save, "movesets", "gleaming")
  L.say("stand-in: MOVESETS GLEAMING again")

  -- ------------------------------------------------ 3: the TM Radar
  save.inventory = save.inventory or {}
  save.inventory.TM_LIQUIDATION = nil
  local sources = TmSources.fromGame(game)
  local best = TmSources.best(sources, "TM_LIQUIDATION")
  -- Its ball in the Whirl Islands first (TmPlaces.lua), the counter after.
  L.check(best and best.kind == "Ball" and best.map == "WHIRL_ISLAND_SW",
    "TM76's source: a ball in Whirl Island SW (%s)", tostring(best and best.kind))
  local counter
  for _, s in ipairs(TmSources.of(sources, "TM_LIQUIDATION")) do if s.kind == "Counter" then counter = s end end
  L.check(counter and counter.badges == 8, "the house's counter from eight badges (%s)",
    tostring(counter and counter.badges))
  local radar = TmRadar.rows(save, data.items, sources, false)
  local onList = false
  for _, row in ipairs(radar or {}) do if row.id == "TM_LIQUIDATION" then onList = true end end
  L.check(onList, "the TM Radar lists TM76 while it is missing")

  -- ------------------------------------------------ 4: the counter
  save.gleamingHouse = { owned = true, plots = {}, upgrades = { tms = true, tutor = true } }
  L.say("stand-in: the house owned, the TM counter and the Tutor Master bought")
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  local KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }
  local function badges(list)
    save.player.badges, save.player.kantoBadges = {}, {}
    for _, b in ipairs(list) do
      if has(KANTO, b) then save.player.kantoBadges[b] = true else save.player.badges[b] = true end
    end
    L.say("stand-in: badges %s", table.concat(list, ","))
  end
  local all = {}
  for _, b in ipairs(NAMES) do all[#all + 1] = b end
  for _, b in ipairs(KANTO) do all[#all + 1] = b end
  badges(all)
  game.world:setMoney(0, 100000)
  L.say("stand-in: ¥100,000")
  local azumarill = Mon.new(data, "AZUMARILL", 30)
  local quilava = Mon.new(data, "QUILAVA", 30)
  local pikachu = Mon.new(data, "PIKACHU", 30)
  while #azumarill.moves > 2 do table.remove(azumarill.moves) end
  save.party = { azumarill, quilava, pikachu }
  L.say("stand-in: Azumarill (two moves: %s), Quilava, Pikachu, level 30", ids(azumarill))

  local martSeen, buying = nil, nil
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then return "a" end
    if top and top.martType ~= nil and top.buildEntries then
      if top.phase == "buy" and not martSeen then
        martSeen = {}
        for _, e in ipairs(top.entries or {}) do martSeen[#martSeen + 1] = tostring(e.item or e.id) end
        for i, entry in ipairs(top.entries or {}) do
          if entry.item == buying or entry.id == buying then top.index = i; top.scroll = math.max(0, i - 4) end
        end
        L.U.wait(10)
        L.U.still(game, L.out .. "/teachables-counter.png")
      end
      if buying and (save.inventory[buying] or 0) > 0 then buying = nil end
      if buying then return "a" end
      return "b"
    end
    if id == "Gen2PartyMenu" then return "a" end
    if id == "GleamingRelearn" then
      L.U.wait(10)
      L.U.still(game, L.out .. "/teachables-tutor-list.png")
      return "a"
    end
  end
  local SP = House.SERVICE_PLACES
  buying = "TM_LIQUIDATION"
  local m0 = game.world:money(0)
  game.world:warpToMapId(House.BASEMENT, SP.tms.x - 1, SP.tms.y, "right")
  P.settle(game)
  L.say("stand-in: the warp into the basement")
  P.talkAt(game, SP.tms.x, SP.tms.y, "the TM counter, sixteen badges")
  P.settle(game)
  local seen = martSeen or {}
  L.check(has(seen, "TM_LIQUIDATION"), "the counter sells TM76 (%d TMs)", #seen)
  L.check(#seen == 75 + #Teachables.machines(), "every TM, the new ones too (%d)", #seen)
  L.check((save.inventory.TM_LIQUIDATION or 0) == 1, "TM76 bought")
  L.check(m0 - game.world:money(0) == 20000, "at ¥20,000 (%d)", m0 - game.world:money(0))
  radar = TmRadar.rows(save, data.items, sources, false)
  onList = false
  for _, row in ipairs(radar or {}) do if row.id == "TM_LIQUIDATION" then onList = true end end
  L.check(not onList, "bought: off the TM Radar's list")

  -- ------------------------------------------------ 5: the pocket, taught
  save.inventory.TM_SWORDS_DANCE, save.inventory.HM_CUT = 1, 1
  local pocketOrder = { "TM_SWORDS_DANCE" }
  for _, m in ipairs(newTms) do
    save.inventory[m.id] = 1
    pocketOrder[#pocketOrder + 1] = m.id
  end
  pocketOrder[#pocketOrder + 1] = "HM_CUT"
  L.say("stand-in: TM75, the twelve new TMs and HM01 in the bag")
  local pack = PackMenu.new(game, { pocket = "TM_HM" })
  pack:rebuild()
  local order, at = {}, nil
  for i, row in ipairs(pack.rows) do
    if row.id then order[#order + 1] = tostring(row.id) end
    if row.id == "TM_LIQUIDATION" then at = i end
  end
  local text = table.concat(order, ",")
  L.check(text:find(table.concat(pocketOrder, ","), 1, true) ~= nil, "TM75, TM76 to TM87, HM01 in order (%s)", text)
  L.check(at ~= nil, "TM76 has a row")
  pack.index = at or 1
  game.stack:push(pack)
  L.U.wait(20)
  P.shot(game, "tm-pocket")
  local desc = pack:description()
  L.check(desc and desc ~= "?" and desc == data.moves.LIQUIDATION.description,
    "the pocket shows Liquidation's description (%s)",
    tostring(desc))
  local labels, shotParty = {}, false
  local ok, err = pcall(pack.openTeachParty, pack, pack.rows[at or 1])
  L.check(ok, "the pocket opens the party to teach (%s)", tostring(err))
  for frame = 1, 1200 do
    local top = game.stack:top()
    if top and top.screenId == "Gen2PartyMenu" and not shotParty then
      shotParty = true
      L.U.wait(10)
      P.shot(game, "teach-party")
      labels[1] = Party.tmhmLabel(top, azumarill)
      labels[2] = Party.tmhmLabel(top, quilava)
    end
    if knows(azumarill, "LIQUIDATION") and top == pack and frame > 30 then break end
    if top ~= pack and frame % 8 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  L.check(shotParty, "the party was up")
  L.check(labels[1] == Party.TMHM.able, "Azumarill: ABLE (%s)", tostring(labels[1]))
  L.check(labels[2] == Party.TMHM.notAble, "Quilava: NOT ABLE (%s)", tostring(labels[2]))
  L.check(knows(azumarill, "LIQUIDATION"), "Azumarill learned Liquidation (%s)", ids(azumarill))
  L.check((save.inventory.TM_LIQUIDATION or 0) == 1, "the TM stays")
  if game.stack:top() == pack then game.stack:pop() end
  L.U.wait(10)

  -- ------------------------------------------------ 6: the Tutor Master
  badges({ "HIVE" })
  pikachu.moves = { pikachu.moves[1] }
  if not knows(pikachu, "HEADBUTT") then
    pikachu.moves[2] = { id = "HEADBUTT", pp = 15, ppUps = 0 }
  end
  save.party = { pikachu, azumarill, quilava }
  L.say("stand-in: Pikachu first, knowing %s", ids(pikachu))
  local offered = Master.movesFor(data, save, pikachu)
  L.check(table.concat(offered, ",") == "SIGNAL_BEAM", "Bugsy's badge: Signal Beam offered (%s)",
    table.concat(offered, ","))
  local rows = { 1, 3 }
  local menuInput = P.input
  P.input = function(top)
    if top and top.screenId == "Gen2ScriptMenu" then
      local want = rows[1] or 3
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    return menuInput(top)
  end
  m0 = game.world:money(0)
  game.world:warpToMapId(House.BASEMENT, SP.tutor.x, SP.tutor.y + 1, "up")
  P.settle(game)
  local said = P.joined(P.talkAt(game, SP.tutor.x, SP.tutor.y, "the Tutor Master, TUTOR MOVE"))
  L.check(said:find("Tutor", 1, true) ~= nil, "his greeting (%s)", said)
  L.check(Services.state.last == "tutor:taught", "TUTOR MOVE (%s)", tostring(Services.state.last))
  L.check(knows(pikachu, "SIGNAL_BEAM"), "Pikachu learned Signal Beam (%s)", ids(pikachu))
  L.check(game.world:money(0) == m0, "free")
  P.input = nil

  -- PR 2: the new tutor moves open by their leaders' badges.
  badges({ "RISING", "VOLCANO" })
  local dragonite, charizard = Mon.new(data, "DRAGONITE", 55), Mon.new(data, "CHARIZARD", 55)
  local dOffer, cOffer = Master.movesFor(data, save, dragonite), Master.movesFor(data, save, charizard)
  L.check(has(dOffer, "DRACO_METEOR"), "Clair's badge: Draco Meteor offered to Dragonite (%s)",
    table.concat(dOffer, ","))
  L.check(has(cOffer, "LAVA_PLUME") and has(cOffer, "DRACO_METEOR"),
    "Blaine's and Clair's: Lava Plume and Draco Meteor offered to Charizard (%s)", table.concat(cOffer, ","))
  L.check(not has(dOffer, "VACUUM_WAVE"), "no Chuck's badge: no Vacuum Wave")

  -- Regional forms: lists of their own (Forms.def, teachables/FormSplit).
  local alolan = Mon.new(data, "NINETALES", 40, { dvs = { form = "ALOLAN_FORM" } })
  local kanto = Mon.new(data, "NINETALES", 40)
  L.check(alolan.form == "ALOLAN_FORM" and not kanto.form, "an Alolan Ninetales and a plain one (%s)",
    tostring(alolan.form))
  local aDef, kDef = Teachables.defFor(data.pokemon, alolan), Teachables.defFor(data.pokemon, kanto)
  L.check(aDef ~= kDef and has(aDef.tmhm, "TRIPLE_AXEL") and not has(kDef.tmhm, "TRIPLE_AXEL"),
    "TM80 Triple Axel: the Alolan one's list has it, the plain one's not")
  L.check(has(aDef.tmhm, "BLIZZARD") and not has(aDef.tmhm, "FLAMETHROWER") and has(kDef.tmhm, "FLAMETHROWER"),
    "the ROM's form list: Blizzard, no Flamethrower")
  local tauros = Mon.new(data, "TAUROS", 40, { dvs = { form = "TAUROS_PALDEAN_WATER_FORM" } })
  L.check(has(Teachables.defFor(data.pokemon, tauros).tmhm, "LIQUIDATION")
    and not has(data.pokemon.TAUROS.tmhm, "LIQUIDATION"), "Liquidation: the Paldean water Tauros, not the plain")
  local fakeMenu = { tmhm = { move = "TRIPLE_AXEL" }, pokemon = data.pokemon, tmhmAble = function() return "?" end }
  L.check(Party.tmhmLabel(fakeMenu, alolan) == Party.TMHM.able
    and Party.tmhmLabel(fakeMenu, kanto) == Party.TMHM.notAble,
    "the party's label: ABLE for the Alolan one, NOT ABLE for the plain")
  -- Taught from the bag.
  while #alolan.moves > 2 do table.remove(alolan.moves) end
  save.party = { alolan, kanto }
  L.say("stand-in: Alolan and plain Ninetales, %s", ids(alolan))
  local pack2 = PackMenu.new(game, { pocket = "TM_HM" })
  pack2:rebuild()
  local axelRow
  for _, row in ipairs(pack2.rows) do if row.id == "TM_TRIPLE_AXEL" then axelRow = row end end
  L.check(axelRow ~= nil, "TM80 in the pocket")
  game.stack:push(pack2)
  L.U.wait(10)
  local ok2, err2 = pcall(pack2.openTeachParty, pack2, axelRow or pack2.rows[1])
  L.check(ok2, "the pocket opens the party (%s)", tostring(err2))
  for frame = 1, 1200 do
    local top = game.stack:top()
    if knows(alolan, "TRIPLE_AXEL") and top == pack2 and frame > 30 then break end
    if top ~= pack2 and frame % 8 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  L.check(knows(alolan, "TRIPLE_AXEL"), "the Alolan Ninetales learned Triple Axel (%s)", ids(alolan))
  L.check(game.data.pokemon.NINETALES == data.pokemon.NINETALES and not has(game.data.pokemon.NINETALES.tmhm,
    "TRIPLE_AXEL"), "the game's species record is back, without it")
  if game.stack:top() == pack2 then game.stack:pop() end
  L.U.wait(10)

  L.pass("TM76 to TM87 (the items, the lists, the TM Radar, the counter, TM76 taught from the pocket), Signal Beam "
    .. "and PR 2's tutor moves from the Tutor Master; a regional form's own lists")
end
