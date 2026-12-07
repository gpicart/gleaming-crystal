# Plan: the Game Corners' prize counter

Written 2026-11-27 from a brainstorm. I asked for better Game Corner prizes and a menu that matches the rest of the game. The brainstorm offered the shop's cards on each of the two vendors, or one screen with shelves; I chose **one screen with shelves, with a new shelf of items** (option B). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at d4756a4.

## Where we are

Both Game Corners (`GOLDENROD_GAME_CORNER`, `CELADON_GAME_CORNER_PRIZE_ROOM`) have two vendors, one for TMs and one for Pokémon. They are the ROM's scripts, run by the engine as they are: a text menu of three rows and Cancel (`loadmenu`, `verticalmenu`), the coins in a box (`Special_DisplayCoinCaseBalance`), `checkcoins`, a yes/no, `givetmhm` or `givepoke`, `takecoins`. The cart has no module for them.

- A TM's row says "TM35    4000": no move name, no description, nothing tells a TM already owned.
- A Pokémon's row says its name and price: no level, nothing tells one already caught.
- The prizes:

| | Goldenrod | Celadon |
|---|---|---|
| TMs | Flamethrower, Thunderbolt, Ice Beam (4000 each) | Double Team 3500, Toxic 5500, Giga Impact 7500 |
| Pokémon | Abra Lv5 200, Cubone Lv10 800, Clefairy Lv15 1500 | Mr. Mime Lv10 3333, Eevee Lv20 6666, Porygon Lv30 9999 |
| Items | none | none |

- A coin costs ¥20 at the coin vendor (50 for ¥1000, 500 for ¥10000).
- The fixed levels are useless by the time the player has coins to spare: wild Pokémon and trainers follow the badges, the prizes do not.
- `TmSources.lua` (the TM Radar and the Pokédex's TM sources) finds the prize TMs by reading those scripts: a `givetmhm` in a script that also has a `checkcoins`.

## What the player gets

For comparison, today's menu (redrawn) and the option I did not choose:

- **One prize screen**, opened by either vendor, in the shop's look: the dark bar with the coins in gold at the right, the shop's cards under it.
- **Three shelves**, TMs, Pokémon and Items, as tabs on the bar. Left and right change the shelf, as the bag's pockets. The TM vendor opens it on TMs and the Pokémon vendor on Pokémon.
- **A TM's card**: the move's name, the TM's number, the move's description, the price. A TM already owned says "Owned" in the price's place and cannot be taken again.
- **A Pokémon's card**: its party icon, its name, the level it would come at, its type and one short line, the price. A small ball beside the name when the species is already caught.
- **An item's card**: the shop's card as it is, with how many are in the bag.
- A price the coins do not reach is red, as in the shops.
- A picks a prize: "{name}? Is that right?" with yes/no, as Buena's counter. One at a time for TMs and Pokémon; items ask how many with the shop's quantity panel.
- B leaves. The vendors keep their hello and their goodbye, and the no-Coin-Case line.

The mock-ups are drawings on the game's pixel grid with the cart's small font, not shots of the game. The descriptions of the Pokémon in them are placeholders.

## The prizes

- **TMs: unchanged.** Both corners keep their three TMs and prices.
- **Pokémon: same species and prices, the level follows the badges.** A prize Pokémon comes at the level of the wild Pokémon for the player's badges (the table the badge-relative wild slots use, `Encounters.level`), never below the ROM's level. It is not evolved: the prize is the species on the card.
- **Items: a new shelf.** Held items the game otherwise sells only for Battle Points after the League, a few of them, so the coins buy something the shops do not:

| Goldenrod | Coins | Celadon | Coins |
|---|---|---|---|
| Rare Candy | 500 | PP Max | 3000 |
| PP Up | 1000 | Zoom Lens | 1500 |
| Wide Lens | 1500 | Metronome | 3000 |
| Scope Lens | 2500 | Expert Belt | 4000 |
| Muscle Band | 3000 | Lucky Egg | 8000 |
| Wise Glasses | 3000 | | |

  At ¥20 a coin, a Rare Candy is ¥10,000 and a Muscle Band ¥60,000 for a player who buys the coins instead of winning them. The level cap still stops a Rare Candy.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **Both vendors stay behind the counter** and open the same screen on their own shelf. Removing one would leave a hole in the map for nothing.
2. **Items have no vendor of their own.** The shelf is reached with left and right from either vendor; the vendors' hello says "TMs, Pokémon and items".
3. **The item lists and prices above.** Bottle Caps, Ability Capsules and Choice items are left out on purpose: they are rewards of other parts of the game (achievements, the Battle Tower) and coins can be bought with money.
4. **Double Team stays in Celadon.** It is the weak one of the six TMs, and I would not have chosen it, but swapping a TM moves where another one is found; to do apart if wanted.
5. **Prize Pokémon levels follow the badges**, with the ROM's level as the floor. With no badges nothing changes.
6. **A full party sends the prize Pokémon to the PC box**, with the usual line, instead of the ROM's "no more room".
7. **The purple pill and the coin sign** are the counter's colour, as Buena's points and the BP counters have their own.
8. **The slots, the Card Flip and the coin vendor are not touched.** The minigames stay classic, as decided on 2026-11-17.

## How it is built

- `cart/runtime/PrizeCorner.lua`: the two corners' shelves as data (TMs and Pokémon as the ROM has them, the items above), the coins (`CoinCase`), what a pick does (give, take the coins, the Pokédex entry of a new species through the engine's `GameCornerPrizeMonCheckDex`), the level rule. Pure functions for the unit test.
- `cart/runtime/ui/PrizeView.lua`: the screen. It draws with `MartView`'s cards and `BagView.paint`'s bar and tabs, so a change to the shop's cards reaches it.
- The four vendors' scripts are taken over at their labels (`GoldenrodGameCornerTMVendorScript`, `GoldenrodGameCornerPrizeMonVendorScript` and Celadon's two) through `ScriptLink`, as the cart's other owned scripts: the hello and the Coin Case check stay the ROM's lines, the menu loop becomes the screen. The engine is not edited.
- `TmSources.lua` keeps reading the ROM's scripts for the prize TMs, which do not change. A unit test pins that the six TMs of `PrizeCorner` are the six it finds.
- The GUIDE's and the README's lines about the Game Corner, if any mention the prizes.

## The PRs

| # | What | Tests |
|---|---|---|
| 1 | The screen with the TM and Pokémon shelves, both corners, today's prizes. Pokémon to the box on a full party | unit `polished_cart_prizecorner_test.lua` (shelves, owned, caught, prices, picks); driver `prizecorner.lua` (both corners: open from each vendor, change shelf, a TM, a Pokémon, not enough coins, shots) |
| 2 | The item shelf and the badge levels of the prize Pokémon | the unit test's item and level cases; the driver buys an item with a quantity and checks a level at 0 and at 8 badges; `celadon.lua` still passes |

Drivers run on my PC as usual; no full battery.

## Changes while coding

- **PR 1.** The scripts are not taken over at their labels: the cart answers the vendors' own loop instead. ScriptLink's `special` skips the coin box when a prize menu follows, and a `verticalmenu` arm opens the screen for a corner's menu of three prizes and Cancel (`PrizeCorner.shelfOf`: a first row "TM.." is the TM vendor's, any other the Pokémon vendor's). B answers the menu with 0, so each vendor says the ROM's own goodbye. The vendors' lines (the question, "Here you go!", too few coins, the TM already owned, no room) are read from the branches of the same script (`PrizeCorner.lines`), so each corner keeps its own wording: Goldenrod's "TM35 Flamethrower. Is that right?", Celadon's "OK, so you wanted an Eevee?" ("a" made "an" before a vowel: the ROM has "a Eevee").
- **PR 1.** The screen is the engine's mart model (`MartMenu`) opened with `cartPrize`, drawn by `ui/PrizeView.lua` with MartView's cards and the bag's paint. Four cards in view, not five: the footer "LEFT - RIGHT: change shelf" of the mock-up takes the last row.
- **PR 1.** A Pokémon's card line is its types and its Pokédex kind ("Psychic. The Psi Pokémon."), the ROM's data, in place of the mock-up's placeholder sentences.
- **PR 1.** A Pokémon picked closes the screen for the give (the "Here you go!", the nickname question or the box line run in the script, as the ROM's), and the screen opens again on the Pokémon with the cursor where it was.
- **PR 2.** Celadon's Metronome is `METRONOME_I` in the items (the move has the plain name).
- **PR 2.** An item asks how many on the shop's quantity panel, in coins ("500 coins each", "After 3500 coins"), then the vendor's question with the count before the name ("3 Rare Candy. Is that right?"; Celadon's "a" is dropped before a count). Its card has how many are in the bag at the top right, in blue.
- **PR 2.** The vendors' hello is left as the ROM's ("We exchange your coins for fabulous prizes!"): it does not list the shelves, and it already covers the items.
- **PR 2.** The level rule as planned makes the three Pokémon of a corner come at the same level once the badges pass the ROM's levels (Celadon's three at 36 with eight badges); the prices still differ by the species.
