# Plan: base forms from the DexNav, with WILD SCALING on

Written 2026-11-18 from a brainstorm. I noticed that with WILD SCALING on some Pokemon are never met in their base form again, and proposed that the DexNav let the player find them. The brainstorm checked how much is really lost and offered four ways: a call of the base form from the DexNav, rare slots that evolve only half the time, both, or nothing. I chose, on a card at 16:31 UTC, **the call of the base form from the DexNav**. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. The plan is written on `main` at 5c0e2a5.

## What was checked before planning

**What WILD SCALING evolves.** `battle/Scaling.lua` evolves only the rare slots of a table, when the raise crosses the species' evolution level (`Scaling.wildEvolve`):

- grass and cave slots 4 to 7 (10, 5, 3 and 2 percent: one encounter in five),
- the third water slot (one in ten),
- the last entry of a rod's list, of a Headbutt tree's lists and of a Rock Smash rock's list.

The common slots stay base forms at any level. Caterpie, Pidgey, Rattata, Zubat and Geodude sit on common slots of several maps and are met as before.

**What is lost.** Counted with a scratch script over Polished 3.2.3's public wild tables (`data/wild/*.asm`); the count is close, not exact. Of 187 wild species 110 can evolve, and 21 of those sit only on rare slots, on every map they are found. Once the reference is high enough, these are never met in the wild as themselves:

Abra, Chansey, Cubone, Dunsparce, Electabuzz, Farfetch'd, Gloom, Hoppip, Jigglypuff, Magby, Magmar, Mareep, Mr. Mime, Phanpy, Pikachu, Pupitar, Rhydon, Scyther, Teddiursa, Weepinbell and Yanma.

Breeding still gives every one of them. What breeding does not give back early is the choice of branch: since stone and friendship rows evolve from level 30 (PR #521), a wild Gloom or Scyther arrives already decided (Vileplume or Bellossom, Scizor or Kleavor). The same holds on any map where a species has only a rare slot, even when a common slot exists far away.

**What the DexNav already knows.** `DexNav.evolveEntries` keeps each rare entry's own species in `base` beside the species the scaling gives it, and `DexNav.group` marks the row with `evolvedFrom`. The area screen draws the orange mark on it and the card says "Evolved by Wild Scaling". A call of the row gives the evolved species (`DexNav.call`, `callTree`, `callRock`). The card's keys are A (call), B (back), left and right; SELECT is free there.

DIFFICULTY plays no part: WILD SCALING is its own option, and the feature is the same on Normal, Hard and Ultra.

## The decisions

1. **A second call on the card.** The card of a row with `evolvedFrom` gains a line under its button: `SEL Base form: MAREEP`. SELECT calls the base form. Rows that WILD SCALING did not evolve have no such line, and SELECT does nothing on their cards.
2. **What the call gives.** The slot's own species at the slot's scaled level, with the slot's form: the encounter the map would have given without the evolution. A Mareep at level 45 on Route 43, where the row shows Ampharos. It evolves at its next level unless the player stops it; that is the player's business, as with any Pokemon caught late.
3. **Which entries.** A row can hold entries the scaling evolved beside entries that are the row's species from the start (a Pidgeotto slot and an evolved Pidgey slot). The base call rolls only among the entries whose `base` differs from the row's species, by their weights. When they have different bases (a Pidgeot row from a Pidgey slot and a Pidgeotto slot), the line names the lowest stage and the call gives that one.
4. **Every way of meeting.** Grass, cave, surf, the three rods, Headbutt and Rock Smash. The tree's and the rock's base calls go through the same pinned rolls as their ordinary calls (`World.treemonRandom`, `World.rockmonRandom`), with the scaling's evolution left out for that one battle.
5. **The same refusals.** The base call is refused for the reasons the ordinary call is (no Pokemon able to fight, not facing water, a tree or a rock, another tree's list), with the same texts on the same line.
6. **The Pokedex.** A base form never seen is named `?????` on the line and can be called all the same, as unseen rows are today. The battle marks it seen. The area's count (6/12) does not change: it counts rows, and the base form has no row of its own here.
7. **The chain.** Nothing new: the chain counts the species fought, so base calls build a chain of the base species and break a chain of the evolved one, as any other wild battle would. The chain's rewards (perfect DVs, the egg move, the hidden ability, the shiny tries) apply to a called base form when the chain is its own.
8. **Random encounters do not change.** Walking in the grass gives the evolved species on a rare slot, as today. START's random call on the area screen does not pick base forms either.
9. **No new option row and no save data.** The line shows whenever WILD SCALING has evolved the row.
10. **The engine is not touched.** Everything is in `cart/`.

## The PR

- `DexNav.lua`: `DexNav.baseOf(row)` (the base species the line names, or nil) and a `base` flag through `DexNav.call`, `callTree` and `callRock`: `DexNav.roll` filtered to the evolved entries, and the scaling's evolution skipped for the roll. The encounter keeps no "scaled from" mark, since nothing evolved.
- `ui/DexNavMenu.lua`: the card's view gains `base = { label, ok }`, SELECT in `updateCard`, and the keys line of the card names it.
- `ui/DexNavView.lua`: the card draws the line under its button, in the small font, with the base form's mini when it has been seen.
- `docs/extras.md`: one sentence under the DexNav.

Tests:

- `polished_cart_dexnav_test.lua`: a row evolved by the scaling offers its base and an untouched row does not; the base roll takes only evolved entries and gives the slot's species, form and scaled level; a row with two bases names the lowest stage; the refusals; a tree's and a rock's base call.
- `cart/tests/drivers/dexnav.lua`: with WILD SCALING on and a high reference, open the card of an evolved row, press SELECT, and check the wild Pokemon is the base form at the scaled level. One capture of the card for the review.

Not in this plan: rare slots that evolve only part of the time (the brainstorm's option B), and base forms on the Pokedex's Area page.

## Changes while coding

- **The card's button is split, not a line under it.** The card has no room under its button (it ends at the screen's last pixel row). When the call is open, the button row holds two buttons: `A Call` in orange and `SEL Base: Rattata` in green. When the call is refused, the refusal takes the whole row as before, since it applies to both calls. The base form's mini is left out: the button is 11 pixels high.
- **The tree's and the rock's base calls** reach the engine's own Headbutt and Rock Smash code, which rolls through the scaling's wraps. The DexNav sets `Scaling.state.keepBase` before such a call; the scaling's next rare roll leaves the species as it is and clears it. Every other DexNav call clears it first, so it never outlives one call.
- **The slot's variant form** is kept for the base call even where the evolution dropped it (a target without that form): the entry keeps `baseSlotForm`.
- **Lowest stage without the species table** (unit tests only): the base of the lowest slot level.
