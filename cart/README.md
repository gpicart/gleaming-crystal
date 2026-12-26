# Gleaming Crystal cart

Gleaming Crystal plays Polished Crystal 3.3.0 as a mod (cart) for unmodified [gen1recomp](https://github.com/bryanthaboi/gen1recomp), with Crystal 1.1 as the base game. The phase plans and reports are in [docs/dev/](../docs/dev/README.md), installing is in [docs/install.md](../docs/install.md), and every place the cart reaches into the engine is in [docs/dev/cart-seams.md](../docs/dev/cart-seams.md).

Nothing from Polished Crystal is in this folder. The player supplies the ROM; the cart extracts it into its own cache on first boot.

## Layout

- `manifest.json`: id `gleaming_crystal`, base game `crystal`, the ROM as a `required_imports` entry (MD5-checked by the launcher).
- `main.lua`: plugs the runtime modules in, in order.
- `debug/`: the debug menu, in a dev build only (`build.sh --dev`; [docs/dev/debug-menu.md](../docs/dev/debug-menu.md)). Nothing under `runtime/` names it; `main.lua`'s last row loads it when it is there.
- `build.sh`: assembles the mod (with `--dev`, the debug menu too), adding an as-is copy of `src/polished/` (the extractor) and the ROM manifest as a Lua table.
- `export_g1rcart.lua`: writes the launcher's cartridge, sealed+, pinning the installed mod and nothing else (the 3D is off: `docs/dev/voxel-off.md`) (`cd .upstream && luajit ../cart/export_g1rcart.lua gleaming_crystal.g1rcart`; `tools/release.sh --github` writes the published one). `tests/polished_cart_g1rcart_test.lua` checks it.
- `label.png`: the cartridge's label art, 500x441, which `export_g1rcart.lua` puts in the cartridge and `tools/release.sh` in the cart bundle. `tools/cart_label.py` draws it (my own art, nothing from the ROM); it is not part of the mod's zip.
- `tests/drivers/`: frame drivers run by `tools/cart_run.sh` (listed below).
- `runtime/`: the cart's code, one module per row below. Each module's header comment says which phase and PR brought it and which ROM code it follows.

### The import and the data

| Module | What it does |
| --- | --- |
| `Import.lua` | Runs the extractor over the ROM the launcher validated, into `mod.cache` |
| `Cache.lua` | Where the cart's copy of the cache lives, and how to read it |
| `Convert.lua` | The post-import step: tilesets into Crystal's shape, and the sound translation |
| `audio/Translate.lua` | Translates Polished's songs, effects, cries and drumkits into Crystal's sound dialect |
| `Tilesets.lua` | Polished's tilesets in the shape Crystal's renderer draws, roofs baked in |
| `DataRouting.lua` | Puts Polished's world data where the engine reads it |
| `Species.lua` | Species, moves and the type chart, through the public registries |
| `RomLines.lua` | The ROM's own lines, by label or address, for the scenes the cart scripts itself |
| `Log.lua` | One prefix for every line the cart prints |

### The world

| Module | What it does |
| --- | --- |
| `Boot.lua` | The boot (Polished's title and intro movie) and the new game's defaults |
| `NewGame.lua` | The main menu's rows, Elm's speech with Glaceon, the three photos and the third player |
| `InitialEvents.lua` | Seeds a new game under Polished's "already seeded" flag |
| `MapEvents.lua` | Polished's bg_events in the shape Crystal's engine reads |
| `Objects.lua` | object_events with Crystal's movement numbers and Polished's time-of-day masks |
| `VariableSprites.lua` | Polished's variable sprites |
| `MonIconObjects.lua` | Pokemon standing on the map with their own icons and colours |
| `ScriptLink.lua` | Polished's script commands on Crystal's script VM |
| `Addresses.lua` | The ROM's RAM and routine addresses the cart answers, by label; `tools/rom_addresses.py` writes the numbers from the version's `.sym` |
| `RomPlaces.lua` | The texts, scripts and movements of the ROM the cart patches, and the engine flags it reads by number, by label; `tools/rom_tables.sh` writes them for a version, with `Addresses.lua` and `ui/SpeakerNames.lua` |
| `NewCommands.lua`, `NewSpecials.lua` | What Polished 3.3.0 added to scripts: `nooryes`, `digmod`, `toggleevent`, four `callasm` routines and five specials |
| `HalfSteps.lua` | Half steps and the follow in step: the Spinarak carts of Azalea's gym |
| `EngineMemory.lua` | The bytes a script reads with `readmem` that the engine keeps in fields of its own |
| `Specials.lua` | The `special`s the engine's table does not have |
| `TextBuffers.lua` | Texts that read two string buffers |
| `MenuStrings.lua` | The engine's menu labels in Polished's wording |
| `MapPalettes.lua` | The world's colours, clock and darkness |
| `MapSign.lua` | Which maps show their name on entry |
| `Decorations.lua` | The bedroom's decoration blocks |
| `Overcast.lua` | The overcast maps' rainy blocks, colours and battle rain |
| `Weather.lua` | The rain drawn on the overworld |
| `Bridges.lua` | The two-level bridges (Route 47, the Yellow Forest, Route 24) |
| `SpinTiles.lua` | The spin tiles |
| `SideStairs.lua` | The sideways stairs (Olivine's lighthouse yard) |
| `FieldMoveRules.lua` | The field moves' rules: HM or TM in the bag, badges, the party menu's rows, the whirlpool |
| `Region.lua` | Polished's three regions |
| `Daily.lua` | The daily reset |
| `GameClock.lua` | The game's own clock: the hour, the weekday and the day in the save, a day every 72 real minutes |
| `Dusk.lua` | The slow change of the map's colours in the last half hour before a period |
| `MomClockQuestions.lua` | Mom's weekday and Daylight Saving Time questions taken out of her Pokegear event |
| `Encounters.lua` | The wild Pokemon |
| `WildRolls.lua` | Two rules of the wild rolls the engine lacks |
| `Fishing.lua` | The fish groups, the row pick and the hooked items |
| `Grottoes.lua` | The hidden grottoes |
| `FruitTrees.lua` | The fruit trees as the engine draws them |
| `ApricornBox.lua` | The Apricorn Box, the fruit trees' Apricorns and Kurt's menu |
| `Trainers.lua` | The trainers and their classes |
| `PhoneNames.lua` | The phone's non-trainer callers by Polished's names |
| `RadioTexts.lua` | The radio's programs in Polished's words |
| `radio/Stations.lua` | The cart's two stations on the radio's dial: the playlist player, the keeps across maps and battles |
| `radio/Playlists.lua` | The two stations' songs and titles |
| `Audio.lua` | The translated songs, effects and cries, the drumkits and the map songs on the engine |
| `Credits.lua` | The credits roll after the Hall of Fame |
| `LeafCredits.lua` | Leaf's credits |

### Places and events

| Module | What it does |
| --- | --- |
| `CatchLesson.lua` | Lyra's catching lesson on Route 29 |
| `DayCare.lua` | The Day Care's compatibility, odds and eggs, and the Odd Egg |
| `BugContest.lua` | The Bug-Catching Contest's mons, rivals, score and prizes |
| `Squirtbottle.lua` | The Squirtbottle on Route 36's weird tree |
| `SeamTwins.lua` | A person Polished writes into both maps at a seam is drawn once, not as the live one plus the neighbour's ghost |
| `Beasts.lua` | The roaming beasts and the legendary checks |
| `WonderTrade.lua` | Wonder Trade |
| `WingCase.lua` | The Wing Case and the wings from the Headbutt trees |
| `TreeMallet.lua` | The Tree Mallet: Headbutt trees without the move, from the Ilex Forest tutor |
| `Magikarp.lua` | The Lake of Rage guru's Magikarp lengths |
| `LuckyNumber.lua` | The Radio Tower's daily Lucky Number |
| `CandyJar.lua` | The Exp. Candies, the candy man and the jar |
| `ItemManiacs.lua` | The people who buy one kind of item |
| `Celadon.lua` | Celadon's specials, Mr. Hyper's Hyper Training among them |
| `VermilionGym.lua` | Lt. Surge's trash-can switches |
| `TrainerHouseB1F.lua` | Viridian's Trainer House |
| `OakRating.lua` | Prof. Oak's Pokedex rating |
| `OaksAides.lua` | The Route 38 aide's Soothe Bell in place of the Linking Cord |
| `Inver.lua` | Psychic Inver's inverse battle |
| `Islands.lua` | The Orange Islands' specials |
| `BPMart.lua` | The Battle Point marts |
| `BattleTower.lua` | The Battle Tower and Battle Factory's state: the save's block, the streaks, the points and the specials around a challenge |
| `TowerChallenge.lua` | The challenge itself: teams, rentals, streaks, Palmer and Thorton |

### Pokemon, items and battle

| Module | What it does |
| --- | --- |
| `battle/Stats.lua` | The stat formula, DVs, natures, EVs and personality, as pure functions |
| `battle/Identity.lua` | Puts them in the engine (Mon.new, stats, shiny, gender, vitamins, Hidden Power, older saves) |
| `battle/Damage.lua` | The damage, critical, accuracy, confusion and Speed rules, as pure functions |
| `battle/Rules.lua` | Puts them in the engine, with the statuses, X items, recoil and Pay Day |
| `battle/Moves.lua` | Every move effect, priorities, Protect, weather, hazards, Trick Room |
| `MoveSplit.lua` | Each move's physical or special category |
| `battle/Abilities.lua` | The abilities in battle, part 1 (switch-in, immunities, damage changes, reactions) |
| `battle/Abilities2.lua` | Part 2 (contact, end of turn, speed and priority, trapping, switch-out) |
| `battle/FieldAbilities.lua` | The abilities out of battle |
| `battle/HeldItems.lua` | The held items in battle, part 1 |
| `battle/HeldItems2.lua` | The held items that react, part 2 |
| `battle/Berries.lua` | The berries in battle |
| `battle/Ai.lua` | The trainer AI: the scoring layers, the switch and the item choice |
| `battle/AiSharp.lua` | DIFFICULTY Hard and Ultra's sharper AI: no coin flips, the first turn, the full bag |
| `battle/challenge/` | DIFFICULTY Hard and Ultra's teams and shops: `Challenge.lua` (the gate), `Items.lua`, `Sets.lua`, `Bosses.lua`, `Marts.lua` |
| `battle/Balls.lua` | The Poke Balls' capture |
| `battle/Whiteout.lua` | A lost battle's money and lines |
| `battle/Experience.lua` | The experience and EXP SHARE |
| `battle/Scaling.lua` | DIFFICULTY, LEVEL SCALING, WILD SCALING and SCALE FROM |
| `battle/Chevrons.lua` | EFFECTIVENESS's marks on the FIGHT list |
| `BattleTexts.lua` | The battle's wording, from the ROM's lines, and the third stat stage |
| `BattleTypes.lua` | `VAR_BATTLETYPE`'s numbers, NEVER_SHINY and the legendary opening |
| `Forms.lua` | The forms: rolls, types, stats, learnsets, sprites and colours |
| `Happiness.lua` | Happiness, evolution at 160 and Return |
| `Evolutions.lua` | The evolution methods, the Linking Cord rows at 37, the trade items as stones |
| `CaughtData.lua` | The caught data beside the engine's |
| `Items.lua` | The items, TMs, bag pockets and marts, and the items on the maps |
| `ItemUse.lua` | Medicines, PP items, stones and Sweet Honey from the bag |
| `TmPocket.lua` | The TM/HM pocket's descriptions |
| `Storage.lua` | The storage system on the engine's boxes |
| `Relearn.lua` | RELEARN, the Move Maniac and the HM rule |
| `EarlyMoves.lua` | MOVESETS: which list each species and form carries, the cart's own (GLEAMING) or the ROM's (POLISHED), synced on load and when the option changes |
| `Learnsets.lua` | MOVESETS GLEAMING's lists written whole, one table for all (data in `learnsets/`: `Starters.lua` first, the audit's batches next), nothing after level 65; EarlyMoves puts them on `levelMoves` in place of the ROM's |
| `learnsets/Roles.lua`, `Checks.lua`, `Batches.lua` | The learnset audit's roles of the fully evolved Pokemon, its checks, and its batches by where each line is first met (for `tools/learnset_report.lua` and the tests) |
| `NewMoves.lua` | The moves the cart adds (Wave Crash, Liquidation, Lava Plume, Mud Shot, Poison Fang, Discharge, Leaf Blade, Shadow Sneak; the second wave: Dual Chop, Struggle Bug, Signal Beam, Snarl, Mirror Shot, Spirit Break, Pixie Slap, Psycho Cut, Vacuum Wave, Fire Fang, Ice Fang, Thunder Fang, Draco Meteor, Phantom Force, Foul Play, Triple Axel), put into the cache's moves table in memory before anything reads it |
| `InheritedMoves.lua` | MOVESETS GLEAMING's line moves: an evolved Pokemon of the player's learns its pre-evolutions' level-up moves (level-up offer, Rare Candy, Day Care, RELEARN, Candy Jar, Pokedex), never on `levelMoves` |
| `Options.lua` | The options, Polished's and mine, with EXTRAS |
| `GoldenrodPeople.lua` | The tea lady, the stone clerk, Mr. Hyper's brother and Mr. Efficient |
| `PokecomTables.lua` | The tables where the Judge Machine stood in Goldenrod's PokeCom Center, and the people at them |
| `DexNav.lua` | The DexNav |

### My extras

| Module | What it does |
| --- | --- |
| `Rivals.lua` | One engine for the extra rivals, with EXTRAS off removing them |
| `rivals/Cap.lua` | Cap's data and battles |
| `rivals/Laser.lua` | Laser's data and battles |
| `OrangeGyms.lua` | The four Orange gyms' doors, scenes, badges and daily rematches |
| `orange/Gyms.lua` | Their data |
| `OrangeTalk.lua` | The islanders' talks |
| `orange/Islanders.lua` | Their data |
| `Rogue.lua` | Trial Isle: the boat, the lobby, the tower's floors |
| `rogue/Rules.lua` | The run's state, the doors and the rewards |
| `rogue/Lines.lua` | Trial Isle's lines |
| `Annex.lua` | Trial Isle's second building: the Battle Hall's and the Battle Arcade's lobby, their rooms, the door shut with EXTRAS off |
| `annex/Lines.lua` | The annex's lines |
| `annex/Hall.lua` | The Battle Hall's rules: the ranks and their owner, levels, EVs, points, the sets by type |
| `annex/Arcade.lua` | The Battle Arcade's rules: the panels and their effects, the points, the five boards, the speeds, Dahlia's turn |
| `annex/Brains.lua` | The annex's Frontier Brains: Argenta's and Dahlia's classes, pictures, palettes, teams and flags |
| `Snapshot.lua` | Snapshots of the settled overworld, for the autosave and the retry |
| `Autosave.lua` | AUTOSAVE: the two copies apart from the save, and the CONTINUE question |
| `Retry.lua` | RETRY BOSSES: "Try again?" after a lost boss battle |
| `LevelCap.lua` | LEVEL CAP: the next leader's ace, the experience and the candies |
| `LeaderRematches.lua` | The sixteen leaders' daily rematches in their gyms after Red |
| `EggTutor.lua` | The Day-Care couple's daughter, who teaches egg moves |
| `Nuzlocke.lua` | NUZLOCKE: the first encounters, the clauses, the releases, the run's end |
| `Randomizer.lua` | RANDOMIZER and SEED: the mapping, the wild tables, the starters, the trainers |
| `Records.lua` | The seventeen achievements and their counters |
| `Missions.lua` | The daily missions: the draw, the counters, the boards in the Pokemon Centers, the rewards |
| `DailyWeather.lua` | The daily weather: three routes a day with rain, harsh sunlight or hail, on the map, in battle, on the sign and in the AGENDA |
| `ui/DayIcons.lua` | The Pokegear map's day icons: the outbreak, the weather, the contest, the gym rematches, the facilities |
| `UndergroundMarket.lua` | The Underground market: a seller in Goldenrod's Underground with five rows a day, one of each |
| `MysteryGift.lua` | The daily Mystery Gift: a row in the player's PC, a decoration or an item a day |
| `Bed.lua` | The bed in the player's room: sleep until morning, day, evening or night |
| `Celebi.lua` | Celebi's descent at the Ilex Forest shrine before its battle |
| `battle/QuickItem.lua` | SELECT on the battle menu uses the last item again |

### Screens (`ui/`)

| Module | What it does |
| --- | --- |
| `ui/HallTypes.lua` | The Battle Hall's type list with the ranks |
| `ui/ArcadeBoard.lua` | The Battle Arcade's roulette: the 4x4 board, the cursor, A stops it |
| `ui/Gbc.lua` | A small Game Boy Color compositor (maps, window, sprites, palettes) for the cart's screens |
| `ui/Hud.lua` | The battle HUD and the move info box |
| `ui/Summary.lua` | The summary's pages, the IV/EV page among them |
| `ui/Party.lua` | The party menu |
| `ui/Pack.lua` | The pack's art |
| `ui/Mart.lua` | The mart's screens and the TM counter |
| `ui/Naming.lua` | The naming screen |
| `ui/PhotoMenu.lua` | The new game's photo menu |
| `ui/PlayStyle.lua` | The play style screen |
| `ui/Pokegear.lua` | The Pokegear |
| `ui/Pokepic.lua` | The pokepic window |
| `ui/TypeChart.lua` | The Type Chart |
| `ui/BoxCard.lua` | Every bordered box as a card (FRAME "Gleaming"), the blue "more" arrow |
| `ui/SpeakerTab.lua` | The speaker's name on a tab over the text box (the texts' "Name: " and trainers), the yes/no highlight |
| `TextSpeed.lua` | TEXT SPEED's Instant: the dialogue box and the engine's typer put a page up whole |
| `ui/ItemIcon.lua` | An item's or badge's icon in the text box |
| `ui/MapSignBanner.lua` | The map sign's sliding banner |
| `ui/SongBanner.lua` | The song banner and the map sign's second line (the outbreak, the weather), queued on the sign |
| `ui/VaryColors.lua` | A mon's colours varied by its DVs |
| `ui/CandyJar.lua` | The Candy Jar's screen |
| `ui/WingCase.lua` | The Wing Case's screen |
| `ui/BillsPC.lua` | The storage system's screen |
| `ui/RelearnList.lua` | The move reminder's list |
| `ui/Pokedex.lua` | Polished's own Pokedex in the cart's look: the list, the entry's tabs, the mode menu, the search, the Unown Dex |
| `ui/pokedex/*.lua` | The Pokedex's parts: the list (`DexList`) and its screen and the Unown Dex (`ListView`), the entry's five tabs (`EntryView`), Area's nests and map (`Area`) and its frame (`AreaView`), the search's walk (`Search`) and page (`SearchView`), the mode menu's rules (`Mode`), the forms (`Info`), a list's paging (`Pages`) |
| `DexForms.lua` | The forms seen and caught, for the Pokedex |
| `ui/DexNavMenu.lua` | The DexNav's screen |
| `ui/EVEditor.lua` | Mr. Efficient's EV editor |
| `ui/ExtrasBar.lua` | The extras' screens' shared pieces: the bar, the footer, the hot row, the quantity |
| `ui/EVPanel.lua` | The six-stat EV panel the EV editor and the Wing Case share |
| `ui/OrangeCard.lua` | The Orange badges' art, for the trainer card's Badges card |
| `ui/Cursors.lua` | CURSOR MEMORY: FIGHT's and the bag's cursors |
| `ui/DexMoves.lua` | The rows of the Pokedex's Moves page |
| `ui/StatTags.lua` | STAT TAGS: the stat stages in the battle HUD |
| `ui/Ask.lua` | A YES/NO question over any screen |
| `ui/TrainerCardScreen.lua` | The trainer card: the licence and its Badges, Records and Stats cards |
| `ui/CardView.lua` | The trainer card's draw lists |
| `ui/MomentView.lua` | The moment screens' shared pieces: the bar with the moment's tile, the cards, the buttons |
| `ui/FileCard.lua` | The file card the save screen and the main menu share: the player's bust, the place, badges, Pokedex, time, the party |
| `ui/SaveView.lua` | The save screen: one question with two buttons, the file card, the "Saved" pill |
| `ui/TitleView.lua` | The main menu: the file card as Continue (one press), the other rows as buttons |
| `ui/EvolutionView.lua` | The evolution on a stage, and its result card: the stats gained, the moves learned |
| `ui/HatchView.lua` | The egg hatching on a stage, and the newborn's card: nature, ability, moves, egg moves |
| `ui/HallView.lua` | The Hall of Fame on a gold stage: each Pokémon's card, the team's photo with the player, the PC viewer opening each team on its photo |
| `ui/TradeView.lua` | The trade under a teal bar naming the partner, its stats panels as cards, and the closing card with both Pokémon; B skips to it |

## Building and running

```sh
tools/upstream.sh                     # .upstream/ = gen1recomp at the pinned commit, cart installed
POLISHED_ROM=<polishedcrystal-3.3.0.gbc> CRYSTAL_ROM=<crystal 1.1> \
  tools/cart_run.sh cart/tests/drivers/boot.lua
```

`scripts/test.sh` runs the ROM-free tests against the same checkout.

`tools/drivers.sh` runs every driver (or the ones named) in parallel instances, each with its own copy of `.upstream/` and of the LOVE identity (`--jobs N`, default 3). The story drivers (cherrygrove, violet, azalea, goldenrod) run in order in one instance, and each starts from the save the one before it wrote (`CHECKPOINT_DIR`), so the game is played from New Bark once per batch. A story driver named on its own starts from the last batch's save; `--fresh` plays it from the beginning when a change touches what came before. Results go to `/tmp/gleaming-drivers/<tag>/results.txt`. `--options on` plays them with the cart's own option rows on instead of Polished's defaults (see `tools/driver_seed.lua`), with its own story saves.

The drivers: `boot.lua` (the cart loads and imports), `data.lua` (Polished's data is in the engine; `CART_OFF=1` checks Crystal alone is unchanged), `newbark.lua` (the boot to the bedroom, the tileset conversion, and captures of the house, the town and the lab at four times of day; run it with `POKEPORT_BOOT_CINEMA=1`), `walk.lua` (down the stairs, out the door, the sign, the lab, Route 29 and Route 27), `talk.lua` (Mom's Pokegear event, Mom, Lyra and Elm, the lab's leave check, Elm's aide, and the songs that play), and `music.lua` (Polished's own songs: the engine's audio tables, the maps, `playmusic`, every song rendered on the synthesizer, and a list played through the game's music player), `starter.lua` (from a new game to the lab, the Cyndaquil ball, the nickname, and out of the lab with it), `route29.lua` (Polished's encounter tables, the split, and a wild battle in Route 29's grass), `items.lua` (Polished's items and TMs, the six pockets, Cherrygrove's mart, an item ball, a fruit tree and a hidden item, and the pack), `cherrygrove.lua` (after `starter.lua`: Route 29 to Cherrygrove, a Route 30 trainer, Mr. Pokemon, the Mystery Egg and the Pokedex, Elm's call, and the rival's battle, on Polished's trainer classes), and `sounds.lua` (Polished's own effects and cries: the cart's programs file, every effect and cry rendered on the synthesizer, and the engine's players; with `SOUNDS_WAV_DIR` set it writes each as a WAV for the listening test), and `stats.lua` (after `starter.lua`: Polished's six DVs, nature, ability slot, EVs and stat formula on the starter, trainer teams with their class layer and spreads, wild rolls, EVs from a knockout, a vitamin, Hidden Power, and an older save's mon converted), and `rules.lua` (Polished's formula on a scripted battle with the real data at the top and bottom rolls, the critical, accuracy, wild item and sleep rates, and a whole battle with no hook failing), and `moves.lua` (every move's effect has a record, one battle per move and side with no error, priorities, Trick Room, Low Kick against real weights, Bulk Up, hail, Toxic Spikes, and Mirror Coat against a special Normal move), and `abilities.lua` (every species in each ability slot in a short battle with no error, then real species with their abilities: Levitate, Sturdy, Intimidate, Volt Absorb, Cloud Nine, Liquid Ooze, Synchronize, Insomnia and Keen Eye), and `abilities2.lua` (real species with part 2's abilities: Static and Cursed Body at about 30%, Shadow Tag, Arena Trap, Run Away, Prankster, Magic Bounce, Regenerator, Rain Dish, Ice Body, Speed Boost, Aftermath and Infiltrator), and `fieldabilities.lua` (the abilities out of battle: the encounter rate and type pull by the lead, Natural Cure and Pickup after a battle, Magma Armor on an egg, and the walking poison), and `helditems.lua` (Polished's held items: the damage items against the same hit without them, the Speed items, Quick Claw at about 20%, the Choice and Assault Vest locks over a real turn, King's Rock at about 10%, Safety Goggles and the Clear Amulet), and `helditems2.lua` (the items that react: a Ground move against a Flying type, the Iron Ball and the Air Balloon, the Focus Sash, the Rocky Helmet, Life Orb's recoil, the Weakness Policy, the White Herb, the Power Herb, and over a real turn the Eject Button, Leftovers, the Black Sludge and the Toxic Orb, then the Smoke Ball), and `berries.lua` (Polished's berries: a Sitrus Berry under half HP, a Cheri Berry against Thunder Wave, a Liechi Berry in a pinch, a Jaboca Berry on a contact hit, Bug Bite on a Sitrus Berry and a Leppa Berry over a real turn), and `texts.lua` (Polished's battle texts: the menu's labels, the "Foe" prefix, a wild battle's opening, used-move, stat, faint and experience lines, and the third stat stage), and `hud.lua` (Polished's battle HUD: both HUDs with a status, gender, the shiny star and the caught ball, the weather icon in rain and sun, the move info box for a physical, a special and a status move, and a trainer battle's ball rows with their borders), and `summary.lua` (Polished's summary: every page and the cart's fifth, the move info and a move swap, the mon switch onto the next mon and an egg, and B out; then the orange page for a catch, a hatch and a trade, two egg pages, and the caught data the engine's setters write), and `party.lua` (Polished's party menu: the list with six mons, the submenu, an egg and its submenu), and `items2.lua` (Polished's bag: the medicines' amounts and lines, the PP items, a Super Potion from the pack, a TM taught and kept, the stones, the Old Rod's groups and hooked item on Route 32, and Sweet Honey in the grass), and `evolve.lua` (Polished's evolution rows on real mons, the Linking Cord rows at 37, a King's Rock used on Poliwhirl through the evolution screen with its personality kept, a Rare Candy on Machoke), and `violet.lua` (on from `cherrygrove.lua`: Sprout Tower, Falkner in Dark Cave and in his gym, the Old Rod, Union Cave, a lost battle's whiteout and Lyra's lesson), and `azalea.lua` (on from `violet.lua`: Azalea, Kurt and Slowpoke Well, the Apricorn Box, a fruit tree and Kurt's Fast Balls, Bugsy, the rival, Ilex Forest's apprentice, Farfetch'd and Cut, and the Exp. Share aide), and `balls.lua` (Polished's capture: Poke Balls at a wild Pidgey from the battle screen, the odds over many throws, the Heavy Ball's rate kept for the battle, a Heal Ball and a Friend Ball catch), and `debts.lua` (phase 6's debts: an item, a key item and a TM received with their icons, Route 32's hidden grotto over three days, an egg's shake by its hatch cycles and two Pidgey in other colours), and `goldenrod.lua` (on from `azalea.lua`: Route 34, Lyra at the Day Care, the Odd Egg and a laid egg, Goldenrod's Bicycle, the Radio Card quiz, Whitney's gym and the Plain Badge, the PokeCom Center with the engineer and Cap at its tables, and the Department Store), `pokecom.lua` (the PokeCom Center's tables where the Judge Machine stood: the corner's blocks, each seat drawn as the room's stool, the six people at the tables and their lines, the hidden Rare Candy), `ai.lua` (Polished's trainer AI in real battles: AI_Basic, AI_Types into Levitate, a Whitney-class Miltank's Attract, Rollout and Milk Drink, a switch to a better matchup, and a Super Potion), and `park.lua` (the Bug-Catching Contest: Polished's tables, the entry on a Tuesday, a catch with Park Balls, the judging with Polished's score and first prize, and the officer's day check), and `screens.lua` (Polished's pack art in every pocket, for both genders, and the Type Chart), and `ecruteak.lua` (the Squirtbottle from the Flower Shop, Sudowoodo from the bag, the Charm tutor, Rei's blessing and Polished's happiness), and `debts8.lua` (phase 7's debts: the TM pocket's descriptions, "Cancel", the map sign's banner on a route and a town, and the Park Ball icon), and `debts9.lua` (phase 8's debts: the Lake of Rage's red Gyarados with its form, DVs, opening, colours and Red Scale, a ball refused at a Pidgeot in the air, a Great Ball from the bag on a party mon, a Route 34 night slot's form and Magikarp's patterns), and `mahogany.lua` (Route 42 to the Lake of Rage: Lyra's battle and HM Whirlpool, Kiyo and his Tyrogue, Mahogany's Rage Candy Bar, the Rockets' mart, Route 43's toll, the red Gyarados and Lance, the Hidden Power guru, the Magikarp guru and his house's sign, the Lake's wild Magikarp), and `hideout.lua` (the Rocket Hideout and Pryce: Lance at the mart's stairs, B1F's cameras, traps and secret switch, the passwords, the rival, Petrel, Ariana with Lance, the Electrodes and TM Thief, then Pryce's ice, the Glacier Badge with its line and icon, TM Avalanche and Elm's call; `HIDEOUT_FROM=gym` starts at the gym), `radiotower.lua` (Goldenrod taken, the Radio Tower's 1F to 5F, Petrel and the Basement Key, the switch room's rival and shutters, the Director's Card Key, Proton, Ariana, Archer and the Clear Bell, then the daily Lucky Number's Master Ball; `RT_FROM=underground` starts with the Basement Key, `RT_FROM=lucky` with the tower cleared), `candyjar.lua` (the Candy Jar: the candy man's gift, his shop with a full jar's "no room", and the jar on a party: no effect at L100, an Egg, an empty size, Cyndaquil from L12 to L17 with its stats box, move and evolution, and "Only 2" XL on a L98 Pikachu), and `morty.lua` (the Burned Tower's rival and fall, the beasts' scene, a roamer caught on Route 37, Morty's dark floor and the Fog Badge, Bellchime Trail), and `debts10.lua` (phase 10's debts: Route 41's whirlpool crossed by Polished's rules, the Whirl Islands to the empty Lugia chamber with an item ball and a hidden item, and the Department Store 5F twin's daily Berry), and `icepath.lua` (Route 44, the Ice Path's HM Waterfall and its four boulders pushed with Strength into the holes and found again on B2F, down and out to Blackthorn City, its Pokemon Center and the Move Deleter), and `blackthorn.lua` (Clair's gym with 2F's boulders pushed into their holes and 1F's pits filled, Clair, the Dragon's Den over the pond and through B1F's whirlpool, the Shrine's five questions, the Rising Badge and Elm's Master Ball call, TM Dragon Pulse, Dratini with Extreme Speed, and Routes 45 and 46 down their ledges to Route 29), and `victoryroad.lua` (Route 27 by Surf and its rest house, Tohjo Falls with Waterfall, Route 26's two houses, the League's gate and the closed way to Route 28, Route 23's eight badge checks, the Victory Road with the rival, the Indigo Plateau and its Pokemon Center), and `league.lua` (the four Elite rooms with their doors, Lance, Mary and Oak, the Silver Trophy, the Hall of Fame, the credits, CONTINUE to New Bark, RespawnOneOffs and Elm's S.S. Ticket call), and `newgame.lua` (Polished's new game: the main menu's rows, the clock, Elm and Glaceon, the photo menu with Crys, "So this is you?", the naming screen, the shrink, the bedroom as Crys and a battle with Crys's back pic), and `title.lua` (Polished's boot from the copyright card: the GAME FREAK splash, the intro movie, the title, START to the main menu, and A in the movie skipping to the title), `debts11.lua` (phase 11's leftovers: Cherrygrove's mart, Goldenrod's TM counter, Surf's pokepic, a red Gyarados in the Hall of Fame and the credits' heading), `naming.lua` (Polished's naming screen: the player as Crys, the case switch, a ligature, Del, End, a shiny mon's nickname and a box), `options.lua` (Polished's play style screen at a new game: the intro, the rows, a description, every row changed, START to Elm's speech and the bedroom; the stat formula reading them, the GLEAMING page in OPTIONS, SHINY ODDS Always, the Pokedex's SELECT shiny view with and without the Shiny Charm, and a save read back), `pokedex.lua` (Polished's Pokedex as the ROM runs it: the list, Info, Bio, Stats, Moves, Evolution, Area, the mode menu, the Unown Dex and the search, against the ROM's screenshots, `chevrons.lua` (EFFECTIVENESS: ×, ▲ and nothing on a wild Pidgey's FIGHT list, with the row on and off), `summary12.lua` (the summary's IV/EV page: IVs, the star and the Hyper Training mark, EVs and their total under each EV GAIN, PERFECT STATS), `summaryhp.lua` (the Stats tab's Hidden Power line: ??? without the Type Prism, the type with it), `summarydex.lua` (START on the summary: the START Dex hint on the three tabs, nothing before the Pokédex, Quilava's entry on Moves with UP and DOWN staying on it, B back to the same tab, nothing for an egg), `relearn.lua` (RELEARN under Switch, the reminder's list and a move learned, nothing to relearn, Surf forgotten, and Cianwood's Move Maniac with and without a Gold Leaf), `wavecrash.lua` (Wave Crash, the cart's own move: its record, its animation from both sides with pictures, and a turn with a third of the damage back), `newmoves.lua` (the cart's other seven moves: each record, each animation from both sides with pictures, a turn of each, Mud Shot's Speed drop and Shadow Sneak's priority; `NEWMOVES_ONLY` plays some), `movesets.lua` (MOVESETS: a Bellsprout raised to 20 under POLISHED and GLEAMING, a new one at 20, RELEARN at 25, the Pokedex's moves page, a Galarian Slowpoke, a Victreebel raised to 29 offered Weepinbell's Knock Off with RELEARN and the Pokedex listing Wrap, a wild Victreebel unchanged, and a GLEAMING save loaded), `goldenrod12.lua` (Goldenrod's new people: the mint tea in the Flower Shop, the stone clerk on 4F, Mr. Hyper's brother's Bottle Cap and Hyper Training, and Mr. Efficient's EV editor), `aides.lua` (Prof. Oak's Route 38 aide: the Soothe Bell in place of the Linking Cord at 29 and 30 kinds caught, and no Linking Cord given or sold), `dexnav.lua` (the DexNav: Route 29's grass page at each period, an uncaught Hoothoot called at night, SELECT, surfing on Route 32 with an Old Rod, and no DEXNAV in the contest), `box.lua` (Polished's box from Cherrygrove's PC: the screen, the cursor, Deposit, Withdraw, Switch within a box and across boxes, the last healthy mon, a Berry to the bag, Release, the swap and item modes, Change, Theme, Rename, B, and BOX in START), `scaling.lua` (DIFFICULTY and the level scaling: Falkner and Mikey with Bosses and All against a party at 30, a boss's Haunter raised to a Gengar, Ultra and Hard, WILD SCALING and SCALE FROM on a Route 29 roll), and `exp.lua` (Polished's experience in wild battles: Old, the held Exp. Share's split, Gen 6 and Reduced with their one line, New's 742, No with the EVs only, and a catch), `cap.lua` (my extra rival Cap: his class, picture, palette and theme; the gate's can-lose battle lost and won; Route 36 lapsed and met; the Lighthouse, Mahogany, Route 26 and Vermilion), `laser.lua` (my extra rival Laser: his class, picture, palette and theme; each of his five battles from its moment, walked up to from off screen with Zinnia's song first; Route 33 lapsed; Blackthorn waiting for the Rising Badge), `retryrival.lua` (RETRY BOSSES against my extra rivals: Cap's catch-up in Ecruteak lost and Laser's Route 38 battle after the gate's scene lost, each with the retry card and Try again back before the battle), `orangegyms.lua` (my four Orange gyms: the leaders' classes, Cissy's refusal, Rudy's gym through Shamouti's Merchant door and Luana's through Valencia's opened door with their guides, statues and trainers, Danny's and Cissy's roofs, the badges and TMs), `islanders.lua` (the fourteen islanders and the Tourist Center's guide, 3.2.3's TODO lines by day and at night, the trainer card's ORANGE page, and Rudy's daily rematch once Red is beaten), `rogue.lua` (Trial Isle: the sailor from Vermilion's ferry gate, the lobby and its records, a run with the bag through a trainer, a wild mon, an item, a heal and the floor 5 boss, saved and resumed in the hallway, the floor 10 boss won, a run without the bag lost, a run quit at the clerk, and the sailor back), `rogue2.lua` (Trial Isle's ??? rooms: the BP vendor, the hard trainer, the strong wild mon, the trainee nurse and the empty room; the floor 10 prize to the PC, kept with every box full and handed over; the records), `brains.lua` (Palmer's and Thorton's gold teams on a streak of 35, beaten), `annex.lua` (Trial Isle's second building: its sign and door, the lobby's two desks, nurse and records, the two battle rooms, and the door shut with EXTRAS off), `hall.lua` (the Battle Hall: ten wins on Dragon, Steel and Ghost, saved and resumed, a loss, the ranks reset by another Pokemon), `hall2.lua` (Argenta, the Hall Matron, at the 50th win: silver, the flag on the records sign), `arcade.lua` (the Battle Arcade: seven panels over seven wins, SWAP, the weather, a status, a level, the berries, a stage and the points; saved and resumed with a new roll, a loss), `arcade2.lua` (the roulette's board stopped before seven battles, Dahlia the Arcade Star at the third challenge's seventh battle, silver, the flag on the sign), `radio.lua` (the cart's two stations: CHILL CHANNEL and BATTLE CHANNEL tuned, A, the gear closed, a warp, the song's end, a battle on each, dead air; the song banner and the outbreak's line), `missions.lua` (the daily missions: the draw, three Centers' boards, the AGENDA, a reward, the next day), `weather.lua` (the daily weather: the draw, rain, sun, hail and none on the map and in battle, the sign's lines, the AGENDA and the map's icons), `market.lua` (the Underground market: closed before the Radio Tower, five rows, a row bought and sold out, the bargain flags untouched, the next day), `gift.lua` (the daily Mystery Gift: the PC's row, today's gift, none twice a day, a month of gifts, the PC when the bag is full), `bed.lua` (the bed: night at noon, morning at night on the next day, no heal, already, cancel), `dusk.lua` (New Bark from day to evening in steps, the evening at 17:00, a pinned interior unchanged), `gameclock.lua` (the game's own clock: 20 game seconds a real second at any speed, a period change and a midnight while standing in New Bark, the contest's stopwatch on the PC's time), `celebi.lua` (the GS Ball chain: the Wonder Trade's spiky-eared Pichu after the Elite Four, Kurt, the shrine's descent and the wild Celebi), `inverse.lua` (CHALLENGE INVERSE: the chevrons on the inverse chart, an immunity turned super effective, RECORDS 2), `quickitem.lua` (SELECT's item: none yet, a Potion again, a Poke Ball at once, none left; the party's "can evolve" mark), `textbox.lua` (the text box as a card: FRAME Gleaming after the first boot and its row in OPTIONS, a line with the blue arrow, yes/no, the party screen, a mart, OPTIONS and a wild battle's boxes, the speaker tabs: a name taken off the text, the player's token and a change at a paragraph, a plain line and a gym sign with none, Route 30's Youngster Joey; TEXT SPEED's Instant against Mid; then the dialogue and the party on Polished's frame 1), `save.lua` (the moment screens' save screen and main menu: the file card over Goldenrod with six minis and an egg, one question with Save and Cancel, Saving and the Saved pill with a file already on disk, the main menu's lit card and buttons, one press continuing, and the menu with no save), `trade.lua` (Mike's Abra-for-Muscle trade on the screen alone: each beat under the bar, the panels, the closing card, then B to skip), `halloffame.lua` (a six-Pokémon team inducted on the screen alone: the slides on the stage, the cards, the photo waiting for A; then the PC's viewer over two teams), `hatch.lua` (an egg hatching through the world's HatchEggs: the green stage, the newborn's card with its egg move, then the world's lines and the nickname question), `servicescreens.lua` (the service screens: no special opens Crystal's Battle Tower menu, Goldenrod's, Celadon's and the Rocket Hideout's elevators with a ride and the current floor, the Bank of Mom's deposit and withdrawal capped; the contest's comparison with Keep, the decorations with no Exit or Cancel row, the Day-Care's card; a letter read from the party with its holder, the mailbox's cards with six letters, the scroll and the submenu; a letter written from the party's held-item menu on the naming keys and from the PC's push). `debugmenu.lua` (the debug menu: every map in one warp row with a walkable landing, DEBUG as START's last row, warps to Goldenrod City, its Department Store and Union Cave through the menu, the heal, the save's mark and copy, the three switches, and DEBUG on the file card). `route.lua` holds the story drivers' helpers (walk, warps, ladders, talk, the nurse, battles on the way, over land and sea with Surf, up a waterfall, and boulders pushed with Strength); `walking.lua`'s route hops ledges. `walking.lua` holds the walking and talking helpers that the world drivers (`walk.lua`, `talk.lua`, `starter.lua`, `route29.lua`, `items.lua`, `cherrygrove.lua`, `fieldabilities.lua`) share. Screenshots go to `SHOT_DIR` and never into the repository: they are Polished's art.

Every driver gets three checks for free from `L.pass` (`tests/drivers/checks.lua`, phase 31): the save it leaves goes through the round trip SAVE and CONTINUE make (encoded, decoded, migrated, normalized, validated and encoded again, the same text and nothing quarantined), the state's sanity (the party, the bag's items and pockets, money and BP, the map), and no error the engine or the cart caught and logged while it ran. A finding fails the driver. Known harmless ones are listed with their reason in `tests/drivers/checks_allow.txt`; `L.skipCheck(name, reason)` turns one check off for one driver; `DRIVER_CHECKS=report` only reports, `off` skips them.

`tools/longrun.sh` is the long run (phase 31): the story drivers in order on one save, from a new game on, each a process of its own that resumes the save the one before it left, in an instance and with saves of its own. It runs with `DRIVER_CHAIN=1`: a story driver's `L.start` loads its `<segment>-start` save and asserts what its stand-ins would have set instead of setting it, and `L.pass` saves the next segment's start. Battles are assisted and logged (`assist:` lines: the party raised to a level per segment with the evolutions and moves a raise skips, healed before leaders and rivals and before any trainer when the party is under half its HP, the move picked against the foe, HM users added where the story gives none, Oak fought with stand-in mode's six); EXTRAS and Lyra's calls are on, every other option at its default. `--from` and `--to` run part of it from the last run's saves, `--half johto|kanto` one half, `--fresh` from a new game. It writes `ledger.md`: per segment its time, its stand-ins and assists, its checks and the game's state. It runs at each phase's close and on demand, never in a PR's battery: the whole game, 26 segments to Red, takes about 30 minutes alone on the machine (each half about 15), so run it beside nothing else or as two halves.

`cart_run.sh` needs `love` (11.x), `luajit` and `xvfb-run`. It imports Crystal into the LOVE identity `pokeport-test-caches` the first time (or uses `CART_IDENTITY`).

To play it: build it into a gen1recomp install's `mods/` folder (`cart/build.sh <gen1recomp>/mods`), start the launcher, give the mod the Polished ROM in its import panel, and play Crystal.
