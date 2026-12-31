# How Gleaming Crystal differs from the ROM

Gleaming Crystal plays Polished Crystal 3.3.0's game, read from your own ROM, on gen1recomp's engine. Almost everything is the ROM's, but not all of it. This page lists every difference the project knows of, and for each one says which kind it is:

- **My choice**: I decided to play it another way.
- **Engine**: gen1recomp's engine does it its own way, and the mod is not allowed to change the engine (it runs on gen1recomp unmodified).
- **ROM bug, fixed** or **ROM bug, kept**: Polished Crystal's code does something it clearly did not mean. Some of these the mod plays as meant, the others as the ROM does.
- **Not done**: a corner of the ROM the mod does not play yet.

My additions (new rivals, gyms, Trial Isle, the Battle Hall and Battle Arcade, the leaders' gym rematches, the egg-move tutor, the RECORDS pages, the AGENDA card, the daily outbreaks, the DexNav chain, and my options, the Nuzlocke, the randomizer and the challenges among them) are not differences in this sense: they are new content, listed in [extras.md](extras.md), and the EXTRAS option switches off the ones you would meet without looking for them.

## My choices

- **Trade evolutions without trading.** The four Linking Cord evolutions (Kadabra, Machoke, Graveler, Haunter) happen by level at 37. The nine trade items (King's Rock, Metal Coat, Dragon Scale, Up-Grade, Dubious Disc, Protector, Electirizer, Magmarizer, Charcoal) are used from the bag on the Pokemon, like a stone. A real trade holding the item still evolves it. The Linking Cord has no use, so no one gives or sells it: Prof. Oak's aide in the Route 38 gate gives a Soothe Bell for 30 kinds caught instead, and Celadon's Dept. Store no longer stocks it.
- **The move tutors are free.** Polished's 28 move tutors ask for a Silver Leaf and Cianwood's Move Maniac for a Gold Leaf; here they all teach for nothing, and their lines no longer name a price. Leaves come from wild Oddish and Bellsprout, so the cost only meant catching them again and again. The leaves are still found and sold.
- **HM moves can always be forgotten** when a move is learned, at level up, by TM, tutor or RELEARN, or in battle. Polished keeps a failsafe for Fly, Surf, Strength and Whirlpool when the HM is not in the bag.
- **The options start at Polished's defaults**, and the options that are mine start off: difficulty Normal, level and wild scaling off, EXP RATE 100%, the effectiveness marks off, SHINY ODDS the ROM's own. EXTRAS starts on, and DAY LENGTH starts at 72 MIN (see below); its PC CLOCK is Polished's way.
- **Some comforts start on**: CURSOR MEMORY, STAT TAGS, AUTOSAVE (which never writes your save), PIC LOOP and the Pokedex's Moves page. None changes a rule of the game, and all but the Moves page can be switched off.
- **The Pokedex is drawn in the cart's own look**: a grid of thirty minis with the species' card, an entry of five tabs (Info, Stats, Bio with the evolution line and Met: N, the level-up Moves, Area), a search page of seven rows and an Unown Dex in the list's shape. The model is Polished's (the orders, the forms, the search's walk, the area's nests, the shiny view); Area keeps Polished's map.
- **Pages that only show information are always there**: the Pokedex's evolution page and encounter count, the Pokegear's AGENDA card and RECORDS 2. The DexNav chain only rewards, so it is always on too; the daily outbreak adds a wild slot on one route and goes with EXTRAS Off. Every option of mine that changes a rule (QUICK HEAL, CHALLENGE) starts Off, except MOVESETS, which starts on GLEAMING (see below).
- **MOVESETS GLEAMING** (the default; MOVESETS POLISHED brings back Polished's learnsets) replaces every learnset but four (Ditto, Unown, Wobbuffet, Wynaut) with a list of my own, written whole so that each Pokemon's moves fit its stats and its role, with nothing after level 65. The moves follow what the newer games teach each species where Polished has them; the levels are mine, on a power curve. The cart adds 24 moves Polished's ROM has no room for (its move table is full): 23 from the newer games and Pixie Slap of my own, each on an effect the game already has, with animations made from Polished's pieces. Under POLISHED no list teaches them. GLEAMING also lets the player's evolved Pokemon learn their pre-evolutions' level-up moves (Polished's move reminder reads only the Pokemon's own species): each move the evolved Pokemon has no row of its own for comes at the level of the nearest pre-evolution that learns it, on a level-up, a candy, in the Day-Care, from RELEARN and on the Pokedex's Moves page. Wild and trainer Pokemon keep Polished's list. See [extras.md](extras.md).
- **Twelve new TMs and five new tutor moves.** TM76 to TM87 and five move tutors in the world teach moves from the newer games that Polished does not have, with either MOVESETS. Discharge (TM87) and Lava Plume were never taught by TM or tutor in the newer games; who learns them is mine. The HMs come after TM87 in the TM pocket. Every move tutor wears one purple sprite that only tutors use. See [extras.md](extras.md#new-tms-and-move-tutors).
- **MOVESETS GLEAMING also changes who learns each TM, HM, tutor move and egg move.** The ROM's learners all stay, and the Pokemon the newer games teach the move to are added; egg lists also grow with moves of the line's other role, marked as mine; a regional form has lists of its own instead of its species'. MOVESETS POLISHED brings back the ROM's lists.
- **A critical capture shows.** Four little stars fly out of the ball as it shuts, and "A critical capture!" comes before "Gotcha!" or the broke-free line. Polished marks one only with Sfx_CriticalCapture and the single shake; how often one comes and the shake are the ROM's.
- **A critical capture always catches.** Polished (like the official games from Gen 5) makes one wobble check after a critical, which can fail; the cart skips it. CATCH RATE counts it so.
- **Team Rocket's teams are rewritten** (with EXTRAS on): every grunt, scientist and executive row keeps its size and levels, with species chosen by hand by place and executive (the Meowth forms, Houndour, Sneasel, Murkrow, Hisuian Qwilfish, Tyranitar for Archer's last battle and Giovanni). Rattata, Zubat, Koffing and Grimer go from half of the Rockets' Pokemon to about a third. Ariana, Jessie & James, Giovanni's Mewtwo and three scientists are Polished's. With EXTRAS Off every Rocket has Polished's team. See [extras.md](extras.md#team-rockets-teams).
- **A regional form evolves by its own rows** under LEVEL SCALING (a Galarian Meowth into Perrserker, a Hisuian Qwilfish into Overqwil), keeps its types and learns its own moves, also on a trainer's row with no moves of its own (a Galarian Corsola has Ghost moves, not Corsola's Water ones).
- **Some trainers carry a shiny Pokemon** (with EXTRAS on): the rivals' starter, about one boss in three and one ordinary trainer in forty, always the same one. Only the colour changes. Polished's own shiny trainer Pokemon (Lance's Dragonite and a few more) stay. See [extras.md](extras.md#shiny-trainers).
- **Random phone calls come twice as often.** The registered trainers ring after half the ROM's wait: 10 minutes after a call, then 5, 3 and 2 while each try loses the coin flip, where Polished waits 20, 10, 5 and 3. That is about one call every 14 minutes of walking instead of every 27. The coin flip, the maps with no signal and who may call are the ROM's.
- **A phone trainer's rematch or gift waits for you.** When a registered trainer asks for a rematch or says they have an item for you, the offer stays (and the Pokégear's phone list and AGENDA keep showing it) until you battle them or pick it up, on any later day. Polished drops both at midnight if you have not gone that day.
- **The game keeps its own clock.** The hour, the weekday and the day come from a clock kept in the save, a day every 72 real minutes by default, not from the PC's clock, and it runs only while a save is loaded. A new game starts on a Monday and Mom asks neither the weekday nor about daylight saving time; the bed moves time forward, to the next day when it must, so the daily events renew. The Bug Contest's 20 minutes and the phone's call waits stay in real time. DAY LENGTH PC CLOCK brings back the PC's hour. See [extras.md](extras.md#the-games-clock).
- **Route 31's Finch waits to be spoken to.** The trainers who battle once you have beaten everyone else on their route stand still in Polished, all but Finch, the first: he spots you, plays the encounter tune and walks up to say he will not battle yet. Here he is like the others, and says it when you speak to him.
- **A roaming Raikou, Entei or Suicune flees on a 25% roll** each turn, unless it is trapped, asleep or frozen, instead of fleeing at once.
- **The credits roll** after the Hall of Fame has one more act, before the copyright: Gleaming Crystal, a mod by me, based on Polished Crystal by Rangi42 and contributors, and on gen1recomp in its license's own sentence.

## Engine

- **The credits roll is gen1recomp's own** (its port's staff on Crystal's machinery), not Polished's `CreditsScript`, which is Game Freak's Crystal staff and which the engine leaves out on purpose.
- **"Laser" has no accent.** The engine's font for Gen 2 has no glyph for Polished's `á`, which prints as a blank, so my rival is spelled without it.
- **No forfeit.** Running from a trainer battle is refused with the engine's own line; Polished asks whether you want to forfeit.
- **The end-of-turn order is Crystal's.** Poison, burn, Leech Seed and Curse hurt after each Pokemon's move, as in Crystal; Polished does them all at the end of the turn, after the weather.
- **U-turn, Volt Switch, Baton Pass and the Eject Button and Eject Pack send in the first able Pokemon in party order**, with no party menu in the middle of the turn, as the engine's own Baton Pass does. A trainer's U-turn also takes its next Pokemon rather than the one Polished's switching AI would pick.
- **Battle animations cannot be skipped with B** on gen1recomp v0.4.2 and v0.4.7. On the engine the mod used before, skipping a catch's animation made the thrown ball vanish; v0.4.2 removed the skip.
- **A few lines differ in battle**: when a trap ability stops an escape, the line does not name the ability; a move bounced back prints "used" a second time.
- **Celebi's descent at the Ilex shrine** is drawn with Celebi's party icon over the map, for the ROM's length, not with the ROM's own Celebi sprite and its frames.
- **Contact abilities trigger once per move**, not once per hit, so a multi-hit move rolls Static once.
- **Vending machines**: buying about 80 drinks in a row without closing the machine's menu crashes the game. Each purchase starts the machine's script again inside the last one, and gen1recomp's script runner runs out of room. Close the menu and talk to the machine again every few dozen drinks.

## ROM bugs, fixed

- **The Move Reminder lists each move once.** The ROM's check for repeats never runs, so a species with a move twice in its level-up table lists it twice.
- **Nobody says "Object event".** The ROM leaves about a hundred people without a script of their own, and talking to one prints that debug line. Nearly all of them only stand in a scene, but two stood where you could walk up to them: the owner of the lost Pikablu waited in Noisy Forest a few steps from it, and now shows up only when you find the Pikablu (Rocky Beach's boy tells the story), and the picnicker outside the Battle Tower has a line. The rest only turn to face you.

## ROM bugs, kept

These play as the ROM does, because the ROM's behaviour is what a player of Polished Crystal knows.

- **The Battle Factory's type hint** counts only the first opponent's first type. It says "favors X" when that type appears twice among the opponent's three, and otherwise that there is no preference.
- **A critical capture** happens at a Pokedex count "at most" the threshold, where the table's comment says "less than".
- **A Soothe Bell or a Luxury Ball adds 1 happiness** on events that give none.

[share-back.md](dev/share-back.md) has each of these with the ROM's code, written so that they can be reported to Polished Crystal.

## What 3.3.0 changed

For whoever comes from Gleaming 1.x or from Polished 3.2.3: these are not differences from the ROM. Polished Crystal 3.3.0 changed them, most of them bugs of 3.2.3, and the mod plays them as 3.3.0 does.

- **The Heavy Ball** changes the catch rate for its own throw only, not for the rest of the battle, and its weight bands end at 204.8, 307.2 and 409.6 kg.
- **The Moon Ball** works on every Pokemon that evolves with a Moon Stone, Eevee among them.
- **Room Service** is no longer used up on entry when Trick Room is not up.
- **Low Kick** uses the higher power at the exact weight of each step (10, 25, 50, 100 and 200 kg).
- **Facade** is not weakened by its user's burn.
- **Sound moves** damage the Pokemon behind a Substitute.
- **Elm** no longer asks where Togepi is right after you showed it to him.
- **Encore and Disable** last a fixed three and four uses of the move, whoever was faster, and Encore ends when the move runs out of PP.
- **A Substitute** that takes a hit, or breaks from it, also stops the abilities and items the hit would set off. It takes False Swipe whole, and it no longer stops the damage of Wrap and the like.
- **Counter and Mirror Coat** answer a hit that took nothing (Endure on 1 HP), for 1 HP.
- **The odds** of a wild Pokemon's item, Effect Spore's three statuses, Shed Skin, thawing and hitting yourself in confusion are exact fractions, not bytes out of 256.
- **Skill Swap** shows both abilities, and a copied Neutralizing Gas does nothing.
- **Mold Breaker** also ignores Bulletproof, and the Levitate of a Pokemon its Roar brings in over Spikes. Dragon Claw, Metal Claw and Shadow Claw count as slicing moves (Sharpness), and X-Scissor has its high critical rate.
- **Moody's** drops are answered by the White Herb and the Eject Pack. The Binding Band counts as the trap is set.
- **Hustle, Pressure and Vital Spirit** raise the level of a wild Pokemon half the time. **Intimidate and Keen Eye** turn away those five levels below or more. In **long grass** the common slots come up less.
- **The fossils** at Pewter's museum are taken only once the Pokemon is yours. With the party and every box full, you keep the fossil.

## Not done

- **Silph Co. 3F's shop** opens as a standard mart with the standard lines; on the ROM it is a buy list with an employee's lines.
- **Inver's gym**: the trainers' AI guesses damage with the normal type chart, so they pick moves as in a normal battle (the damage itself uses the inverse chart); the score counts every hit of a multi-hit move.
- **New Game+ and the Music Player** are not in.
- **Giovanni's Armored Mewtwo** does not start its battle with every stat raised one level, as it does on the ROM.
- **3.3.0's lights and tracks**: the lamps and windows that light up at night, the glows, and the tracks people leave in the sand are not drawn.
- **3.3.0's random rain** is not in: the mod's daily weather takes its place. The places where it always rains, and Zapdos's storm, are.
- **A save exports to a cartridge `.sav` only with boxes 15 to 20 empty.** The mod has Polished's 20 boxes and a Crystal `.sav` has 14. gen1recomp's export keeps boxes 1 to 14 and drops the rest without a word, so the mod refuses an export while boxes 15 to 20 hold Pokemon, and says which boxes. Move those Pokemon to the first 14 boxes, then export. The mod can only refuse once it has loaded: an export from the launcher before any game was started this session goes through the engine alone, and loses those boxes. A `.sav` imported into the mod is plain Crystal's save: its Pokemon keep Crystal's stats (see [install.md](install.md#the-mod-alone)).
- **Not tried with the mod**: the launcher's Box panel and gen1recomp's online play (trades, battles). They may work; nobody has played them with the mod.

If you find a difference that is not on this page, please report it (see the [README](../README.md#reporting-a-problem)).
