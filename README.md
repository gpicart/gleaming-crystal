# Gleaming Crystal

Based on [Polished Crystal](https://github.com/Rangi42/polishedcrystal) by Rangi42 and its contributors, made with Rangi42's OK. A mod for gen1recomp. Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp).

> **About AI.** I made Gleaming Crystal with the help of AI (Claude, by Anthropic), which wrote most of the code under my direction. The art direction, the gameplay, the features and every decision are mine: I decided what goes in and how it looks and plays, and nothing went in without my OK. The project follows a standard development workflow: brainstorming, a written plan for each feature, development in pull requests, automated tests (unit tests and scripted runs of the game), and my own manual playtesting. More in [Use of AI](#use-of-ai).

Gleaming Crystal is my mod using Polished Crystal 3.2.3 as its base, with a new interface I made, **GleamingUI**, and other changes of mine (extra rivals, new facilities, a phone-style Pokégear, more options). It also supports Gmarc's Gen 2 Voxel Mod for a 3D view, which I adapted to Polished's maps.

It is not a new game. The maps, story, Pokemon, graphics, text and music are Polished Crystal's, read from your own Polished Crystal ROM; this project is the code that runs them on gen1recomp, the PC recompilation of the Game Boy Pokemon games, with Pokemon Crystal 1.1 as the base game. Everything I added is marked as mine.

This is an unofficial project. It is not affiliated with BOIS CLUB GAMES, Rangi42, Nintendo, Creatures Inc. or GAME FREAK inc.

> **Two lines.** The branch `main` is moving to Polished Crystal 3.3.0, 2D only at first, and cannot be played while that lasts ([the plan](docs/dev/polished-3-3-0-plan.md)). To play, use the [latest release](https://github.com/gpicart/gleaming-crystal/releases); its line, on Polished Crystal 3.2.3 with the 3D view, lives on the branch `1.x`.

## What it covers

All of Polished Crystal 3.2.3:

- **Johto**: Polished's boot and title, the new game with Elm and the three players, the eight gyms, the Rocket Hideout, the Radio Tower, the Victory Road, the Elite Four, Lance, the Hall of Fame and the credits.
- **Kanto**: the S.S. Aqua, the sixteen badges, both Snorlax, the Magnet Train, Mewtwo, the League's rematch, Mt. Silver's Red and the Dojo.
- **The Orange Islands**: the Seagallop crossings, Shamouti and its islands, Lugia, Navel Rock, Faraway Island, and Leaf.
- **The Battle Tower and the Battle Factory**, with their Battle Point shops.
- **Polished's rules underneath**: its stats, natures, abilities, held items, moves, physical and special split, AI, catching, items and Pokedex, and its play style screen and options.

Not included: Polished's New Game+ and Music Player.

## GleamingUI

GleamingUI is the name I give to the visual overhaul of the game's interface: the menus and screens, not the world. The maps, sprites and music are still Polished's. The biggest changes:

- **The menu**: START opens a phone, with the day and the clock on top and the menu's rows as icons you can reorder.
- **The Pokégear** as an app, with a home dock: phone, AGENDA, map, radio and clock.
- **The party** and **the summary**, with three tabs.
- **The bag**, as cards or as a grid, with a new HELD ITEMS pocket.
- **Bill's PC**: a 5x4 grid of the box with your party beside it.
- **The Pokédex** and **the DexNav**.
- **The text box**: a card with the speaker's name on a tab.
- **The battle HUD in 3D**, as cards.

The marts and the Game Corners' prize counters, options, trainer card, naming screen, move screens, Apricorn Box, saving, evolution, hatching, trading and the Hall of Fame were redone too. And here is [the whole UI overhaul, before and after](https://github.com/gpicart/gleaming-crystal/releases/latest/download/gleamingui-before-after.png).

## Features

[docs/extras.md](docs/extras.md) describes every feature in detail. In the game, the **GUIDE** lists them all too: a row on your PC and at the top of OPTIONS → GLEAMING opens a grid of categories, and each entry says what it is, where it is and when it opens.

### New places

- **Trial Isle**: a tower of ten floors, reached on the Seagallop ferry from Vermilion's ferry gate. Each floor has three doors (a trainer, a wild Pokemon, a nurse, an item or a surprise), with bosses on floors 5 and 10. A lost run ends, and floor 10 gives one of three strong Pokemon, one of them a starter you are missing.
- **The Battle Hall and the Battle Arcade**, on Trial Isle, in the style of Pokemon Platinum's: one Pokemon against a type you pick, ten times; or three Pokemon and a roulette that changes each battle. Their Frontier Brains are Argenta and Dahlia.
- **Four Orange gyms**, with their leaders, trainers, badges and TMs, and islanders in the houses Polished left empty.
- **Super Fly**: the girl who gave Fly away in Red and Blue is back in her Route 16 house. Beat her and START on the Fly map or the Pokégear map (or pushing the cursor past the map's edge) switches between Johto, Kanto and the Orange Islands.
- **A house of your own** in Cherrygrove, from Goldenrod's estate agent, with a yard, a garden pen and two basements: see [below](#a-house-of-your-own).

### New difficulty modes

Normal is Polished's own game. **Hard** and **Ultra** make every trainer battle harder, not only the bosses':

- **Hard**: bosses get more EVs and DVs as you collect badges. Every trainer's Pokemon gets an item, four chosen moves, a role (sweeper, fast attacker, wall or disruptor), a nature and EVs; trainer classes have a style of their own, and some teams bring weather or screens. The Johto leaders' teams grow by one Pokemon a badge, some short teams get a third Pokemon, and trainers' Pokemon past their evolution level are evolved. The marts sell the items you need to keep up.
- **Ultra**: all of Hard, with 252 EVs and perfect DVs for the bosses, full spreads from the first badge and six Pokemon for every Johto leader. Bosses always come two levels over your team, whatever LEVEL SCALING says, and every trainer from the first badge brings three Pokemon or more.
- **LEVEL SCALING** starts on All when you pick Hard or Ultra at a new game; you can still change it.
- **A smarter AI**, on both, and sharper the harder the setting: trainers read the battle before they move. They weigh the damage each side can do, the attacks your Pokemon may still be hiding, their own bench, the stat boosts on the field and the abilities that change a move's worth. They never read the move you picked this turn. The legendaries think too, without ever taking the catch away from you.
- **On Normal**, the AI is Polished's, with one change: trainers only poison or seed your Pokemon when it has time to pay off.

### Level scaling, EXP and the Exp. Share

- **LEVEL SCALING**: trainers' levels follow your party's, for the bosses only or for everyone. A raised Pokemon evolves when its new level reaches its evolution, and learns new moves on the way.
- **WILD SCALING**: wild Pokemon follow your party's level too. **SCALE FROM** reads your party alone, or your party and your boxes.
- **EXP RATE**: 100%, 75%, 50% or 25% of the experience.
- **EXP SHARE**: Held (the item, as in Polished), Gen 6 (the whole party shares; the Pokemon that did not fight get half) or Reduced (as Gen 6, but they get a quarter).

> **Note:** if you play with LEVEL SCALING, I recommend EXP SHARE Reduced, and maybe EXP RATE 75%, so you do not reach level 100 too early.

### New TMs and move tutors

- **Twelve new TMs**, TM76 to TM87: Liquidation, Mud Shot, Snarl, Psycho Cut, Triple Axel, Foul Play, Play Rough, Phantom Force, the three fangs and Discharge. They lie around Johto and Kanto or are given by people there, the TM Radar names where, and the house's TM counter sells them too.
- **Five new move tutors** in Azalea, Cianwood, Blackthorn and Cinnabar, for Signal Beam, Vacuum Wave, Dual Chop, Draco Meteor and Lava Plume, free. Every move tutor wears a purple gown and mortarboard, so you can tell one at a glance.
- **Who learns what**, with MOVESETS Gleaming: the TMs, HMs and tutor moves only gain Pokemon, from the newer games; egg moves give each line its other role (an Azumarill can learn Play Rough and Liquidation for a physical set); and regional forms have lists of their own.

See [extras.md](docs/extras.md#new-tms-and-move-tutors) for where each one is.

### Options

- **MOVESETS** (Gleaming by default): Gleaming gives every Pokemon a level-up list of my own that fits its stats and role, all by level 65, with 24 moves brought in from the newer games (Liquidation, Wave Crash, the fangs, Triple Axel and more), and lets an evolved Pokemon learn its pre-evolutions' moves. It also widens who learns each TM, tutor move and egg move ([below](#new-tms-and-move-tutors)).
- **LEVEL CAP**: your Pokemon stop at the level of the next leader's strongest Pokemon.
- **RETRY BOSSES**: a lost boss battle asks "Try again?" and puts you back right before it.
- **EFFECTIVENESS**: marks by each move in battle saying how it fares against the foe, once you have seen its species. When you go to switch, the party menu and the summary paint each party member's moves the same way.
- **CATCH RATE**: each ball's chance of a catch, as stars or as a percentage, in wild battles, once Kurt is back home from the Slowpoke Well.
- **SHINY ODDS**: a better chance of a shiny.
- **CURSOR MEMORY** and **STAT TAGS**: the menus remember where you were, and stat changes show as small tags in battle.
- **DAY LENGTH**: how long a day of the game's own clock lasts, 72 minutes by default (see [A day of the game's own](#a-day-of-the-games-own)).
- **REMATCH**: talk to a trainer you have beaten to battle again, as often as you like, with their team raised to yours.
- **PIC LOOP**: the classic battle pics play their animation again and again, in battle, on the summary and in the Pokédex.
- **RIDE MUSIC**, **DEX UNITS** and **START MENU**: the bike's and surf's music, metres or feet, and the phone or the old list on START.
- **At a new game**: NUZLOCKE, a RANDOMIZER with a seed, any Pokemon as your STARTER, and a CHALLENGE run: Monotype, Solo, No Items, Hardcore or Inverse.

### Comfort

For players who do not have that much time to play, these options and helpers make the grinding easier:

- **CASUAL**: cheaper training and money: any Bottle Cap trains all six stats, the house is free, everything the mod sells costs half, and trainers pay double. Nothing in a battle changes.
- **FREE HMS**: a field move works with its badge and its machine alone, even if no Pokemon in your party can learn it.
- **CHEAP IMPROVEMENTS**: every upgrade of the house costs ¥100 at the estate agent (the house itself keeps its price).
- **QUICK HEAL**: the nurse heals in one line.
- **AUTORUN**: you run without holding B.
- **AUTOSAVE**: a save kept apart from yours after every map change and battle, offered on CONTINUE when it is newer.
- **INFO All**: everything the story's key items unlock (below) is there from the start.
- **RELEARN** in the party menu, free, once Chuck gives you the Move Journal, and every move tutor and the Move Maniac free too, with no Silver or Gold Leaf; IVs and EVs in the summary with Whitney's Stat Scope; a tea lady in Goldenrod who changes natures; and with CASUAL, Hyper Training, an EV editor and Ability Capsules and Ability Patches for sale there and from your house's trainer too.
- **The bed** moves the clock forward to the time of day you want; past midnight it is a new day, and the daily events renew.
- **START on a summary** opens that Pokemon's Pokédex entry on its Moves tab, and B comes back.

### A house of your own

From Goldenrod's estate agent, once you have the money, a house in Cherrygrove that grows with you:

- **The room**: you lay it out freely, as in Gen 3's secret bases, with Polished's decorations and furniture from the agent (beds, tables, plants, rugs, a TV, pictures...), a trophy case and, from your first Hall of Fame, the **Champion Photo** on the wall, which opens your Hall of Fame photos, each with the day it was taken.
- **The table**: a guest book, and **TROPHIES**, a shelf of 33 trophies for your records, counters, badges, Pokédex, shinies, cups and title defenses, from bronze to crystal.
- **Visitors**: most days someone waits at the table. Mom, the professors, Kurt and Bill bring gifts; Lyra, Cap and Laser come as friends or for a battle; and the gym leaders whose badges you have drop by for a friendly battle.
- **The yard**, through the back door: eight plots for Berries and Apricorns (twelve with an upgrade), four of your boxed Pokemon walking about, and a **gardener** who waters every day and picks and replants the ripe plots for you.
- **The garden pen**: a fenced corner where wild Pokemon come to stay, one each morning, day and night, for a battle. Some are rare and grow with the story (babies, Eevee, Dratini and Larvitar, the starters, the fossils, regional forms after Red); a sign by the gate shows who may come. Honey on its tree makes the next three visitors twice as likely to be rare: Sweet Honey from your bag draws any rare group, and a honey bought there for a group draws that group only. The agent's PEN LVL 1, 2 and 3 raise the odds, the perfect DVs and the shiny chance.
- **The basements**: a TM counter, a catalogue clerk (with stones, held items and candies as upgrades), a trainer for Hyper Training, EVs, nicknames and mint tea, a Tutor Master who teaches tutor and egg moves for free, a practice dummy, and a Day Care one floor down.

### Information you unlock

The game's detailed numbers open along the story. Each person below hands you a key item right after their TM, so any gym order works, and a save that is already past them gets the item when it loads:

| Who gives it | Item | What it opens |
|---|---|---|
| Bugsy | TM Radar | A list of the TMs you are missing in the bag's TM/HM pocket (use the TM Radar, or START > Need there), each with where to get it |
| Whitney | Stat Scope | IVs, EVs and the EV total in the summary, the EV numbers in the Wing Case, and Goldenrod's Mr. Hyper's brother and Mr. Efficient |
| Morty | Evo Chip | The evolution conditions in the Pokédex |
| Chuck | Move Journal | RELEARN in the party menu |
| Jasmine | Nav Antenna | The DexNav's call |
| Pryce | Type Prism | Hidden Power's real type, in battle and in the menus, and every Pokémon's on the summary's Stats tab |
| Clair | Move Chip | Every level-up move of every species seen in the Pokédex (before it, the moves of a caught species up to your party's highest level) |
| Prof. Elm, after your first Hall of Fame | Nav Booster | The DexNav's chain |

Two more open without an item: CATCH RATE once Kurt is back home from the Slowpoke Well, and the EFFECTIVENESS marks against a species from the second time you meet it. **INFO All** (OPTIONS → GLEAMING → COMFORT) shows everything from the start; the items are still given either way.

### Trade evolutions without trading

You do not need a second player or a link to finish your Pokédex:

- **Kadabra, Machoke, Graveler and Haunter** evolve by level, at **37**. The Linking Cord does nothing, so no one gives or sells it.
- **The trade items are used from the bag on the Pokemon, like a stone**: King's Rock (Poliwhirl to Politoed, Slowpoke to Slowking), Metal Coat (Onix to Steelix, Scyther to Scizor), Dragon Scale (Seadra to Kingdra), Up-Grade (Porygon to Porygon2), Dubious Disc (Porygon2 to Porygon-Z), Protector (Rhydon to Rhyperior), Electirizer (Electabuzz to Electivire), Magmarizer (Magmar to Magmortar) and Charcoal (Koffing to Galarian Weezing).
- A real trade still evolves them as before. The Pokédex's Evolution page and the "can evolve" arrow in the party show these rules.

### Red's, Yellow's and Spark's Pikachu

Yellow, Spark and Red each give you a Pikachu like their own after you beat them, with their signature moves (Yellow's knows Surf and Fly), and from then on that Pikachu also lives in the Yellow Forest's grass. See [extras.md](docs/extras.md).

### The DexNav

Under the Pokédex in the menu: which Pokemon live where you stand, by time of day and by method, with a card for each species (regional forms as themselves) and, with Jasmine's Nav Antenna, a call for one you have not caught yet. With the Nav Booster, Prof. Elm's gift after your first Hall of Fame, battling the same species again and again builds a **chain**, with fishing too: perfect DVs at 5, 10 and 20, an egg move at 20, the hidden ability from 30, and more shiny chances every ten.

### Every day

- **An outbreak**: a Pokemon that does not live there appears on one route all day. Professor Oak tells you which on the radio.
- **An alpha**: a strong Pokemon on a route, with perfect DVs and its hidden ability, one chance a day.
- **A wandering trainer** with a strong team, and **three missions** at the Pokemon Centers, for items and Battle Points.
- **Weather** on three routes, an **Underground market** with rare goods, and a **Mystery Gift** at your PC.
- **Team Rocket** holds a place for three days, with its song playing and three grunts and an executive to drive out. In the Radio Tower they hold every floor, and in the other buildings each narrow way: each one blocks the way and challenges you on sight.
- **A weekly cup** at the Indigo Plateau, with a new rule each week.
- **After Red**: the sixteen gym leaders take a rematch once a day, and a challenger comes for your title at the Indigo Plateau.
- **Three new radio stations**: the game's calm themes, its battle themes, and GLEAMING NEWS with the day's events.

### A day of the game's own

The game keeps its own clock in the save instead of reading your PC's: a day lasts **72 real minutes**, an hour every three minutes, so you see morning, day, evening and night in a single sitting. The colours change slowly over the half hour before each new period. It runs while you play (on the map, in menus and in battles), stops on the title screen and with the game closed, and the speed-up does not change it. Every new game day renews the daily events, and the bed can skip ahead to the next one. A new game starts on a Monday, and Mom no longer asks the weekday. The phone's bar shows a sun or a moon by the hour.

**DAY LENGTH** (OPTIONS → GLEAMING → MODES) sets the day to 24 minutes, 72 minutes or 3 hours, or back to the PC's clock as in Polished.

### Two extra rivals

- **Cap**, with a Squirtle and a Mareep, and **Laser**, an impatient rival from Lavender Town with a Gastly and a Charmander. They have been rivals all their lives: Cap wears you down, Laser hits fast, and their battles never seem to finish.
- They meet you along the story, from Route 31 to Vermilion and from Route 33 to Lavender, and their battles cannot be skipped.
- After the story, they call you, visit your house for a battle, and wait for you at Mt. Silver's summit for two battles in a row.
- With Lyra they keep you posted on the game's extras: call them when their phone row shows the blue mark, or wait for them to ring.
- Cap's and Laser's Pokemon have nicknames (a ship's captain for Cap, Miami in the 90s for Laser), and so do Lyra's, and Silver's once he has lost on Victory Road and taken Lance's words to heart (from his next battle on).

### Customize your experience

Want it closer to Polished Crystal? These bring it back:

- **EXTRAS Off** removes what you would meet without looking for it: Cap and Laser, the daily events, Team Rocket's heists and rewritten teams, the house, the weekly cup, Trial Isle and its annex, Palmer's and Thorton's fixed teams, the trainers' Pikachu gifts, the trainers' shinies and the new calls. The rest is only met by walking up to it.
- **DIFFICULTY Normal**, **LEVEL SCALING Off** and **EXP SHARE Held** keep Polished's battles and growth.
- **MOVESETS Polished** keeps Polished's learnsets (Gleaming is the default).
- **INFO All** shows every number from the start, with the DexNav and RELEARN open too.
- **DAY LENGTH PC Clock** brings back the PC's clock for the time of day.
- **START MENU List** brings back the old menu list, and OPTIONS → GRAPHICS → FRAME has Polished's text box frames.
- Most other options start off. CURSOR MEMORY, STAT TAGS, AUTOSAVE and PIC LOOP start on, and with the Voxel Mod most of the 3D rows (CLOUDS among them), since they change no rule; all of them can be switched off too. DAY LENGTH starts at 72 minutes.

## Recommended mods

Gleaming Crystal is a normal gen1recomp mod, so other mods can run next to it. These are the ones I have tested with it:

- **[Gmarc's Gen 2 Voxel Mod](https://github.com/gmarcmods/gmarcs_gen2_voxel_mod)** (v1.0.19 tested): a 3D view of the overworld and of battles. The mod is Gmarc's; I adapted Gleaming Crystal to it so that Polished's maps, buildings and trees are built right in 3D, and GleamingUI's battle cards fit it. **The cartridge brings it** (see [Installing](#installing)): v1.0.19, downloaded from Gmarc's own Release, and on from the start; you can switch it off in the launcher's mod list while the cartridge is selected. With the zip alone, install it from the launcher yourself. Gleaming Crystal also adds **clouds** to the 3D sky and to the water's reflection, drifting with the wind, warm at dusk, dark at night and thicker in the rain; the CLOUDS option turns them off and gives back the mod's own sky and water. With GYM FIELD on, the gym leaders', the Elite Four's, the Orange leaders' and Red's battles are fought on battlefields of their own, with both trainers standing behind their Pokemon. If something looks wrong in 3D on Gleaming Crystal, report it to me, not to Gmarc.

**It makes the game slower to open.** With the Voxel Mod installed, Gleaming Crystal takes about 9 seconds to start on my PC, and the window may look frozen while it works. On every launch the mod builds the 3D shapes for Polished's tilesets (more than 50 of them, about 4,000 tiles, with over 1,000 of Gmarc's own models reused) and hands them to the Voxel Mod, which loads its own base models and checks every shape before it draws them. The shapes are too big for the cache gen1recomp gives mods, so they are built again each time. The first boot after a new version of Gleaming Crystal takes a little longer, because its cache, 3D shapes included, is built again.

Mods that add followers or visible wild Pokemon do not work well with it yet.

> **Note:** most gen1recomp mods are written for Pokemon Crystal, and Gleaming Crystal plays Polished Crystal's game on top of it. Polished has its own maps, tilesets and tile numbers, more species with their own Pokedex numbers and forms, and its own people on the maps. A mod that expects Crystal's may draw the wrong thing, put a sprite on the wrong person or skip Gleaming Crystal's rules. The Gen 2 Voxel Mod needed a full adapter for this reason. If you try another mod, start a new save to test it, and do not report its problems to its author before checking it without Gleaming Crystal.

## Installing

Get the [latest Release](https://github.com/gpicart/gleaming-crystal/releases/latest) and follow [docs/install.md](docs/install.md). It comes two ways:

- **The cartridge** (`gleaming_crystal.g1rcart`), the recommended way: the game as I test it. It installs Gleaming Crystal and Gmarc's Voxel Mod at the versions I tested together, gives the game its own save folder, and runs no other mod. The 3D starts on; you can switch it off.
- **The mod alone** (`gleaming_crystal-<version>.zip`), for whoever wants to choose the other mods, or another version of the Voxel Mod, by hand. Nothing is pinned, and it shares plain Crystal's save folder.

Either way, you need:

1. gen1recomp v0.4.7 or newer;
2. the cartridge given to the launcher, or the zip unzipped into gen1recomp's `mods/` folder;
3. Pokemon Crystal 1.1, imported by gen1recomp;
4. the Polished Crystal 3.2.3 ROM, given to the mod.

The first boot extracts the ROM, which takes from a few seconds to a few minutes.

## How it differs from the ROM

Gleaming Crystal plays the ROM's game, but not every corner is the same. [docs/differences.md](docs/differences.md) lists every known difference and why it is there: my choices, the limits of the engine, and the few bugs of the ROM the mod fixes or keeps.

## Known issues

- **Vending machines**: buying about 80 drinks in a row without closing the machine's menu crashes the game. Each purchase starts the machine's script again inside the last one, and gen1recomp's script runner runs out of room. Close the menu and talk to the machine again every few dozen drinks.

## Reporting a problem

[Open a bug report](https://github.com/gpicart/gleaming-crystal/issues/new?template=bug_report.md). Whenever you can, add:

- a screenshot (or a short video) of the problem;
- the version of Gleaming Crystal and of gen1recomp you play on;
- every other mod you have installed, with its version;
- for a randomized game, the RANDOMIZER setting and the seed shown on the trainer card.

Do not report problems to the Polished Crystal, gen1recomp or Gen 2 Voxel Mod developers: they do not support this project.

## Requesting a feature

Have an idea? [Open a feature request](https://github.com/gpicart/gleaming-crystal/issues/new?template=feature_request.md). Check the GUIDE in the game and [docs/extras.md](docs/extras.md) first: it may already be there, or be an option that is off.

## Credits

- **Polished Crystal** is by Rangi42 and many contributors. Its credits are in [CREDITS.md](https://github.com/Rangi42/polishedcrystal/blob/v3.2.3/CREDITS.md) (version 3.2.3, the one this mod reads). The game's content comes from their work. Rangi42 gave me the OK for this project before it was published.
- Polished Crystal is built on [pokecrystal](https://github.com/pret/pokecrystal), the pret disassembly of Pokemon Crystal.
- **gen1recomp** is by BOIS CLUB GAMES, LLC.
- **Gen 2 Voxel Mod** is by Gmarc.
- **Gleaming Crystal**, GleamingUI and my extras are by me, built with AI assistance (see below).

### Use of AI

I built Gleaming Crystal with Claude (Anthropic) as a coding assistant. The design, the testing (including my own manual playtesting of every build) and every decision are mine; the commits and pull requests that Claude wrote carry a `Co-Authored-By: Claude` line.

This covers only this project's own work: the mod's code, its tests, its tools and its docs, GleamingUI and my extras. The AI use stops there. The work this project builds on is its authors' own and is not part of it: Polished Crystal by Rangi42 and its contributors, pokecrystal by pret, gen1recomp by BOIS CLUB GAMES, LLC, the Gen 2 Voxel Mod by Gmarc, and the other third-party work it uses. Problems found here are this project's, not theirs.

Polished Crystal's guidelines ask forks to share back what they find. What this project found in the ROM and the engine is in [docs/dev/share-back.md](docs/dev/share-back.md).

## License

Gleaming Crystal is a mod that runs inside gen1recomp and patches its code, so it is a work based on gen1recomp and is licensed the same way: **GPLv3 with gen1recomp's Additional Terms** (Section 7). See [LICENSE.md](LICENSE.md). The terms are gen1recomp's, unchanged, with my copyright line added above BOIS CLUB GAMES'.

In short (the license file is what counts):

- You may use, change and share this mod, and use parts of it in other projects, as long as what you share stays under GPLv3 with the same Additional Terms, with its source.
- Anything based on it must keep the license and the copyright notices, and must credit gen1recomp visibly in its README and in-app credits, with the line: "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)".
- The license gives no right to the names or logos of BOIS CLUB GAMES, LLC.

### What the license does not cover

The license covers only this project's own code, tests, tools and documents. It does not cover, and this repository does not include:

- **Pokemon Crystal**: its code, names, text, graphics and music. Pokemon and all related names and content are the property of Nintendo, Creatures Inc. and GAME FREAK inc. The player supplies a ROM they own, and gen1recomp imports it on their computer.
- **Polished Crystal** by Rangi42 and its contributors: its text, graphics, music, maps and data. The player supplies the Polished Crystal 3.2.3 ROM, and the mod reads it on their computer. Polished Crystal is published without a license; this project is based on it with Rangi42's OK. Where the mod plays Polished's rules, its code was written for gen1recomp by reading Polished's public source, and the names it uses to find things in the ROM come from that source too: those rules and names remain Rangi42's and the contributors', as do the few short in-game names or lines that appear in the code as fallbacks.
- **gen1recomp** itself, which is not in this repository and keeps its own license, including its proprietary Launcher.
- **Other mods** the cart can work beside, such as Gmarc's Gen 2 Voxel Mod: their files are read from the player's own install and are not copied here.

---

## For developers

- `cart/`: the mod. Its README says how to build it, install it and run the test drivers, and maps its modules.
- `src/polished/`: the extractor. It reads the player's Polished ROM into the mod's cache on first boot.
- `tools/`: the ROM manifest and its generator, `upstream.sh` (checks out the pinned gen1recomp in `.upstream/`), `cart_run.sh` and `drivers.sh` (run the drivers on it), and `audit.sh`.
- `tests/`: the Polished tests. Run them with `scripts/test.sh`, after `tools/upstream.sh`.
- [CONTRIBUTING.md](CONTRIBUTING.md): the rules a pull request follows and the checks to run before one.
- `docs/dev/`: the project's engineering notes, indexed in [its README](docs/dev/README.md), among them [cart-seams.md](docs/dev/cart-seams.md), which lists every place the cart reaches past the mod API.

gen1recomp itself is not in this repository. The cart is pinned to its release v0.4.7 (commit `b4bb287`), and `tools/upstream.sh` checks out that commit unchanged. Newer releases are accepted too, with no upper bound; v0.4.8 to v0.4.20 are tested.

### What this repository does not include

- No ROM, no extracted game data, and no graphics, text or music from any game. The player supplies a ROM they own, and the data is extracted from it on their computer. What the repository does hold is names and addresses to find things in that ROM (`tools/rom_manifest_polishedcrystal_3_3_0.json`, made from Polished Crystal's public source) and saves the mod's own tests wrote; [docs/dev/audit.md](docs/dev/audit.md) lists them.
- No Polished Crystal graphics, music, maps, text or data. Polished Crystal 3.2.3 is the ROM the player downloads or builds from Rangi42's public source; this project only reads it. What the mod does have is its own code for Polished's rules, written by reading that source, with Rangi42's OK. [docs/dev/audit.md](docs/dev/audit.md) is the check.

### ROMs

| Game | File | SHA-1 |
| --- | --- | --- |
| Pokemon Crystal 1.1, the base game, imported by gen1recomp | - | `f2f52230b536214ef7c9924f483392993e226cfb` |
| Polished Crystal 3.3.0, given to the cart on `main` | `polishedcrystal-3.3.0.gbc` | `fd653cd1cef00c167c58b61b90bf8944ce02dfa1` |
| Polished Crystal 3.2.3, given to the cart of the 1.x releases | `polishedcrystal-3.2.3.gbc` | `6930b48af5844d373e3c9130f26d6dd1084cf4ed` |
