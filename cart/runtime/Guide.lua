-- The GUIDE: what Gleaming Crystal adds to Polished
-- Crystal, where it is and when it opens, one screen an entry.
--
-- Not Polished's: the cart's writing, from docs/extras.md and the phases'
-- docs.  Opened from a GUIDE row on the player's PC (the bedroom's, any
-- Center's, the house's) and from the GLEAMING options (PR 5).
--
-- Each entry names the module it describes (`module`, under cart/runtime)
-- and, where the module has one, the function that tells whether it is open
-- (`fn`, called with the save).  `when` is a condition the guide reads
-- itself: badges, the Hall of Fame, Red beaten, the house, an upgrade.  An
-- entry is marked ★ only when the save surely meets them: a mark may come
-- late, never early.  The guide shows every entry all the same, with the
-- condition in words (`opens`); EXTRAS' entries are hidden with EXTRAS Off.
-- tests/polished_cart_guide_test.lua checks every `module` and `fn` exists
-- and that every player-facing module has an entry.
--
-- The guide describes; it changes nothing and gives nothing.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Guide"):gsub("Guide$", "")

local Guide = {}

-- The categories, in the grid's order: { name, short (the card's, when the
-- name does not fit), desc (the footer's two lines under the cursor) }.
Guide.CATEGORIES = {
  { name = "Play style", desc = "The rules you pick for a game: difficulty, levels, catches." },
  { name = "Modes", desc = "Ways to play a whole game: Nuzlocke, Randomizer, runs." },
  { name = "Battles", desc = "Rivals, cups, rematches and the trainers who come looking for you." },
  { name = "Special trainers", short = "Sp. trainers",
    desc = "Strong trainers who wait off the road, one by one." },
  { name = "Legendaries", desc = "Where every legendary Pokemon waits and what brings it out." },
  { name = "Places", desc = "New islands, people, TMs, tutors and shops to find." },
  { name = "Daily", desc = "What changes every day: missions, outbreaks, the weather and gifts." },
  { name = "House", desc = "A house of your own: its rooms, upgrades and visitors." },
  { name = "Garden", desc = "The house's yard: plots, the gardener, the pen, the honey tree." },
  { name = "Pokegear", desc = "The Pokegear's AGENDA, friends' calls, radio and map." },
  { name = "Menus", desc = "DexNav, the summary, the Pokedex, records and more." },
}
Guide.TITLE = "Guide"
Guide.ENTRY = { id = "cart_guide", label = "Guide" }

-- { cat, title (16 at most), module, fn, when, extras, species, text, where,
-- opens }.  `species`: a Legendaries entry's Pokemon ("SPECIES" or
-- "SPECIES:FORM"); with all of them caught its row says "Caught".  `module`
-- may be left out in Special trainers and Legendaries, which describe
-- Polished's own events, and where `polished` marks another of them.
Guide.ENTRIES = {
  -- Play style
  { cat = "Play style", title = "Gleaming page", module = "Options",
    text = "The options sit under Gleaming in Options, on four pages: Rules, Exp., Modes and Comfort. Each row says " ..
      "what it does at the bottom of the screen.",
    where = "START, Options, then Gleaming.", opens = "Always." },
  { cat = "Play style", title = "Extras", module = "Options", fn = "extrasOn",
    text = "Switches off the extras you would meet without looking for them: Cap and Laser, the daily fights, the " ..
      "heists and Rocket teams, the house, the weekly cup, Trial Isle, the trainers' shinies, the new calls and " ..
      "the achievements' prizes. What you already have is kept.",
    where = "Gleaming options.", opens = "Always. On by default." },
  { cat = "Play style", title = "Difficulty", module = "battle.AiSharp",
    text = "Difficulty Hard and Ultra give bosses more EVs and DVs, every trainer a sharper AI, items and chosen " ..
      "moves, evolved Pokémon, some short teams a third Pokémon, legendaries an AI, and the Johto leaders " ..
      "bigger teams. On Ultra bosses come two levels over you and every trainer has three Pokémon or more.",
    where = "Gleaming options.", opens = "Always." },
  { cat = "Play style", title = "Level scaling", module = "battle.Scaling",
    text = "Level scaling makes trainers follow your party's level. Wild scaling does it for wild Pokémon. Scale " ..
      "from picks the party or the party and the boxes.",
    where = "Gleaming options.", opens = "Always." },
  { cat = "Play style", title = "Info unlocks", module = "InfoUnlocks",
    text = "Key items from the story open the detailed numbers: Bugsy's TM Radar (the TMs you lack, in the TM " ..
      "pocket: use it, or START, then Need there), Whitney's Stat Scope (IVs and EVs), Morty's " ..
      "Evo Chip (evolutions in the Pokédex), Chuck's Move Journal (Relearn), Jasmine's Nav Antenna (DexNav " ..
      "calls), Pryce's Type Prism (Hidden Power's type), Clair's Move Chip (every move in the Pokédex) and " ..
      "Elm's Nav Booster (DexNav chains). Catch rate opens once Kurt is home, and Effectiveness marks a " ..
      "species you have seen before. Info All shows everything from the start.",
    where = "Gleaming options, Comfort, Info.", opens = "Always. Story by default." },
  { cat = "Play style", title = "Level cap", module = "LevelCap",
    text = "Your Pokémon stop gaining experience at the level of the next leader's strongest Pokémon. Rare Candies " ..
      "are refused at the cap.",
    where = "Gleaming options, Level cap.", opens = "Always." },
  { cat = "Play style", title = "Exp. and catches", module = "battle.Experience",
    text = "Exp. rate lowers the experience, Exp. Share gives it to the whole party, Shiny odds raises the shiny " ..
      "chance and Catch rate shows each ball's chance in the bag.",
    where = "Gleaming options.", opens = "Always." },
  { cat = "Play style", title = "Movesets", module = "EarlyMoves",
    text = "Movesets Gleaming gives every Pokemon a level-up list of its own, made to fit its stats and role, "
      .. "all by level 65, with moves from the newer games: Feraligatr gets Liquidation at 32 and Wave Crash at 54. "
      .. "Trainers and wild Pokemon use the same lists. "
      .. "Your evolved Pokemon also learn their pre-evolutions' level-up moves, at the pre-evolution's level.",
    where = "Gleaming options, Rules.",
    opens = "Always. Gleaming by default. Polished gives Polished's learnsets back. "
      .. "A move a Pokemon is past comes back with Relearn." },
  { cat = "Play style", title = "Casual", module = "Options", fn = "casual",
    text = "For a player with little time: Mr. Hyper's brother and Mr. Efficient in Goldenrod, any Bottle Cap " ..
      "trains six stats, the house and its trainer free, the cart's prices at half and trainers pay double. Battles " ..
      "stay the same.",
    where = "Gleaming options, Modes.",
      opens = "Always. Off by default, and nothing is taken back when you turn it off." },
  { cat = "Play style", title = "Gold Cap", module = "GoldCap",
    text = "A Gold Bottle Cap Hyper Trains all six stats at once, at Celadon's Mr. Hyper or the house's trainer. A " ..
      "plain Bottle Cap trains one stat. With Casual it trains six too.",
    where = "Every weekly cup won, Completion at 75% and 100%, the first win at the summit.", opens = "Always." },
  { cat = "Play style", title = "Comforts", module = "Autosave",
    text = "Autosave, Cursor memory, Stat tags, Quick heal, Autorun, Ride music and Retry bosses change no rule. " ..
      "Each can be turned off.",
    where = "Gleaming options.", opens = "Always." },
  { cat = "Play style", title = "Free HMs", module = "FieldMoveRules",
    text = "A field move works with its badge and its HM alone, even if no Pokémon in your party can learn it. " ..
      "The first Pokémon that is not an egg uses it.",
    where = "Gleaming options, Comfort.", opens = "Always. Off by default." },
  { cat = "Play style", title = "Day length", module = "GameClock",
    text = "The game keeps a clock of its own in the save: a day lasts 72 real minutes by default, so morning, " ..
      "day, evening and night pass in one sitting. It runs while you play and stops with the game closed. " ..
      "24 minutes, 3 hours, or the PC's clock as in Polished.",
    where = "Gleaming options, Modes.", opens = "Always. 72 minutes by default." },
  { cat = "Play style", title = "Trade evolutions", module = "Evolutions",
    text = "No trade needed: Kadabra, Machoke, Graveler and Haunter evolve at level 37, and the trade items " ..
      "(King's Rock, Metal Coat, Up-Grade and the rest) are used from the bag like a stone. A real trade " ..
      "still works.",
    where = "Your party and the bag.", opens = "Always." },
  -- Modes
  { cat = "Modes", title = "Nuzlocke", module = "Nuzlocke", fn = "on",
    text = "One catch per place, dupes and shiny clauses, a nickname for every Pokémon, and a fainted Pokémon is " ..
      "gone. The house and the facilities are safe.",
    where = "The play style screen of a new game.", opens = "Chosen at New Game only." },
  { cat = "Modes", title = "Randomizer", module = "Randomizer",
    text = "Swaps species for others of a similar strength, the wild ones or every trainer's too, from a five-digit " ..
      "Seed shown on the trainer card.",
    where = "The play style screen of a new game.", opens = "Chosen at New Game only." },
  { cat = "Modes", title = "Challenges", module = "challenge.Runs",
    text = "Monotype, Solo, No Items, Hardcore or Inverse for the whole game. Entering the Hall of Fame completes it.",
    where = "The play style screen, Challenge.", opens = "Chosen at New Game only." },
  { cat = "Modes", title = "Any starter", module = "Starter",
    text = "Starter Any lets you pick any first stage of a line that evolves. Elm's three balls hold it.",
    where = "The play style screen, Starter.", opens = "Chosen at New Game only." },
  -- Battles
  { cat = "Battles", title = "Cap and Laser", module = "Rivals", extras = true,
    text = "Two new rivals. Cap meets you six times from Route 31, Laser five times from Route 33. After the first " ..
      "battle each gives you his number, and after the story he calls when a rematch waits. Walk past one and he " ..
      "catches up with you on the next town or route. Both visit the house after their last battle.",
    where = "Along the story, Johto and Kanto.", opens = "From the first badge." },
  { cat = "Battles", title = "The summit", module = "RivalsFinale", fn = "begun", extras = true,
    text = "The day after you beat Red, Cap and Laser have beaten him too. They come to your house, or call, and " ..
      "invite you to Mt. Silver's summit: two battles in a row, and a weekly rematch.",
    where = "The news, the house, Mt. Silver's top.", opens = "After Red and their last battles." },
  { cat = "Battles", title = "Weekly cup", module = "Cup", fn = "open", extras = true,
    text = "One cup a week, its rule in turn: Little, Monotype, Inverse, No Items or Rental. Three at level 50 " ..
      "against three trainers. BP, a Gold Cap for every cup won, and Results.",
    where = "The Indigo Plateau's Pokémon Center.", opens = "After the Hall of Fame." },
  { cat = "Battles", title = "The alpha", module = "Alpha", extras = true,
    text = "One route with grass has a strong wild Pokémon every day: every DV 15, its hidden ability, an item. One " ..
      "chance a day.",
    where = "A route you visited. The map shows a crown.", opens = "Always, with Extras on." },
  { cat = "Battles", title = "The wanderer", module = "Wanderer", extras = true, when = { badges = 2 },
    text = "A strong trainer waits on a route every day. Talk to them to fight, once a day. A win pays money and 3 BP.",
    where = "A route you visited. The map shows them.", opens = "From the second badge." },
  { cat = "Battles", title = "The challenger", module = "Challenger", fn = "open", extras = true,
    text = "A stranger comes for your title every day. Six evolved Pokémon that grow with your streak of defenses. " ..
      "A loss costs nothing.",
    where = "The Indigo Plateau's Pokémon Center.", opens = "After you beat Red." },
  { cat = "Battles", title = "Leader rematches", module = "LeaderRematches", fn = "open",
    text = "Each of the sixteen leaders is back in their gym and battles once a day with their Dojo team. With " ..
      "Rematch on, as often as you like.",
    where = "Every gym.", opens = "After you beat Red." },
  { cat = "Battles", title = "Rematch", module = "TrainerRematch", fn = "enabled",
    text = "Talk to a trainer you have beaten and they ask to battle again, as often as you like, with their team " ..
      "raised to yours. Money and experience every time. Leaders too, from their badge on.",
    where = "Gleaming options, Modes. Any trainer on a map, every gym and the Orange gyms.",
      opens = "Always. Off by default." },
  { cat = "Battles", title = "Rocket heists", module = "Heist", extras = true, when = { badges = 8 },
    text = "Team Rocket holds a place for three days, with its song playing: three grunts, then an executive " ..
      "who pays an item and 5 BP and gives back a stolen Pokemon. They block the way and challenge you on sight.",
    where = "The Agenda and the map say where.", opens = "Once the Radio Tower is free." },
  { cat = "Battles", title = "Battle SELECT", module = "battle.QuickItem",
    text = "SELECT on the battle menu uses again the last item you used from the bag in a battle. " ..
      "The battle menu shows which item.",
    where = "Any battle.", opens = "Always." },
  { cat = "Battles", title = "Battle INFO", module = "battle.InfoPanel",
    text = "START on the battle menu shows each Pokemon's ability, changed stats and effects, and the turns " ..
      "left of screens and weather. A foe's ability shows once it has worked.",
    where = "Any battle but the Bug Contest.", opens = "Always." },
  { cat = "Battles", title = "Pic loop", module = "battle.PicLoop",
    text = "With the classic pics, a Pokémon plays its Crystal animation again and again, with a short " ..
      "pause between moves: in battle, in its summary and in the Pokédex.",
    where = "Gleaming options, Comfort.", opens = "Always. On by default." },
  -- Special trainers (Polished's own: the scripts in maps/, read for each).
  { cat = "Special trainers", title = "Steven", when = { hof = true },
    text = "Hoenn's former Champion, who studies the old tower's stones. Its door is a groove in the rock until " ..
      "a quake opens it: the Elite Four's (with EXTRAS on) or the one all 28 Unown set off at the Ruins of " ..
      "Alph's Research Center. He battles once you have beaten the Elite Four, and gives a gift the first time.",
    where = "The Embedded Tower, west end of Route 47, beside Quiet Cave.",
    opens = "After the Elite Four. Again after each Hall of Fame entry." },
  { cat = "Special trainers", title = "Lorelei", when = { badges = 8 },
    text = "A former Elite Four ice master, deep in the Ice Path. She battles when you find her and gives a gift. " ..
      "After the Elite Four she battles once more, stronger.",
    where = "Ice Path B3F.", opens = "When you reach her." },
  { cat = "Special trainers", title = "Valerie",
    text = "Kalos's fairy Gym Leader takes a walk on Bellchime Trail in the morning. The first win gives a gift. " ..
      "She battles again on later mornings, stronger after the Elite Four and with sixteen badges.",
    where = "Bellchime Trail, Ecruteak, in the morning.", opens = "After Suicune's battle in the Tin Tower.",
    when = { caught = { "SUICUNE" } } },
  { cat = "Special trainers", title = "Rei",
    text = "The shrine maiden blesses a Pokémon or an egg, or battles you: once a day, your pick. Her team grows " ..
      "after the Elite Four and with sixteen badges.",
    where = "Ecruteak's shrine.", opens = "Once a day." },
  { cat = "Special trainers", title = "Cynthia", when = { hof = true },
    text = "Sinnoh's Champion, at the Mystri Stage past the Sinjoh Ruins. She battles once you have beaten the " ..
      "Elite Four and gives a gift. Later she waits in the Sinjoh Ruins' house.",
    where = "Through the small chamber outside the Ruins of Alph. It opens with the Elite Four (EXTRAS on) " ..
      "or all 28 Unown.",
    opens = "After the Elite Four. Again after each Hall of Fame entry." },
  { cat = "Special trainers", title = "Agatha", when = { hof = true },
    text = "The old ghost master of the Elite Four, in Lavender's Soul House. One battle, and a TM for the win.",
    where = "The Soul House, Lavender Town.", opens = "Once you reach Lavender." },
  { cat = "Special trainers", title = "Kukui", when = { hof = true },
    text = "Alola's professor, on the road to the League. He battles again after each Hall of Fame " ..
      "entry, stronger once you have beaten the Elite Four twice.",
    where = "Route 22.", opens = "Once you reach Route 22." },
  { cat = "Special trainers", title = "Bill", when = { caught = { "RAIKOU", "ENTEI", "SUICUNE" } },
    text = "Bill himself wants a battle, once you have caught the three legendary beasts. One battle.",
    where = "Bill's house on Cerulean Cape.", opens = "With Raikou, Entei and Suicune caught." },
  { cat = "Special trainers", title = "Maylene", when = { hof = true },
    text = "Sinnoh's fighting Gym Leader eats at Celadon's café. She battles again after each Hall of Fame " ..
      "entry, stronger once you have beaten the Elite Four twice.",
    where = "The café, Celadon City.", opens = "Once you reach Celadon." },
  { cat = "Special trainers", title = "Flannery", when = { hof = true },
    text = "Hoenn's fire Gym Leader rests in the Safari Zone. She battles again after each Hall of Fame entry, " ..
      "stronger once you have beaten the Elite Four twice.",
    where = "Safari Zone West's rest house.", opens = "Once you reach the Safari Zone." },
  { cat = "Special trainers", title = "Victor", when = { hof = true },
    text = "A surfer who battles only a trainer with a Pikachu that knows Surf. One battle.",
    where = "Route 19's beach house.", opens = "With a Pikachu that knows Surf in your party." },
  { cat = "Special trainers", title = "Imakuni", when = { hof = true },
    text = "An odd man in Celadon University. One battle, and a Berry for the win.",
    where = "Celadon University, a classroom.", opens = "Once you reach Celadon." },
  { cat = "Special trainers", title = "Larry", when = { hof = true },
    text = "Paldea's Normal-type Gym Leader, on Shamouti for business. He battles again after each Hall of Fame " ..
      "entry, stronger once you have beaten the Elite Four twice, and gives a gift the first time.",
    where = "The Tourist Center, Shamouti Island.", opens = "Once you can sail to the islands." },
  -- Legendaries (Polished's own events; the levels are the scripts', more
  -- with WILD SCALING).
  { cat = "Legendaries", title = "Raikou and Entei", species = { "RAIKOU", "ENTEI" }, when = { badges = 4 },
    text = "They run from the Burned Tower and roam Johto's routes. Level 40. In battle one may flee each " ..
      "turn: put it to sleep or trap it. Not caught, each comes back at 50 after the next Hall of Fame entry.",
    where = "Johto's routes.", opens = "After the Burned Tower's basement." },
  { cat = "Legendaries", title = "Suicune", species = { "SUICUNE" }, when = { badges = 8 },
    text = "Free the Radio Tower and its director gives the Clear Bell. Ring it for the sages at the Tin Tower's " ..
      "door: Suicune waits inside, level 40. Not caught, it roams Johto after the next Hall of Fame entry.",
    where = "The Tin Tower 1F, Ecruteak.", opens = "With the Clear Bell." },
  { cat = "Legendaries", title = "Ho-Oh", species = { "HO_OH" },
    when = { hof = true, caught = { "RAIKOU", "ENTEI", "SUICUNE" } },
    text = "With the three beasts caught, a sage in the Tin Tower gives the Rainbow Wing, and the way to the " ..
      "roof opens. Ho-Oh waits there, level 75. Not caught, it comes back after the next Hall of Fame entry.",
    where = "The Tin Tower's roof.", opens = "After the Elite Four, with Raikou, Entei and Suicune caught." },
  { cat = "Legendaries", title = "Lugia", module = "OrangeTreasures", species = { "LUGIA" }, when = { hof = true },
    text = "Two ways. Catch the three Kanto birds and Lawrence comes for them: beat him in the Shamouti Shrine " ..
      "Ruins for the Silver Wing, and Lugia waits in the Whirl Islands, level 75. Or bring the three Orange " ..
      "treasures to Melody in the ruins: her song calls Lugia down, once a day.",
    where = "The Whirl Islands' deepest chamber, or the Shamouti Shrine Ruins.",
    opens = "The Silver Wing, or the three treasures." },
  { cat = "Legendaries", title = "Kanto birds", species = { "ARTICUNO", "ZAPDOS", "MOLTRES" }, when = { hof = true },
    text = "Articuno in Seafoam's depths, Moltres at the bottom of Cinnabar Volcano and Zapdos by the Power " ..
      "Plant once its power is back, all at level 65. The Orange Islands' guardians give a treasure for each " ..
      "one. Not caught, they come back after the next Hall of Fame entry.",
    where = "Seafoam Islands B4F, Cinnabar Volcano B2F, Route 10.", opens = "Once you reach Kanto." },
  { cat = "Legendaries", title = "Mewtwo", species = { "MEWTWO" }, when = { hof = true },
    text = "Mewtwo waits at the bottom of Cerulean Cave, level 80. The guard at the cave's mouth leaves once " ..
      "Blue is beaten. Not caught, it comes back after the next Hall of Fame entry.",
    where = "Cerulean Cave B1F, by water.", opens = "After Blue's badge." },
  { cat = "Legendaries", title = "Mew", species = { "MEW" }, when = { hof = true },
    text = "An Old Sea Map lies in the Pokémon Mansion's basement. The Seagallop sailor reads it and sails to " ..
      "an island where Mew plays in the jungle, level 30. Not caught, it comes back after the next Hall of " ..
      "Fame entry.",
    where = "Cinnabar's mansion, then Vermilion's ferry gate.", opens = "Once you reach Cinnabar." },
  { cat = "Legendaries", title = "Celebi", module = "KurtGsBall", species = { "CELEBI" }, when = { hof = true },
    text = "Kurt gives you an old ball, the GS Ball, and the Pichu that brought it. The Ilex Forest shrine " ..
      "takes it and Celebi comes, level 30. It comes once: save first.",
    where = "Kurt's house in Azalea, then Ilex Forest.", opens = "After the Elite Four." },
  { cat = "Legendaries", title = "The shrine again", module = "Celebi", fn = "caught",
    text = "With Celebi in your party, look at the Ilex Forest shrine once more.",
    where = "Ilex Forest.", opens = "With Celebi caught." },
  { cat = "Legendaries", title = "Galarian birds", module = "NpcHints", when = { hof = true },
    species = { "ARTICUNO:GALARIAN_FORM", "ZAPDOS:GALARIAN_FORM", "MOLTRES:GALARIAN_FORM" },
    text = "Candela, Blanche and Spark meet under the Game Corner in the evening and at night. Each one beaten " ..
      "gives a lure, and the Great Tree answers it with a bird, level 65.",
    where = "Celadon's Game Corner, behind the poster. The Great Tree at Cherrygrove Bay.", opens = "Once you reach Celadon." },
  -- Places
  { cat = "Places", title = "Orange gyms", module = "OrangeGyms",
    text = "Four leaders of the Orange Islands, each with three trainers, a badge and a TM. Daily rematches after Red.",
    where = "Shamouti, Valencia and the shrines.", opens = "Once you can sail to the islands." },
  { cat = "Places", title = "Orange champion", module = "OrangeGyms",
    text = "Drake, the Orange League's champion, and two Ice trainers on the way to him. Beat his six for the " ..
      "league's trophy, on RECORDS 2 and in the trophy case. Daily rematches after Red.",
    where = "Ice Island's shrine roof.", opens = "With the four Orange badges." },
  { cat = "Places", title = "Orange treasures", module = "OrangeTreasures",
    text = "A guardian by each shrine says where his island's bird is, and gives its treasure once you have " ..
      "caught or beaten it. Melody plays the song for the three: Lugia at 75, or her Shell Bell and a Master Ball.",
    where = "The Fire, Ice and Lightning shrine roofs, and the Shrine Ruins.", opens = "Once you can sail to the islands." },
  { cat = "Places", title = "Super Fly", module = "Amelia", fn = "has",
    text = "Amelia, who gave Fly away years ago, battles you. Win and START on the Fly or Pokégear map, or a " ..
      "push past its edge, switches between Johto, Kanto and the Orange Islands, to the places you have been.",
    where = "Her house on Route 16, behind the Cut tree west of Celadon.", opens = "Once you reach Kanto." },
  { cat = "Places", title = "Trial Isle", module = "Rogue", extras = true,
    text = "A tower of ten floors with three doors each: trainers, wild Pokémon, nurses and items. Levels follow " ..
      "your party, and each room pays BP.",
    where = "The Seagallop sailor in Vermilion's ferry gate.", opens = "Once you reach Vermilion." },
  { cat = "Places", title = "Hall and Arcade", module = "Annex", extras = true,
    text = "The Battle Hall (one Pokémon, a type a battle) and the Battle Arcade (a roulette before each battle), " ..
      "with their own Brains.",
    where = "Trial Isle's annex, south of the tower.", opens = "With Trial Isle." },
  { cat = "Places", title = "Goldenrod people", module = "GoldenrodPeople",
    text = "A tea lady changes a nature and a clerk sells stones. With Casual, Mr. Hyper's brother trains every " ..
      "stat for a Bottle Cap and sells Ability Capsules and Patches, and Mr. Efficient sets EVs.",
    where = "Goldenrod City.", opens = "Always. The last two only with Casual." },
  { cat = "Places", title = "Egg-move tutor", module = "EggTutor",
    text = "The Day-Care couple's daughter teaches an egg move for ¥3,000, half with Casual. " ..
      "Stronger attacks need five and eight badges.",
    where = "The Day-Care on Route 34.", opens = "Always." },
  { cat = "Places", title = "Tree Mallet", module = "TreeMallet", fn = "has",
    text = "A key item that shakes Headbutt trees without a Pokémon that knows Headbutt."
      .. " The tree's Pokémon are the same.",
    where = "The Headbutt tutor in Ilex Forest.", opens = "Once you reach Ilex Forest." },
  { cat = "Places", title = "Cable car", module = "CableCarRide", when = { hof = true },
    text = "A cable car climbs from Route 3 to Mt. Moon Square and back, with a view that follows the hour. A " ..
      "nurse at the lower station heals your party. B skips the ride.",
    where = "Its station on Route 3, by Mt. Moon.", opens = "Once you reach Kanto." },
  { cat = "Places", title = "Aquarium", polished = true, when = { hof = true },
    text = "Two floors of tanks, each with a sign that shows its Pokémon. Some change on weekends.",
    where = "Fuchsia City.", opens = "Once you reach Fuchsia." },
  { cat = "Places", title = "Fossils", polished = true, when = { hof = true },
    text = "Two scientists bring fossils back to life. With more than one in the bag you pick which. With a full " ..
      "party the Pokémon goes to your boxes.",
    where = "Pewter's museum, and the Ruins of Alph's Research Center.",
    opens = "Once you reach Pewter. At the Ruins, with all 28 Unown and the quake they set off." },
  { cat = "Places", title = "New TMs", module = "TmPlaces",
    text = "TM76 to TM87, moves from the newer games: six on the ground, three from people, the fangs at " ..
      "Goldenrod's TM counter. The TM Radar names where.",
    where = "Johto and Kanto. The house's TM counter sells them too.", opens = "Always." },
  { cat = "Places", title = "New tutors", module = "NewTutors",
    text = "Five tutors teach Signal Beam, Vacuum Wave, Dual Chop, Draco Meteor (Dragons only) and Lava Plume. " ..
      "Free. Every move tutor wears a purple gown.",
    where = "Azalea, Cianwood, Blackthorn (two) and Cinnabar.", opens = "Always." },
  { cat = "Places", title = "Underground shop", module = "UndergroundMarket", when = { badges = 8 },
    text = "Five rare goods a day: stones, vitamins, PP Up, Rare Candy, Bottle Cap, Ability Cap. One of each.",
    where = "Goldenrod's Underground, the shops' corridor.", opens = "Once the Radio Tower is free." },
  -- Daily
  { cat = "Daily", title = "Daily missions", module = "Missions",
    text = "Three missions a day: battles, catches, eggs, steps, fishing. Each pays an item and 3 BP.",
    where = "The picture in every Pokémon Center, and the Agenda.", opens = "With the Pokegear." },
  { cat = "Daily", title = "The outbreak", module = "Outbreaks",
    text = "One route has a Pokémon that does not live there, all day. Prof. Oak's talk on the radio tells it.",
    where = "The radio, the DexNav, the Agenda.", opens = "Always." },
  { cat = "Daily", title = "Daily weather", module = "DailyWeather",
    text = "Three routes a day have rain, sun or hail, in battle too.",
    where = "The map's sign, the Agenda, the map.", opens = "Always." },
  { cat = "Daily", title = "Mystery Gift", module = "MysteryGift",
    text = "Once a day a gift: a decoration you lack, a Rare Candy, a Berry or an Ether.",
    where = "Your PC, Mystery Gift.", opens = "Always." },
  { cat = "Daily", title = "The bed", module = "Bed",
    text = "Sleep until the next morning, day, evening or night. Past midnight it is a new day. The house's bed also heals.",
    where = "Your bed at home, or the house's bed.", opens = "Always." },
  -- House
  { cat = "House", title = "Your house", module = "House", fn = "owned", extras = true, when = { badges = 4 },
    text = "A house in Cherrygrove for ¥10,000, with a bed that heals, a PC, a table and a fenced yard behind. Lyra " ..
      "calls about it. With Casual it is free.",
    where = "The estate agent, Goldenrod Dept. Store 1F.", opens = "From the fourth badge." },
  { cat = "House", title = "Decorating", module = "HouseDecor", extras = true, when = { house = true },
    text = "Lay out the room yourself: dolls, trophies, plants, posters, a carpet, the bed and the record player.",
    where = "The house's table, Decorate, or your PC there.", opens = "With the house." },
  { cat = "House", title = "Furniture", module = "HouseFurniture", extras = true, when = { house = true },
    text = "Beds to sleep in, tables to set dolls on, plants, rugs, and a TV, a fridge, shelves and pictures for " ..
      "the wall.",
    where = "The estate agent's FURNITURE row, then Decorate.", opens = "With the house." },
  { cat = "Garden", title = "The garden", module = "Garden", extras = true, when = { house = true },
    text = "Plant Berries and Apricorns. They ripen the next day. The Squirtbottle waters a plot once for one more.",
    where = "The yard, through the house's back door.", opens = "With the house." },
  { cat = "Garden", title = "Twelve plots", module = "Garden", fn = "count", extras = true,
    when = { upgrade = "garden" },
    text = "The Garden upgrade adds four plots on the garden's second row.",
    where = "The estate agent, for ¥5,000.", opens = "Five badges and the house." },
  { cat = "Garden", title = "The gardener", module = "Garden", fn = "talkGardener", extras = true,
    when = { upgrade = "gardener" },
    text = "He waters every growing plot each day. Talk to him to pick every ripe plot at once and plant them " ..
      "again with one of their own fruit.",
    where = "The yard, by the field.", opens = "Five badges, ¥5,000 at the estate agent." },
  { cat = "Garden", title = "The garden pen", module = "GardenPen", extras = true, when = { house = true },
    text = "A wild Pokémon comes to stay each morning, day and night, three at most. A new one takes the place of "
      .. "the first. Talk to one to battle it. Some are rare, more as the story goes on, with perfect DVs and a "
      .. "better shiny chance. The sign by the gate lists who may come. The estate agent sells PEN LVL 1, 2 and 3, "
      .. "each after the one before, for better chances.",
    where = "The house's yard, the fenced corner by the north fence.", opens = "With the house." },
  { cat = "Garden", title = "The honey tree", module = "HoneyTree", extras = true, when = { house = true },
    text = "Spread honey on it: the next three Pokémon to come to the pen are twice as likely to be rare. "
      .. "Sweet Honey from your bag draws any rare one. Buy a group's honey there and the rare ones are of that "
      .. "group, a new group as the story goes on. One honey at a time: a new one takes the old one's place.",
    where = "The garden pen.", opens = "With the house." },
  { cat = "House", title = "The lot", module = "HouseLot", extras = true, when = { house = true },
    text = "Four Pokémon from your boxes play in the house's yard each day. Talk to them. One of them finds something.",
    where = "The house's yard, round the field.", opens = "With the house and a boxed Pokémon." },
  { cat = "House", title = "Record player", module = "HouseMusic", extras = true, when = { upgrade = "record" },
    text = "Picks the house's music from all of the game's songs. Each plays as the cursor rests on it. A keeps it " ..
      "for the three floors.",
    where = "Set it up in the room, then A on it.", opens = "With the house, ¥2,000." },
  { cat = "House", title = "Practice dummy", module = "HouseDummy", extras = true, when = { upgrade = "dummy" },
    text = "Battle any species you have seen at your level. It never acts, shows each hit's damage and never " ..
      "faints. Nothing is counted.",
    where = "The basement, after the Dummy upgrade.", opens = "Three badges, ¥5,000." },
  { cat = "House", title = "TM counter", module = "HouseServices", fn = "has", extras = true,
    when = { upgrade = "tms" },
    text = "Every TM, no HMs, one of each. The list grows with your badges.",
    where = "The basement, after the TM Counter upgrade.", opens = "Four badges, ¥7,500." },
  { cat = "House", title = "Catalogue", module = "HouseServices", extras = true, when = { upgrade = "shop" },
    text = "What the towns' Poke Marts sell, at their prices, growing with your badges. Boutique adds stones " ..
      "and held items, Candy adds Rare Candy (three a day before the Hall of Fame) and Exp. Candies.",
    where = "The basement, after the Catalogue upgrade.", opens = "Six badges, ¥10,000." },
  { cat = "House", title = "Home trainer", module = "HouseServices", extras = true, when = { upgrade = "trainer" },
    text = "Hyper Train (a Gold Cap, or any cap with Casual), Effort, Nickname and Mint tea (a new nature), at " ..
      "their usual prices.",
    where = "The basement, after the Trainer upgrade.",
      opens = "The Hall of Fame, ¥25,000. With Casual, free with the house." },
  { cat = "House", title = "Tutor Master", module = "TutorMaster", extras = true, when = { upgrade = "tutor" },
    text = "Teaches the move tutors' moves, the five new ones too, each one open once its leader's badge is " ..
      "yours, and Egg moves. All free.",
    where = "The basement, after the Tutor Master upgrade.",
      opens = "Four badges, ¥7,500. Cheap Improvements: ¥100." },
  { cat = "House", title = "Day Care at home", module = "HouseDayCare", extras = true, when = { upgrade = "daycare" },
    text = "A second Day Care, apart from Route 34's: two places and an egg of its own, with the same rules and " ..
      "fees. The two left there walk around down there and say how they get along. Both Day Cares " ..
      "take a Pokémon from your boxes too.",
    where = "The house's second basement, down the stairs in the first basement.",
      opens = "Three badges, at the estate agent." },
  { cat = "House", title = "Visitors", module = "HouseVisitors", extras = true, when = { house = true },
    text = "Most days someone visits: Mom, Elm, Oak, Kurt and Bill bring gifts, Lyra, Cap and Laser drop by with " ..
      "an item until their last battle, then ask for one, as Silver does, and so do the leaders you beat. Who never came comes first. The " ..
      "guest book keeps them.",
    where = "Beside the house's table.", opens = "With the house." },
  { cat = "House", title = "Trophy case", module = "Trophies", extras = true, when = { house = true },
    text = "A shelf of 33 trophies, read from your save: the Records rows won once, and the counters, badges, " ..
      "Pokedex, shinies, cups and defenses from bronze to crystal. They pay nothing.",
    where = "The house's table, TROPHIES, or the Trophy Case set up in the room.", opens = "With the house." },
  { cat = "House", title = "Champion photo", module = "HouseArt", extras = true, when = { house = true },
    text = "A picture for the wall that opens the Hall of Fame's photos, each with its date. Left and right " ..
      "go from one win to another.",
    where = "The decorating mode's Pictures.", opens = "The Hall of Fame, with the house." },
  -- Pokegear
  { cat = "Pokegear", title = "Agenda", module = "ui.Agenda",
    text = "What is on, in three pages: Today, You and Week, the seven days and what each one brings. SELECT " ..
      "switches between All and To do. A on a row opens the map on its place.",
    where = "The Pokegear, right of the RADIO.", opens = "With the Pokegear." },
  { cat = "Pokegear", title = "Friends' calls", module = "Announce", extras = true,
    text = "Lyra calls once when something new opens: the missions, the house, Kanto's extras, the cup, Oak's word about Mt. Silver, the Tin Tower's sages after the beasts, Kurt's old " ..
      "ball after the Elite Four and the Ilex Forest shrine after Celebi. Laser " ..
      "calls for the wanderer, the heists and the rematches once his number is in your phone.",
    where = "Your Pokegear rings outside.", opens = "With the Pokegear." },
  { cat = "Pokegear", title = "Friends' tips", module = "Tips", extras = true,
    text = "Lyra, Cap and Laser have tips about the extras. A blue mark on their phone row means one waits: call " ..
      "them, or wait for them to ring. A tip is never told once you have found the thing yourself.",
    where = "The phone card.", opens = "With the Pokegear." },
  { cat = "Pokegear", title = "Radio stations", module = "RadioTexts",
    text = "CHILL CHANNEL, BATTLE CHANNEL and Gleaming NEWS, everywhere. A on the card skips a song.",
    where = "The radio card: 11.5, 14.5, 17.5.", opens = "With the radio card." },
  { cat = "Pokegear", title = "Map marks", module = "MapMarks",
    text = "On the map, the cursor moves square by square and names the route or town under it. START picks " ..
      "among a square's places. A place you have been to reads its trainers beaten and item balls taken. " ..
      "Icons mark the day's events, and SELECT lists them.",
    where = "The Pokegear's map.", opens = "With the map card." },
  -- Menus
  { cat = "Menus", title = "DexNav", module = "DexNav",
    text = "The whole map on one screen: a line per way of meeting, the species caught and not, SELECT for the time " ..
      "of day, A for a species' card and A again to call. A chain improves a species you battle again and again.",
    where = "START, under the Pokedex.", opens = "With the Pokedex." },
  { cat = "Menus", title = "Can-evolve mark", module = "Evolutions",
    text = "A small arrow beside a Pokémon in the party and on its summary says it can evolve now.",
    where = "The party list and the summary.", opens = "Always." },
  { cat = "Menus", title = "Summary to Dex", module = "ui.Summary",
    text = "START on a Pokémon's summary opens its Pokédex entry on the Moves tab. B comes back.",
    where = "A Pokémon's summary, START.", opens = "With the Pokédex." },
  { cat = "Menus", title = "Relearn", module = "Relearn",
    text = "A Pokémon relearns a move it forgot, free.",
    where = "The party menu.", opens = "With Chuck's Move Journal, or Info All." },
  { cat = "Menus", title = "Summary IV/EV", module = "battle.Stats",
    text = "The summary's Stats tab shows each stat's IV and EV, and the EV total.",
    where = "A Pokémon's summary, the Stats tab.", opens = "With Whitney's Stat Scope, or Info All." },
  { cat = "Menus", title = "Pokedex pages", module = "ui.DexEvolution",
    text = "A Pokedex entry has a Moves page with the level-up moves and an Evolution page with the whole line, " ..
      "how each stage evolves and how many you met. Morty's Evo Chip shows the conditions, Clair's Move " ..
      "Chip every move.",
    where = "A Pokedex entry, between Stats and Area. Left and right turn the pages.", opens = "With the Pokedex." },
  { cat = "Menus", title = "Sorting the bag", module = "ui.PackSort",
    text = "START in the bag sorts a pocket by name, quantity or type, or shows the bag as a grid of icons (View).",
    where = "The bag, START.", opens = "Always." },
  { cat = "Menus", title = "Records", module = "Records",
    text = "Two pages of achievements and counters on the trainer card, with the Nuzlocke's memorial.",
    where = "The trainer card, after the badges.", opens = "Always." },
  { cat = "Menus", title = "Completion", module = "Completion",
    text = "How much of the game you have done, as a percentage, with a row per part: Pokedex, badges, trainers, " ..
      "items, decorations, records, facilities and the story's ends.",
    where = "The trainer card's last page.", opens = "Always." },
  { cat = "Menus", title = "Completion gifts", module = "CompletionPrizes",
    text = "Each row of Completion pays its own prizes as it fills, and Prof. Elm calls to give them: stones and " ..
      "Master Balls for the Pokedex and the badges, PP Ups for the trainers and more. At 100% of the " ..
      "total, a star on your card.",
    where = "Prof. Elm's call, the star in his lab.", opens = "Always." },
  { cat = "Menus", title = "Achievements", module = "Achievements",
    text = "Six counters pay small sets at fixed steps, right after the battle or the hatch:"
      .. " balls for wild knock-outs, Apricorn balls for catches, potions and heals for trainer wins,"
      .. " breeding items for eggs, Bottle Caps for alphas, Repels for steps."
      .. " The Counters page shows the next step. Only with EXTRAS on.",
    where = "Anywhere, by themselves.", opens = "With EXTRAS on." },
}

local function badges(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

local function moduleOf(name)
  local ok, m = pcall(require, ROOT .. name)
  return ok and type(m) == "table" and m or nil
end

-- Whether every Pokemon of `list` ("SPECIES" or "SPECIES:FORM") is caught:
-- the Pokedex's flag, the DexNav's record for a form.
function Guide.caught(save, list)
  if type(list) ~= "table" or #list == 0 then return false end
  local DexNav = moduleOf("DexNav")
  for _, name in ipairs(list) do
    local species, form = tostring(name):match("^([^:]+):?(.*)$")
    if form == "" then form = nil end
    local ok, got = pcall(function()
      if DexNav and DexNav.isCaught then return DexNav.isCaught(save, species, form) end
      local dex = type(save) == "table" and save.pokedex
      return not form and type(dex) == "table" and type(dex.caught) == "table" and dex.caught[species] == true
    end)
    if not (ok and got) then return false end
  end
  return true
end

-- Whether the save surely meets `when`.
function Guide.meets(save, when, ctx)
  if not when then return true end
  ctx = ctx or {}
  if when.badges and (ctx.badges or badges(save)) < when.badges then return false end
  local House = moduleOf("House")
  if when.house and not (House and House.owned(save)) then return false end
  if when.upgrade then
    local S = moduleOf("HouseServices")
    if not (S and S.has(save, when.upgrade)) then return false end
  end
  if when.caught and not Guide.caught(save, when.caught) then return false end
  if when.hof then
    local hof = ctx.hof
    if hof == nil then hof = require(ROOT .. "DailyObjects").hofEntered(save) end
    if not hof then return false end
  end
  return true
end

-- Whether the entry is marked: its `when` met and, for an `fn` that answers
-- a boolean, true.
function Guide.marked(entry, save, ctx)
  if not Guide.meets(save, entry.when, ctx) then return false end
  if entry.fn and entry.fn ~= "count" and entry.fn ~= "has" then
    local m = moduleOf(entry.module)
    local f = m and m[entry.fn]
    if type(f) ~= "function" then return false end
    local ok, v = pcall(f, save)
    return ok and v and true or false
  end
  return true
end

-- The categories for `save`, in order, each with its entries:
-- { name, short, desc, count, rows = { { entry = e, mark = bool, caught } } }.  A
-- category with no entry for the save (House and Garden with EXTRAS Off) is
-- left out.  `extras`: EXTRAS on.
function Guide.categories(save, extras, ctx)
  local out = {}
  for _, cat in ipairs(Guide.CATEGORIES) do
    local rows = {}
    for _, e in ipairs(Guide.ENTRIES) do
      if e.cat == cat.name and (extras or not e.extras) then
        rows[#rows + 1] = { entry = e, mark = Guide.marked(e, save, ctx),
          caught = e.species and Guide.caught(save, e.species) or nil }
      end
    end
    if #rows > 0 then
      out[#out + 1] = { name = cat.name, short = cat.short, desc = cat.desc, count = #rows, rows = rows }
    end
  end
  return out
end

-- Words into lines of at most `width`.
function Guide.wrap(text, width)
  width = width or 16
  local lines, line = {}, ""
  for word in tostring(text or ""):gmatch("%S+") do
    if line == "" then
      line = word
    elseif #line + 1 + #word <= width then
      line = line .. " " .. word
    else
      lines[#lines + 1] = line
      line = word
    end
  end
  if line ~= "" then lines[#lines + 1] = line end
  return lines
end

-- An entry's page: its text, then where and when, as lines.
function Guide.page(entry, width)
  local out = {}
  for _, l in ipairs(Guide.wrap(entry.text, width)) do out[#out + 1] = l end
  out[#out + 1] = ""
  for _, l in ipairs(Guide.wrap("Where: " .. entry.where, width)) do out[#out + 1] = l end
  for _, l in ipairs(Guide.wrap("Opens: " .. entry.opens, width)) do out[#out + 1] = l end
  return out
end

-- The PC's rows with the GUIDE added before TURN OFF (or last).
function Guide.pcRows(entries)
  local out, placed = {}, false
  for _, e in ipairs(entries or {}) do
    if e.id == Guide.ENTRY.id then return entries end
    if e.id == "turnoff" and not placed then
      out[#out + 1] = Guide.ENTRY
      placed = true
    end
    out[#out + 1] = e
  end
  if not placed then out[#out + 1] = Guide.ENTRY end
  return out
end

Guide.state = {}

-- Opens the guide's screen over `game`; `onClose()` after B.
function Guide.open(game, cache, onClose)
  if not (game and game.stack and cache) then return false end
  local UI = require(ROOT .. "ui.Guide")
  Guide.state.ctx = Guide.state.ctx or require(ROOT .. "ui.Party").context(cache)
  local save = game.save
  local Options = moduleOf("Options")
  local extras = not Options or Options.extrasOn(save)
  local screen
  screen = UI.new(Guide.state.ctx, game, {
    categories = Guide.categories(save, extras),
    onClose = function()
      if game.stack:top() == screen then game.stack:pop() end
      Guide.state.screen = nil
      if onClose then onClose() end
    end,
  })
  Guide.state.screen = screen
  game.stack:push(screen)
  return true
end

function Guide.apply(mod, Log, cache)
  Guide.state.cache = cache
  mod.hooks:wrap("ui.pc.items", function(nextFn, game, entries)
    return Guide.pcRows(nextFn(game, entries))
  end, HookOrder.of("ui.pc.items", "Guide"))
  local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
  local choose = Patch.original(ItemPcMenu, "choose")
  Patch.wrap(ItemPcMenu, "choose", function(self, ...)
    local entry = self.entries and self.entries[self.index]
    if not (entry and entry.id == Guide.ENTRY.id) then return choose(self, ...) end
    Guide.open(self.game, cache)
    return nil
  end)
  if Log then Log.say("guide: %d entries in %d categories", #Guide.ENTRIES, #Guide.CATEGORIES) end
  return true
end

return Guide
