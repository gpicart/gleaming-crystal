# Plan: candies, trophies, photos, a gardener and more guests for the house

This plan comes from a brainstorm on 2026-11-26 (thread "Extend the house and its shop"). At 07:52 UTC I asked for an upgrade so the house's clerk also sells candies, and for other ideas for the house and its people; at 07:54 UTC I added that the guest book shows only Mom until late in the game. At 08:01 UTC I answered the brainstorm point by point. At 08:06 UTC I approved the plan and added that the draw should favour the people who have not visited yet (decision 18). Every change made while coding goes in "Changes while coding" at the end.

The work is six PRs, each one playable on its own. There are no players yet, so nothing here keeps old saves working.

The plan is written on `main` at b90d817, engine gen1recomp v0.4.7.

## What was checked before planning

- **Rare Candy today**: the Underground market at ¥4,800 (one a day, and only on the days it is among the day's five goods), the BP marts at 16 BP, the Blue Card at 4 points, and gifts (Elm one visit in five, the visitors' first wins, missions, heists, COMPLETION). `LevelCap.lua` already stops the Rare Candy and the Candy Jar at the cap.
- **Exp. Candies** (XS to XL) live in the Candy Jar (`CandyJar.lua`, `save.polishedCandies`, 99 of each at most). The Underground's candy man gives the jar and sells them through `MARTTYPE_EXP_CANDY` at the ROM's prices.
- **The catalogue clerk** (`HouseServices.lua`): upgrade `shop`, six badges, ¥30,000. `SHOP_ROWS` gives the Recovery, Poké Balls and Other rows; each opens the standard mart with that list. The basement trainer's six-row menu already touches the text box's border, so a longer menu needs a list that scrolls (`ui/ApricornMenu.lua` is one).
- **The upgrades** (`Services.UPGRADES`, `Services.ORDER`): record player, dummy, Day Care, garden, catalogue, TM counter, trainer, Tutor Master. Each has a badge count or the Hall of Fame, and a price; CHEAP IMPROVEMENTS and CASUAL lower it.
- **The stone clerk** (`GoldenrodPeople.STONES`, mart 200): nine stones at ¥3,000 in Goldenrod's Dept. Store. The marts' held items come with the Shops extra: the type items from one badge, Leftovers and six more from three, the Choice items and five more from six.
- **The achievements** (`Achievements.lua`) already have tiers on six counters (trainers, wild KOs, caught, hatched, alphas, steps) and pay items once per tier. `Counters.LIST` has eleven counters; `Records.LIST` and `Records.LIST2` have twenty-four marks (Champion, Badges, Red, the facilities, the challenges, the summit...). All of it is computed from the save, so a trophy screen needs no new counting.
- **The Hall of Fame** (`ui/HallView.lua`): the PC's viewer already opens each team on a photo (the party round the player, the name, the play time, the badges and the Pokédex count) and walks the teams. `Core.buildParty` is wrapped to keep the player's data on the entry (`cartPlayer`). No date is stored.
- **The garden** (`Garden.lua`): eight plots, twelve with the GARDEN upgrade. A plot is ripe the day after planting and waits; it gives 3 to 5, one more if watered. Picking and planting are one plot at a time.
- **The visitors** (`HouseVisitors.lua`): one a day, nobody one day in four, never the same as yesterday, drawn evenly from the pool. The pool is Mom (from the purchase), Elm (the Hall of Fame), Silver (after Mt. Moon), and Lyra, Cap and Laser (after their last battle). The house is sold from four badges, so for most of the game the pool is Mom alone. A fighter's team is raised so its highest level is my highest; the battle can be lost; a win pays the class's money and 3 BP, and the first win a decoration.
- **The leaders' rematches** (`LeaderRematches.lua`): after Red each leader fights again in their gym with their second roster (`FALKNER 2`...); with the REMATCH option, before Red, with the first roster raised to the party.
- **Not checked:** which Exp. Candy sizes the candy man's mart lists and at what price; whether the catalogue's stock already lets the Shops extra's held items through; how many teams the engine's Hall of Fame keeps. The coding thread reads these first.

## Starting decisions

### The clerk

1. **CANDY, a new upgrade**: seven badges, ¥30,000, and it needs the catalogue clerk. It adds a **Candy** row to the clerk: Rare Candy at ¥4,800 (the Underground market's price) and the Exp. Candies at the candy man's prices. If I have no Candy Jar the clerk hands me one the first time.
2. **Rare Candy has a daily stock before the Hall of Fame: three a day.** After the Hall of Fame it is unlimited. Exp. Candies are never limited. I said seven badges because the Underground sells it anyway, but the Underground sells one on some days; an unlimited row at seven badges would be a different thing, with LEVEL CAP and LEVEL SCALING both off by default. Three a day is already more than the Underground gives. I approved this with the plan.
3. **BOUTIQUE, a second new upgrade**: six badges, ¥30,000, and it needs the catalogue clerk. It adds two rows: **Stones** (the stone clerk's nine, ¥3,000) and **Held items** (the Shops extra's items, each from the badge count at which the marts sell it, at the same prices).
4. **The clerk's menu becomes a list that scrolls**, since it can now have six rows and Cancel.

### The gardener

5. **GARDENER, a new upgrade**: five badges, ¥20,000, and it needs the house only. A person stands in the yard by the field.
6. **He does the round, not the growing.** Each day he waters every growing plot. Talking to him picks every ripe plot at once into the bag (the Apricorn Box for Apricorns; what does not fit stays on the tree) and, if I say yes, plants each picked plot again with one of its own fruit. A plot still gives one harvest per planting and still waits when ripe, so days away do not pile up: he saves the twelve presses, not the visit.

### The trophy case

7. **A piece of the room, free with the house**: a wall piece, TROPHY CASE, set up in the decorating mode like the bookcase. A on it opens the case; the table's menu also gets a TROPHIES row, so the screen is there with the piece put away.
8. **The screen is a drawn shelf**: wooden boards, four trophies to a board, three boards to a page, a cursor that moves over them, and pages left and right. A trophy not won yet is a dark silhouette. The line under the shelf names the trophy under the cursor, says what it is for and, for one with tiers, how far the next tier is ("137/250"). The bar counts the trophies won.
9. **Two kinds of trophy.** *Marks* are won once: every row of RECORDS and RECORDS 2 (Champion, Red, the summit, each facility, each challenge, Chain 50...). *Counters* have tiers and the trophy changes colour as the harder ones fall: bronze, silver, gold, platinum and, for the last tier, crystal. The tiered ones are the six counters the achievements already have, with the same numbers, plus Badges (8, 16, 20 with the Orange ones), Pokédex, Shinies, Cups and Defenses with tiers of their own.
10. **A trophy pays nothing.** The achievements keep their items and COMPLETION its prizes; the case only shows. Everything is read from the save, so a save that already did things opens the case with them on the shelf.

### The champion's photos

11. **A wall picture, CHAMPION PHOTO, given at the first Hall of Fame** (it arrives at the house like a visitor's decoration). A on it opens the Hall of Fame's photo of the latest team; left and right go from one win to the next; A walks that team's Pokémon, as the PC's viewer does.
12. **Each photo carries its date**: the real day of the induction, kept on the entry with the player's data, written under the play time. The PC's viewer shows it too.

### The guests

13. **Elm comes from the day the house is mine.** Before the Hall of Fame he brings a PP Up, an Ether or five of a rarer Berry; from the Hall of Fame on, what he brings today.
14. **Lyra, Cap and Laser come as friends before their last battle**: Lyra from the purchase, Cap and Laser from their first battle. They do not fight; they talk about where my journey is and leave an item with a line of their own that says why. Laser leaves something to get stronger with ("Take this. Maybe then you'll keep up with me."): a vitamin, or an X item early on. Cap leaves something for the road: a PP Up, an Exp. Candy, Revives. Lyra leaves something for catching and caring: balls, Sweet Honey, a rarer Berry. What they leave grows with my badges. After their last battle they ask for a battle, as today. Silver still comes only after Mt. Moon.
15. **Kurt** comes once he is back from the Slowpoke Well and brings three Apricorn balls of one kind and three Apricorns of another, since one ball is little next to the garden. **Bill** comes once I have met him in Ecruteak and brings an evolution stone.
16. **Prof. Oak** comes once I have met him. He rates the Pokédex at home and leaves balls to help fill it, better ones as the rating goes up: five Poké Balls, then Great, Ultra, and at the top ratings two of a rare ball as well.
17. **Every leader I have beaten comes**, the sixteen of Johto and Kanto, each from their badge. A leader asks for a friendly battle: their first roster before Red and their second after, raised like the other fighters', lost without blacking out. A win pays 3 BP and no money, and there is no first-win decoration: sixteen more of those would empty the Mystery Gift's list.
18. **The draw is by group, then by person**, so thirty people do not push Mom out: family and professors (Mom, Elm, Oak), friends (Lyra, Kurt, Bill), rivals (Silver, Cap, Laser), leaders. A group with nobody unlocked is skipped. Whoever has never visited goes first: while a group has people with no visit in the guest book, the day's person is drawn among them, and a group that has such people is drawn before one that has none. Once everybody unlocked has come, the draw is even again. Still one visitor a day, never yesterday's, and nobody one day in four.
19. **The guest book counts out of the total** ("7/31 guests") and keeps a card per person; the leaders get the wins and losses pills.

## The PRs

**PR 1: the clerk's new rows.** The CANDY and BOUTIQUE upgrades, the Candy, Stones and Held items rows, the Rare Candy's daily stock (in `save.gleamingDaily`), the jar handed over, the menu as a scrolling list. Tests: unit (the rows by upgrade and badges, the stock before and after the Hall of Fame, the prices) and the services driver extended.

**PR 2: the gardener.** The upgrade, the person in the yard, the daily watering, pick all and plant again. Tests: unit (a full bag, the Apricorn Box, replanting takes one fruit, no second harvest without a new day) and a driver in the yard.

**PR 3: the early guests.** Elm from the purchase, the friendly visits with their items and lines, Kurt, Bill and Oak, the draw by group, the guest book's count. Tests: unit (the pool at each point of the story, the draw and its first-visit rule, each gift by badges) and the visitors driver extended.

**PR 4: the leaders as guests.** The sixteen leaders, their rosters and raise, the friendly battle and its 3 BP, their lines. Tests: unit (the pool by badges, the roster before and after Red) and a driver that fights one and loses to another.

**PR 5: the trophy case.** The trophy table (marks and tiers), the shelf screen, the wall piece and its 3D shape, the table's TROPHIES row. Tests: unit (every trophy's state from a save, the tiers' colours, an empty save) and a driver with shots of an empty and a full case in 2D and 3D.

**PR 6: the champion's photos.** The date on the entry, the wall picture and its gift, the viewer from the picture, the date in the PC's viewer. Tests: unit (the date kept, the order of the photos) and a driver through two Hall of Fame entries.

Each PR also brings its part of extras.md, the GUIDE, economy.md and a CHANGELOG line.

## Open points

- **Trophy art**: one trophy drawn once and recoloured per tier, with a small emblem per trophy. I will see shots of the shelf before PR 5 merges.
- **The leaders' lines**: sixteen short sets (ask, later, win, loss, after). I will read them on PR 4.
- **The gardener's and the new guests' sprites**: Polished's own sheets; the coding thread picks and shows them.

## Changes while coding

- **The three facts not checked** (PR 1): the candy man's mart lists all five Exp. Candies, XS ¥100, S ¥800, M ¥3,000, L ¥10,000, XL ¥30,000 (ExpCandyShopData). The catalogue does not let the held items through: the marts sell them only on DIFFICULTY Hard and Ultra (`battle/challenge/Marts.lua`), and the clerk's mart is not one of the ROM's, so the HELD ITEMS row is BOUTIQUE's own, on every difficulty. The engine's Hall of Fame keeps the 30 newest teams (`HallOfFame.NUM_TEAMS`), so the champion's photos (PR 6) go back 30 wins.
- **OTHER grows with the badges** (2026-11-26 08:12 UTC, I said the row did not scale): the catalogue also reads Goldenrod Dept. Store's 3rd floor from two badges (every X item, Dire Hit, Guard Spec), and Goldenrod Harbor from six (Ether and Elixir, in RECOVERY).
- **More held items** (08:20 UTC, I said the row had far fewer than the game): besides Hard's tiers, the other money marts' held items, from the badges at which each is reached: the Harbor's Mirror Herb and Destiny Knot at six, Mahogany's Air Balloon, Quick Claw and King's Rock at seven, Shamouti's herbs, weather rocks and Light Clay at eight. The BP marts' items stay theirs.
- **Max Elixir and Max Ether after the Hall of Fame** (09:12 UTC, I asked for rare items later on): Max Revive is already in RECOVERY from eight badges (Celadon's 2F list), Full Restore too (the Plateau's); no mart sells Max Elixir (Blue Card points only) or Max Ether for money, so both join RECOVERY from the Hall of Fame (`Services.AFTER_HOF`), at the ROM's ¥4,500 and ¥2,000, unlimited. PP Up and PP Max stay BP, Blue Card and Underground prizes.
- **A longer welcome** (08:20 UTC): the clerk says where his stock comes from and that it grows with the badges.
- **The scrolling menu** is a menu of the cart's (`ui/ScrollMenu.lua`), used only past five labels, so the catalogue alone keeps the engine's menu.
- **The gardener** (PR 2) is Polished's SPRITE_GRAMPS, standing at (8, 11) on the grass west of the field's top row, facing it. His watering is counted, not done: a plot grows only on the day it is planted, so a plot planted on or after the first day the yard was loaded with him hired (`save.gleamingHouse.gardenerDay`) counts as watered. The Squirtbottle no longer asks on those plots.
- **The early guests** (PR 3). Kurt comes after EVENT_CLEARED_SLOWPOKE_WELL (49), Bill after his intro in Ecruteak's Pokémon Center (event 83, read off the ROM), and Oak once the Pokédex is had (`save.pokedexReceived`). Oak's tiers by caught count: Poké Balls under 35, Great under 80, Ultra under 155, then Ultra plus two of Dream, Quick or Dusk. The "rarer Berry" is one of Liechi, Ganlon, Salac, Petaya, Apicot, Kee and Figy. In a draw among people who never visited, only the groups that still have such people are drawn from.
- **The trophy case** (PR 5). The look is the mock I approved on 2026-11-26, after asking for each trophy to look like what it is for (the Pokédex a Poké Ball, and so on): 32 figures of their own (`ui/TrophyFigures.lua`), a mark in gold, a tier in its colour. Badges, Pokédex and Shinies are RECORDS rows but tiered trophies here, so there are 21 marks and 11 tiers. The Pokédex's last tier is every species. The wall piece TROPHY CASE and its 3D shape are left for a later PR; the table's TROPHIES row opens the case.
- **The champion's photos and the case's piece** (PR 6), in the looks I approved on mocks on 2026-11-26: the Champion Photo is two cells wide (four silhouettes in a gold frame, the wall's brown), and the TROPHY CASE is not a wall piece but a glass case standing on the floor, one cell wide and two tall (I asked it not to take a wall slot), free with the house. Both are drawn by the cart (`HouseArt.lua`, blocks $c4-$c6, tiles drawn into the tileset by `Tilesets.pasteArt`), keeping the Game Boy Color's four shades of one palette a tile: the case's frame is dark and its glass white so each shelf can have a palette of its own (gold, the Poké Ball, silver, crystal). The photo arrives in the decorating mode with the first Hall of Fame; no message. In 3D (I asked to fix it after PR 6 merged) both are the cart's own models (`voxel/props.lua`, naming the drawn tiles "case:r:c" and "photo:r:c"): the photo on the wall's front only, as the other pictures, and the case a glass box at the front of its two cells, 32 px tall with the whole drawing on its front. The viewer's left and right go from one team to another (the newest first). The date is "26 Nov 2026" under the play time, kept on the entry (`cartPlayer.date`); entries from before have none. The Hard HoF trophy became a crown in flames, apart from Champion's.
- **The leaders** (PR 4) are REMATCH's list (`LeaderRematches.lua`): its sprites, badges and tab names ("Surge"), and its rosters, Rematches.FIRST before Red and Rematches.MEMBER (the Dojo's) after. The money is held back by a wrap of the engine's `Battle.awardPrizeMoney` while a leader's house battle is on. Sixteen leaders are one group, so with every badge they come about a quarter of the days, as the other three groups do.
