-- The two stations' playlists.
--
-- Not Polished's: the lists and the titles are the cart's.  Every label is a
-- `Music_*` song of Polished 3.3.0 that phase 3 translated into the cart's
-- chip blob (Audio.lua), or one of Cap's and Laser's own battle songs
-- (audio/RivalSongs.lua), so it plays through Music.play like any map theme.
-- The ROM has no display titles; these are the cart's, at most 16
-- characters, so "♪ " and the title fit the radio card's box and the song
-- banner (18 tiles).
--
-- Left out on purpose: the jingles and fanfares (no loop point, they would
-- end at once), the engine's command labels, the tables, the radio
-- programs' own themes, and the very short loops (Music_Printer,
-- Music_Evolution).  tests/polished_cart_stations_test.lua checks every
-- label against the cache's songs.
local Playlists = {}

Playlists.TITLE_MAX = 16

Playlists.CHILL = {
  { "Music_NewBarkTown", "New Bark Town" },
  { "Music_CherrygroveCity", "Cherrygrove City" },
  { "Music_Route29", "Route 29" },
  { "Music_Route30", "Route 30" },
  { "Music_VioletCity", "Violet City" },
  { "Music_AzaleaTown", "Azalea Town" },
  { "Music_EcruteakCity", "Ecruteak City" },
  { "Music_LakeOfRage", "Lake of Rage" },
  { "Music_NationalPark", "National Park" },
  { "Music_Route36", "Route 36" },
  { "Music_Route37", "Route 37" },
  { "Music_Route26", "Route 26" },
  { "Music_Route1", "Route 1" },
  { "Music_Route3", "Route 3" },
  { "Music_Route12", "Route 12" },
  { "Music_PalletTown", "Pallet Town" },
  { "Music_LavenderTown", "Lavender Town" },
  { "Music_LavenderTownFRLG", "Lavender (FRLG)" },
  { "Music_CeladonCity", "Celadon City" },
  { "Music_VermilionCity", "Vermilion City" },
  { "Music_ViridianCity", "Viridian City" },
  { "Music_ViridianForest", "Viridian Forest" },
  { "Music_CeruleanCityHGSS", "Cerulean (HGSS)" },
  { "Music_CianwoodCityHGSS", "Cianwood (HGSS)" },
  { "Music_CinnabarIslandHGSS", "Cinnabar (HGSS)" },
  { "Music_Route47HGSS", "Route 47 (HGSS)" },
  { "Music_SafariZoneGateHGSS", "Safari Gate (HG)" },
  { "Music_Route101RSE", "Route 101 (RSE)" },
  { "Music_DewfordTownRSE", "Dewford (RSE)" },
  { "Music_EverGrandeCityRSE", "Ever Grande (E)" },
  { "Music_CableCarRSE", "Cable Car (RSE)" },
  { "Music_MeteorFallsRSE", "Meteor Falls (E)" },
  { "Music_Route203DPPt", "Route 203 (DPPt)" },
  { "Music_Route205DPPt", "Route 205 (DPPt)" },
  { "Music_Route209DPPt", "Route 209 (DPPt)" },
  { "Music_Route210DPPt", "Route 210 (DPPt)" },
  { "Music_CanalaveCityDPPt", "Canalave (DPPt)" },
  { "Music_EternaForestDPPt", "Eterna Forest" },
  { "Music_SunyshoreCityDPPt", "Sunyshore (DPPt)" },
  { "Music_Route12BW", "Route 12 (BW)" },
  { "Music_HiddenGrottoB2W2", "Hidden Grotto" },
  { "Music_MarineTubeB2W2", "Marine Tube (B2)" },
  { "Music_LaverreCityXY", "Laverre (XY)" },
  { "Music_FrostCavernXY", "Frost Cavern" },
  { "Music_PokemonLullaby", "Pokémon Lullaby" },
  { "Music_LugiasSong2000_NoIntro", "Lugia's Song" },
  { "Music_Surf", "Surf" },
  { "Music_TinTower", "Tin Tower" },
}

Playlists.BATTLE = {
  { "Music_JohtoWildBattle", "Johto Wild" },
  { "Music_JohtoWildBattleNight", "Johto Wild Night" },
  { "Music_JohtoTrainerBattle", "Johto Trainer" },
  { "Music_JohtoGymBattle", "Johto Gym" },
  { "Music_KantoWildBattle", "Kanto Wild" },
  { "Music_KantoWildBattleNight", "Kanto Wild Night" },
  { "Music_KantoTrainerBattle", "Kanto Trainer" },
  { "Music_KantoGymBattle", "Kanto Gym" },
  { "Music_RivalBattle", "Rival Battle" },
  { "Music_RivalBattleXY", "Rival (XY)" },
  { "Music_RocketBattle", "Team Rocket" },
  { "Music_ChampionBattle", "Champion Battle" },
  { "Music_ChampionBattleB2W2", "Champion (B2W2)" },
  { "Music_ChampionBattleDPPt", "Champion (DPPt)" },
  { "Music_ChampionBattleRSE", "Champion (RSE)" },
  { "Music_EliteFourBattleBW", "Elite Four (BW)" },
  { "Music_EliteFourBattleSM", "Elite Four (SM)" },
  { "Music_GymLeaderBattleBW", "Gym Leader (BW)" },
  { "Music_GymLeaderBattleDPPt", "Gym Leader (Pt)" },
  { "Music_GymLeaderBattleGo", "Gym Leader (GO)" },
  { "Music_GymLeaderBattlePrism", "Leader (Prism)" },
  { "Music_GymLeaderBattleRSE", "Gym Leader (RSE)" },
  { "Music_GymLeaderBattleSwSh", "Leader (SwSh)" },
  { "Music_GymLeaderBattleXY", "Gym Leader (XY)" },
  { "Music_TrainerBattleBW", "Trainer (BW)" },
  { "Music_TrainerBattleDPPt", "Trainer (DPPt)" },
  { "Music_TrainerBattlePrism", "Trainer (Prism)" },
  { "Music_TrainerBattleSM", "Trainer (SM)" },
  { "Music_WildBattleGo", "Wild Battle (GO)" },
  { "Music_WildBattlePrism", "Wild (Prism)" },
  { "Music_WildBattleSM", "Wild Battle (SM)" },
  { "Music_HoOhBattleHGSS", "Ho-Oh (HGSS)" },
  { "Music_LugiaBattleHGSS", "Lugia (HGSS)" },
  { "Music_SuicuneBattle", "Suicune Battle" },
  { "Music_KantoLegendBattleXY", "Kanto Legend" },
  { "Music_LegendaryBattleXY", "Legendary (XY)" },
  { "Music_MewtwoBattleStadium", "Mewtwo (Stadium)" },
  { "Music_MotherBeastBattleSM", "Mother Beast" },
  { "Music_FrontierBrainBattleRSE", "Frontier Brain" },
  { "Music_WCSBattleBW", "WCS Battle (BW)" },
  { "Music_ZinniaBattleORAS", "Zinnia (ORAS)" },
  { "Music_WallyBattleORAS", "Wally (ORAS)" },
  { "Music_FinalPokemonBW", "Final Pokémon" },
  { "Music_GleamingCapBattle", "Cap's Battle" },
  { "Music_GleamingCapChampion", "Cap, Full Team" },
  { "Music_GleamingLaserBattle", "Laser's Battle" },
  { "Music_GleamingLaserChampion", "Laser, Full Team" },
}

-- The list of a station id.
function Playlists.of(id)
  if id == "chill" then return Playlists.CHILL end
  if id == "battle" then return Playlists.BATTLE end
  return nil
end

-- The title of a label, from either list.
function Playlists.title(label)
  for _, list in ipairs({ Playlists.CHILL, Playlists.BATTLE }) do
    for _, row in ipairs(list) do
      if row[1] == label then return row[2] end
    end
  end
  return nil
end

return Playlists
