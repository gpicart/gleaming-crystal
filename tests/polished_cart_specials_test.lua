-- The stretch's specials (Violet City to Goldenrod, and the std scripts) and
-- Polished's whiteout, without the ROM.  The real run is
-- cart/tests/drivers/violet.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local DataRouting = require("cart.runtime.DataRouting")
local Specials = dofile("cart/runtime/Specials.lua")
local Whiteout = dofile("cart/runtime/battle/Whiteout.lua")
local ENGINE = require("src.script.gen2.Specials").ALL

local checks = require("tests.polished_harness").new()
local check = checks.check

-- Every `special` of the 66 maps of the stretch and of Polished's
-- engine/events scripts, as Polished's sources name them (measured on
-- polishedcrystal 3.2.3 with a grep of `special` over maps/ and
-- engine/events/).
local STRETCH = {
  "CheckBattleCaughtResult", "CountCaught", "DeleteSavedMusic", "FadeInPalettes_EnableDynNoApply",
  "FadeOutPalettes", "GetCurBoxName", "GetFirstPokemonHappiness", "GiveOddEgg", "HealParty",
  "JudgeMachine", "LoadMapPalettes", "PlaceMoneyTopRight", "RestartMapMusic", "SaveMusic",
  "ShowItemIcon", "SpecialNameRater", "Special_BillsGrandfather", "Special_CardFlip",
  "Special_CelebiShrineEvent", "Special_CheckForLuckyNumberWinners", "Special_CurBoxFullCheck",
  "Special_DayCareLady", "Special_DayCareMan", "Special_DayCareManOutside", "Special_DayCareMon1",
  "Special_DayCareMon2", "Special_DisplayCoinCaseBalance", "Special_FadeBlackQuickly",
  "Special_FadeInQuickly", "Special_FadeOutMusic", "Special_GameCornerPrizeMonCheckDex",
  "Special_GetOvercastIndex", "Special_MagnetTrain", "Special_MoveTutor",
  "Special_PrintTodaysLuckyNumber", "Special_ReloadSpritesNoPalettes",
  "Special_ResetLuckyNumberShowFlag", "Special_SelectApricornForKurt", "Special_SlotMachine",
  "WonderTrade",
  -- phase 7, PR 2: Route 35, the National Park and its gates
  "CheckFirstMonIsEgg", "ContestDropOffMons", "Special_GiveParkBalls",
  "Special_SelectRandomBugContestContestants", "UpdateSprites",
  -- PR 3: Routes 36 and 37, Ecruteak
  "Special_ReiBlessing", "PlayCurMonCry", "RefreshSprites", "PlaceMoneyTopRight",
  -- PR 4: the Burned Tower, Morty's gym, Bellchime Trail, and the legendary
  -- checks the later scripts ask
  "InitRoamMons", "SpecialBeastsCheck", "SpecialBirdsCheck", "SpecialDuoCheck",
  -- phase 8: Routes 38 to 41, Olivine, Cianwood, Routes 47 and 48, the
  -- Yellow Forest
  "PlaySlowCry", "ReturnShuckie", "Special_CianwoodPhotograph",
  -- phase 9, PR 2: Route 42 to the Lake of Rage
  "Special_HiddenPowerGuru", "Special_FindThatSpecies", "CheckMagikarpLength", "Special_MagikarpHouseSign",
  -- phase 13, PR 2: the S.S. Aqua, Vermilion, Diglett's Cave, Routes 6
  -- and 11, and Elm's lab after the Hall of Fame (the item maniacs' three
  -- price specials, Route 32 Coast's and Shamouti Tunnel's too)
  "Special_FindThatSpeciesYourTrainerID", "SpecialSnorlaxAwake", "Special_ChooseItem",
  "GetFossilManiacPrice", "GetGourmetManiacPrice", "GetOreManiacPrice", "Give_hMoneyTemp",
  -- PR 5b: Celadon (the Hotel, the Mansion, the prize room, Eusine)
  "Special_HyperTrain", "Special_MintTeaPickMon", "Special_MintTeaChangeNature", "SpecialSeenMon",
  "PrintDiploma",
  -- PR 5c: Route 16, Psychic Inver
  "PickPsychicInverParty",
  -- engine/events/*.asm
  "BugContestJudging", "CheckPartyFullAfterContest", "ClearBGPalettes", "ContestReturnMons",
  "HealMachineAnim", "MapRadio", "PlayMapMusic", "PokemonCenterPC", "RandomPhoneMon",
  "RestoreMusic", "SpecialCheckPokerus", "Special_DisplayMoneyAndCoinBalance", "Special_TownMap",
  "ShowKeyItemIcon", "WarpToSpawnPoint", "Special_SurfStartStep", "UpdatePlayerSprite",
  "UpdateTimePals", "WaitSFX",
}

local names = DataRouting.specialNames(STRETCH, ENGINE)
local missing = {}
for i, name in ipairs(names) do
  if not (ENGINE[name] or Specials.HANDLERS[name] or Specials.LATER[name] or Specials.ELSEWHERE[name]
    or Specials.GONE[name]) then
    missing[#missing + 1] = STRETCH[i] .. " (" .. name .. ")"
  end
end
check(#missing == 0, "every special of the stretch has a handler or a reason: " .. table.concat(missing, ", "))
for name in pairs(Specials.HANDLERS) do
  check(not ENGINE[name] or Specials.OVERRIDES[name], name .. " is not the engine's, or is a listed override")
end

-- The handlers.
local vm = { scriptVar = 7 }
Specials.state.lastResult = "caught"
Specials.HANDLERS.CheckBattleCaughtResult(vm)
check(vm.scriptVar == 1, "CheckBattleCaughtResult after a catch")
Specials.state.lastResult = "win"
Specials.HANDLERS.CheckBattleCaughtResult(vm)
check(vm.scriptVar == 0, "and after a battle won without one")
local restarted = false
Specials.HANDLERS.RestoreMusic({ specials = { restartMapMusic = function() restarted = true end } })
check(restarted, "RestoreMusic plays the map's song again")
local dex = { pokedex = { caught = {} } }
for i = 1, 14 do dex.pokedex.caught[i] = true end
dex.pokedex.caught[99] = false
local aide = { scriptVar = 15, cartScriptVarHigh = 0, specials = { world = { game = { save = dex } } } }
Specials.HANDLERS.CountCaught(aide)
check(aide.scriptVar == 0, "CountCaught: 14 caught is short of 15")
dex.pokedex.caught[15] = true
aide.scriptVar = 15
Specials.HANDLERS.CountCaught(aide)
check(aide.scriptVar == 1, "CountCaught: 15 caught is enough")
aide.scriptVar, aide.cartScriptVarHigh = 1, 1
Specials.HANDLERS.CountCaught(aide)
check(aide.scriptVar == 0, "CountCaught reads setval16's high byte (257)")
check(aide.cartNum == 15, "and leaves the count for the text's {NUM}")
local FakeVm = {}
function FakeVm.showRaw(self, body) self.shown = body end
function FakeVm.showText(self, key) self.shown = self.text[key] end
Specials.patchNumbers(FakeVm)
local fv = { cartNum = 12, text = { aide = "caught {NUM} kinds" } }
FakeVm.showText(fv, "aide")
check(fv.shown == "caught 12 kinds" and fv.text.aide == "caught {NUM} kinds",
  "{NUM} filled in a map text, the text kept")
FakeVm.showRaw(fv, "Got {NUM}!")
check(fv.shown == "Got 12!", "and in a raw one")
fv.cartNum = nil
FakeVm.showRaw(fv, "Got {NUM}!")
check(fv.shown == "Got {NUM}!", "no number left: the marker stays")
local fades = {}
local fvm = { specials = { fade = function(kind) fades[#fades + 1] = kind end } }
Specials.HANDLERS.FadeBlackQuickly(fvm)
Specials.HANDLERS.FadeInQuickly(fvm)
Specials.HANDLERS.FadeOutPalettes(fvm)
check(fades[1] == "outBlack" and fades[2] == "inBlack" and fades[3] == "outWhite", "the fades are the engine's")
vm.scriptVar = 5
Specials.HANDLERS.GetOvercastIndex(vm)
check(vm.scriptVar == 0, "not overcast until PR 4")

-- LoseMoney.
local party = { { level = 12 }, { level = 15 }, { level = 9 } }
check(Whiteout.loss(3000, 0, party) == 8 * 15, "no badge: 8 x the highest level")
check(Whiteout.loss(3000, 1, party) == 16 * 15, "one badge: 16 x")
check(Whiteout.loss(100000, 16, party) == 120 * 15, "past eight badges: 120 x")
check(Whiteout.loss(50, 3, party) == 50, "never more than the wallet")
check(Whiteout.loss(0, 3, party) == 0, "nothing from an empty wallet")
check(Whiteout.badgeCount({ player = { badges = { ZEPHYR = true, HIVE = false }, kantoBadges = { BOULDER = true } } }) == 2,
  "the badges of both regions count")
check(Whiteout.label(0, true) == "WhiteoutText", "an empty wallet's line")
check(Whiteout.label(120, true) == "WhiteoutToTrainerText", "the trainer's")
check(Whiteout.label(120, false) == "WhiteoutToWildText", "the wild one's")
-- A stand-in line with the ROM's slots (not its wording).
local rom = { WhiteoutToTrainerText = "{PLAYER} lost.\f{PLAYER} paid\n¥{NUM}.{DONE}" }
check(Whiteout.text(rom, "WhiteoutToTrainerText", "KRIS", 120)
  == "KRIS lost.\fKRIS paid\n¥120.", "the line, filled")

-- The patches on stand-ins.
local emitted, ended = {}, nil
local Battle = { BATTLETYPE_CANLOSE = 1, lostBattle = function() return "engine" end,
  battleBadgeBoosts = function() end, badgeTypeBoost = function() end }
local CallAsm = { HANDLERS = { HalveMoney = function() end }, ALL = { HalveMoney = function() end } }
Whiteout.state.romText = rom
Whiteout.patch(Battle, CallAsm)
local save = { player = { name = "KRIS", money = 1000 }, party = party }
local b = { save = save, trainer = { lossText = "" }, battleType = 0,
  emit = function(_, ev) emitted[#emitted + 1] = ev end, endBattle = function(_, o) ended = o end,
  printWinLossText = function() emitted[#emitted + 1] = { kind = "loss-text" } end }
Battle.lostBattle(b)
check(ended == "lose" and emitted[1] and emitted[1].text:find("paid\n¥120", 1, true),
  "a lost trainer battle says what it costs")
CallAsm.ALL.HalveMoney({ game = { save = save } })
check(save.player.money == 880, "and takes it, not half")
check(Battle.lostBattle({ battleType = 1 }) == "engine", "a battle that can be lost is the engine's")
check(next(Battle.battleBadgeBoosts()) == nil and Battle.badgeTypeBoost() == false, "no badge boosts")

-- Lyra's lesson.
local CatchLesson = dofile("cart/runtime/CatchLesson.lua")
local CT = { DUDE_NAME = "DUDE", PACK = {}, begin = function(sv)
  sv.mom = sv.mom or {}; sv.mom.name = sv.player.name; sv.player.name = "DUDE"; return {} end }
CatchLesson.patch(CT, function(id) return id == "POKE_BALL" and "POKE_BALL" or id end)
local lsave = { player = { name = "KRIS" }, mom = { name = "MOM" } }
CT.begin(lsave)
check(CT.DUDE_NAME == "Lyra" and CT.PACK.POKE_BALL == 10 and CT.PACK.PREMIER_BALL == 1, "Lyra and her pack")
check(lsave.mom.name == "MOM", "Mom keeps her name")
check(CatchLesson.backPath({ graphics = { LyraBackpic = { image = "assets/generated/gfx/battle/lyra_back.png" } } },
  "cache/")
  == "cache/assets/generated/gfx/battle/lyra_back.png", "Lyra's back-pic from the cart's cache")

-- The box specials (phase 6, PR 5).
do
  local buf
  local bvm = { scriptVar = 7, setStringBuffer = function(_, v) buf = v end,
    specials = { world = { game = { save = { currentBox = 3, boxNames = {} } } } } }
  Specials.HANDLERS.CurBoxFullCheck(bvm)
  check(bvm.scriptVar == 0, "CurBoxFullCheck: the mon went to the current box")
  Specials.HANDLERS.GetCurBoxName(bvm)
  check(buf == "Box 3", "GetCurBoxName: Polished's default name (" .. tostring(buf) .. ")")
  bvm.specials.world.game.save.boxNames[3] = "Eggs"
  Specials.HANDLERS.GetCurBoxName(bvm)
  check(buf == "Eggs", "and the player's own")
end

-- The item maniacs (phase 13, PR 2).
do
  Specials.state.itemManiacs = dofile("cart/runtime/ItemManiacs.lua")
  local shown = {}
  local mvm = { scriptVar = 9, showRaw = function(_, t) shown[#shown + 1] = t end }
  local picks = { { id = "TM_WILD_CHARGE", index = 1, pocket = "TM_HM" }, { id = "S_S_TICKET", index = 2, pocket = "KEY_ITEM" },
    { id = "RARE_BONE", index = 240, pocket = "ITEM" } }
  local n = 0
  Specials.chooseItemWith(mvm, function() n = n + 1; return picks[n] end)
  check(mvm.scriptVar == 1 and n == 3, "ChooseItem: a TM and a key item refused, then the Rare Bone")
  check(#shown == 2 and shown[1] == "That item can't be\nselected.", "ItemCantBeSelectedText for each refusal")
  check(Specials.state.chosenItem == picks[3], "the chosen item is kept for the specials after it")
  Specials.HANDLERS.GetFossilManiacPrice(mvm)
  check(mvm.scriptVar == 1 and mvm.cartNum == 5000, "the fossil maniac pays 5000 for a Rare Bone")
  Specials.HANDLERS.GetGourmetManiacPrice(mvm)
  check(mvm.scriptVar == 0, "the Baker does not want it")
  local money = 100
  local world = { money = function() return money end, setMoney = function(_, _, v) money = v end }
  Specials.HANDLERS.Give_hMoneyTemp({ specials = { world = world } })
  check(money == 5100, "Give_hMoneyTemp pays it (" .. money .. ")")
  money = 998000
  Specials.HANDLERS.Give_hMoneyTemp({ specials = { world = world } })
  check(money == 999999, "up to MAX_MONEY")
  Specials.chooseItemWith(mvm, function() return nil end)
  check(mvm.scriptVar == 0, "B in the pack: FALSE")
  Specials.chooseItemWith(mvm, function() return { id = "ORAN_BERRY", index = 60, pocket = "BERRIES" } end)
  Specials.HANDLERS.GetGourmetManiacPrice(mvm)
  check(mvm.scriptVar == 1 and mvm.cartNum == 20, "the Baker pays 20 for an Oran Berry")
  Specials.chooseItemWith(mvm, function() return { id = "BIG_NUGGET", index = 1, pocket = "ITEM" } end)
  Specials.HANDLERS.GetOreManiacPrice(mvm)
  check(mvm.scriptVar == 1 and mvm.cartNum == 20000, "the ore maniac pays 20000 for a Big Nugget")
end

-- Elm's Togepi check (Special_FindThatSpeciesYourTrainerID).
do
  Specials.state.speciesByIndex = { [175] = "TOGEPI" }
  local tsave = { player = { id = 12345 }, party = { { species = "TOGEPI", otId = 999 } } }
  local tvm = { scriptVar = 175, specials = { world = { game = { save = tsave } } } }
  Specials.HANDLERS.FindThatSpeciesYourTrainerID(tvm)
  check(tvm.scriptVar == 0, "a traded Togepi does not count")
  tsave.party[2] = { species = "TOGEPI", otId = 12345 }
  tvm.scriptVar = 175
  Specials.HANDLERS.FindThatSpeciesYourTrainerID(tvm)
  check(tvm.scriptVar == 1, "the player's own does")
end

-- Lt. Surge's trash cans (VermilionGym.lua).
do
  local G = dofile("cart/runtime/VermilionGym.lua")
  local rolls = { 0x00, 0x30, 0x37 }
  local i = 0
  local c1, c2 = G.sample(function() i = i + 1; return rolls[i] end)
  check(i == 3 and c1 == 6 and c2 == 11, "a zero nibble rerolls twice; $37: can 6, then its down neighbour 11 ("
    .. tostring(c1) .. ", " .. tostring(c2) .. ")")
  c1, c2 = G.sample(function() return 0x01 end)
  check(c1 == 0 and c2 == 1, "$01: can 0 and its left neighbour, 1")
  check(G.canAt(1, 7) == 0 and G.canAt(9, 11) == 14 and G.canAt(5, 9) == 7, "the cans' numbers by cell")
  check(G.canAt(2, 7) == nil and G.canAt(1, 13) == nil, "no can off the bg_events")
  local state = { can1 = 6, can2 = 11 }
  check(not G.check(state, false, 3), "a wrong first can")
  check(G.check(state, false, 11) and state.can2 == 6, "the second can found first: the other is now second")
  check(not G.check(state, true, 11), "after the first switch, the same can again is wrong")
  check(G.check(state, true, 6), "and the other one opens the second fence")
  local full = {}
  for a = 0, 255 do
    if a % 16 ~= 0 then
      local x, y = G.sample(function() return a end)
      full[x] = true
      check(y ~= x and y >= 0 and y <= 14, "the neighbour differs from the first")
    end
  end
  local count = 0
  for _ in pairs(full) do count = count + 1 end
  check(count == 15, "every can can hold the first switch")
end

-- SnorlaxAwake (Polished's Special_SnorlaxAwake): the music alone decides.
do
  local function awake(song)
    local vm4 = { specials = { currentMusic = function() return song end } }
    Specials.HANDLERS.SnorlaxAwake(vm4)
    return vm4.scriptVar
  end
  check(awake("Music_PokeFluteChannel") == 1, "SnorlaxAwake: the Poke Flute channel wakes it")
  check(awake("Music_Route12") == 0, "SnorlaxAwake: any other song does not")
  check(awake(nil) == 0, "SnorlaxAwake: no song does not")
end

-- Special calls: Polished's condition names become Crystal's `when`.
do
  local events = { specialCalls = {
    { id = 8, call = "SPECIALCALL_MASTERBALL", condition = "ONLY_WHEN_OUTSIDE" },
    { id = 5, call = "SPECIALCALL_SSTICKET", condition = "WHEREVER_YOU_ARE" },
    { id = 1, call = "SPECIALCALL_POKERUS", condition = 16776, when = "outside" },
  } }
  check(DataRouting.specialCallWhen(events) == 2, "two rows get a when")
  check(events.specialCalls[1].when == "outside", "ONLY_WHEN_OUTSIDE reads outside")
  check(events.specialCalls[2].when == "anywhere", "WHEREVER_YOU_ARE reads anywhere")
  check(events.specialCalls[3].when == "outside", "Crystal's row stays")
  check(DataRouting.specialCallWhen(nil) == 0, "no events: nothing")
end

-- The shiny Ditto for the Red Scale (SpecialGiveShinyDitto).
check(Specials.shinyDittoOtId(0) == 0x65a6, "the Ditto's ID from ID 0")
check(Specials.shinyDittoOtId(0xa000) == 0x05a7, "the high byte's carry goes into the low byte")
local FakeMon = { PARTY_SIZE = 6, new = function(_, species, level, opts)
  return { species = species, level = level, dvs = opts.dvs, moves = opts.moves, nickname = opts.nickname } end }
local dittoSave = { party = {}, player = { id = 0 }, currentBox = 1 }
check(Specials.giveShinyDitto({ moves = { TRANSFORM = { pp = 10 } } }, FakeMon, dittoSave, nil) == 1,
  "into the party (1)")
local ditto = dittoSave.party[1]
check(ditto.species == "DITTO" and ditto.level == 5 and ditto.item == "EVERSTONE" and ditto.nickname == "Masuda",
  "Masuda, level 5, Everstone")
check(ditto.dvs.shiny and ditto.dvs.abilitySlot == 3 and ditto.dvs.attack == 15 and ditto.caught.ball == "PREMIER_BALL",
  "shiny, hidden ability, 15s, Premier Ball")
check(#ditto.moves == 1 and ditto.moves[1].id == "TRANSFORM", "Transform only")
check(dittoSave.pokedex.caught.DITTO, "caught in the Pokedex")
local fullSave = { party = { {}, {}, {}, {}, {}, {} }, player = {}, currentBox = 1 }
check(Specials.giveShinyDitto({ moves = {} }, FakeMon, fullSave, { isFull = function() return true end }) == 0,
  "nowhere with both full (0)")

-- Bill's call (BillBoxSwitchCheck): 0 only when every box is full.
local boxStub = { NUM_BOXES = 3, isFull = function(_, i) return i ~= 2 end }
check(Specials.allBoxesFull({}, boxStub) == false, "a box with room is not all full")
check(Specials.allBoxesFull({}, { NUM_BOXES = 3, isFull = function() return true end }) == true,
  "every box full is all full")
do
  local vm3 = { specials = { world = { game = { save = {} } } } }
  local Boxes = require("src.core.gen2.Boxes")
  local full = Boxes.isFull
  Boxes.isFull = function() return true end
  Specials.HANDLERS.BillBoxSwitchCheck(vm3)
  check(vm3.scriptVar == 0, "Bill's check answers 0 with the whole PC full")
  Boxes.isFull = function() return false end
  Specials.HANDLERS.BillBoxSwitchCheck(vm3)
  check(vm3.scriptVar == 1, "and 1 with room")
  Boxes.isFull = full
end

local eq = checks.eq
-- The rare-mon call (RandomPhoneRareWildMon): slots 5..7, not one of the 4 commonest.
local function slots(list)
  local out = {}
  for i, species in ipairs(list) do out[i] = { species = species } end
  return out
end
local rareGrass = { R = { slots = {
  DAY = slots({ "A", "B", "C", "D", "RARE", "B", "E" }),
  NITE = slots({ "A", "B", "C", "D", "OWL", "OWL", "OWL" }),
} } }
local pick = function(value) return function() return value end end
eq(Specials.rareWildMon(rareGrass, "R", "DAY", pick(1)), "RARE", "the fifth slot is rare")
eq(Specials.rareWildMon(rareGrass, "R", "DAY", pick(2)), nil, "a rare slot that is also common is not rare")
eq(Specials.rareWildMon(rareGrass, "R", "DARK", pick(1)), "OWL", "dark reads the night's list")
eq(Specials.rareWildMon(rareGrass, "R", "EVE", pick(1)), "RARE", "evening reads the day's list 60% of the time")
eq(Specials.rareWildMon(rareGrass, "R", "EVE", function(n) return n == 100 and 61 or 1 end), "OWL",
  "and the night's otherwise")
eq(Specials.rareWildMon(rareGrass, "NOWHERE", "DAY", pick(1)), nil, "a map with no grass has nothing")
do
  local Phone = require("src.core.gen2.Phone")
  local saved = Phone.CONTACTS[200]
  Phone.CONTACTS[200] = { map = "R" }
  local random = Specials.random
  Specials.random = pick(1)
  local shown
  local world = { tod = "DAY", encounters = { grass = rareGrass },
    landmarkName = function(_, id) return id == 7 and "ROUTE R" or nil end,
    game = { save = { pokedex = { seen = {} } },
      data = { maps = { R = { landmark = 7 } }, pokemon = { RARE = { name = "Rarey" } },
        text = { _JustSawSomeRareMonText = "rare {STRBUF} in {STRBUF}.{PROMPT}" } } } }
  local vm2 = { curPhoneCaller = 200, specials = { world = world }, showRaw = function(_, body) shown = body end }
  Specials.HANDLERS.RandomPhoneRareWildMon(vm2)
  check(vm2.scriptVar == 0 and shown == "rare Rarey in ROUTE R.{PROMPT}", "an unseen rare one is told about (0)")
  world.game.save.pokedex.seen.RARE = true
  shown = nil
  Specials.HANDLERS.RandomPhoneRareWildMon(vm2)
  check(vm2.scriptVar == 1 and shown == nil, "a seen one is not (1)")
  Specials.random = random
  Phone.CONTACTS[200] = saved
end

print(("polished_cart_specials_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
