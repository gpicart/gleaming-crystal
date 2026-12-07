# Plan: prizes per COMPLETION category, and achievements on the counters

Written 2026-11-16 from a brainstorm. I asked for it at 19:44 UTC: prizes per category of COMPLETION, themed to the category, and achievement-style tiers on the counters with related rewards. At 19:49 UTC I chose who hands the category prizes over (Prof. Elm calls and gives them) and said the category prizes must be large, because those percentages take long. The rest of "Starting decisions" is the brainstorm's proposal. I approved the whole plan at 19:52 UTC ("OK"), decision 10 as recommended. Every change made while coding goes in "Changes while coding" at the end.

Two PRs, small to medium each. The plan is written on `main` at 961b3b1.

## What the player gets

- **Category prizes.** Each of COMPLETION's eight rows pays its own prizes as it fills, themed to the row. Prof. Elm phones the player and the prize arrives with the call. No trip to New Bark.
- **Achievements.** Six of the counters of the Counters page pay small themed sets at fixed tiers, on the spot: a box after the battle, "Achievement! 50 Wild KOs." and the items.
- **The total.** Only the 100% prize stays (the ★, 50 BP, a Gold Bottle Cap). The 25, 50 and 75% prizes of the total go away: the categories pay for that progress now.

## Starting decisions

1. **Categories pay through Elm's call** (my call). One call hands over everything waiting.
2. **Category prizes are large** (my call). The tables below.
3. **Long rows pay at 25, 50, 75 and 100%; short rows at 50 and 100%.** Pokédex, Trainers, Items and Decor are long lists. Badges, Records, Facility and Story are short (Facility and Story have two cells with EXTRAS Off, four with it On), so four steps mean nothing there.
4. **Achievements arrive by themselves**, with no one to visit. The bag full sends the items to the PC, with a line.
5. **Wild KOs and Caught do not pay the same thing.** Wild KOs pays shop balls, Caught pays Apricorn balls.
6. **No achievement for Shinies, Tower, Defenses, Cups or Time.** Shinies is luck, Time pays for leaving the game open, and the other three already pay BP.
7. **Achievements do not count for COMPLETION.** They are not marks of RECORDS and add no row. The ★ keeps meaning "all the content", not "500 knock-outs".
8. **Early tiers are a shop trip in size**, and no tier gives a shop item before the story's marts sell it at that point of a normal run.
9. **Old saves are paid what they already reached**: one call for every category prize passed, one box sequence for the achievements. The total's 25/50/75 prizes already taken are kept; a save that had not taken them does not get them.
10. **The achievements follow EXTRAS** (approved as recommended): with EXTRAS Off no achievement is paid (the tiers are remembered and paid once EXTRAS is on). Free potions and balls change Polished's curve a little, and the audit already flagged extras that are on against the "faithful" claim. The category prizes stay as Elm's prizes are today, with EXTRAS On or Off.

## The category prizes

| Row | 25% | 50% | 75% | 100% |
|---|---|---|---|---|
| Pokédex | Fire, Water, Thunder and Leaf Stone | Sun Stone, Moon Stone, Linking Cord, Lucky Egg | Master Ball | 2 Master Balls, Gold Bottle Cap |
| Trainers | 3 PP Up | 5 PP Up | PP Max, 3 PP Up | 3 PP Max |
| Items | 2 Nuggets | Big Nugget | 2 Big Nuggets | 5 Big Nuggets |
| Decor | 10 BP | 20 BP | 30 BP | 50 BP |

| Row | 50% | 100% |
|---|---|---|
| Badges | one of each vitamin | three of each vitamin |
| Records | 3 Bottle Caps | Gold Bottle Cap, 3 Bottle Caps |
| Facility | 20 BP | 50 BP, Gold Bottle Cap |
| Story | 5 Rare Candies | 10 Rare Candies |

The denominators change with EXTRAS (Completion.rows); the prizes are the same, as today.

## The achievements

| Counter | Tiers | Prizes, in order |
|---|---|---|
| Wild KOs | 10, 50, 100, 250, 500 | 5 Poké Balls; 5 Great Balls; 10 Great Balls; 10 Ultra Balls; 20 Ultra Balls |
| Caught | 10, 25, 50, 100, 200 | 2 Friend Balls; 2 Level, 2 Lure; 2 Fast, 2 Heavy, 2 Moon; 2 of each of the seven; 3 of each of the seven |
| Trainers | 10, 50, 100, 250, 500 | 3 Potions, Antidote, Paralyze Heal; 3 Super Potions, Awakening, Burn Heal, Ice Heal; 3 Hyper Potions, 2 Full Heals, Revive; 3 Max Potions, 3 Full Heals, 2 Revives; 3 Full Restores, Max Revive |
| Hatched | 1, 5, 10, 25, 50 | Everstone; Destiny Knot; Bottle Cap; 2 Bottle Caps; 3 Bottle Caps |
| Alphas | 1, 5, 10, 25 | Bottle Cap; Bottle Cap; 2 Bottle Caps; Gold Bottle Cap |
| Steps | 1,000, 10,000, 50,000, 100,000 | 3 Repels; 3 Super Repels; 5 Max Repels; 10 Max Repels |

Twenty-eight boxes in a whole save.

## What was checked before planning

- COMPLETION's rows are `Completion.rows` (`cart/runtime/Completion.lua`): dex, badges, trainers, items, decor, records, facility, story, each with `done`, `all`, `pct`.
- Today's prizes are `cart/runtime/CompletionPrizes.lua`: marks 25/50/75/100 of the total, `save.gleamingPrizes`, a wrap of `World.interactBody` for Elm in ELMS_LAB, one prize a talk, an AGENDA row, and the Gold Bottle Caps owed to old saves (`GoldCap.owed`) handed over in the same talk.
- The counters are `cart/runtime/Counters.lua` (`save.gleamingCounters`), fed by `battle.ended`, `pokemon.caught`, `egg.hatched`, `world.stepped`.
- The cart already rings its own special call: `cart/runtime/Announce.lua`, id 200, its own queue, Elm as caller (contact 4) with his own lines. The slot is filled only on a map load with the slot empty.
- The item names used in the tables appear in the cart's code or data (Master Ball, PP Up, PP Max, Nugget, Big Nugget, Rare Candy, Bottle Cap, Everstone, Destiny Knot, Lucky Egg, Linking Cord, the seven Apricorn balls, the Repels, Full Heal, Revive, Max Revive, Full Restore).
- **Not checked:** nothing was run. Whether Polished's item table has every vitamin, status heal and stone under these names; whether Polished already gives the Lucky Egg, the Everstone or the Destiny Knot as a one-time gift somewhere (a second one is harmless, but coding says so here); at which badge each mart starts selling Great and Ultra Balls, against decision 8; whether a call's script can give items with the same ops Elm's lab script uses.

## PR 1: category prizes by Elm's call (small to medium)

- **Rules.** `CompletionPrizes.lua` gets a table per row (`Prizes.ROWS[key][mark]`) and pure functions: the prizes a save is owed given the rows, the marking of one as given. `save.gleamingPrizes` keeps its number keys for the total and gains `rows = { dex = { [25] = true }, ... }`. `Prizes.LIST` keeps only 100.
- **The call.** A second kind in Announce's queue (or a sibling queue through the same row and id 200, whichever keeps Announce's seeding of old saves untouched): when a prize is owed and no call of the cart is waiting, Elm's call is queued. Its script: his greeting, one line naming the row and the percentage, the items and BP, the bag-full line. Everything owed in one call. The call rings even if Elm's lab was never revisited; Elm's number is in the phone from the start.
- **The lab.** The wrap of `interactBody` stays for the total's 100% and the owed Gold Bottle Caps, and also hands over category prizes still waiting (a player standing in front of him should not have to leave the map to be called).
- **AGENDA.** "Elm: a prize" stays, for the 100% and for a call that has not rung yet.
- **Old saves.** The first load computes what the rows already passed; nothing is marked given silently.
- **Tests.** Unit: each row's marks, the short rows' two steps, EXTRAS Off denominators, one call for several prizes, an old save with total prizes taken, bag full. Driver `prizes.lua`: a stand-in save past two marks, the call rings on a map load, the bag holds the items.
- **Docs.** `docs/extras.md`, the GUIDE's page that names Elm's prizes, CHANGELOG.

## PR 2: achievements on the counters (small to medium)

- **Rules.** New `cart/runtime/Achievements.lua`: the tiers' table, `owed(save)` and `give(save, env)` as pure functions; `save.gleamingAchievements = { wildKOs = 2, ... }` (the tiers paid).
- **The box.** Counters' events only mark the save; the box is shown from the map, at the first moment the world is idle after the battle or the hatch (never from inside the battle's own screens). Several tiers at once show one after another.
- **The Counters page.** If it fits the row's sixteen glyphs, the next tier after the value ("37/50"); otherwise the page is left as it is. Decided while coding, with a screenshot.
- **EXTRAS.** Per decision 10.
- **Challenges.** NO ITEMS and Hardcore still receive the items; their rules already forbid using them.
- **Tests.** Unit: each counter's tiers, two tiers crossed at once, old save, EXTRAS Off then On, bag full. Driver `records.lua`, a new part: a counter set one short of a tier, one wild KO, the box and the bag.
- **Docs and zip.** `docs/extras.md`, CHANGELOG, a zip named after this PR's number.

## Out

- New decorations or titles as prizes.
- Achievements on Shinies, Tower, Defenses, Cups, Time.
- A separate achievements page.

## Tests to run

Unit tests and the `prizes` and `records` drivers per PR. No full battery while I am playtesting, unless he asks.

## Changes while coding

- **PR 1, the call's id.** Elm's call is a sibling row at id 201, not a second kind in Announce's queue at 200: it keeps Announce's seeding and its EXTRAS rule untouched (the category prizes ring with EXTRAS Off too), and the caller is always Elm. Both queues ring only into an empty slot, so the two never ring on the same map.
- **PR 1, the lab.** Talked to with category prizes owed, Elm asks to see the card's COMPLETION and hands everything over; a call queued for them is taken off the slot.
- **PR 1, a row with nothing to count** (`all` = 0, which Completion shows as 100%) pays nothing.
- **PR 1, drivers.** `tools/driver_seed.lua` turns the category prizes off (`Prizes.state.rowsOff`) for every driver but `prizes.lua`, as it does for Lyra's calls (`DRIVER_ANNOUNCE=on` turns both on).
- **PR 2, when the boxes show.** A frame listener (`Snapshot.onStep`) starts the cart's script once the world has been settled for 12 frames and a tier is owed: no hook in the battle's or the hatch's own screens.
- **PR 2, the Counters page.** It shows "value/next tier" (thousands as "k": "1234/10k") while a tier is left and EXTRAS is on; every row fits its sixteen glyphs (the longest, "Steps 99999/100k", is sixteen). Screenshot in the records driver (`records-counters-next-tier.png`).
- **PR 2, texts.** "10 wild Pokémon defeated!" (not "knocked out", which does not fit the box with a long number).
- **PR 2, drivers.** `tools/driver_seed.lua` turns the achievements off (`Achievements.state.off`) for every driver but `records.lua`. The records driver stands in the 1,000th step (`Counters.add`; the step event itself is walked in `qol20.lua`).
- **PR 2, decision 8 checked against Polished's marts:** Great Balls are sold from Goldenrod, Super Potions from Azalea, Burn and Ice Heals from Goldenrod, Hyper Potions and Super Repels from Olivine, Ultra Balls, Max Potions and Max Repels from Blackthorn. The tiers that may come a little early on a fast run are Wild KOs 50 (Great Balls before Goldenrod) and Steps 10,000 (Super Repels before Olivine); not measured on a real run.
- **Checked.** Every item name is in Polished's table under the name used (the driver gives them; `ThunderStone` is Polished's spelling). Polished's Elm already gives one Master Ball in his lab after the eighth badge (seen in the driver's log), so with the Pokedex row a full save ends with four.
