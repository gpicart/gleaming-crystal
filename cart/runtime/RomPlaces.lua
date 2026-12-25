-- Where the texts, scripts and movements the cart changes live in the ROM,
-- by label, and the numbers of Polished's engine flags it names.
--
-- `keys`: a label's key in the cache ("bank:address").  A text without a
-- label of its own goes by the label before it and its order after it:
-- "AzaleaTown_CelebiTrigger#2" is the second text Polished wrote inside that
-- script.  `flags`: constants/engine_flags.asm, counted from 0.
--
-- The values are Polished Crystal 3.3.0's.  tools/rom_places.lua writes them
-- from the version's .sym, cache and manifest (tools/rom_tables.sh runs it
-- with the other tables); nobody types one.  To add a place, write its row
-- with an empty value (["SomeText"] = "",) and run it.
local RomPlaces = {}

RomPlaces.keys = {
  -- Annex.lua
  ["BattleTower1FContinueChallenge.ResumeChallenge#1"] = "30:40aa",
  ["BattleTower1FContinueChallenge.LeftWithoutSaving2#1"] = "30:40c2",
  ["BattleTower1FContinueChallenge.WonChallenge2#1"] = "30:410a",
  ["Script_CommitBattleTowerResult.WeHopeToServeYouAgain#1"] = "30:4139",
  ["BattleTower1FReceptionistScript.Challenge#1"] = "30:42dd",
  ["BattleTower1FReceptionistScript.Challenge#2"] = "30:42ee",
  ["Script_ReturnToBattleTowerChallenge#1"] = "30:431d",
  ["Script_BattleRoomLoop.DontBattleNextOpponent#1"] = "30:4bf9",
  -- FreeTutors.lua
  ["Text_SafariZoneNorthTutorDoubleEdge"] = "31:561f",
  ["Text_Route35NationalParkGateTutorQuestion"] = "0b:7a4d",
  ["Text_Route31TutorSleepTalk"] = "15:7226",
  ["Route40FisherScript.QuestionText"] = "1c:4d79",
  ["Text_GoldenrodGameCornerTutorPayDayQuestion"] = "1d:7b18",
  ["Text_CeladonCityTutorSwagger"] = "22:515f",
  ["Text_Route4TutorIronHead"] = "2b:6902",
  ["Text_Route4TutorAquaTail"] = "2b:6922",
  ["Text_MrPsychicsHouseTutorZenHeadbutt"] = "21:7b96",
  ["Text_CherrygroveBayTutorEarthPower"] = "35:440e",
  ["Text_ViridianCityTutorDreamEater"] = "27:5631",
  ["Text_Route46TutorRollout"] = "22:6921",
  ["MoveReminderIntroText"] = "29:67da",
  ["MoveReminderCancelText"] = "29:686b",
  ["Text_IlexForestTutorHeadbutt"] = "2a:5de2",
  ["Text_Route1617Gate2FTutorQuestion"] = "2a:4e7d",
  ["Text_GoldenrodHarborTutorHyperVoice"] = "2c:5078",
  ["GoldenrodMuseum2FTutorBatonPassText"] = "2c:5829",
  ["BattleTowerTutorTrickScript#1"] = "30:43b5",
  ["Text_MahoganyMart1FTutorQuestion"] = "32:5f2b",
  ["Text_CeladonDeptStore3FTutorCounter"] = "04:79e2",
  ["Text_YellowForestTutorSeedBomb"] = "36:4611",
  ["Text_WarmBeachShackBodySlamTutorBodySlamQuestion"] = "2d:7f08",
  ["Text_WarmBeachShackEndureTutorEndureQuestion"] = "2d:7f97",
  ["Text_SnowtopMountainInsideTutorIcyWind"] = "2d:4f20",
  ["Text_Museum2FTutorSeismicToss"] = "52:586a",
  ["Text_MountMortarB1FTutorDefenseCurl"] = "51:4458",
  ["ScaryCave1FPharmacistScript.QuestionText"] = "51:56ae",
  -- GoldenrodPeople.lua
  ["CeladonMansionManagerScript.Done#1"] = "3b:6042",
  ["CeladonMansionManagerScript.AcceptedText"] = "3b:6112",
  ["CeladonMansionManagerScript.Egg#1"] = "3b:6061",
  ["CeladonMansionManagerScript.TeaIsReadyText"] = "3b:6172",
  ["CeladonMansionManagerScript.MonLooksDifferentText"] = "3b:6195",
  ["CeladonMansionManagerScript.RefusedText"] = "3b:60f6",
  ["MrHyperScript.TextTrainWho"] = "53:7944",
  ["MrHyperScript.TextGotStronger"] = "53:794f",
  ["MrHyperScript.TextNoBottleCaps"] = "53:7920",
  -- KurtGsBall.lua
  ["AzaleaTown_CelebiTrigger"] = "1b:5ac6",
  ["KurtsHouseKurtThisBallStartedToShakeText"] = "1b:6e39",
  ["AzaleaTown_CelebiTrigger#2"] = "1b:5ae6",
  -- NoCableClub.lua
  ["CherrygrovePokeCenter1FTeacherScript#1"] = "2b:40a9",
  ["CherrygrovePokeCenter1FTeacherScript.Text2"] = "2b:40d3",
  ["GoldenrodPokecenter1FGameboyKidText"] = "27:4a81",
  -- NpcHints.lua
  ["Route48NurseText2"] = "52:7d7b",
  ["YellowForestYellowGoodbyeText"] = "36:45b2",
  ["MrFujiUseThisText"] = "61:4e29",
  ["ChuckExplainBadgeText"] = "29:611a",
  ["CeladonGymGuyText"] = "22:5c98",
  -- ObjectEventLines.lua
  ["ObjectEvent"] = "00:003e",
  -- OaksAides.lua
  ["ProfOaksAide2Script.Explain#1"] = "1c:7eb2",
  -- TreeMallet.lua
  ["IlexForestTutorHeadbuttScript"] = "2a:5993",
  -- UnownDoor.lua
  ["RuinsOfAlphResearchCenterScientist3Script.PrinterAvailable"] = "26:62d4",
  ["RuinsofAlphResearchCenterScientistInterruptedText"] = "26:6724",
  -- WideScenes.lua
  ["Movement_LyraEnters_NBT"] = "29:41eb",
  ["Movement_LyraApproaches_NBT"] = "29:41ee",
  -- YellowDojo.lua
  ["YellowText_Done"] = "21:74d1",
  ["YellowText_Greeting"] = "21:7330",
  ["YellowText_WinLoss"] = "21:74cb",
  -- YellowSpot.lua
  ["YellowForestYellowBattleScript"] = "36:427b",
  -- orange/Islanders.lua
  ["DarachMornDayText"] = "2d:7a3c",
  ["DarachNiteText"] = "2d:7a41",
  ["CaitlinMornDayText"] = "2d:7a46",
  ["CaitlinNiteScript#1"] = "2d:7a4c",
  ["DarachsBookText"] = "2d:7a51",
  ["WarmBeachHouseGrampsText"] = "2d:7d26",
  ["WarmBeachHouseGrannyText"] = "2d:7d2b",
  ["IvysHouseFaithText"] = "4d:60c1",
  ["IvysHouseCharityText"] = "4d:60cb",
  ["GenericTrainerSightseersCyandvi1.SeenText"] = "2e:6a31",
  ["GenericTrainerSightseersCyandvi1.BeatenText"] = "2e:6a3a",
  ["GenericTrainerSightseersCyandvi1#1"] = "2e:6a28",
  ["GenericTrainerSightseersCyandvi2.SeenText"] = "2e:6a54",
  ["GenericTrainerSightseersCyandvi2.BeatenText"] = "2e:6a5d",
  ["GenericTrainerSightseersCyandvi2#1"] = "2e:6a4b",
  -- the drivers (cart/tests/drivers, L.PLACE)
  ["ProfOaksAide2Script"] = "1c:7e90",
  ["IlexForestHeadbuttGuyScript"] = "2a:5980",
  ["DayCareLadyScript"] = "1d:7d62",
  ["AzaleaGymBugsyScript#1"] = "1b:6024",
  ["FalknerZephyrBadgeText"] = "26:78ab",
}

RomPlaces.flags = {
  ENGINE_GYM_LEADER_REMATCH_3 = 102, -- YellowDojo.lua
  ENGINE_RED_IN_MOUNT_SILVER = 106, -- TrainerPikachu.lua
}

-- A name that is not here is a mistake in the cart: say so at load.
for kind, rows in pairs({ keys = RomPlaces.keys, flags = RomPlaces.flags }) do
  setmetatable(rows, { __index = function(_, name)
    error(("RomPlaces.%s has no %s"):format(kind, tostring(name)), 2)
  end })
end

return RomPlaces
