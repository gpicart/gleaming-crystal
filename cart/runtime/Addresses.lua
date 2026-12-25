-- The addresses of the ROM the cart answers, by label.
--
-- Two kinds.  `ram`: bytes a script reads or writes (`readmem`, `writemem`,
-- `loadmem`) that the cart or the engine keeps somewhere else.  `routines`:
-- what a `callasm` calls, as bank * $10000 + address; the engine's callasm
-- does nothing, so the cart runs these itself.
--
-- The numbers are Polished Crystal 3.3.0's.  tools/rom_addresses.py writes
-- them from the version's .sym; nobody types one.  No other file of the cart
-- writes an address of these two kinds.
local Addresses = {}

Addresses.ram = {
  wBugContestOfficerPrize = 0xdc73,
  wCableCarGatesSceneID = 0xda2e,
  wCandyAmounts = 0xdbc8,
  wFollowInSync = 0xd9e2,
  wInverseBattleScore = 0xd0f8,
  wJackFightCount = 0xda3e, -- the first of the phone trainers' 28 (PhoneBook.lua)
  wMintTeaDislikedFlavor = 0xd1f2,
  wMintTeaLikedFlavor = 0xd1f1,
  wPlayerState = 0xd9dd,
  wStringBuffer3 = 0xd09f,
  wStringBuffer4 = 0xd0b2,
  wStringBuffer5 = 0xd0c5,
  wTempWildMonSpecies = 0xd234,
  wTimeOfDay = 0xd26f,
  wVariableSprites = 0xd7cc,
}

Addresses.routines = {
  ["CeruleanCityPrepareRoute24BridgeOverhead.thisasm"] = 0x314945, -- maps/CeruleanCity.asm
  ["CeruleanCityPrepareRoute24BridgeUnderfoot.thisasm"] = 0x31494d,
  CheckForLures = 0x755dc8, -- engine/events/lures.asm, the Great Tree of Cherrygrove Bay
  CheckVermilionGymTrashCan = 0x1d6204, -- maps/VermilionGym.asm
  CutDownTree = 0x03490a, -- Script_CutTree, AutoCutTreeScript (CutTreeAnim.lua)
  ["DayCare_MeetGrandma.GetPlayerPronouns"] = 0x1d7cf8, -- maps/DayCare.asm, Lyra's scene
  Diploma = 0x0343a7, -- maps/CeladonMansion3F.asm, the game designer
  DisableDynPalUpdates = 0x4a4d4f, -- the S.S. Aqua's captain's cabin
  ["DragonShrineTakeTestScene.CheckUsedBackDoor"] = 0x1f689c, -- maps/DragonShrine.asm
  FadeInPalettes = 0x234086, -- maps/Route36NationalParkGate.asm, after the judging
  FadeInPalettes_EnableDynNoApply = 0x234082, -- the captain's cabin
  HasCutAvailable = 0x035297, -- AskCutTreeScript
  HasRockSmash = 0x035057, -- AskRockSmashScript
  ["Kurt1.CheckHaveAnyApricorns"] = 0x1b695b, -- maps/KurtsHouse.asm
  PrepareOverworldMove = 0x034df1, -- RockSmashScript, Script_CutTree
  RockItemEncounter = 0x2e43fa, -- engine/events/treemons.asm
  RockMonEncounter = 0x2e445b,
  SampleVermilionGymTrashCans = 0x1d6199, -- maps/VermilionGym.asm
  SetBlackObjectPals = 0x000afa, -- the captain's cabin
  SetUpLureMenu = 0x755df7, -- engine/events/lures.asm
  ShowParkBallIcon = 0x044d8c, -- maps/Route35NationalParkGate.asm
  ["TrainerHouseB1FCallback.PickDailyTrainerHouseOpponent"] = 0x276226, -- maps/TrainerHouseB1F.asm
  ["TrainerHouseReceptionistScript.GetOpponentName"] = 0x2762a9,
  ["TrainerHouseReceptionistScript.LoadOpponentTrainer"] = 0x2762b9,
  ["_HiddenGrottoInitScript.StoreCurHiddenGrotto"] = 0x2f4c35, -- engine/events/std_scripts.asm
  _HiddenGrottoBackupMap = 0x2f4c3b,
}

-- A label that is not here is a mistake in the cart: say so at load.
local function strict(kind, rows)
  return setmetatable(rows, { __index = function(_, label)
    error(("Addresses.%s has no %s"):format(kind, tostring(label)), 2)
  end })
end
strict("ram", Addresses.ram)
strict("routines", Addresses.routines)

-- The address in a command's first two operands (`readmem` and its family).
function Addresses.word(cmd)
  local args = cmd and cmd.args or {}
  return (args[1] or 0) + (args[2] or 0) * 0x100
end

-- The routine a `callasm` row calls.
function Addresses.far(args)
  args = args or {}
  return (args[1] or 0) * 0x10000 + (args[2] or 0) + (args[3] or 0) * 0x100
end

-- And the other way, for the tests: the operands that call `address`.
function Addresses.operands(address)
  local low = address % 0x10000
  return { math.floor(address / 0x10000), low % 0x100, math.floor(low / 0x100) }
end

return Addresses
