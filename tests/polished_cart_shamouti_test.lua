-- Phase 14, PR 2: the Seagallop and Shamouti.  RegionCheck on Polished's
-- landmarks and what reads it (the battle songs, the bike's, the Centers'
-- floors), and the trendy phrase's default.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Region = require("cart.runtime.Region")
local Islands = require("cart.runtime.Islands")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- RegionCheck: Johto below Pallet Town, Kanto up to Shamouti Island.
Region.init({ "SPECIAL", "NEW_BARK_TOWN", "SNOWTOP_MOUNTAIN", "PALLET_TOWN", "VERMILION_CITY",
  "SHAMOUTI_ISLAND", "FARAWAY_ISLAND" })
eq(Region.KANTO, 3, "Pallet Town's index")
eq(Region.ORANGE, 5, "Shamouti Island's index")
eq(Region.SNOWTOP, 2, "Snowtop Mountain's index")
eq(Region.of(1), "johto", "New Bark")
eq(Region.of("PALLET_TOWN"), "kanto", "Pallet Town by name")
eq(Region.of(4), "kanto", "Vermilion")
eq(Region.of("SHAMOUTI_ISLAND"), "orange", "Shamouti")
eq(Region.of(6), "orange", "Faraway Island")
eq(Region.of(nil), "johto", "no landmark")

-- PlayBattleMusic.
local function song(ctx) return Region.battleSong(ctx) end
eq(song({ region = "orange" }), "Music_WildBattleSM", "a wild mon in the islands")
eq(song({ region = "orange", nite = true }), "Music_WildBattleSM", "and at night")
eq(song({ region = "kanto", nite = true }), "Music_KantoWildBattleNight", "Kanto's at night")
eq(song({ region = "johto" }), "Music_JohtoWildBattle", "Johto's by day")
eq(song({ region = "orange", species = "ZAPDOS" }), "Music_KantoLegendBattleXY", "a legendary before the region")
eq(song({ region = "kanto", safari = true }), "Music_WildBattleGo", "the Safari Game")
eq(song({ region = "orange", class = "SWIMMERF" }), "Music_TrainerBattleSM", "an island trainer")
eq(song({ region = "kanto", class = "SWIMMERF" }), "Music_KantoTrainerBattle", "a Kanto trainer")
eq(song({ region = "johto", class = "YOUNGSTER" }), "Music_JohtoTrainerBattle", "a Johto trainer")
eq(song({ region = "orange", class = "LAWRENCE" }), "Music_ZinniaBattleORAS", "Lawrence's own")
eq(song({ class = "RIVAL2", member = "RIVAL24" }), "Music_ChampionBattle", "the rival at the League")
eq(song({ class = "RIVAL2", member = "RIVAL23" }), "Music_RivalBattle", "the rival before")
eq(song({ class = "GIOVANNI", member = "GIOVANNI1" }), "Music_MotherBeastBattleSM", "Giovanni's Armored Mewtwo")
eq(song({ class = "GIOVANNI", member = "GIOVANNI2" }), "Music_RocketBattle", "Giovanni otherwise")
eq(song({ class = "BROCK" }), "Music_KantoGymBattle", "a Kanto leader")
eq(song({ class = "FALKNER", region = "kanto" }), "Music_JohtoGymBattle", "a Johto leader anywhere")
eq(song({ class = "SWIMMERF", tower = true, region = "orange" }), "Music_TrainerBattleBW", "the Battle Tower")
eq(song({ class = "TOWERTYCOON", tower = true }), "Music_FrontierBrainBattleRSE", "the class before the tower")

-- .get_bike_music.
eq(Region.bikeSong("kanto"), "Music_BicycleRB", "Kanto's bike")
eq(Region.bikeSong("orange"), "Music_BicycleRSE", "the islands' bike")
eq(Region.bikeSong("johto"), "Music_Bicycle", "Johto's bike")

-- GetPlayerStateMusic.
eq(Region.surfSong("kanto"), "Music_SurfingRBY", "Kanto's surf")
eq(Region.surfSong("orange"), "Music_SurfRSE", "the islands' surf")
eq(Region.surfSong("johto"), "Music_Surf", "Johto's surf")

-- PokeCenterSpecialCase: slot 7 from 4 (Kanto), 6 (Snowtop), 2 (Johto).
local seven = { "p1", "p2", "p3", "p4", "p5", "p6", "p7" }
eq(Region.pokeCenterSeven(seven, "kanto")[7], "p4", "Kanto's floor is the water's")
eq(Region.pokeCenterSeven(seven, "johto", true)[7], "p6", "Snowtop's is brown")
eq(Region.pokeCenterSeven(seven, "johto")[7], "p2", "Johto's is red")
eq(Region.pokeCenterSeven(seven, "orange"), seven, "the islands' unchanged")
eq(seven[7], "p7", "the palettes themselves untouched")

-- The trendy phrase: InitName's "Nothing" for an empty entry.
eq(Islands.phrase("Crys"), "Crys", "a phrase kept")
eq(Islands.phrase(""), "Nothing", "an empty entry")
eq(Islands.phrase("   "), "Nothing", "only spaces")
eq(Islands.phrase(nil), "Nothing", "the screen cancelled")
eq(Islands.current({}), "Nothing", "no phrase yet")
eq(Islands.current({ trendyPhrase = "Crys" }), "Crys", "the phrase kept in the save")

-- CheckTrainerClass: a class-0 trainer's script without its battle.
local seen = {
  { op = "opentext" }, { op = "trainertext", index = 0 }, { op = "loadtemptrainer" },
  { op = "startbattle" }, { op = "reloadmapafterbattle" },
  { op = "trainerflagaction", action = 1 }, { op = "scripttalkafter" },
}
local talker = Islands.withoutBattle(seen)
local ops = {}
for _, c in ipairs(talker) do ops[#ops + 1] = c.op end
eq(table.concat(ops, ","), "opentext,trainertext,loadtemptrainer,trainerflagaction,scripttalkafter",
  "the talker's script: the text and the flag, no battle")
eq(#seen, 7, "the engine's script untouched")

print(("polished_cart_shamouti_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
